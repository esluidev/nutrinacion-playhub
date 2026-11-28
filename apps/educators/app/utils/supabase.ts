import { createClient, type SupabaseClient } from '@supabase/supabase-js'
import { urlEnEsteEquipo } from '@playhub/ui/app/utils/equipo-local'
import type { Database } from '../../../../supabase/database.types'

// Cliente de Supabase de Educators. El educador tiene una cuenta de Supabase Auth (0019): su correo y, de contraseña,
// su PIN de 6 dígitos. El cliente guarda su sesión en el dispositivo y la renueva; todo lo demás lo pide a las funciones
// `educador_*`, que saben quién es por esa sesión. Educators sigue sin leer tablas.
let client: SupabaseClient<Database> | null = null

export function useSupabaseClient(): SupabaseClient<Database> {
  if (client) return client
  const config = useRuntimeConfig()
  // Compartida por Tailscale, `127.0.0.1` sería el equipo de quien la abre: se usa este (equipo-local).
  const url = urlEnEsteEquipo(config.public.supabaseUrl as string)
  const key = config.public.supabaseAnonKey as string
  if (!url || !key) {
    throw new Error('Supabase no configurado. Agrega NUXT_PUBLIC_SUPABASE_URL y NUXT_PUBLIC_SUPABASE_ANON_KEY a .env.local')
  }
  // Sin leer la sesión de la URL: los enlaces de Educators (`/acceso/<token>`) no son de Auth.
  client = createClient<Database>(url, key, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false } })
  return client
}

/** Sin URL ni anon key, Educators funciona en modo demo con los datos de fixtures/. */
export function isSupabaseConfigured(): boolean {
  const config = useRuntimeConfig()
  return !!(config.public.supabaseUrl && config.public.supabaseAnonKey)
}

/** La base responde 28000 cuando la cuenta no es de un educador activo: hay que volver a «Entrar». */
export function sesionNoValida(error: { code?: string } | null | undefined): boolean {
  return error?.code === '28000'
}
