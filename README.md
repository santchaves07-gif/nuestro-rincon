# Nuestro Rincón

Aplicación web progresiva para que una pareja comparta planes, recuerdos, notas y cartas. Usa Supabase para iniciar sesión y guardar los datos; GitHub Pages aloja la interfaz.

## Estado y uso

La aplicación está publicada en [Nuestro Rincón](https://santchaves07-gif.github.io/nuestro-rincon/) y el código está en [GitHub](https://github.com/santchaves07-gif/nuestro-rincon). Regístrate con correo y contraseña; Supabase puede pedir confirmar el correo. Una persona crea el rincón y desde Ajustes comparte una invitación privada.

En **Recuerdos**, los botones “Añadir foto” y “Nuevo recuerdo” abren el mismo formulario para escribir título, descripción y adjuntar una foto opcional. **Calendario** presenta un mes visual, permite completar o cancelar eventos, repetirlos cada mes y genera el recordatorio mensual del aniversario guardado en Ajustes. **Cartas** separa las cartas abiertas de las que esperan su fecha. **Nuestra historia** organiza recuerdos y planes en una línea de tiempo.

El propietario del rincón puede eliminarlo desde Ajustes después de dos confirmaciones. Se borran las fotos, cartas, planes y datos compartidos; después podrá crear otro con la misma cuenta. Esta acción es permanente y también afecta a la cuenta invitada.

## Ejecutar en un computador

Se necesita Node.js 20 o posterior.

1. Descarga o clona este repositorio.
2. Copia `.env.example` como `.env.local`.
3. Completa `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY` con la URL y la clave pública del proyecto Supabase. Nunca uses la clave `service_role` en la aplicación.
4. Ejecuta `npm install` y luego `npm run dev`.

## Publicar en GitHub Pages

El workflow `.github/workflows/deploy.yml` construye y publica el sitio al actualizar `main`. En Settings → Secrets and variables → Actions → Variables deben existir `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY`. Son valores del cliente web; los datos privados se protegen con autenticación y políticas RLS en Supabase. En Settings → Pages selecciona GitHub Actions.

## Seguridad y cambios de base de datos

Las tablas usan políticas de seguridad por pareja y el bucket de imágenes es privado. La clave pública no concede acceso administrativo. No publiques credenciales privadas. El contenido de cartas programadas se mantiene separado hasta la fecha de apertura.

Para instalar desde cero ejecuta `supabase/schema.sql`. En el proyecto ya existente, las migraciones nuevas se ejecutan desde Supabase → SQL Editor; revisa el archivo indicado antes de aplicar cambios.

El proyecto Supabase usa el plan Free. Consulta sus límites y condiciones vigentes directamente en Supabase antes de ampliar el uso. Exportar registros desde la aplicación no incluye las fotografías.

## Funciones y límites conocidos

Incluye correo/contraseña, recuperación de acceso, creación e invitaciones de pareja, perfiles, tema claro/oscuro, recuerdos con fotos, planes, eventos, recordatorios mensuales, sueños, cartas con apertura programada, nota diaria, preguntas, razones, canciones y sorpresas.

La PWA puede mostrar recursos básicos sin conexión, pero no guarda cambios para sincronizarlos después. Las notificaciones push requieren aplicar la migración de `supabase/migrations/20261211_web_push_notifications.sql`, desplegar la función `notify-partner` y guardar las claves VAPID como secretos de Edge Functions en Supabase. Cada persona debe activar los avisos desde Ajustes en cada dispositivo. La edición completa de todos los elementos, administración avanzada de álbumes y papelera todavía requieren trabajo. Conviene probar el uso compartido con las dos cuentas de la pareja.

## Instalar en el teléfono

- iPhone: abre el sitio en Safari → Compartir → Agregar a pantalla de inicio.
- Android: abre el sitio en Chrome → menú → Instalar aplicación.
