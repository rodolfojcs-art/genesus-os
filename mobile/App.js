/**
 * GENESUS OS — app nativa de Android.
 *
 * Es un contenedor delgado: la interfaz de verdad es la web de GENESUS, que
 * vive en el servidor. No se bundlea el HTML como en apps de un solo archivo,
 * porque GENESUS es cliente + servidor: sin la API no hay cerebros, memoria
 * ni Supabase. Asi que la app apunta al servidor remoto, que esta siempre
 * encendido, y no depende de que la PC lo este.
 *
 * SEGURIDAD: la llave de acceso NO viene horneada en el APK. Se pide una vez
 * en pantalla nativa y se guarda con expo-secure-store (el llavero cifrado de
 * Android). Si el APK se filtra, no se filtra nada. Tampoco viaja en la URL:
 * se inyecta en localStorage antes de que cargue la pagina, porque una
 * direccion con el secreto dentro acaba en el historial y en los registros.
 */
import { useCallback, useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator,
  BackHandler,
  KeyboardAvoidingView,
  Platform,
  SafeAreaView,
  ScrollView,
  StatusBar,
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';
import { WebView } from 'react-native-webview';
import * as SecureStore from 'expo-secure-store';

const SERVIDOR_POR_DEFECTO = 'https://genesus.162-243-101-192.sslip.io';

const CLAVE_LLAVE = 'genesus_llave_acceso';
const CLAVE_SERVIDOR = 'genesus_servidor';

const COLORES = {
  fondo: '#14121F',
  panel: '#1C1A2B',
  borde: '#2E2B45',
  texto: '#ECEAF5',
  tenue: '#9A94B8',
  violeta: '#7B68FF',
  verde: '#00D4A0',
  rojo: '#F06292',
};

/** Las 4 barras del logo oficial (packages/ui/src/Logo.tsx), en vista nativa. */
function Logo() {
  const barras = [
    { color: '#7B68FF', alto: 52, baja: 0 },
    { color: '#00D4A0', alto: 74, baja: -6 },
    { color: '#FFC040', alto: 44, baja: 26 },
    { color: '#F06292', alto: 30, baja: 46 },
  ];
  return (
    <View style={estilos.logo}>
      {barras.map((b, i) => (
        <View
          key={i}
          style={{
            width: 9,
            height: b.alto,
            marginTop: b.baja + 20,
            marginRight: 7,
            backgroundColor: b.color,
            transform: [{ skewX: '-18deg' }],
            borderRadius: 1,
          }}
        />
      ))}
    </View>
  );
}

export default function App() {
  const [cargandoAjustes, setCargandoAjustes] = useState(true);
  const [llave, setLlave] = useState(null);
  const [servidor, setServidor] = useState(SERVIDOR_POR_DEFECTO);
  const [pidiendoLlave, setPidiendoLlave] = useState(false);
  const [borradorLlave, setBorradorLlave] = useState('');
  const [borradorServidor, setBorradorServidor] = useState(SERVIDOR_POR_DEFECTO);
  const [error, setError] = useState(null);
  const [cargandoWeb, setCargandoWeb] = useState(true);

  const webRef = useRef(null);
  const puedeVolver = useRef(false);

  // --- Arranque: leer lo guardado en el llavero cifrado ---------------------
  useEffect(() => {
    (async () => {
      try {
        const [l, s] = await Promise.all([
          SecureStore.getItemAsync(CLAVE_LLAVE),
          SecureStore.getItemAsync(CLAVE_SERVIDOR),
        ]);
        if (s) {
          setServidor(s);
          setBorradorServidor(s);
        }
        if (l) {
          setLlave(l);
        } else {
          setPidiendoLlave(true);
        }
      } catch {
        setPidiendoLlave(true);
      } finally {
        setCargandoAjustes(false);
      }
    })();
  }, []);

  // --- Boton "atras" de Android: navega dentro de GENESUS, no cierra la app -
  useEffect(() => {
    const sub = BackHandler.addEventListener('hardwareBackPress', () => {
      if (puedeVolver.current && webRef.current) {
        webRef.current.goBack();
        return true;
      }
      return false;
    });
    return () => sub.remove();
  }, []);

  const guardar = useCallback(async () => {
    const l = borradorLlave.trim();
    let s = borradorServidor.trim().replace(/\/+$/, '');
    if (!s) s = SERVIDOR_POR_DEFECTO;
    if (!/^https?:\/\//i.test(s)) s = 'https://' + s;
    if (!l) return;
    await SecureStore.setItemAsync(CLAVE_LLAVE, l);
    await SecureStore.setItemAsync(CLAVE_SERVIDOR, s);
    setLlave(l);
    setServidor(s);
    setPidiendoLlave(false);
    setError(null);
    setCargandoWeb(true);
  }, [borradorLlave, borradorServidor]);

  const cambiarLlave = useCallback(() => {
    setBorradorLlave('');
    setBorradorServidor(servidor);
    setPidiendoLlave(true);
    setError(null);
  }, [servidor]);

  if (cargandoAjustes) {
    return (
      <View style={estilos.centro}>
        <StatusBar barStyle="light-content" backgroundColor={COLORES.fondo} />
        <ActivityIndicator color={COLORES.violeta} size="large" />
      </View>
    );
  }

  // --- Pantalla nativa de la llave -----------------------------------------
  if (pidiendoLlave) {
    return (
      <SafeAreaView style={estilos.pantalla}>
        <StatusBar barStyle="light-content" backgroundColor={COLORES.fondo} />
        <KeyboardAvoidingView
          behavior={Platform.OS === 'ios' ? 'padding' : undefined}
          style={{ flex: 1 }}
        >
          <ScrollView contentContainerStyle={estilos.formulario} keyboardShouldPersistTaps="handled">
            <Logo />
            <Text style={estilos.titulo}>GENESUS OS</Text>
            <Text style={estilos.subtitulo}>
              Pega tu llave de acceso. Se guarda cifrada en este telefono y no sale de aqui.
            </Text>

            <Text style={estilos.etiqueta}>Llave de acceso</Text>
            <TextInput
              style={estilos.campo}
              value={borradorLlave}
              onChangeText={setBorradorLlave}
              placeholder="pegala aqui"
              placeholderTextColor={COLORES.tenue}
              autoCapitalize="none"
              autoCorrect={false}
              secureTextEntry
            />

            <Text style={estilos.etiqueta}>Servidor</Text>
            <TextInput
              style={estilos.campo}
              value={borradorServidor}
              onChangeText={setBorradorServidor}
              autoCapitalize="none"
              autoCorrect={false}
              keyboardType="url"
            />
            <Text style={estilos.ayuda}>
              El de arriba es el servidor remoto, encendido siempre. Para usar tu PC (con Ollama y
              control del equipo), pon su direccion de Tailscale.
            </Text>

            <TouchableOpacity
              style={[estilos.boton, !borradorLlave.trim() && estilos.botonApagado]}
              onPress={guardar}
              disabled={!borradorLlave.trim()}
            >
              <Text style={estilos.botonTexto}>Entrar</Text>
            </TouchableOpacity>
          </ScrollView>
        </KeyboardAvoidingView>
      </SafeAreaView>
    );
  }

  // --- Pantalla de error ----------------------------------------------------
  if (error) {
    return (
      <SafeAreaView style={estilos.pantalla}>
        <StatusBar barStyle="light-content" backgroundColor={COLORES.fondo} />
        <View style={estilos.formulario}>
          <Logo />
          <Text style={estilos.titulo}>Sin conexion</Text>
          <Text style={estilos.subtitulo}>{error}</Text>
          <Text style={estilos.ayuda}>{servidor}</Text>
          <TouchableOpacity
            style={estilos.boton}
            onPress={() => {
              setError(null);
              setCargandoWeb(true);
            }}
          >
            <Text style={estilos.botonTexto}>Reintentar</Text>
          </TouchableOpacity>
          <TouchableOpacity style={estilos.botonSecundario} onPress={cambiarLlave}>
            <Text style={estilos.botonSecundarioTexto}>Cambiar llave o servidor</Text>
          </TouchableOpacity>
        </View>
      </SafeAreaView>
    );
  }

  // --- GENESUS ---------------------------------------------------------------
  // La llave se deja en localStorage ANTES de que cargue la pagina: apps/web/
  // src/api.ts la lee de ahi y la manda como cabecera x-genesus-token.
  const inyectar = `
    (function () {
      try { localStorage.setItem('genesus_access_token', ${JSON.stringify(llave)}); } catch (e) {}
    })();
    true;
  `;

  return (
    <SafeAreaView style={estilos.pantalla}>
      <StatusBar barStyle="light-content" backgroundColor={COLORES.fondo} />
      <WebView
        ref={webRef}
        source={{ uri: servidor }}
        injectedJavaScriptBeforeContentLoaded={inyectar}
        onNavigationStateChange={(nav) => {
          puedeVolver.current = nav.canGoBack;
        }}
        onLoadEnd={() => setCargandoWeb(false)}
        onError={(e) => setError(e.nativeEvent.description || 'No pude abrir GENESUS.')}
        onHttpError={(e) => {
          const c = e.nativeEvent.statusCode;
          if (c === 401 || c === 403) {
            setError('El servidor rechazo la llave. Revisa que sea la correcta.');
          } else if (c >= 500) {
            setError('El servidor respondio con error ' + c + '.');
          }
        }}
        // Voz: dictado y modo conversacion necesitan el microfono sin gesto previo.
        mediaPlaybackRequiresUserAction={false}
        allowsInlineMediaPlayback
        javaScriptEnabled
        domStorageEnabled
        originWhitelist={['https://*', 'http://*']}
        style={{ flex: 1, backgroundColor: COLORES.fondo }}
        containerStyle={{ backgroundColor: COLORES.fondo }}
      />
      {cargandoWeb && (
        <View style={estilos.velo}>
          <Logo />
          <ActivityIndicator color={COLORES.violeta} size="large" style={{ marginTop: 22 }} />
        </View>
      )}
    </SafeAreaView>
  );
}

const estilos = StyleSheet.create({
  pantalla: { flex: 1, backgroundColor: COLORES.fondo },
  centro: { flex: 1, backgroundColor: COLORES.fondo, alignItems: 'center', justifyContent: 'center' },
  velo: {
    ...StyleSheet.absoluteFillObject,
    backgroundColor: COLORES.fondo,
    alignItems: 'center',
    justifyContent: 'center',
  },
  logo: { flexDirection: 'row', height: 112, alignItems: 'flex-start', marginBottom: 14 },
  formulario: { flexGrow: 1, justifyContent: 'center', padding: 28 },
  titulo: { color: COLORES.texto, fontSize: 27, fontWeight: '700', letterSpacing: 0.5 },
  subtitulo: { color: COLORES.tenue, fontSize: 15, lineHeight: 22, marginTop: 10, marginBottom: 26 },
  etiqueta: { color: COLORES.texto, fontSize: 13, fontWeight: '600', marginBottom: 7, marginTop: 14 },
  campo: {
    backgroundColor: COLORES.panel,
    borderColor: COLORES.borde,
    borderWidth: 1,
    borderRadius: 12,
    color: COLORES.texto,
    fontSize: 15,
    paddingHorizontal: 15,
    paddingVertical: 13,
  },
  ayuda: { color: COLORES.tenue, fontSize: 12.5, lineHeight: 18, marginTop: 9 },
  boton: {
    backgroundColor: COLORES.violeta,
    borderRadius: 12,
    paddingVertical: 15,
    alignItems: 'center',
    marginTop: 30,
  },
  botonApagado: { opacity: 0.4 },
  botonTexto: { color: '#FFFFFF', fontSize: 16, fontWeight: '700' },
  botonSecundario: { paddingVertical: 15, alignItems: 'center', marginTop: 4 },
  botonSecundarioTexto: { color: COLORES.tenue, fontSize: 14 },
});
