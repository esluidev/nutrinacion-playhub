// Edge Function: enviar-enlace-hogar
// Envía por correo (Resend) el enlace de la cuenta del hogar (0020, 0021): para crear la cuenta y elegir su clave (un
// PIN o una contraseña), o para elegir otra si la olvidó. La app del hogar la llama con la anon key, sin sesión: quien
// lo pide todavía no ha entrado. El enlace abre `/cuenta/clave` de la app del hogar, donde elige la clave; al
// guardarla, la app abre la sesión con el enlace (`verifyOtp` con `token_hash`, tipo `recovery`: confirma el correo y
// vale una vez).
//
// Luis, 2026-11-28: un enlace y no un código que se copia («un código y tener esa clase de interfaz es horrible»).
//
//   POST { correo, idioma? } → { ok: true } | { ok: false, error: correo | espera | envio }
//
// 1. `hogar_enlace_nuevo` (solo con la service role) decide si toca esperar (un minuto entre envíos, 5 por hora) y
//    dice si el correo ya tiene cuenta y si ya eligió su clave.
// 2. Si no tiene cuenta, se crea en Supabase Auth sin confirmar y marcada como del hogar: nace al pedir el enlace y,
//    si en un día no lo abre, se borra. El alta está cerrada para todo lo demás.
// 3. Supabase Auth genera el enlace (`generateLink`, tipo `recovery`); no manda nada por su cuenta. Dura lo que diga
//    Email OTP Expiration: 15 minutos.
// 4. Toma la copy de `plantillas_correo` en el idioma de la app: `enlace_hogar` si aún no tiene clave y
//    `enlace_hogar_clave` si ya la tiene. La envuelve en el shell de marca, con su botón, y la manda por Resend.
//
// El enlace lleva a la dirección de la app del hogar que está en la base (`configuraciones.home_url`), nunca a una
// que mande quien llama: cualquiera puede llamar a esta función, y un enlace a otro sitio le daría la cuenta.
// La respuesta no dice si el correo ya tenía cuenta. Secretos: los de `enviar-invitacion` (RESEND_API_KEY,
// RESEND_FROM).
//
// Despliegue: nombre EXACTO `enviar-enlace-hogar`, con Verify JWT (la anon key de la app basta).

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const MARCA = 'Nutrinación Play'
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

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ ok: false, error: 'metodo' }, 405)

  let payload: { correo?: string, idioma?: string }
  try {
    payload = await req.json()
  }
  catch {
    return json({ ok: false, error: 'correo' }, 400)
  }
  const correo = String(payload.correo ?? '').trim().toLowerCase()
  const idioma = payload.idioma === 'en' ? 'en' : 'es'

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: sinSesion })

  const apiKey = Deno.env.get('RESEND_API_KEY')?.trim()
  if (!apiKey) {
    console.error('enviar-enlace-hogar: falta RESEND_API_KEY')
    return json({ ok: false, error: 'envio' })
  }

  const { data: r, error } = await admin.rpc('hogar_enlace_nuevo', { p_correo: correo })
  if (error || !r) {
    console.error('enviar-enlace-hogar:', error?.message)
    return json({ ok: false, error: 'envio' })
  }
  const resultado = r as { ok: boolean, error?: string, existe?: boolean, tiene_pin?: boolean }
  if (!resultado.ok) return json({ ok: false, error: resultado.error ?? 'envio' })

  if (!resultado.existe) {
    const { error: errCuenta } = await admin.auth.admin.createUser({
      email: correo,
      email_confirm: false,
      app_metadata: { origen: 'hogar' },
      user_metadata: { idioma },
    })
    // Otra petición la creó a la vez: ya existe, el enlace sale igual.
    if (errCuenta && errCuenta.status !== 422) {
      console.error('enviar-enlace-hogar:', errCuenta.message)
      return json({ ok: false, error: 'envio' })
    }
  }

  const clave = resultado.tiene_pin ? 'enlace_hogar_clave' : 'enlace_hogar'
  const [plantillaRes, cfgRes] = await Promise.all([
    admin.from('plantillas_correo').select('asunto, cuerpo, cta_label, activo').eq('clave', clave).maybeSingle(),
    admin.from('configuraciones').select('valor').eq('clave', 'home_url').maybeSingle(),
  ])
  const plantilla = plantillaRes.data
  if (!plantilla || plantilla.activo === false) {
    console.error(`enviar-enlace-hogar: falta la plantilla ${clave}`)
    return json({ ok: false, error: 'envio' })
  }
  const base = String(cfgRes.data?.valor ?? '').trim().replace(/\/+$/, '')
  if (!/^https?:\/\//.test(base)) {
    console.error('enviar-enlace-hogar: falta la dirección de la app del hogar (configuraciones.home_url)')
    return json({ ok: false, error: 'envio' })
  }

  const { data: enlace, error: errEnlace } = await admin.auth.admin.generateLink({ type: 'recovery', email: correo })
  const token = enlace?.properties?.hashed_token
  if (errEnlace || !token) {
    console.error('enviar-enlace-hogar:', errEnlace?.message ?? 'sin enlace')
    return json({ ok: false, error: 'envio' })
  }
  const link = `${base}/cuenta/clave?token_hash=${encodeURIComponent(token)}`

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
    console.error('enviar-enlace-hogar: sin conexión con Resend', String(e))
    return json({ ok: false, error: 'envio' })
  }
  if (!res.ok) {
    const detalle = await res.json().then(b => b?.message ?? '').catch(() => '')
    console.error(`enviar-enlace-hogar: Resend respondió ${res.status} ${detalle}`)
    return json({ ok: false, error: 'envio' })
  }
  return json({ ok: true })
})
