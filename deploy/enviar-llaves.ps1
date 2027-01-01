# ===================================================================
#  Crea el .env del SERVIDOR REMOTO a partir del .env de la PC.
#
#  Por que un script y no copiar y pegar: las llaves no deben aparecer
#  en el chat, ni en un correo, ni en la linea de comandos (ahi las ve
#  cualquiera con `ps`). Aqui el contenido se arma en memoria y viaja
#  por la ENTRADA ESTANDAR de ssh, que no queda en ningun listado.
#
#  Tampoco se sube el .env de la PC tal cual: trae rutas de Windows,
#  Ollama local, el vault y GBrain, que en el servidor no existen, y
#  mas llaves de las necesarias. Aqui se copia solo lo que de verdad
#  usa el servidor remoto.
#
#  La llave de acceso del servidor es NUEVA y distinta a la de la PC:
#  si una se filtra, se revoca sin dejar la otra inservible.
#
#  Uso:
#    powershell -ExecutionPolicy Bypass -File deploy\enviar-llaves.ps1
# ===================================================================
param(
  [string]$Servidor = '162.243.101.192',
  [string]$Llave    = 'C:\Users\rodol\.ssh\nomina_servidor',
  [string]$Dominio  = 'genesus.162-243-101-192.sslip.io',
  [string]$Destino  = '/opt/genesus/server/.env'
)

$ErrorActionPreference = 'Stop'

$ENV_PC = 'C:\Users\rodol\genesus-os\apps\server\.env'
if (-not (Test-Path $ENV_PC)) { throw "No encuentro $ENV_PC" }

# --- Leer el .env de la PC a un diccionario ------------------------
$pc = @{}
foreach ($linea in Get-Content $ENV_PC -Encoding utf8) {
  if ($linea -match '^\s*#') { continue }
  if ($linea -match '^\s*([A-Z0-9_]+)\s*=\s*(.*)$') {
    $pc[$Matches[1]] = $Matches[2].Trim().Trim('"')
  }
}

# --- Lo que SI viaja: cerebros de nube, modelos y memoria ----------
$copiar = @(
  'ANTHROPIC_API_KEY', 'GEMINI_API_KEY', 'GROQ_API_KEY', 'XAI_API_KEY',
  'OPENAI_EMBEDDINGS_KEY',
  'GENESUS_MODEL_OPUS', 'GENESUS_MODEL_SONNET', 'GENESUS_MODEL_HAIKU',
  'GENESUS_MODEL_OPENAI', 'GENESUS_MODEL_CODEX', 'GENESUS_REASONING_MODE',
  'GEMINI_MODEL', 'GROQ_MODEL', 'XAI_MODEL',
  'SUPABASE_URL', 'SUPABASE_ANON_KEY', 'SUPABASE_JWT_SECRET'
)

# --- Llave de acceso NUEVA, solo para el servidor ------------------
$bytes = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$token = ([Convert]::ToBase64String($bytes) -replace '[/+=]', '')
if ($token.Length -lt 32) { throw 'La llave generada salio demasiado corta' }
$token = $token.Substring(0, [Math]::Min(43, $token.Length))

# --- Armar el archivo ----------------------------------------------
$sb = New-Object System.Text.StringBuilder
function Poner([string]$k, [string]$v) { [void]$sb.AppendLine($k + '=' + $v) }

[void]$sb.AppendLine('# GENESUS OS - servidor remoto. Generado por deploy/enviar-llaves.ps1')
[void]$sb.AppendLine('# La PC sigue siendo el cerebro principal; esto es el respaldo encendido.')
Poner 'HOST' '127.0.0.1'          # solo loopback: Caddy es la unica puerta
Poner 'PORT' '8787'
Poner 'GENESUS_ACCESS_TOKEN' $token
Poner 'GENESUS_ALLOWED_ORIGINS' ('https://' + $Dominio)
Poner 'PC_CONTROL_ENABLED' '0'    # pcControl.ts ya exige win32; explicito igual
Poner 'PC_CONTROL_REMOTE' '0'
Poner 'SIMULATE_LLM' '0'
Poner 'BUDGET_DAILY_USD' '10'
Poner 'AUTO_APPROVE_UNDER_USD' '0.05'
Poner 'RATE_LIMIT_PER_MINUTE' '60'
Poner 'MAX_CONCURRENT_AGENTS' '3'
Poner 'MAX_RECURSION_DEPTH' '2'

$copiadas = 0
$faltantes = @()
foreach ($k in $copiar) {
  if ($pc.ContainsKey($k) -and -not [string]::IsNullOrWhiteSpace($pc[$k])) {
    Poner $k $pc[$k]
    $copiadas++
  } else {
    $faltantes += $k
  }
}

# Vacias a proposito: este droplet no mueve modelos locales (961 MB) y
# el vault y GBrain viven en la PC.
foreach ($k in @('OLLAMA_URL', 'OLLAMA_MODEL', 'OBSIDIAN_VAULT_PATH', 'GBRAIN_DIR', 'BUN_BIN')) { Poner $k '' }

# --- Enviar por stdin, nunca por argumentos ------------------------
$contenido = $sb.ToString()
$cmd = "umask 077 && cat > $Destino && chown genesus:genesus $Destino && chmod 600 $Destino && grep -cE '^[A-Z0-9_]+=.+' $Destino"
$n = $contenido | & ssh -i $Llave -o StrictHostKeyChecking=accept-new ("root@" + $Servidor) $cmd
if ($LASTEXITCODE -ne 0) { throw 'Fallo al escribir el .env en el servidor' }

# --- Guardar la llave en la PC para el QR, nunca en pantalla -------
$guardar = 'C:\Users\rodol\genesus-os\deploy\.llave-servidor'
Set-Content -Path $guardar -Value $token -Encoding ascii -NoNewline

Write-Output ('Variables con valor escritas en el servidor: ' + ($n | Select-Object -Last 1))
Write-Output ('Llaves de nube copiadas: ' + $copiadas + ' de ' + $copiar.Count)
if ($faltantes.Count) { Write-Output ('Sin valor en la PC (se omitieron): ' + ($faltantes -join ', ')) }
Write-Output ''
Write-Output 'La llave de acceso del servidor quedo en deploy\.llave-servidor (gitignorado).'
Write-Output 'No se imprimio en pantalla a proposito.'
