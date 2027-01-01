# ===================================================================
#  Pagina local con los DOS accesos a GENESUS, con su QR cada uno.
#
#  No hay un solo acceso porque no hay un solo GENESUS:
#
#   1. REMOTO (DigitalOcean) - siempre encendido, no depende de la PC,
#      HTTPS real, se instala como app con icono. Le faltan control de
#      PC, Ollama local, vault y GBrain, que viven en la PC.
#
#   2. COMPLETO (la PC por Tailscale) - todas las funciones, pero solo
#      mientras la PC este encendida y con Tailscale en el telefono.
#
#  Las dos llaves son DISTINTAS a proposito: si una se filtra, se
#  revoca sin dejar el otro acceso inservible.
#
#  El archivo se escribe en el Escritorio y NO se comparte: los enlaces
#  llevan las llaves dentro. Por eso nunca van por chat ni por correo.
#
#  Uso:
#    powershell -ExecutionPolicy Bypass -File deploy\pagina-instalar-remoto.ps1
# ===================================================================
param(
  [string]$Remoto = 'https://genesus.162-243-101-192.sslip.io',
  [string]$Salida = 'C:\Users\rodol\Desktop\GENESUS-instalar-en-el-telefono.html'
)

$ErrorActionPreference = 'Stop'

# --- Llave del servidor remoto -------------------------------------
$archLlave = 'C:\Users\rodol\genesus-os\deploy\.llave-servidor'
if (-not (Test-Path $archLlave)) { throw "Falta $archLlave. Corre antes deploy\enviar-llaves.ps1" }
$llaveRemota = (Get-Content $archLlave -Raw).Trim()
if ([string]::IsNullOrWhiteSpace($llaveRemota)) { throw 'La llave del servidor remoto esta vacia' }

# --- Llave de la PC, del .env local --------------------------------
$llavePc = $null
foreach ($l in Get-Content 'C:\Users\rodol\genesus-os\apps\server\.env' -Encoding utf8) {
  if ($l -match '^\s*GENESUS_ACCESS_TOKEN\s*=\s*(.+?)\s*$') { $llavePc = $Matches[1].Trim().Trim('"') }
}

# --- Direccion de la PC en Tailscale, si sigue disponible ----------
$enlacePc = $null
$ts = 'C:\Program Files\Tailscale\tailscale.exe'
if ((Test-Path $ts) -and $llavePc) {
  try {
    $j = & $ts status --json 2>$null | ConvertFrom-Json
    $dns = $j.Self.DNSName
    if ($dns) {
      $dns = $dns.TrimEnd('.')
      $serve = (& $ts serve status 2>&1 | Out-String)
      $esq = if ($serve -match 'https://') { 'https' } else { 'http' }
      $enlacePc = $esq + '://' + $dns + '/?t=' + $llavePc
    }
  } catch { $enlacePc = $null }
}

$enlaceRemoto = $Remoto.TrimEnd('/') + '/?t=' + $llaveRemota

$html = @'
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Instalar GENESUS en el telefono</title>
<script src="https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js"></script>
<style>
  :root { color-scheme: dark; }
  body { margin:0; padding:26px 18px 48px; background:#14121F; color:#EDEBF5;
         font-family:-apple-system,Segoe UI,Roboto,sans-serif; }
  .wrap { max-width:600px; margin:0 auto; }
  h1 { font-size:21px; margin:0 0 4px; letter-spacing:-.01em; }
  .sub { color:#A9A4C4; font-size:14px; margin:0 0 24px; }
  .card { background:#1E1B2E; border:1px solid #2E2A42; border-radius:16px;
          padding:18px; margin-bottom:18px; }
  .card h2 { font-size:16px; margin:0 0 2px; }
  .tag { display:inline-block; font-size:11px; font-weight:700; letter-spacing:.06em;
         padding:3px 8px; border-radius:99px; margin-bottom:10px; }
  .t-ok { background:rgba(0,212,160,.16); color:#00D4A0; }
  .t-pc { background:rgba(123,104,255,.18); color:#9B8CFF; }
  .qr { display:flex; justify-content:center; padding:14px; background:#fff;
        border-radius:12px; margin:14px 0 4px; }
  ol { margin:10px 0 0; padding-left:20px; line-height:1.7; font-size:14.5px; }
  .nota { font-size:13px; color:#A9A4C4; line-height:1.65; }
  .warn { color:#FFC040; } .ok { color:#00D4A0; }
  .barras { display:flex; gap:5px; align-items:flex-end; height:30px; margin-bottom:14px; }
  .barras i { display:block; width:9px; border-radius:2px; transform:skewX(-11deg); }
  .falta { font-size:13px; color:#A9A4C4; border-left:2px solid #2E2A42; padding-left:10px; margin-top:12px; }
</style>
</head>
<body>
<div class="wrap">
  <div class="barras">
    <i style="height:18px;background:#7B68FF"></i>
    <i style="height:26px;background:#00D4A0"></i>
    <i style="height:22px;background:#FFC040"></i>
    <i style="height:14px;background:#F06292"></i>
  </div>
  <h1>Instalar GENESUS en el telefono</h1>
  <p class="sub">Dos accesos. El de arriba es el que quieres usar a diario.</p>

  <div class="card">
    <div class="tag t-ok">SIEMPRE ENCENDIDO</div>
    <h2>Servidor remoto</h2>
    <div class="qr" id="qr-remoto"></div>
    <ol>
      <li>Escanea el QR y abre el enlace <b>en Chrome</b>.</li>
      <li>Menu de Chrome &rarr; <b>Agregar a pantalla principal</b> &rarr; <b>Instalar</b>.</li>
    </ol>
    <p class="nota" style="margin:12px 0 0"><b class="ok">No necesita tu PC encendida ni Tailscale.</b> Funciona con datos moviles desde cualquier lugar, con tus conversaciones y tu memoria completas.</p>
    <div class="falta">No tiene control de tu PC, ni Ollama local, ni el vault, ni GBrain: eso vive en la PC.</div>
  </div>

  <div class="card" id="card-pc">
    <div class="tag t-pc">TODAS LAS FUNCIONES</div>
    <h2>Tu PC por Tailscale</h2>
    <div class="qr" id="qr-pc"></div>
    <ol>
      <li>Ten <b>Tailscale</b> encendido en el telefono.</li>
      <li>Escanea el QR y abre el enlace <b>en Chrome</b>.</li>
    </ol>
    <p class="nota" style="margin:12px 0 0"><b class="warn">Solo funciona con tu PC encendida.</b> A cambio incluye control de PC, Ollama local, el vault y GBrain.</p>
  </div>

  <div class="card nota">
    <p style="margin:0 0 10px"><b>No reenvies este archivo ni los QR.</b> Cada enlace lleva su llave de acceso dentro, y son distintas: si una se filtra se revoca sin tumbar la otra.</p>
    <p style="margin:0">Las dos comparten la misma memoria en Supabase, asi que lo que hables en una lo ves en la otra.</p>
  </div>
</div>
<script>
  var REMOTO = '__REMOTO__';
  var PC = '__PC__';
  new QRCode(document.getElementById('qr-remoto'), {
    text: REMOTO, width: 230, height: 230, correctLevel: QRCode.CorrectLevel.M
  });
  if (PC) {
    new QRCode(document.getElementById('qr-pc'), {
      text: PC, width: 230, height: 230, correctLevel: QRCode.CorrectLevel.M
    });
  } else {
    document.getElementById('card-pc').style.display = 'none';
  }
</script>
</body>
</html>
'@

# OJO: Windows PowerShell 5.1 no tiene el operador ??, asi que nada de
# ($enlacePc ?? ''): es error de sintaxis, no un valor vacio.
$pcTexto = ''
if ($enlacePc) { $pcTexto = $enlacePc }

$html = $html.Replace('__REMOTO__', $enlaceRemoto).Replace('__PC__', $pcTexto)
foreach ($m in @('__REMOTO__', '__PC__')) {
  if ($html.Contains($m)) { throw ('El marcador ' + $m + ' no se reemplazo') }
}

Set-Content -Path $Salida -Value $html -Encoding utf8

Write-Output ('Pagina escrita: ' + $Salida)
Write-Output ('Acceso remoto : ' + $Remoto)
if ($enlacePc) { Write-Output 'Acceso por PC : incluido (Tailscale activo)' }
else { Write-Output 'Acceso por PC : omitido (sin Tailscale o sin llave local)' }
Write-Output 'Las llaves estan solo dentro del archivo, no se imprimieron.'
