/**
 * Una cuenta atrás en segundos, para un botón que tiene que esperar («Reenviar en 58 s»): `start()` la pone en marcha
 * y `left` dice cuánto falta (0 cuando ya se puede). Se detiene sola con el componente que la usa.
 */
export function useCountdown(seconds = 60) {
  const left = ref(0)
  let clock: ReturnType<typeof setInterval> | undefined

  function stop() {
    clearInterval(clock)
    clock = undefined
  }

  function start() {
    stop()
    left.value = seconds
    clock = setInterval(() => {
      left.value -= 1
      if (left.value <= 0) stop()
    }, 1000)
  }

  if (getCurrentScope()) onScopeDispose(stop)
  return { left, start }
}
