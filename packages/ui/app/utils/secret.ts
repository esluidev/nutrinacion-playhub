// La clave de una cuenta de PlayHub es una sola y puede ser un PIN de 6 dígitos (como nacen las cuentas de educadores
// y de familias) o una contraseña (como nacen las de Admin). Las apps públicas dejan escribir cualquiera de las dos:
// `UiSecretInput` las pide con su selector y recuerda en el dispositivo cuál se usó la última vez.

export type SecretKind = 'pin' | 'password'

export const PIN_LENGTH = 6
// Lo mínimo que acepta Supabase Auth para cualquier clave (config.toml, `minimum_password_length`).
export const PASSWORD_MIN = 6

const KEY = 'playhub-secret-kind'

/** Solo los dígitos de lo escrito o pegado («246 810», «246-810»), hasta el largo del PIN. */
export function pinDigits(value: string | null | undefined, length = PIN_LENGTH): string {
  return String(value ?? '').replace(/\D/g, '').slice(0, length)
}

/** Si lo escrito vale como clave de ese tipo: los 6 dígitos del PIN, o una contraseña de 6 caracteres o más. */
export function secretValid(kind: SecretKind, value: string): boolean {
  return kind === 'pin' ? new RegExp(`^\\d{${PIN_LENGTH}}$`).test(value) : value.length >= PASSWORD_MIN
}

/** El tipo de clave que se usó la última vez en este dispositivo, si se sabe. */
export function readSecretKind(): SecretKind | null {
  try {
    const kind = localStorage.getItem(KEY)
    return kind === 'pin' || kind === 'password' ? kind : null
  }
  catch { return null }
}

export function saveSecretKind(kind: SecretKind) {
  try { localStorage.setItem(KEY, kind) }
  catch { /* sin almacenamiento: la próxima vez abre en el de la app */ }
}
