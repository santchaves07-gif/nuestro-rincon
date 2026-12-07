# Nuestro Rincón

Aplicación web progresiva para que una pareja comparta planes, recuerdos, notas y cartas. Usa Supabase para iniciar sesión y guardar los datos; GitHub Pages aloja la interfaz.

## Estado actual

La aplicación ya compila y muestra la pantalla de acceso. El esquema de base de datos está en `supabase/schema.sql`; fue instalado en el proyecto Supabase conectado. El repositorio público es [santchaves07-gif/nuestro-rincon](https://github.com/santchaves07-gif/nuestro-rincon).

Para probarla, cada persona debe registrarse con correo y contraseña. Supabase puede pedir confirmar el correo. Después una persona crea el espacio y comparte la invitación desde Ajustes. No compartas contraseñas ni códigos de invitación públicamente.

## Ejecutar en un computador

Se necesita Node.js 20 o posterior.

1. Descarga o clona este repositorio.
2. Copia `.env.example` como `.env.local`.
3. Completa `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY` con la URL y la clave pública del proyecto Supabase. Nunca uses la clave `service_role` en la aplicación.
4. Ejecuta `npm install` y luego `npm run dev`.

## Publicar en GitHub Pages

El workflow `.github/workflows/deploy.yml` construye y publica el sitio al actualizar `main`. En Settings → Secrets and variables → Actions → Variables deben existir `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY`. Son valores del cliente web; los datos privados se protegen con autenticación y políticas RLS en Supabase. En Settings → Pages selecciona GitHub Actions.

La URL prevista es https://santchaves07-gif.github.io/nuestro-rincon/.

## Seguridad y datos

Las tablas usan políticas de seguridad por pareja y el bucket de imágenes es privado. La clave pública no concede acceso administrativo. No publiques credenciales privadas. El contenido de cartas programadas se mantiene separado hasta la fecha de apertura.

El proyecto Supabase usa el plan Free. Consulta sus límites y condiciones vigentes directamente en Supabase antes de ampliar el uso. Exportar registros desde la aplicación no incluye las fotografías.

## Funciones y límites conocidos

Incluye correo/contraseña, recuperación de acceso, creación e invitaciones de pareja, perfiles, tema claro/oscuro y módulos de recuerdos, planes, eventos, sueños, cartas, nota diaria, preguntas, razones, canciones y sorpresas. Las fotos se optimizan en el navegador y se guardan en almacenamiento privado.

La interfaz necesita una prueba real con dos cuentas antes de considerarse validada de extremo a extremo. La PWA puede mostrar recursos básicos sin conexión, pero no guarda cambios para sincronizarlos después ni envía notificaciones push. La administración avanzada de álbumes, papelera, edición completa de todos los elementos y sincronización en tiempo real de cada módulo todavía requiere trabajo.

## Instalar en el teléfono

- iPhone: abre el sitio en Safari → Compartir → Agregar a pantalla de inicio.
- Android: abre el sitio en Chrome → menú → Instalar aplicación.
