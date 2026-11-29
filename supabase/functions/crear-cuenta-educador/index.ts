// Edge Function: crear-cuenta-educador
// Acepta la invitación de un educador que todavía no tiene cuenta (0019): crea su cuenta de Supabase Auth con el
// correo de la invitación y la clave que eligió (un PIN de 6 dígitos o una contraseña, 0021), y lo deja en la
// organización que lo invitó. Educators la llama desde `/acceso/<token>` con la anon key, sin sesión; después entra
// con su correo y esa clave.
//
//   POST { token, clave } → { ok: true } | { ok: false, error: no_vale | clave_invalida | tiene_cuenta | red }
//
// 1. `educador_acceso` dice si el enlace vale y si ese correo ya tiene cuenta. Si la tiene, aquí no se crea nada:
//    Educators le pide entrar y acepta con `educador_aceptar_acceso`.
// 2. Crea la cuenta con el correo ya confirmado: nadie se registra solo, y la invitación llegó a ese correo. Si ese
//    correo pidió un código en la app del hogar y no lo confirmó (0020), ya hay una cuenta a medio crear: se termina
//    con este PIN en vez de crear otra.
// 3. `educador_vincular_acceso` gasta el enlace y deja al educador en la cuenta. Si el enlace dejó de valer mientras
//    tanto, la cuenta recién creada se borra.
//
// Despliegue: nombre EXACTO `crear-cuenta-educador`, con Verify JWT (la anon key de la app basta).

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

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

const sinSesion = { persistSession: false, autoRefreshToken: false }

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ ok: false, error: 'metodo' }, 405)

  let payload: { token?: string, clave?: string }
  try {
    payload = await req.json()
  }
  catch {
    return json({ ok: false, error: 'no_vale' }, 400)
  }
  const token = String(payload.token ?? '').trim()
  // Un PIN de 6 dígitos o una contraseña: lo mínimo que acepta Auth son 6 caracteres, y bcrypt no pasa de 72.
  const clave = String(payload.clave ?? '')
  if (!token) return json({ ok: false, error: 'no_vale' })
  if (clave.length < 6 || clave.length > 72) return json({ ok: false, error: 'clave_invalida' })

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: sinSesion })

  const { data: acceso, error: errAcceso } = await admin.rpc('educador_acceso', { p_token: token })
  if (errAcceso || !acceso) {
    console.error('crear-cuenta-educador:', errAcceso?.message)
    return json({ ok: false, error: 'red' })
  }
  const invitacion = acceso as { ok: boolean, tiene_cuenta?: boolean }
  if (!invitacion.ok) return json({ ok: false, error: 'no_vale' })
  if (invitacion.tiene_cuenta) return json({ ok: false, error: 'tiene_cuenta' })

  // Sus datos, los que la organización escribió al invitarlo: con ellos nace el perfil de la cuenta.
  const { data: edu } = await admin
    .from('educadores')
    .select('nombre, apellido, correo, idioma')
    .eq('acceso_token', token)
    .maybeSingle()
  if (!edu?.correo) return json({ ok: false, error: 'no_vale' })

  const correo = String(edu.correo).trim().toLowerCase()
  const datos = {
    password: clave,
    email_confirm: true,
    user_metadata: { nombre: edu.nombre, apellido: edu.apellido, idioma: edu.idioma === 'en' ? 'en' : 'es' },
  }
  const { data: aMedias } = await admin.rpc('cuenta_sin_confirmar', { p_correo: correo })
  const { data: creada, error: errCuenta } = aMedias
    ? await admin.auth.admin.updateUserById(String(aMedias), datos)
    : await admin.auth.admin.createUser({ email: correo, ...datos })
  if (errCuenta || !creada?.user) {
    // Otra petición la creó a la vez: ya tiene cuenta.
    console.error('crear-cuenta-educador:', errCuenta?.message)
    return json({ ok: false, error: errCuenta?.status === 422 ? 'tiene_cuenta' : 'red' })
  }

  const { data: vinculo, error: errVinculo } = await admin.rpc('educador_vincular_acceso', {
    p_token: token,
    p_usuario_id: creada.user.id,
  })
  if (errVinculo || !(vinculo as { ok?: boolean } | null)?.ok) {
    console.error('crear-cuenta-educador:', errVinculo?.message ?? JSON.stringify(vinculo))
    // La que se creó aquí se borra; la que ya estaba a medias se queda, sin educador.
    if (!aMedias) await admin.auth.admin.deleteUser(creada.user.id)
    return json({ ok: false, error: errVinculo ? 'red' : 'no_vale' })
  }
  return json({ ok: true })
})
