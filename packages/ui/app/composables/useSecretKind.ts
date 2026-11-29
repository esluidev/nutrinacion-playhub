import { readSecretKind, saveSecretKind } from '../utils/secret'
import type { SecretKind } from '../utils/secret'

/**
 * Con qué se escribe la clave en esta app, PIN o contraseña: empieza en el de la app (`fallback`: PIN en Educators y
 * en la app del hogar, contraseña en Admin) y, desde que la persona elige o entra, en el último que usó en este
 * dispositivo. Es uno solo para toda la app: al cambiarlo (el selector, o la app al entrar o al guardar una clave
 * nueva) lo ven al momento todas las pantallas que lo nombran («Cambiar PIN», «Olvidé Mi Contraseña»).
 */
export function useSecretKind(fallback: SecretKind) {
  const state = useState<SecretKind>('ui-secret-kind', () => (import.meta.client ? readSecretKind() : null) ?? fallback)
  return computed<SecretKind>({
    get: () => state.value,
    set: (kind) => {
      state.value = kind
      saveSecretKind(kind)
    },
  })
}
