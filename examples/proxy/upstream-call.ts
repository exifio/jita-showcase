/**
 * Showcase excerpt: single chat-completions call using env-selected model.
 * Prompt text and full validation logic are omitted.
 */

import { chatCompletionsUrl, type ProxyEnv } from "./env.ts"

type ChatMessage = { role: "system" | "user"; content: string }

export async function callLlmJson(params: {
  env: ProxyEnv
  systemPrompt: string
  userPayload: unknown
  maxCompletionTokens: number
  fetchImpl?: typeof fetch
  signal?: AbortSignal
}): Promise<{ ok: true; parsed: unknown } | { ok: false; reason: string }> {
  const url = chatCompletionsUrl(params.env.baseUrl)
  if (!url) return { ok: false, reason: "config" }

  const fetchFn = params.fetchImpl ?? fetch
  const body: Record<string, unknown> = {
    model: params.env.model,
    messages: [
      { role: "system", content: params.systemPrompt },
      { role: "user", content: JSON.stringify(params.userPayload) },
    ] satisfies ChatMessage[],
    max_completion_tokens: params.maxCompletionTokens,
  }

  if (params.env.jsonMode) {
    body.response_format = { type: "json_object" }
  }
  if (params.env.reasoningEffort !== "off" && params.env.reasoningEffort !== "none") {
    body.reasoning_effort = params.env.reasoningEffort
  } else {
    body.temperature = 0
  }

  let response: Response
  try {
    response = await fetchFn(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${params.env.apiKey}`,
      },
      body: JSON.stringify(body),
      signal: params.signal,
    })
  } catch {
    return { ok: false, reason: "network" }
  }

  if (!response.ok) return { ok: false, reason: `upstream_${response.status}` }

  const payload = (await response.json()) as {
    choices?: Array<{ message?: { content?: string } }>
  }
  const content = payload.choices?.[0]?.message?.content
  if (!content) return { ok: false, reason: "no_choices" }

  try {
    return { ok: true, parsed: JSON.parse(content) }
  } catch {
    return { ok: false, reason: "bad_json" }
  }
}