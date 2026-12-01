# Supabase de PlayHub

Qué se ejecuta en producción, qué es solo para local y con qué usuarios se prueba. El modelo de datos está en [docs/backend.md](../docs/backend.md).

## Qué va a producción

**Solo las 30 migraciones de `migrations/`, en orden:**

| Archivo | Qué crea |
|---|---|
| `0001_catalogos.sql` | Enums, configuración, países, tipos de organización y plantillas de correo |
| `0002_organizaciones.sql` | Organizaciones (con sus países), licencias, perfiles de Admin, administradores, colaboradores e invitaciones |
| `0003_contenido.sql` | Storyboards, guías y `disponible_para_organizacion` |
| `0004_operacion.sql` | Educadores, grupos, jornadas (lugar y días; al borrar una, sus talleres quedan sueltos), workshops, asignaciones y feedback |
| `0005_rls.sql` | Quién lee y escribe cada tabla; las funciones `platform_*` |
| `0006_acceso_educadores.sql` | Entrada a Educators con PIN y sus funciones |
| `0007_catalogo_desde_player.sql` | Registrar y publicar storyboards desde Player |
| `0008_storage.sql` | Bucket `narracion` (lo sustituye `audios` en `0026`) |
| `0009_tareas.sql` | Tarea horaria que finaliza los workshops vencidos (pg_cron) |
| `0010_recuperacion.sql` | Quién generaba el enlace para recuperar el acceso a Admin (se quitó en `0021`) |
| `0011_correo_invitaciones.sql` | El estado del correo de cada invitación (cuándo salió o por qué no) |
| `0012_baja_de_educadores.sql` | La baja de un educador es lógica y de los administradores: sin borrado por la API; la baja lo saca de sus grupos |
| `0013_enlace_de_acceso_educadores.sql` | El acceso del educador a Educators es un enlace, como las invitaciones (sin código de activación) |
| `0014_eliminar_educadores_sin_historial.sql` | Un administrador elimina de verdad al educador que no ha dado ningún taller; con historial, se sigue dando de baja |
| `0015_guia_con_orden_y_titulo.sql` | La guía que lee el educador trae el orden y el título de cada escena, para mostrarla en la ficha del taller |
| `0016_titulo_del_taller_para_el_educador.sql` | El educador recibe el título del taller que escribió la organización |
| `0017_telefonos_del_administrador.sql` | Teléfono móvil y de oficina en el perfil; el titular edita los perfiles de sus administradores; Platform los ve |
| `0018_cuenta_del_hogar.sql` | La cuenta opcional del adulto en la app del hogar: correo y PIN (el correo se confirma con un código), sus sesiones y los perfiles de sus niños |
| `0019_cuentas_de_educadores.sql` | El educador tiene una cuenta de Supabase Auth (correo y PIN de 6 dígitos) y entra a cada organización por invitación; sin PIN ni sesiones propias y sin bloqueo por intentos |
| `0020_cuenta_del_hogar_en_auth.sql` | La cuenta del adulto en la app del hogar es una cuenta de Supabase Auth (correo, un enlace que llega al correo y su clave); sin PIN ni sesiones propias y sin bloqueo. La base solo guarda sus perfiles |
| `0021_olvide_mi_clave.sql` | «Olvidé mi clave» con un enlace al correo en las tres apps públicas (y el de crear la cuenta del hogar, que era un código); se quita el enlace de recuperación que generaban el titular y soporte |
| `0022_asignaciones_de_los_talleres.sql` | Los talleres con plazo y sus asignaciones por educador (fecha, hora, lugar, audiencia), y los talleres para un grupo de educadores |
| `0023_escenas_del_hogar.sql` | Cuántas escenas de un storyboard se juegan en casa (`numero_escenas_hogar`), que registra Player |
| `0024_etiquetas.sql` | Los enfoques de salud pasan a llamarse etiquetas (enum y columna) y suman valores nuevos |
| `0025_etiquetas_de_categoria.sql` | Las reglas por categoría y las funciones del catálogo con etiquetas |
| `0026_bucket_audios.sql` | Bucket `audios` para las voces de los storyboards, de lectura pública; quita `narracion` |
| `0027_subcategoria_descubrimiento.sql` | La subcategoría `GENERAL` pasa a llamarse `DESCUBRIMIENTO` |
| `0028_permisos_como_en_local.sql` | Da en la nube los permisos de local sobre tablas, secuencias y funciones (un proyecto nuevo ya no los da) y los mismos por defecto |
| `0029_varios_grupos_por_taller.sql` | Un taller se encarga a uno o varios grupos de educadores (`workshop_educador_grupos`), no a uno solo |
| `0030_publicado_vuelve_a_preparacion.sql` | Un taller publicado que nadie ha empezado vuelve a borrador o a revisión |

Se aplican en un **proyecto nuevo y vacío**:

```bash
supabase link --project-ref <ref-del-proyecto-nuevo>   # con la sesión del CLI iniciada, no pide contraseña
supabase db push --remote --dry-run   # sin --remote, el CLI 3 apunta a la base local; debe listar 0001 a 0030
supabase db push --remote
```

- **Nunca en el proyecto viejo de la nube.** Ese proyecto ya tiene registradas como aplicadas las versiones 0001 a 0011 de las migraciones antiguas. `db push` daría por hechas las nuevas con el mismo número y la base quedaría con el modelo anterior.
- **No van a producción:**
  - `seed.sql`: datos de prueba;
  - `tests/`: pruebas pgTAP;
  - `database.types.ts`: tipos de las apps;
  - `snippets/`.

### Después de las migraciones

1. **Edge Functions:** `supabase functions deploy canjear-invitacion enviar-invitacion enviar-acceso-educador crear-cuenta-educador enviar-enlace-clave enviar-enlace-hogar`. Si siguen desplegadas `enlace-recuperacion`, `enviar-codigo-pin`, `enviar-codigo-clave` o `enviar-codigo-hogar`, se borran.
   - `enviar-acceso-educador` manda la invitación del educador (0013, 0019); usa los mismos secretos que `enviar-invitacion`.
   - `crear-cuenta-educador` crea la cuenta del educador que acepta su invitación sin tener una, con el PIN que eligió (0019). No manda correo.
   - `enviar-enlace-clave` manda el enlace de «Olvidé mi clave» (0021) de Admin y de Educators, a `/clave` de la app que lo pide, con los mismos secretos.
   - `enviar-enlace-hogar` manda el enlace de la cuenta del hogar (0020, 0021), a `/cuenta/clave`, y, si el correo no tiene cuenta, la crea sin confirmar; con los mismos secretos.
   - Las dos arman el enlace con la dirección de la app que está en `configuraciones` (`admin_url`, `educators_url`, `home_url`): sin ellas, el correo no sale.
   - `enviar-invitacion` manda las invitaciones por correo ([decisión 012](../docs/decisions/012-invitaciones-por-correo.md)) y necesita `supabase secrets set RESEND_API_KEY=<key>`. El remitente es `hello@nutrinacion.com`: verifica `nutrinacion.com` en Resend o fija otro con `supabase secrets set RESEND_FROM=…`.
   - Las otras dos no necesitan secretos.
2. **Auth:**
   - *URL Configuration → Site URL* = la URL de Admin. La recuperación no usa los enlaces de Supabase ni *Redirect URLs*: el enlace lo arma la Edge Function con la dirección de la app y la app lo canjea (`verifyOtp` con `token_hash`).
   - *Email → Email OTP Expiration* = `900`: lo que dura el enlace de «Olvidé mi clave» y el de crear la cuenta del hogar (15 minutos), como en `config.toml`.
   - *Email → Minimum password length* = `6` y ningún carácter obligatorio, como en `config.toml`: la clave de una cuenta puede ser un PIN de 6 dígitos (0019, 0021).
   - Los límites de intentos son los de Supabase Auth (*Rate Limits*), por conexión; no hay bloqueo de cuentas ([decisión 014](../docs/decisions/014-educadores-con-cuenta-y-por-invitacion.md)).
3. **Configuración:** las direcciones de las apps vienen con las de desarrollo (`localhost`); en producción se cambian aquí y nada más, sin recompilar ninguna app: `update configuraciones set valor = 'https://<admin>' where clave = 'admin_url';`, y lo mismo con `player_url` y `educators_url`. Con ellas, Admin y Educators abren el runner, el QR del taller lleva a Player, Player deja que Admin y Educators lo incrusten, y los correos de invitación y de acceso llevan sus enlaces. Se leen sin cuenta: nunca pongas un secreto en `configuraciones`.
4. **El primer superadmin:**
   - Crea el usuario en *Authentication → Users*. Un trigger le crea su perfil.
   - Después: `update perfiles set superadmin = true where email = '<tu correo>';`.
   - El resto de usuarios entra por invitación desde Admin.
5. **pg_cron:** `0009` lo activa. Si el proyecto lo rechaza, actívalo en *Database → Extensions* y vuelve a correr `0009`.

## Las migraciones antiguas

`0001_init.sql` … `0011_rls_operacion_por_comunidad.sql` eran del modelo anterior, que se rehízo entero (tarea 006), y `0001`–`0012` del 2026-10-16 al 2026-10-28 tenían comunidades y el bloque del hogar, que salieron con la [decisión 011](../docs/decisions/011-organizacion-como-unidad-de-operacion.md) (tarea 011). Todas quedan en el historial de Git.

## Base local como en producción (sin seed)

Para el QA de punta a punta se parte de lo mismo que tendrá el proyecto nuevo: solo las migraciones.

```bash
supabase db reset --no-seed
```

Después, los pasos de [Después de las migraciones](#después-de-las-migraciones) en su versión local:

1. **Edge Functions:** `supabase start` ya las sirve. Una función nueva o un cambio de `config.toml` se toman al reiniciar con `supabase stop && supabase start`, que conserva los datos.
   - **Correo de las invitaciones:** pega tu key de Resend en `supabase/.env` (`RESEND_API_KEY=`, fuera de Git; plantilla en `supabase/.env.example`) y reinicia. Sin dominio verificado, pon también `RESEND_FROM=onboarding@resend.dev`: Resend solo enviará al correo de tu cuenta. Sin key, la invitación se crea igual y Admin avisa de que el correo no salió; el enlace se copia.
2. **Auth:** `config.toml` ya tiene la URL de Admin (`localhost:3000`), la contraseña mínima de 6 y el enlace de 15 minutos.
3. **Configuración:** las direcciones de las apps (`configuraciones`) ya vienen con las de este equipo (`localhost:3000`, `3001` y `3002`). No hay que tocar nada.
4. **El primer superadmin:** en Studio, *Authentication → Add user* con correo, contraseña y *Auto Confirm User*; después, `update perfiles set superadmin = true where email = '<correo>';`.
5. **pg_cron:** ya está activo en local.

Desde ahí, todo se hace en Admin con el superadmin: la organización (nombre y los países donde opera), su licencia, la invitación al titular (enlace copiado) y, ya como titular, colaboradores, educadores, grupos, jornadas y talleres. El catálogo se registra y publica desde Player.

Una migración nueva se aplica sin borrar nada con `supabase migration up`.

Las pruebas pgTAP (`supabase test db`, también dentro de `verify.sh`) crean sus propios datos y se deshacen al terminar: corren igual contra esta base sin seed que contra la del seed, y no borran lo creado a mano.

## Datos de prueba (solo local)

`supabase db reset` aplica las migraciones y carga `seed.sql`. Cada reset vuelve a dejar estos usuarios.

**Admin** (`localhost:3000`) **y Player** (`localhost:3001`): todos con la contraseña `playhub-local`.

| Correo | Quién es | Qué ve |
|---|---|---|
| `superadmin@playhub.test` | Superadmin | Todo en Admin (Platform incluido). Es el único que gestiona el catálogo en Player |
| `admin@centro.test` | Admin y titular de **Fundación Centro** (Guatemala y El Salvador) | Su organización entera: licencia, administradores, colaboradores, educadores, grupo, jornada y talleres |
| `colaborador@centro.test` | Colaborador de **Fundación Centro** | La operación de la organización (educadores, grupos, jornada, talleres, planificador); no gestiona licencia, administradores ni colaboradores |
| `admin@norte.test` | Admin y titular de **Colegio Norte** (Guatemala; la organización ajena de las pruebas) | Su organización y su único taller |

**Educators** (`localhost:3002`): correo y PIN.

| Correo | PIN | Organización |
|---|---|---|
| `maria@ejemplo.test` | `246810` | Fundación Centro: 12 talleres (publicados, finalizados, uno cancelado y uno del grupo), la mayoría dentro de la jornada «Semana de la nutrición» |
| `pedro@ejemplo.test` | `135790` | Colegio Norte: un taller hoy |
| `lucia@ejemplo.test` | Aún no tiene cuenta: su invitación, `http://localhost:3002/acceso/lucia-enlace-de-prueba` (con ella elige su PIN) | Fundación Centro: el taller del grupo «Equipo de la mañana» |

El catálogo del seed: «El huevo» publicado en Guatemala (el único con JSON en el build de Player) y «La soda» solo registrada.

Estas credenciales salen de `scripts/generar-seed.py`. Si cambias el generador, actualiza también esta tabla.
