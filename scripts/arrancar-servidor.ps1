# =====================================================================
#  Levanta el servidor de GENESUS OS si no esta ya escuchando.
#
#  Por que existe: el servidor vive en esta PC. Si no esta arriba, el
#  telefono no tiene con quien hablar y la app se ve "sin conexion".
#  Paso dos veces por eso (16 y 20 de noviembre) antes de automatizarlo.
#
#  Dos modos:
#    (sin parametros)  arranca si hace falta y termina.
#    -Vigilar          se queda vigilando y lo revive si se muere.
#
#  Siempre es idempotente: si el puerto ya responde, no toca nada. Por
#  eso se puede correr de mas sin riesgo.
#
#  OJO con el directorio de trabajo: apps/server/src/static.ts resuelve
#  la interfaz con resolve(process.cwd(), '..', 'web', 'dist'). Si se
#  arranca desde otro sitio, el servidor sube pero no sirve la web.
# =====================================================================
param(
  [switch]$Vigilar,
  [int]$CadaSegundos = 60
)

$ErrorActionPreference = 'Stop'

$RAIZ   = 'C:\Users\rodol\genesus-os'
$SERVER = Join-Path $RAIZ 'apps\server'
$PUERTO = 8787
$LOG    = Join-Path $SERVER 'arranque.log'

function Escribir([string]$m) {
  $linea = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $m
  try { Add-Content -Path $LOG -Value $linea -Encoding utf8 } catch { }
}

function EstaArriba {
  $c = Get-NetTCPConnection -LocalPort $PUERTO -State Listen -ErrorAction SilentlyContinue
  return [bool]$c
}

function Arrancar {
  if (EstaArriba) { return $true }

  if (-not (Test-Path (Join-Path $SERVER 'src\index.ts'))) {
    Escribir 'ERROR: no encuentro apps/server/src/index.ts'
    return $false
  }
  if (-not (Test-Path (Join-Path $SERVER '.env'))) {
    Escribir 'ERROR: falta apps/server/.env (claves y GENESUS_ACCESS_TOKEN)'
    return $false
  }

  $node = 'C:\Program Files\nodejs\node.exe'
  if (-not (Test-Path $node)) {
    $cmd = Get-Command node -ErrorAction SilentlyContinue
    if (-not $cmd) { Escribir 'ERROR: no hay node en el sistema'; return $false }
    $node = $cmd.Source
  }

  Escribir 'Arrancando servidor...'
  Start-Process -FilePath $node `
    -ArgumentList '--import', 'tsx', 'src/index.ts' `
    -WorkingDirectory $SERVER `
    -RedirectStandardOutput (Join-Path $SERVER 'servidor.out.log') `
    -RedirectStandardError  (Join-Path $SERVER 'servidor.err.log') `
    -WindowStyle Hidden

  # Confirmar que de verdad quedo escuchando, no solo que arranco.
  for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Milliseconds 1000
    if (EstaArriba) { Escribir ('OK: escuchando en ' + $PUERTO); return $true }
  }
  Escribir 'ERROR: arranco pero no llego a escuchar en 30s (ver servidor.err.log)'
  return $false
}

if (-not $Vigilar) {
  if (Arrancar) { exit 0 } else { exit 1 }
}

# --- Modo vigilante -------------------------------------------------
# Un bucle pequeno es suficiente y no necesita tarea programada ni
# permisos de administrador. Solo escribe en el log cuando algo cambia,
# para no llenarlo con una linea por minuto.
Escribir ('Vigilante iniciado (revision cada ' + $CadaSegundos + 's)')
$estabaArriba = $null
while ($true) {
  $ahora = EstaArriba
  if (-not $ahora) {
    if ($estabaArriba -eq $true) { Escribir 'El servidor se cayo; reviviendo...' }
    [void](Arrancar)
    $ahora = EstaArriba
  }
  elseif ($estabaArriba -eq $false) {
    Escribir 'Servidor de nuevo en pie'
  }
  $estabaArriba = $ahora
  Start-Sleep -Seconds $CadaSegundos
}
