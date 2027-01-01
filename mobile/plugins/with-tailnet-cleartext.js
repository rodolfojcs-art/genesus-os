/**
 * Permite HTTP en claro SOLO para el tailnet de Tailscale (*.ts.net).
 *
 * Por que hace falta: desde Android 9 el trafico en claro esta prohibido por
 * defecto, y `tailscale serve --http=80` publica la PC por HTTP plano. Sin
 * esto, la opcion "apuntar a mi PC" de la app se queda en blanco sin decir
 * por que. Se comprobo en el APK 1.0.0: el manifiesto no traia
 * usesCleartextTraffic y la WebView bloqueaba la direccion de Tailscale.
 *
 * Por que NO se usa `android.usesCleartextTraffic: true`: eso abriria el HTTP
 * en claro para TODA la app, incluida cualquier direccion que alguien escriba
 * en la pantalla de ajustes. Con esta configuracion, el resto del trafico
 * sigue obligado a HTTPS y un servidor http:// cualquiera seguira rechazado.
 *
 * El tailnet no necesita HTTPS real: el trafico ya viaja cifrado por WireGuard
 * entre los dos equipos, y solo ellos estan en la red.
 */
const { withAndroidManifest, withDangerousMod } = require('@expo/config-plugins');
const fs = require('node:fs');
const path = require('node:path');

const ARCHIVO = 'network_security_config.xml';

const CONFIG_XML = `<?xml version="1.0" encoding="utf-8"?>
<!-- Generado por plugins/with-tailnet-cleartext.js. No editar a mano. -->
<network-security-config>
    <!-- Todo lo demas sigue obligado a HTTPS. -->
    <base-config cleartextTrafficPermitted="false" />

    <!-- Unica excepcion: el tailnet. Solo los equipos de la red de Tailscale
         resuelven estos nombres, y el tramo ya va cifrado por WireGuard. -->
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="true">ts.net</domain>
    </domain-config>
</network-security-config>
`;

/** Escribe el XML en los recursos de Android durante el prebuild. */
function conArchivoDeRed(config) {
  return withDangerousMod(config, [
    'android',
    async (cfg) => {
      const destino = path.join(
        cfg.modRequest.platformProjectRoot,
        'app',
        'src',
        'main',
        'res',
        'xml',
      );
      fs.mkdirSync(destino, { recursive: true });
      fs.writeFileSync(path.join(destino, ARCHIVO), CONFIG_XML, 'utf8');
      return cfg;
    },
  ]);
}

/** Apunta <application> a esa configuracion. */
function conAtributoEnManifiesto(config) {
  return withAndroidManifest(config, (cfg) => {
    const app = cfg.modResults.manifest.application?.[0];
    if (!app) throw new Error('No encontre <application> en el AndroidManifest');
    app.$['android:networkSecurityConfig'] = '@xml/network_security_config';
    // Explicito aunque sea el valor por defecto: deja claro que la unica via
    // de HTTP en claro es la excepcion del XML de arriba.
    app.$['android:usesCleartextTraffic'] = 'false';
    return cfg;
  });
}

module.exports = function withTailnetCleartext(config) {
  return conAtributoEnManifiesto(conArchivoDeRed(config));
};
