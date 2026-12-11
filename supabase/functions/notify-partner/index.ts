import { createClient } from 'npm:@supabase/supabase-js@2.57.0'
// Pinned Web Push implementation; its encryption runs on Web Crypto under Deno.
// @ts-ignore Supabase Edge Runtime resolves this pinned npm package at deploy time.
import webPush from 'npm:web-push@3.6.7'

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...cors, 'Content-Type': 'application/json' },
})

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors })
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  try {
    const authHeader = req.headers.get('Authorization')
    if (!authHeader) return json({ error: 'Authentication required' }, 401)
    const projectUrl = Deno.env.get('SUPABASE_URL')!
    const publicKey = Deno.env.get('SUPABASE_ANON_KEY') ?? JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') ?? '{}').default
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}').default
    const auth = createClient(projectUrl, publicKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    })
    const { data: { user }, error: authError } = await auth.auth.getUser()
    if (authError || !user) return json({ error: 'Invalid session' }, 401)

    const admin = createClient(projectUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } })
    const { data: profile } = await admin.from('profiles').select('couple_id,display_name').eq('id', user.id).maybeSingle()
    if (!profile?.couple_id) return json({ error: 'No active corner' }, 403)
    const { type, id } = await req.json()
    let recipientId = ''
    let title = 'Nuestro Rincón'
    let body = 'Tu pareja compartió algo contigo.'
    let coupleId = profile.couple_id

    if (type === 'test') {
      recipientId = user.id
      title = 'Notificaciones activas ♡'
      body = 'Todo está listo. Nuestro Rincón puede avisarte cuando tu pareja comparta algo.'
    } else if (type === 'entry' || type === 'entry-status') {
      if (typeof id !== 'string') return json({ error: 'Invalid item' }, 400)
      const { data: entry } = await admin.from('entries').select('id,couple_id,created_by,kind,title,status').eq('id', id).maybeSingle()
      if (!entry || entry.couple_id !== coupleId || (type === 'entry' && entry.created_by !== user.id)) return json({ error: 'Item not found' }, 404)
      const { data: couple } = await admin.from('couples').select('owner_id,partner_id').eq('id', coupleId).single()
      if (!couple || ![couple.owner_id, couple.partner_id].includes(user.id)) return json({ error: 'Not a member' }, 403)
      recipientId = couple.owner_id === user.id ? couple.partner_id : couple.owner_id
      const verbs: Record<string, string> = { memory: 'guardó un recuerdo', event: 'añadió una fecha al calendario', plan: 'creó un plan', dream: 'compartió un sueño', message: 'dejó un mensaje', reason: 'añadió una razón bonita', song: 'añadió una canción', surprise: 'preparó una sorpresa' }
      title = type === 'entry-status' ? 'Actualizó el calendario ♡' : 'Algo nuevo en Nuestro Rincón ♡'
      body = type === 'entry-status' ? `Actualizó “${entry.title}” (${entry.status}).` : `${profile.display_name || 'Tu pareja'} ${verbs[entry.kind] || 'compartió algo'} contigo.`
    } else if (type === 'note') {
      if (typeof id !== 'string') return json({ error: 'Invalid note' }, 400)
      const { data: note } = await admin.from('daily_notes').select('couple_id,updated_by').eq('couple_id', coupleId).eq('note_date', id).maybeSingle()
      if (!note || note.updated_by !== user.id) return json({ error: 'Note not found' }, 404)
      const { data: couple } = await admin.from('couples').select('owner_id,partner_id').eq('id', coupleId).single()
      recipientId = couple?.owner_id === user.id ? couple?.partner_id : couple?.owner_id
      title = 'Te dejaron una nota ♡'
      body = `${profile.display_name || 'Tu pareja'} compartió un pensamiento para hoy.`
    } else if (type === 'answer') {
      if (typeof id !== 'string') return json({ error: 'Invalid answer' }, 400)
      const { data: answer } = await admin.from('answers').select('couple_id,created_by').eq('id', id).maybeSingle()
      if (!answer || answer.couple_id !== coupleId || answer.created_by !== user.id) return json({ error: 'Answer not found' }, 404)
      const { data: couple } = await admin.from('couples').select('owner_id,partner_id').eq('id', coupleId).single()
      recipientId = couple?.owner_id === user.id ? couple?.partner_id : couple?.owner_id
      title = 'Respondió a la pregunta del día ♡'
      body = `${profile.display_name || 'Tu pareja'} dejó su respuesta. Entra para leerla.`
    } else if (type === 'letter') {
      if (typeof id !== 'string') return json({ error: 'Invalid letter' }, 400)
      const { data: letter } = await admin.from('letters').select('couple_id,sender_id,recipient_id,opens_at').eq('id', id).maybeSingle()
      if (!letter || letter.couple_id !== coupleId || letter.sender_id !== user.id) return json({ error: 'Letter not found' }, 404)
      recipientId = letter.recipient_id
      title = letter.opens_at > new Date().toISOString() ? 'Una carta espera para ti ✉' : 'Te escribió una carta ✉'
      body = letter.opens_at > new Date().toISOString() ? `La carta se abrirá el ${new Date(letter.opens_at).toLocaleDateString('es-CO')}.` : `${profile.display_name || 'Tu pareja'} te escribió una carta.`
    } else {
      return json({ error: 'Unsupported notification type' }, 400)
    }

    if (!recipientId) return json({ error: 'No recipient yet' }, 409)
    const vapidPublic = Deno.env.get('VAPID_PUBLIC_KEY')
    const vapidPrivate = Deno.env.get('VAPID_PRIVATE_KEY')
    if (!vapidPublic || !vapidPrivate) return json({ error: 'Push server is not configured' }, 500)
    webPush.setVapidDetails('mailto:notifications@santchaves07-gif.github.io', vapidPublic, vapidPrivate)
    const { data: subscriptions, error: listError } = await admin.from('push_subscriptions').select('id,subscription').eq('user_id', recipientId).eq('couple_id', coupleId)
    if (listError) throw listError
    if (!subscriptions?.length) return json({ sent: 0, message: 'Recipient has not enabled notifications' })

    let sent = 0
    await Promise.all(subscriptions.map(async (row: any) => {
      try {
        await webPush.sendNotification(row.subscription, JSON.stringify({ title, body, url: './' }))
        sent++
      } catch (error: any) {
        const status = error?.statusCode ?? error?.status
        if (status === 404 || status === 410) await admin.from('push_subscriptions').delete().eq('id', row.id)
        else console.error('Push delivery failed:', status, error?.message)
      }
    }))
    return json({ sent })
  } catch (error: any) {
    console.error('notify-partner failed:', error?.message || error)
    return json({ error: 'Could not send notification' }, 500)
  }
})
