# Nuestro Rincón

Aplicación web/PWA privada para un espacio de pareja. El cliente sirve desde GitHub Pages y usa Supabase para autenticación, datos multi pareja, fotos privadas y cambios compartidos en tiempo real.

## Arquitectura antes de implementar

La propuesta, relaciones entre tablas, reglas de autorización y límites están documentados en [ARQUITECTURA.md](./ARQUITECTURA.md). La decisión central es que PostgreSQL impone la membresía, no la interfaz. El contenido de cartas programadas está separado y protegido por una política que valida la fecha con el reloj de la base de datos.

## Requisitos y configuración local

Se requiere Node.js 20 o posterior y npm.

1. Crea un repositorio GitHub llamado `nuestro-rincon` y copia el contenido de esta carpeta a la raíz del repositorio.
2. Crea una cuenta/proyecto Supabase en el plan Free. Evita activar complementos o planes pagos. El proyecto puede pausarse tras una semana inactivo y sus límites actuales incluyen 500 MB de base, 1 GB de archivos, hasta 50.000 usuarios activos mensuales y límites de transferencia y Realtime. No hay backups automáticos en Free. Confirma la tarifa vigente antes de usarlo con más personas.
3. En Supabase → SQL Editor, ejecuta el archivo completo `supabase/schema.sql` una vez. Comprueba que aparecen las tablas, las políticas RLS y el bucket privado `memories`.
4. En Authentication → URL Configuration, añade la URL local `http://localhost:5173` y la URL publicada `https://TU_USUARIO.github.io/nuestro-rincon/` como Site URL/redirect URL. Configura recuperación de contraseña para volver a esa URL.
5. Copia `.env.example` a `.env.local` y asigna el Project URL y la clave pública anon/publishable desde Project Settings → API. Nunca pongas `service_role` en el cliente ni en GitHub.
6. Ejecuta `npm install` y `npm run dev`.

## Publicación en GitHub Pages

El workflow `.github/workflows/deploy.yml` compila y publica en cada push a `main`. En el repositorio crea Actions Variables `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY`; son configuración pública del frontend, no secretos privilegiados. En Settings → Pages selecciona GitHub Actions como fuente. Confirma el subdirectorio si cambias el nombre del repositorio: edita `base` en `vite.config.ts`.

Pages sirve archivos estáticos. La documentación de GitHub indica límites de sitio (1 GB publicado y 100 GB/mes de ancho de banda blando) y excluye usos primariamente dirigidos a SaaS comercial. No alojes un negocio en este despliegue.

## Probar dos integrantes y dos parejas

1. Crea una cuenta con el correo de la primera persona y confirma el correo.
2. Inicia sesión, crea el espacio y desde Ajustes genera una invitación. Comparte el código por un canal privado; vence en 48 horas y es de un uso.
3. En una sesión privada u otro dispositivo, registra la segunda cuenta y canjea el código.
4. Crea un plan/nota en una sesión; la otra debe verlo al sincronizar. La suscripción Realtime cubre planes y notas.
5. Crea otra pareja con dos cuentas adicionales. Intenta leer o modificar filas de la primera pareja usando el cliente anon y una sesión de la segunda: RLS debe denegar filas ajenas. Revisa también Storage bajo `memories` y que una carta cerrada no entregue `letter_bodies.body` al destinatario hasta su apertura.
6. Para auditar las políticas, usa dos sesiones autenticadas distintas; una consulta como `select * from entries` desde la segunda cuenta solo puede devolver filas de su propia pareja.

No se pueden completar pruebas end-to-end sin un proyecto Supabase y cuentas configuradas. El build también requiere Node/npm y dependencias instaladas; el entorno de generación no trae npm.

## Uso y capacidades

Correo/contraseña, recuperación, creación de espacio, invitaciones de uso único, perfiles/fecha/nombres, tema claro/oscuro, planes, recuerdos, eventos, sueños, cartas con fecha protegida, nota compartida diaria, pregunta/respuestas, frasco de mensajes, razones, canciones y sorpresas. Fotos se redimensionan y convierten a WebP en el navegador antes de subirlas a Storage privado. La PWA guarda el cascarón estático solamente. No hay cola de escrituras offline ni notificaciones push.

## Mantenimiento, datos y recuperación

- Actualizar: modifica el cliente, revisa SQL de migración versionado y publica en `main`.
- Controlar cuota: revisa Usage en Supabase, prioriza imágenes WebP pequeñas y borra fotos innecesarias; Free no incluye backup automático y los proyectos pueden pausarse.
- Exportar: Ajustes → Exportar mis datos descarga registros JSON, no fotografías.
- Recuperar cuenta: usa “¿Olvidaste tu contraseña?” y revisa correo/redirects de Supabase Auth.
- Resolver conexión: verifica internet, URL/anon key, redirect URLs, estado de proyecto Supabase y consola del navegador. Una sesión sin conexión no implica sincronización.
- Eliminar: las operaciones de contenido piden confirmación cuando aplican; la eliminación de un espacio/cuenta debe realizarse en Supabase con cuidado y elimina datos relacionados por cascada.

## Instalación PWA

- **iPhone:** abre la URL en Safari → Compartir → Agregar a pantalla de inicio.
- **Android:** abre en Chrome → menú → Instalar aplicación o Agregar a pantalla principal.
- **Computador:** usa la opción de instalar del navegador compatible.

El modo offline solo ofrece recursos estáticos y la página informativa de desconexión. La aplicación no simula notificaciones push ni escritura sincronizada sin red.
