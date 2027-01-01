# =====================================================================
#  Genera la pagina local con el QR para instalar GENESUS en el telefono.
#
#  Por que un archivo local y no un mensaje: el enlace lleva dentro el
#  GENESUS_ACCESS_TOKEN. Si viaja por chat o correo queda copiado en
#  sitios que no controlamos. Aqui el token sale del .env y solo se
#  escribe en un archivo del Escritorio.
#
#  La direccion la toma de Tailscale (nombre DNS del propio equipo), que
#  es fija y no cambia aunque se reinicie la PC o se caiga la red.
#
#  Uso:  powershell -ExecutionPolicy Bypass -File scripts\pagina-instalar-telefono.ps1
# =====================================================================
$ErrorActionPreference = 'Stop'

$TS      = 'C:\Program Files\Tailscale\tailscale.exe'
$ENVFILE = 'C:\Users\rodol\genesus-os\apps\server\.env'
$SALIDA  = 'C:\Users\rodol\Desktop\GENESUS-instalar-en-el-telefono.html'

if (-not (Test-Path $TS)) { throw 'Tailscale no esta instalado' }

# --- Nombre DNS fijo del equipo dentro de la red privada -------------
$estado = & $TS status --json 2>$null | ConvertFrom-Json
if ($null -eq $estado -or $null -eq $estado.Self) { throw 'Tailscale sin sesion: corre "tailscale up" primero' }
$host_dns = $estado.Self.DNSName.TrimEnd('.')
if ([string]::IsNullOrWhiteSpace($host_dns)) { throw 'Tailscale no devolvio nombre DNS (falta activar MagicDNS)' }

# http o https segun lo que este publicado de verdad. No se asume: se lee la
# config de serve. Mientras "HTTPS Certificates" este apagado en el panel de
# Tailscale, esto va por http y la app abre en el navegador pero NO se puede
# instalar (Chrome exige origen seguro para el service worker).
$serve = (& $TS serve status 2>&1 | Out-String)
$esquema = if ($serve -match 'https://') { 'https' } else { 'http' }
$BASE = $esquema + '://' + $host_dns

# --- Token de acceso, leido del .env, nunca impreso en pantalla ------
$token = $null
foreach ($l in Get-Content $ENVFILE -Encoding utf8) {
  if ($l -match '^\s*GENESUS_ACCESS_TOKEN\s*=\s*(.+)\s*$') { $token = $Matches[1].Trim().Trim('"') }
}
if ([string]::IsNullOrWhiteSpace($token)) { throw 'No hay GENESUS_ACCESS_TOKEN en apps/server/.env' }

$ENLACE = $BASE + '/?t=' + $token

# Plantilla con comillas simples: PowerShell NO interpola nada aqui dentro,
# asi que el CSS y el JS llegan intactos. El enlace entra despues por
# reemplazo del marcador, que es lo unico variable.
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
  body { margin:0; padding:28px 18px; background:#14121F; color:#EDEBF5;
         font-family:-apple-system,Segoe UI,Roboto,sans-serif; }
  .wrap { max-width:560px; margin:0 auto; }
  h1 { font-size:21px; margin:0 0 4px; letter-spacing:-.01em; }
  .sub { color:#A9A4C4; font-size:14px; margin:0 0 22px; }
  .card { background:#1E1B2E; border:1px solid #2E2A42; border-radius:16px;
          padding:18px; margin-bottom:16px; }
  #qr { display:flex; justify-content:center; padding:16px; background:#fff; border-radius:12px; }
  ol { margin:0; padding-left:20px; line-height:1.75; font-size:15px; }
  li + li { margin-top:6px; }
  .nota { font-size:13px; color:#A9A4C4; line-height:1.6; }
  .ok { color:#00D4A0; } .warn { color:#FFC040; }
  .barras { display:flex; gap:5px; align-items:flex-end; height:30px; margin-bottom:14px; }
  .barras i { display:block; width:9px; border-radius:2px; transform:skewX(-11deg); }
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
  <p class="sub">Direccion fija y privada. No cambia al reiniciar.</p>

  <div class="card"><div id="qr"></div></div>

  <div class="card">
    <ol>
      <li>En el telefono, instala <b>Tailscale</b> desde Play Store e inicia sesion con <b>la misma cuenta</b> que usaste en la PC.</li>
      <li>Deja el interruptor de Tailscale <b>encendido</b>.</li>
      <li>Escanea este QR y abre el enlace <b>en Chrome</b>.</li>
      __PASO_FINAL__
    </ol>
  </div>

  <div class="card nota">
    <p style="margin:0 0 10px"><b class="ok">Funciona con datos moviles</b>, desde cualquier lugar, sin abrir nada a internet: solo tus dispositivos ven el servidor.</p>
    <p style="margin:0 0 10px"><b class="warn">La PC tiene que estar encendida</b>, porque ahi viven tus claves, Ollama y tu memoria.</p>
    <p style="margin:0"><b>No reenvies este archivo ni el QR.</b> El enlace lleva tu llave de acceso dentro.</p>
  </div>
</div>
<script>
  var ENLACE = '__ENLACE__';
  new QRCode(document.getElementById('qr'), {
    text: ENLACE, width: 240, height: 240, correctLevel: QRCode.CorrectLevel.M
  });
</script>
</body>
</html>
'@

$paso = if ($esquema -eq 'https') {
  '<li>Menu de Chrome &rarr; <b>Agregar a pantalla principal</b> &rarr; <b>Instalar</b>.</li>'
} else {
  '<li><b>Guardalo como marcador.</b> Todavia no se puede instalar como app con icono: eso necesita HTTPS, y para eso hay que activar <b>HTTPS Certificates</b> en el panel de Tailscale.</li>'
}

$html = $html.Replace('__ENLACE__', $ENLACE).Replace('__PASO_FINAL__', $paso)
foreach ($m in @('__ENLACE__', '__PASO_FINAL__')) {
  if ($html.Contains($m)) { throw ('El marcador ' + $m + ' no se reemplazo') }
}

Set-Content -Path $SALIDA -Value $html -Encoding utf8
Write-Output ('Pagina escrita: ' + $SALIDA)
Write-Output ('Direccion fija: ' + $BASE)
Write-Output 'El enlace con la llave esta solo dentro de ese archivo.'
