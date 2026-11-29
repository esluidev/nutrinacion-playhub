// Edge Function: enviar-enlace-clave
// «Olvidé mi clave» (0021) en Admin y en Educators: envía por correo (Resend) el enlace con el que se elige la clave
// nueva de la cuenta, sea un PIN o una contraseña. La app la llama con la anon key, sin sesión, y dice cuál es (`app`).
// El enlace abre `/clave` de esa app, donde se elige la clave; al guardarla, la app abre la sesión con el enlace
// (`verifyOtp` con `token_hash`, tipo `recovery`: vale una vez). La app del hogar tiene la suya, `enviar-enlace-hogar`,
// que además crea la cuenta.
//
// Luis, 2026-11-28: un enlace y no un código que se copia («un código y tener esa clase de interfaz es horrible»).
//
//   POST { correo, idioma?, app: admin | educators } → { ok: true } | { ok: false, error: correo | envio }
//
// 1. `clave_enlace_nuevo` (solo con la service role) dice si ese correo tiene cuenta y si acaba de salir otro enlace
//    (un minuto entre envíos y 5 por hora a un correo).
// 2. Supabase Auth genera el enlace (`generateLink`, tipo `recovery`); no manda nada por su cuenta. Dura lo que diga
//    Email OTP Expiration: 15 minutos.
// 3. La copy sale de `plantillas_correo` (`enlace_clave`), en el idioma de la app, y va por Resend con su botón.
//
// El enlace lleva a la dirección de la app que está en la base (`configuraciones.admin_url` o `educators_url`), nunca
// a una que mande quien llama: cualquiera puede llamar a esta función, y un enlace a otro sitio le daría la cuenta.
// La respuesta es `ok` también si el correo no tiene cuenta o si toca esperar: no dice quién tiene cuenta. Que
// cualquiera pueda escribir un correo no le da nada: el enlace solo llega a ese correo, y la clave sigue valiendo
// hasta que alguien lo use. Secretos: los de `enviar-invitacion` (RESEND_API_KEY, RESEND_FROM).
//
// Despliegue: nombre EXACTO `enviar-enlace-clave`, con Verify JWT (la anon key de la app basta).

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const MARCA = 'Nutrinación'
const FROM_POR_DEFECTO = 'Nutrinación <hello@nutrinacion.com>'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })
}

type Localized = Record<string, string> | null

// Valor en el idioma pedido, con respaldo al español y luego a cualquiera.
function pick(loc: Localized, idioma: string): string {
  if (!loc) return ''
  return loc[idioma] ?? loc.es ?? Object.values(loc)[0] ?? ''
}

function escapeHtml(s: string): string {
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
}

// La línea bajo el botón, en el idioma del correo.
const SI_NO_FUNCIONA: Record<string, string> = {
  es: 'Si el botón no funciona, copia este enlace:',
  en: 'If the button does not work, copy this link:',
}

// El cuerpo (texto plano; línea en blanco = párrafo) dentro del shell de marca, con el botón que abre el enlace.
function renderHtml(cuerpo: string, ctaLabel: string, link: string, idioma: string): string {
  const href = escapeHtml(link)
  const parrafos = cuerpo
    .split(/\n\s*\n/)
    .map(p => `<p style="margin:12px 0 0;color:#374151;font-size:15px;line-height:1.5;">${escapeHtml(p).replace(/\n/g, '<br>')}</p>`)
    .join('')

  return `<!doctype html><html><body style="margin:0;background:#f3f7fc;padding:24px;font-family:-apple-system,Segoe UI,Roboto,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center">
    <table role="presentation" width="480" cellpadding="0" cellspacing="0" style="max-width:480px;background:#ffffff;border-radius:16px;padding:32px;">
      <tr><td>
        <h1 style="margin:0 0 8px;font-size:20px;color:#111827;">${MARCA}</h1>
        ${parrafos}
        <a href="${href}" style="display:inline-block;margin:24px 0 8px;background:#a3cf2b;color:#1f2a0a;text-decoration:none;font-weight:700;font-size:15px;padding:12px 24px;border-radius:10px;">${escapeHtml(ctaLabel)}</a>
        <p style="margin:16px 0 0;color:#6b7280;font-size:12px;word-break:break-all;">${escapeHtml(SI_NO_FUNCIONA[idioma] ?? SI_NO_FUNCIONA.es)} <a href="${href}" style="color:#4a6b0f;">${href}</a></p>
      </td></tr>
    </table>
  </td></tr></table>
  </body></html>`
}

const sinSesion = { persistSession: false, autoRefreshToken: false }

// La app que lo pide: de dónde sale su dirección y qué página abre el enlace.
const APPS: Record<string, { url: string, ruta: string }> = {
  admin: { url: 'admin_url', ruta: '/clave' },
  educators: { url: 'educators_url', ruta: '/clave' },
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ ok: false, error: 'metodo' }, 405)

  let payload: { correo?: string, idioma?: string, app?: string }
  try {
    payload = await req.json()
  }
  catch {
    return json({ ok: false, error: 'correo' }, 400)
  }
  const correo = String(payload.correo ?? '').trim().toLowerCase()
  const idioma = payload.idioma === 'en' ? 'en' : 'es'
  const app = APPS[String(payload.app ?? '')]
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(correo)) return json({ ok: false, error: 'correo' })
  if (!app) return json({ ok: false, error: 'envio' }, 400)

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: sinSesion })

  const { data: r, error } = await admin.rpc('clave_enlace_nuevo', { p_correo: correo })
  if (error || !r) {
    console.error('enviar-enlace-clave:', error?.message)
    return json({ ok: false, error: 'envio' })
  }
  const cuenta = r as { existe: boolean, espera: boolean }
  if (!cuenta.existe || cuenta.espera) return json({ ok: true })

  const apiKey = Deno.env.get('RESEND_API_KEY')?.trim()
  if (!apiKey) {
    console.error('enviar-enlace-clave: falta RESEND_API_KEY')
    return json({ ok: false, error: 'envio' })
  }

  const [plantillaRes, cfgRes] = await Promise.all([
    admin.from('plantillas_correo').select('asunto, cuerpo, cta_label, activo').eq('clave', 'enlace_clave').maybeSingle(),
    admin.from('configuraciones').select('valor').eq('clave', app.url).maybeSingle(),
  ])
  const plantilla = plantillaRes.data
  if (!plantilla || plantilla.activo === false) {
    console.error('enviar-enlace-clave: falta la plantilla enlace_clave')
    return json({ ok: false, error: 'envio' })
  }
  const base = String(cfgRes.data?.valor ?? '').trim().replace(/\/+$/, '')
  if (!/^https?:\/\//.test(base)) {
    console.error(`enviar-enlace-clave: falta la dirección de la app (configuraciones.${app.url})`)
    return json({ ok: false, error: 'envio' })
  }

  const { data: enlace, error: errEnlace } = await admin.auth.admin.generateLink({ type: 'recovery', email: correo })
  const token = enlace?.properties?.hashed_token
  if (errEnlace || !token) {
    console.error('enviar-enlace-clave:', errEnlace?.message ?? 'sin enlace')
    return json({ ok: false, error: 'envio' })
  }
  const link = `${base}${app.ruta}?token_hash=${encodeURIComponent(token)}`

  const asunto = pick(plantilla.asunto as Localized, idioma)
  const cuerpo = pick(plantilla.cuerpo as Localized, idioma)
  const ctaLabel = pick(plantilla.cta_label as Localized, idioma) || 'Abrir'

  let res: Response
  try {
    res = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: { 'Authorization': `Bearer ${apiKey}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        from: Deno.env.get('RESEND_FROM')?.trim() || FROM_POR_DEFECTO,
        to: correo,
        subject: asunto,
        html: renderHtml(cuerpo, ctaLabel, link, idioma),
        text: `${cuerpo}\n\n${ctaLabel}: ${link}\n\n${MARCA}`,
      }),
    })
  }
  catch (e) {
    console.error('enviar-enlace-clave: sin conexión con Resend', String(e))
    return json({ ok: false, error: 'envio' })
  }
  if (!res.ok) {
    const detalle = await res.json().then(b => b?.message ?? '').catch(() => '')
    console.error(`enviar-enlace-clave: Resend respondió ${res.status} ${detalle}`)
    return json({ ok: false, error: 'envio' })
  }
  return json({ ok: true })
})
