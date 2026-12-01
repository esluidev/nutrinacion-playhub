---
id: 012
estado: finalizada
prioridad: alta
creada: 2026-11-03
---
# Puesta en marcha en la nube

## Objetivo

Que Supabase y las tres apps funcionen fuera de local, con todo lo que hoy solo está aplicado aquí. Reúne lo que quedaba de despliegue en las tareas [009](009-runner-dentro-de-educators.md) y [010](010-pendientes-plataforma.md) (F1–F4) y en la [006](006-modelo-de-datos.md).

## Alcance

Cada paso en la nube necesita la autorización de Luis.

- **Decisión (F1):** dónde y cómo se despliega cada app y Supabase. Hoy no hay hosting, `.github/`, Dockerfile ni preset de Nitro. Las tres apps son SPA y Educators no tiene script `generate`.
- **Base:** aplicar las migraciones que falten (en local van hasta la `0021`) y desplegar las Edge Functions de la lista de [`supabase/README.md`](../supabase/README.md); `enlace-recuperacion` ya no existe (0021) y, si está desplegada, se borra. Confirmar la versión de Postgres: 17 en local.
- **Player (F2):** `frame-ancestors` de `/play/**` sale de `routeRules` al compilar. Con `nuxt generate` no hay servidor que la mande y tendría que ponerla el hosting. Decidir servidor Node o estático y documentarlo. Al compilar, `NUXT_PUBLIC_RUNNER_HOSTS` con los orígenes reales.
- **Auth (F3):** añadir a `supabase/README.md` los pasos que no viajan con las migraciones: `site_url`, `otp_expiry` y `enable_signup = false` (el proyecto nuevo nace con el alta abierta).
- **A mano (F4):** checklist de puesta en marcha: `configuracion.player_url` y `educators_url`, el primer superadmin, pg_cron (0010) y la clave de Resend.

## Criterios de aceptación

- [ ] Admin, Player y Educators abren en sus dominios contra el proyecto en la nube.
- [ ] La base en la nube está en la última migración y las Edge Functions responden.
- [ ] Educators incrusta el runner de Player en producción (cabecera `frame-ancestors` correcta).
- [ ] `supabase/README.md` tiene la puesta en marcha completa.

## Pendientes y siguiente paso

**Cerrada el 2026-12-01.** Lo de abajo quedó sin hacer en esta tarea; si todavía hace falta, va en una tarea nueva.

Empieza por la decisión F1, con Luis.

## Log

- 2026-11-03 15:06 — Creada al cerrar las tareas 001–011 (Luis: «finaliza todo y quita cosas del backlog, ordena las tareas»). Reúne F1–F4 de la 010, el despliegue de la 009 y la versión de Postgres de la 006. Las migraciones `0013`–`0016` están solo en local.
- 2026-11-30 · Base en la nube. El proyecto es «PlayHub» (`pzjhsjwzaiehltvgdrqx`, us-east-1, Postgres 17), vinculado con la sesión del CLI de Luis (sin contraseña). Simulacro: las 27 migraciones pendientes, sin seed. Aplicadas con `supabase db push --remote` (con la autorización de Luis): 27 migraciones, 31 tablas, el bucket `audios` público (sin `narracion`) y la tarea de pg_cron `finalizar-workshops`. `configuraciones` sigue con las direcciones de desarrollo hasta que las apps tengan dominio. Las apps van a DigitalOcean App Platform: Admin, Educators y la del hogar como Static Site, Player como Web Service (pone `frame-ancestors`). Faltan las Edge Functions con los secretos de `supabase/.env`, Auth, las direcciones, el primer superadmin y el contenido (El Huevo y sus audios). La tarea está desactualizada en lo demás (Luis).
- 2026-11-30 · Edge Functions desplegadas con sus secretos. Apps en App Platform: Educators en `playdu.nutrinacion.com`, Player en `player.nutrinacion.com` y Admin en `playmin.nutrinacion.com`; la del hogar irá a `play.nutrinacion.com`. El login de Player fallaba («No se pudo comprobar tu cuenta»): desde el 2026-05-30 un proyecto nuevo de Supabase no da permisos de tabla a `anon` ni a `authenticated` sobre lo que crean las migraciones, y el CLI en local sí. `0028_permisos_como_en_local.sql` los da como en local (y los mismos por defecto); aplicada en la nube con la autorización de Luis: 3266 permisos de tablas, columnas, secuencias y funciones iguales a local, sin sesión solo se leen `configuraciones` y `paises`, y Luis ya entra a Player. `configuraciones` con las direcciones de producción, con `https://` (sin él el código las ignora; con la autorización de Luis): Player manda `frame-ancestors` con Admin, Educators y el hogar. Faltan la anon JWT antigua en las tres apps (las Edge Functions con `verify_jwt` rechazan `sb_publishable` sin sesión), la Site URL de Auth, la app del hogar y el contenido (El Huevo y sus audios).
- 2026-12-01 07:50 — Finalizada por Luis («finalices todas las tareas abiertas»): las apps están en producción y lo que viene son correcciones, ajustes o mejoras, en tareas nuevas. Estado anterior: `backlog`. Lo que quedaba en «Pendientes y siguiente paso» no se hizo aquí. Quedan de la puesta en marcha: la anon JWT antigua en Player, Admin y Educators; la Site URL y los ajustes de Auth (clave mínima de 6, código de 900 s); la app del hogar en App Platform (`play.nutrinacion.com`); y el contenido en la nube (registrar El Huevo y subir sus audios).
