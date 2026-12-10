/**
 * Showcase excerpt: how the proxy reads LLM provider settings from the environment.
 * No secrets are defined here — only names and defaults.
 */

export type ProxyEnv = {
  enabled: boolean
  baseUrl: string
  model: string
  apiKey: string
  perMin: number
  perDay: number
  jsonMode: boolean
  reasoningEffort: string
}

function positiveInt(raw: string | undefined, fallback: number): number {
  if (raw === undefined || raw.trim() === "") return fallback
  const value = Number(raw)
  if (!Number.isInteger(value) || value < 1) return fallback
  return value
}

export function readProxyEnv(source: NodeJS.ProcessEnv): ProxyEnv {
  return {
    enabled: source.JITA_PROXY_ENABLED === "true",
    baseUrl: source.LLM_BASE_URL?.trim() ?? "",
    model: source.LLM_MODEL?.trim() ?? "",
    apiKey: source.LLM_API_KEY?.trim() ?? "",
    perMin: positiveInt(source.RATE_LIMIT_PER_MIN, 5),
    perDay: positiveInt(source.RATE_LIMIT_PER_DAY, 50),
    jsonMode: source.LLM_JSON_MODE?.trim().toLowerCase() !== "off",
    reasoningEffort: source.LLM_REASONING_EFFORT?.trim().toLowerCase() || "none",
  }
}

export function isLlmConfigured(env: ProxyEnv): boolean {
  return env.baseUrl.length > 0 && env.model.length > 0 && env.apiKey.length > 0
}

export function chatCompletionsUrl(baseUrl: string): string | null {
  const trimmed = baseUrl.trim().replace(/\/+$/, "")
  if (!trimmed) return null
  if (trimmed.endsWith("/chat/completions")) return trimmed
  return `${trimmed}/chat/completions`
}