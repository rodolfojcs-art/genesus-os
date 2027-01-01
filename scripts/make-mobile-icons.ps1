# =====================================================================
#  Iconos de la app Android (mobile/assets) desde el logo OFICIAL.
#
#  A diferencia de make-icon.ps1 y make-pwa-icons.ps1, este script NO lleva
#  las coordenadas copiadas: las LEE de packages/ui/src/Logo.tsx. Esa es la
#  unica fuente de verdad y el propio archivo avisa "NUNCA modificar las
#  coordenadas". Si Logo.tsx cambia, basta volver a correr esto.
#
#  Uso:  powershell -ExecutionPolicy Bypass -File scripts\make-mobile-icons.ps1
# =====================================================================
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RAIZ = Split-Path -Parent $PSScriptRoot
$LOGO = Join-Path $RAIZ 'packages\ui\src\Logo.tsx'
$OUT  = Join-Path $RAIZ 'mobile\assets'

if (-not (Test-Path $LOGO)) { throw "No encuentro el logo oficial en $LOGO" }
if (-not (Test-Path $OUT))  { New-Item -ItemType Directory -Force $OUT | Out-Null }

# --- Leer los poligonos del SVG oficial ------------------------------------
$texto = Get-Content $LOGO -Raw

$mv = [regex]::Match($texto, 'viewBox="0 0 (\d+) (\d+)"')
if (-not $mv.Success) { throw 'No pude leer el viewBox de Logo.tsx' }
$VW = [double]$mv.Groups[1].Value
$VH = [double]$mv.Groups[2].Value

# Arreglo de objetos, NO hashtable: las claves de PowerShell no distinguen
# mayusculas y dos colores que solo difieran en caso colapsarian en silencio.
$BARRAS = @()
foreach ($m in [regex]::Matches($texto, '<polygon\s+points="([^"]+)"\s+fill="(#[0-9A-Fa-f]{6})"')) {
  $nums = @()
  foreach ($par in ($m.Groups[1].Value -split '\s+')) {
    if ($par -match '^(-?[\d.]+),(-?[\d.]+)$') { $nums += [double]$Matches[1]; $nums += [double]$Matches[2] }
  }
  $BARRAS += [pscustomobject]@{ pts = $nums; hex = $m.Groups[2].Value }
}

if ($BARRAS.Count -ne 4) { throw "Esperaba 4 barras en Logo.tsx y lei $($BARRAS.Count). Revisar el logo antes de seguir." }
Write-Output ("Logo leido de Logo.tsx: viewBox ${VW}x${VH}, " + $BARRAS.Count + ' barras -> ' + (($BARRAS | ForEach-Object { $_.hex }) -join ' '))

$FONDO = [System.Drawing.Color]::FromArgb(20, 18, 31)   # #14121F, el del manifest

function New-IconoGenesus {
  param(
    [int]$Lado,
    [string]$Destino,
    [double]$Ocupacion,
    [switch]$Transparente
  )
  $bmp = New-Object System.Drawing.Bitmap($Lado, $Lado)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

  if ($Transparente) {
    # Para el icono adaptativo y el splash: Android/Expo ponen el color de
    # fondo por su cuenta (adaptiveIcon.backgroundColor), asi que el primer
    # plano va sin fondo o se veria un cuadrado dentro de la mascara.
    $g.Clear([System.Drawing.Color]::Transparent)
  } else {
    # A sangre completa: Android recorta con su propia mascara y el color
    # tiene que llegar a los bordes.
    $g.Clear($FONDO)
  }

  $escala = ($Lado * $Ocupacion) / $VW
  $tx = ($Lado - $VW * $escala) / 2.0
  $ty = ($Lado - $VH * $escala) / 2.0

  foreach ($b in $BARRAS) {
    $col = [System.Drawing.ColorTranslator]::FromHtml($b.hex)
    $br  = New-Object System.Drawing.SolidBrush($col)
    $pts = @()
    for ($i = 0; $i -lt $b.pts.Length; $i += 2) {
      $pts += New-Object System.Drawing.PointF(
        ([float]($b.pts[$i]     * $escala + $tx)),
        ([float]($b.pts[$i + 1] * $escala + $ty))
      )
    }
    $g.FillPolygon($br, [System.Drawing.PointF[]]$pts)
    $br.Dispose()
  }

  $g.Dispose()
  $bmp.Save($Destino, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  Write-Output ('  ' + (Split-Path $Destino -Leaf).PadRight(26) + [math]::Round((Get-Item $Destino).Length / 1KB, 1) + ' KB')
}

# icon.png: el de la tienda y el de respaldo. 0.62 deja el margen de la zona
# segura "maskable" (Android puede recortar ~10% por lado).
New-IconoGenesus -Lado 1024 -Destino (Join-Path $OUT 'icon.png') -Ocupacion 0.62

# adaptive-icon.png: SOLO el primer plano, sin fondo. La zona segura de un
# icono adaptativo es el circulo central (~66% del lienzo), asi que el logo va
# mas pequeno: a 0.42 su diagonal (~575 px de 1024) entra holgada en esos 676.
New-IconoGenesus -Lado 1024 -Destino (Join-Path $OUT 'adaptive-icon.png') -Ocupacion 0.42 -Transparente

# splash-icon.png: la pantalla de arranque pone su propio color de fondo.
New-IconoGenesus -Lado 512 -Destino (Join-Path $OUT 'splash-icon.png') -Ocupacion 0.72 -Transparente

# favicon para `expo start --web`, que no estorba.
New-IconoGenesus -Lado 64 -Destino (Join-Path $OUT 'favicon.png') -Ocupacion 0.70

Write-Output 'Iconos de la app regenerados desde packages/ui/src/Logo.tsx'
