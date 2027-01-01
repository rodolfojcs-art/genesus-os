# ===================================================================
#  Sube GENESUS OS al servidor remoto. Idempotente: se puede repetir.
#
#  Sube SOLO dos cosas:
#    apps/server/dist-bundle/server.cjs  -> /opt/genesus/server/
#    apps/web/dist/*                     -> /opt/genesus/web/dist/
#
#  NO sube ningun .env. bundle-server.mjs deja una copia del .env de la
#  PC dentro de dist-bundle ("uso personal"), y ese archivo trae mas
#  llaves de las que el servidor necesita. El .env del servidor se crea
#  alla una sola vez, a mano, desde deploy/env.servidor.ejemplo.
#
#  La estructura de carpetas NO es decorativa: static.ts resuelve la
#  interfaz con resolve(process.cwd(), '..', 'web', 'dist'), y el
#  servicio arranca con cwd en /opt/genesus/server. Si web/dist no
#  queda al lado, el servidor sube pero no sirve la app.
#
#  Uso:
#    powershell -ExecutionPolicy Bypass -File deploy\subir.ps1 -Servidor 1.2.3.4 -Llave C:\Users\rodol\.ssh\mi_llave
# ===================================================================
param(
  [Parameter(Mandatory = $true)][string]$Servidor,
  [Parameter(Mandatory = $true)][string]$Llave,
  [string]$Usuario = 'genesus',
  [string]$Base    = '/opt/genesus'
)

$ErrorActionPreference = 'Stop'
$RAIZ   = 'C:\Users\rodol\genesus-os'
$BUNDLE = Join-Path $RAIZ 'apps\server\dist-bundle\server.cjs'
$WEB    = Join-Path $RAIZ 'apps\web\dist'

if (-not (Test-Path $BUNDLE)) { throw "Falta $BUNDLE. Corre antes: pnpm desktop:bundle" }
if (-not (Test-Path (Join-Path $WEB 'index.html'))) { throw "Falta $WEB\index.html. Corre antes: pnpm desktop:bundle" }

$destino = "$Usuario@$Servidor"
$ssh = @('-i', $Llave, '-o', 'StrictHostKeyChecking=accept-new')

Write-Output '1/4  Preparando carpetas en el servidor...'
& ssh @ssh $destino "mkdir -p $Base/server $Base/web/dist $Base/data"
if ($LASTEXITCODE -ne 0) { throw 'No pude preparar las carpetas' }

Write-Output '2/4  Subiendo server.cjs (~10 MB)...'
& scp @ssh $BUNDLE "${destino}:$Base/server/server.cjs"
if ($LASTEXITCODE -ne 0) { throw 'Fallo la subida del servidor' }

Write-Output '3/4  Subiendo la interfaz...'
& scp @ssh -r "$WEB\*" "${destino}:$Base/web/dist/"
if ($LASTEXITCODE -ne 0) { throw 'Fallo la subida de la interfaz' }

Write-Output '4/4  Reiniciando el servicio...'
# El .env se comprueba ANTES de reiniciar: sin el, el servicio entra en
# bucle de reinicios y sin verlo de cerca parece que "no arranca".
$hay = & ssh @ssh $destino "test -f $Base/server/.env && echo si || echo no"
if ($hay -notmatch 'si') {
  Write-Output ''
  Write-Output "  AVISO: no hay $Base/server/.env todavia."
  Write-Output '  Creala alla desde deploy/env.servidor.ejemplo (chmod 600) y luego:'
  Write-Output '    sudo systemctl restart genesus'
  exit 0
}

& ssh @ssh $destino 'sudo systemctl restart genesus && sleep 3 && systemctl is-active genesus'
Write-Output ''
Write-Output 'Listo. Comprobar con:  curl -s https://genesus.162-243-101-192.sslip.io/api/health'
