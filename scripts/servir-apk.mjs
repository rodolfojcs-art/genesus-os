/**
 * Sirve el APK de GENESUS OS en la red local y muestra un QR para instalarlo.
 *
 * Por que por LAN y no por el enlace de EAS: los artefactos de EAS EXPIRAN a
 * las dos semanas y empiezan a dar 404. El APK vive en esta PC y se pasa al
 * telefono por WiFi, sin publicar nada en internet.
 *
 *   node scripts/servir-apk.mjs [ruta-del-apk] [puerto]
 */
import { createServer } from 'node:http';
import { createReadStream, existsSync, statSync, readdirSync } from 'node:fs';
import { networkInterfaces } from 'node:os';
import { resolve, dirname, basename } from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const PUERTO = Number(process.argv[3]) || 8900;
const NOMBRE = 'GENESUS-OS.apk';

// --- Encontrar el APK -------------------------------------------------------
function buscarApk() {
  const dado = process.argv[2];
  if (dado) {
    const r = resolve(dado);
    if (!existsSync(r)) throw new Error(`No existe el archivo: ${r}`);
    return r;
  }
  // Donde suele caer: la carpeta de la app, la raiz del repo, o Descargas.
  const candidatos = [
    resolve(RAIZ, 'mobile'),
    RAIZ,
    resolve(process.env.USERPROFILE || process.env.HOME || '.', 'Downloads'),
  ];
  let mejor = null;
  for (const dir of candidatos) {
    if (!existsSync(dir)) continue;
    for (const f of readdirSync(dir)) {
      if (!f.toLowerCase().endsWith('.apk')) continue;
      const ruta = resolve(dir, f);
      const st = statSync(ruta);
      if (!mejor || st.mtimeMs > mejor.mtime) mejor = { ruta, mtime: st.mtimeMs, size: st.size };
    }
  }
  if (!mejor) {
    throw new Error(
      'No encontre ningun .apk. Bajalo primero con:\n' +
        '  cd mobile && eas build:list --platform android --limit 1\n' +
        'o pasame la ruta:  node scripts/servir-apk.mjs C:\\ruta\\al\\app.apk',
    );
  }
  return mejor.ruta;
}

// --- IP de la LAN (la que ve el telefono) -----------------------------------
function ipDeLaLan() {
  const ifaces = networkInterfaces();
  const candidatas = [];
  for (const [nombre, lista] of Object.entries(ifaces)) {
    for (const d of lista || []) {
      if (d.family !== 'IPv4' || d.internal) continue;
      // Tailscale (100.64/10) sirve, pero para instalar por WiFi queremos la
      // IP de la red de casa; se deja de ultima por si no hay otra.
      const esTailscale = d.address.startsWith('100.');
      candidatas.push({ nombre, ip: d.address, prioridad: esTailscale ? 2 : 1 });
    }
  }
  candidatas.sort((a, b) => a.prioridad - b.prioridad);
  return candidatas;
}

const APK = buscarApk();
const TAM = statSync(APK).size;
const REDES = ipDeLaLan();
if (!REDES.length) {
  console.error('No encontre ninguna IP de red local. Conectate a la WiFi y reintenta.');
  process.exit(1);
}
const IP = REDES[0].ip;
const ENLACE = `http://${IP}:${PUERTO}/${NOMBRE}`;

const PAGINA = `<!doctype html>
<html lang="es"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Instalar GENESUS OS</title>
<script src="https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js"></script>
<style>
  :root { color-scheme: dark; }
  body { margin:0; min-height:100vh; display:grid; place-items:center;
         background:#14121F; color:#ECEAF5;
         font-family:'Segoe UI',system-ui,-apple-system,sans-serif; padding:26px; }
  .caja { max-width:430px; text-align:center; }
  .barras { display:flex; justify-content:center; align-items:flex-start; height:74px; margin-bottom:16px; }
  .barras i { display:block; width:9px; margin-right:7px; transform:skewX(-18deg); border-radius:1px; }
  h1 { font-size:21px; margin:0 0 6px; letter-spacing:.4px; }
  p  { color:#9A94B8; font-size:14px; line-height:1.6; margin:0 0 20px; }
  #qr { background:#fff; padding:14px; border-radius:14px; display:inline-block; line-height:0; }
  .enlace { margin-top:18px; font-size:12.5px; color:#7B68FF; word-break:break-all; }
  ol { text-align:left; color:#9A94B8; font-size:13.5px; line-height:1.75; padding-left:20px; margin:22px 0 0; }
  .nota { margin-top:22px; padding:13px 15px; background:#1C1A2B; border:1px solid #2E2B45;
          border-radius:11px; font-size:12.5px; color:#9A94B8; text-align:left; line-height:1.6; }
  b { color:#ECEAF5; font-weight:600; }
</style></head><body>
<div class="caja">
  <div class="barras">
    <i style="height:38px;margin-top:8px;background:#7B68FF"></i>
    <i style="height:54px;margin-top:2px;background:#00D4A0"></i>
    <i style="height:32px;margin-top:22px;background:#FFC040"></i>
    <i style="height:22px;margin-top:38px;background:#F06292"></i>
  </div>
  <h1>Instalar GENESUS OS</h1>
  <p>Escanea con la camara del telefono. Tiene que estar en la misma WiFi que esta PC.</p>
  <div id="qr"></div>
  <div class="enlace">${ENLACE}</div>
  <ol>
    <li>Escanea el codigo y toca la notificacion de descarga.</li>
    <li>Android pedira permiso para <b>instalar de origenes desconocidos</b>: aceptalo.</li>
    <li>Abre GENESUS y pega tu <b>llave de acceso</b> la primera vez.</li>
  </ol>
  <div class="nota">
    <b>Por que asi y no desde una tienda.</b> El APK no sale a internet: viaja por tu WiFi desde
    esta PC. La llave no va dentro del archivo — se pide en la app y se guarda cifrada en el
    telefono, asi que si el APK se filtra, no se filtra nada.
  </div>
</div>
<script>
  new QRCode(document.getElementById('qr'), {
    text: ${JSON.stringify(ENLACE)}, width: 240, height: 240,
    correctLevel: QRCode.CorrectLevel.M
  });
</script>
</body></html>`;

createServer((req, res) => {
  const ruta = decodeURIComponent((req.url || '/').split('?')[0]);

  if (ruta === `/${NOMBRE}` || ruta.toLowerCase().endsWith('.apk')) {
    res.writeHead(200, {
      // Este tipo MIME es el que hace que Android ofrezca instalar en vez de
      // abrir el archivo como texto.
      'Content-Type': 'application/vnd.android.package-archive',
      'Content-Length': String(TAM),
      'Content-Disposition': `attachment; filename="${NOMBRE}"`,
      'Cache-Control': 'no-store',
    });
    createReadStream(APK).pipe(res);
    console.log(`  -> descargando el APK (${req.socket.remoteAddress})`);
    return;
  }

  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(PAGINA);
}).listen(PUERTO, '0.0.0.0', () => {
  const mb = (TAM / 1024 / 1024).toFixed(1);
  console.log('');
  console.log(`  APK:     ${basename(APK)}  (${mb} MB)`);
  console.log(`  Carpeta: ${dirname(APK)}`);
  console.log('');
  console.log(`  Abre en esta PC:   http://localhost:${PUERTO}`);
  console.log(`  El telefono baja:  ${ENLACE}`);
  if (REDES.length > 1) {
    console.log('');
    console.log('  Otras direcciones de esta PC, por si el telefono no alcanza la de arriba:');
    for (const r of REDES.slice(1)) console.log(`    http://${r.ip}:${PUERTO}/${NOMBRE}   (${r.nombre})`);
  }
  console.log('');
  console.log('  Ctrl+C para detener.');
});
