import 'dotenv/config';
import { z } from 'zod';
import type { ModelOverrides } from '@genesus/core';

/**
 * Bandera booleana desde texto. z.coerce.boolean() usa Boolean(string), asi que
 * "0" y "false" daban TRUE — lo contrario de lo escrito en el .env. Esto lee el
 * valor como lo entiende una persona.
 */
const boolFlag = (def: boolean) =>
  z
    .union([z.boolean(), z.string()])
    .default(def)
    .transform((v) => {
      if (typeof v === "boolean") return v;
      const s = v.trim().toLowerCase();
      if (["1", "true", "yes", "y", "on", "si"].includes(s)) return true;
      if (["0", "false", "no", "n", "off", ""].includes(s)) return false;
      return def;
    });

const EnvSchema = z.object({
  PORT: z.coerce.number().default(8787),
  HOST: z.string().default('0.0.0.0'),

  ANTHROPIC_API_KEY: z.string().optional(),
  /** SOLO para desarrollo sin API key: respuestas simuladas, costo 0, marcadas como tales. */
  SIMULATE_LLM: boolFlag(false),

  SUPABASE_URL: z.string().url().optional(),
  SUPABASE_ANON_KEY: z.string().optional(),
  SUPABASE_SERVICE_KEY: z.string().optional(),
  SUPABASE_JWT_SECRET: z.string().optional(),
  DATABASE_URL: z.string().optional(),

  BUDGET_DAILY_USD: z.coerce.number().positive().default(25),
  MAX_CONCURRENT_AGENTS: z.coerce.number().int().positive().default(8),
  MAX_RECURSION_DEPTH: z.coerce.number().int().positive().default(3),
  AUTO_APPROVE_UNDER_USD: z.coerce.number().nonnegative().default(0),
  RATE_LIMIT_PER_MINUTE: z.coerce.number().int().positive().default(60),

  N8N_WEBHOOK_URL: z.string().url().optional(),
  /** Protege POST /webhook/n8n (entrante): si se define, exige header x-webhook-secret igual a este valor. */
  N8N_INBOUND_SECRET: z.string().optional(),
  EVOLUTION_API_URL: z.string().optional(),
  EVOLUTION_API_KEY: z.string().optional(),

  /** Webhook saliente hacia Hermes Agent (notificaciones de vigías por Telegram). */
  HERMES_WEBHOOK_URL: z.string().url().optional(),
  HERMES_WEBHOOK_SECRET: z.string().optional(),

  /** Bóveda Obsidian: espejo legible de la memoria permanente (bidireccional). */
  OBSIDIAN_VAULT_PATH: z.string().optional(),
  /** GBrain — cerebro independiente (RAG híbrido + grafo). Directorio del repo gbrain. */
  GBRAIN_DIR: z.string().optional(),
  /** Ruta al binario de Bun (runtime de gbrain). Si falta, se autodetecta. */
  BUN_BIN: z.string().optional(),
  /** Embeddings semánticos (OpenAI text-embedding-3-small, 1536 dims). Opcional. */
  OPENAI_EMBEDDINGS_KEY: z.string().optional(),
  /** Llave OpenAI para voz (TTS) y embeddings. Si falta, usa OPENAI_EMBEDDINGS_KEY. */
  OPENAI_API_KEY: z.string().optional(),

  GENESUS_MODEL_OPUS: z.string().optional(),
  GENESUS_MODEL_SONNET: z.string().optional(),
  GENESUS_MODEL_HAIKU: z.string().optional(),

  // ── Gateway multi-modelo ────────────────────────────────────────────────
  /** Tope de tokens de SALIDA por respuesta del chat (evita que se corten). */
  GENESUS_MAX_TOKENS: z.coerce.number().int().positive().default(16000),
  /** Modo de razonamiento por defecto: cloud (Claude), local (Ollama), auto (Claude→Ollama), council (varios cerebros + síntesis). */
  GENESUS_REASONING_MODE: z.enum(['cloud', 'local', 'auto', 'council']).default('auto'),
  /** Endpoint de Ollama local (razonamiento offline, $0). */
  OLLAMA_URL: z.string().default('http://localhost:11434'),
  /** Modelo de Ollama para razonamiento (no embeddings). Ej: llama3.1, qwen2.5, gemma2. */
  OLLAMA_MODEL: z.string().default('llama3.1'),
  /** OpenAI como cerebro de razonamiento. Usa OPENAI_API_KEY. */
  GENESUS_MODEL_OPENAI: z.string().optional(),
  /** Codex (OpenAI, orientado a código). Comparte OPENAI_API_KEY. */
  GENESUS_MODEL_CODEX: z.string().optional(),
  /** Grok (xAI) — API compatible-OpenAI en https://api.x.ai/v1. */
  XAI_API_KEY: z.string().optional(),
  XAI_MODEL: z.string().optional(),
  /** Gemini (Google) — endpoint compatible-OpenAI. */
  GEMINI_API_KEY: z.string().optional(),
  GEMINI_MODEL: z.string().optional(),
  /** Meta Llama vía Groq (host gratis y veloz), compatible-OpenAI. */
  GROQ_API_KEY: z.string().optional(),
  GROQ_MODEL: z.string().optional(),
  /** Hermes (Nous Research) vía OpenRouter — compatible-OpenAI. Llave de openrouter.ai. */
  HERMES_API_KEY: z.string().optional(),
  HERMES_MODEL: z.string().optional(),
  /** OpenCLAW u otro runtime compatible-OpenAI (base URL /v1). */
  OPENCLAW_URL: z.string().optional(),
  OPENCLAW_TOKEN: z.string().optional(),
  OPENCLAW_MODEL: z.string().optional(),

  // ── Control del PC (agente de escritorio) ───────────────────────────────
  /** Habilita que GENESUS ejecute acciones en el PC (con salvaguardas). */
  PC_CONTROL_ENABLED: boolFlag(false),

  // -- Acceso remoto (telefono / internet) ---------------------------------
  /**
   * Llave de acceso a la API. Si se define, TODA peticion a /api (salvo
   * /api/health) debe traerla en la cabecera `x-genesus-token`. Sin esto el
   * servidor es abierto: authenticate() sin token no rechaza, devuelve el
   * usuario local fijo y deja pasar. Imprescindible antes de exponerlo.
   */
  GENESUS_ACCESS_TOKEN: z.string().optional(),
  /**
   * Permite controlar el PC desde fuera de esta maquina. APAGADO por defecto:
   * /api/pc/run ejecuta PowerShell, y con la app publicada en internet eso
   * seria ejecucion remota de codigo. Solo enciendelo si sabes lo que haces.
   */
  PC_CONTROL_REMOTE: boolFlag(false),
  /** Origenes permitidos por CORS, separados por coma. Vacio = mismo origen. */
  GENESUS_ALLOWED_ORIGINS: z.string().optional(),
});

/**
 * En un archivo .env, `CLAVE=` significa "no la tengo configurada", no "su
 * valor es la cadena vacia". Zod no lo sabe, y eso mordia de tres formas:
 *
 *   - `z.string().optional()` ACEPTA '' como string valido, asi que el patron
 *     `.or(z.literal('').transform(() => undefined))` que habia aqui nunca se
 *     ejecutaba: la union resolvia siempre en la primera rama. Era codigo
 *     muerto, y por eso OBSIDIAN_VAULT_PATH= dejaba '' en vez de undefined.
 *     Consecuencia real: vault.ts hace `env.OBSIDIAN_VAULT_PATH ?? join(...)`,
 *     y `??` no cae con '', asi que salia la ruta RELATIVA 'GENESUS/Memoria' y
 *     el servidor moria en bucle con ENOENT al intentar crearla.
 *   - `.default(...)` tampoco entra con '': HOST= habria dejado el host vacio.
 *   - `z.coerce.number()` convierte '' en 0, asi que PORT= habria hecho escuchar
 *     en un puerto aleatorio, y BUDGET_DAILY_USD= habria dejado el limite en 0.
 *
 * Se arregla en un solo sitio: lo vacio se trata como ausente, y entonces
 * optional(), default() y coerce se comportan como uno espera.
 */
function sinVacios(fuente: NodeJS.ProcessEnv): NodeJS.ProcessEnv {
  const limpio: NodeJS.ProcessEnv = {};
  for (const [clave, valor] of Object.entries(fuente)) {
    if (typeof valor === 'string' && valor.trim() === '') continue;
    limpio[clave] = valor;
  }
  return limpio;
}

export const env = EnvSchema.parse(sinVacios(process.env));

export const modelOverrides: ModelOverrides = {
  ...(env.GENESUS_MODEL_OPUS ? { opus: env.GENESUS_MODEL_OPUS } : {}),
  ...(env.GENESUS_MODEL_SONNET ? { sonnet: env.GENESUS_MODEL_SONNET } : {}),
  ...(env.GENESUS_MODEL_HAIKU ? { haiku: env.GENESUS_MODEL_HAIKU } : {}),
};

export const hasSupabase = Boolean(
  env.SUPABASE_URL && (env.SUPABASE_SERVICE_KEY || env.SUPABASE_ANON_KEY),
);
export const hasAnthropic = Boolean(env.ANTHROPIC_API_KEY);

/** ¿El servidor exige llave de acceso? Sin esto, exponerlo a internet es abrirlo. */
export const hasAccessToken = Boolean(env.GENESUS_ACCESS_TOKEN);
/** Orígenes permitidos por CORS (lista blanca). Vacío = solo mismo origen. */
export const allowedOrigins = (env.GENESUS_ALLOWED_ORIGINS ?? '')
  .split(',')
  .map((o) => o.trim())
  .filter(Boolean);
