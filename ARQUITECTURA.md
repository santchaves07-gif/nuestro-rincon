# Arquitectura y modelo

## Componentes

- React, TypeScript y Vite entregan un cliente estático adaptable y una PWA.
- Supabase Auth autentica correo y contraseña; PostgreSQL es el origen de verdad.
- RLS limita lecturas y cambios a la pareja asociada al perfil autenticado.
- RPC `create_couple`, `create_invitation`, `accept_invitation` y `submit_letter` realizan operaciones atómicas que el cliente no puede simular con escritura directa.
- Storage contiene objetos privados `memories`; la carpeta inicial es el UUID del espacio y RLS comprueba esa membresía. Las URLs firmadas expiran y se regeneran al consultar.
- Postgres Changes envía cambios de planes y nota diaria solo a clientes autorizados.

## Relaciones

```text
auth.users 1—1 profiles — couple_id — 1 couples
couples 1—N entries
couples 1—N daily_notes
couples 1—N answers
couples 1—N invitations (hash de código, expiración y uso)
couples 1—N letters 1—1 letter_bodies
couples 1—N storage.objects (ruta bajo el UUID del espacio)
```

`couples.owner_id` y `couples.partner_id` identifican los dos integrantes. Los índices de perfil impiden que una cuenta tenga dos parejas activas; el RPC de vinculación bloquea la invitación y ocupa el único segundo puesto en la misma transacción. El perfil solo puede editar `display_name` y `avatar_path`; su `couple_id` solo cambia desde funciones privilegiadas.

## Cartas cerradas

Los metadatos de carta y su cuerpo viven en tablas separadas. El cliente no tiene permisos de inserción directa. `submit_letter` verifica membresía, destinatario distinto del remitente y fecha de apertura. La política de `letter_bodies` usa el reloj de PostgreSQL: autor o destinatario después de `opens_at`. Una consulta manipulada antes de tiempo no devuelve el cuerpo.

## Límites y riesgos operativos

Supabase Free tiene cuotas, puede pausar proyectos inactivos y no incluye copias automáticas. Las imágenes privadas consumen la cuota de Storage y ancho de banda. Exportar JSON no incluye los archivos; descargarlos requiere sesión y enlaces firmados. GitHub Pages no debe usarse como alojamiento de un SaaS comercial. Esta configuración está dirigida a uso personal/no comercial. Los proveedores pueden cambiar precio y condiciones.

La PWA almacena solo el cascarón estático; no guarda consultas autenticadas en caché ni encola operaciones. Sin conexión se muestra estado informativo y no se afirma sincronización. La app no implementa push ni notificaciones de fondo.
