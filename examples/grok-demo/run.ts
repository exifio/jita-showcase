import { readFileSync } from "node:fs"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"

const API_VERSION = 1
const MAX_FACT_IDS = 2

type Fact = { id: string; text: string }

type Fixture = {
  version: number
  kind: string
  question: string
  topics: string[]
  facts: Fact[]
  renderTemplate: string
}

type SlotResponse = { topic: string; factIDs: string[] }

const here = dirname(fileURLToPath(import.meta.url))

function loadFixture(): Fixture {
  const raw = readFileSync(join(here, "fixtures", "open-question.json"), "utf8")
  const data = JSON.parse(raw) as Fixture
  if (data.version !== API_VERSION || data.kind !== "openQuestion") {
    throw new Error("fixture must be openQuestion version 1")
  }
  return data
}

function chatUrl(baseUrl: string): string {
  const trimmed = baseUrl.trim().replace(/\/+$/, "")
  if (trimmed.endsWith("/chat/completions")) return trimmed
  return `${trimmed}/chat/completions`
}

function buildSystemPrompt(): string {
  return [
    "You choose one topic and up to two fact IDs for a transit assistant.",
    "Reply with JSON only. Keys: topic, factIDs.",
    "topic must be exactly one string from the topics list in the user message.",
    "factIDs must be an array of 0, 1, or 2 strings; each id must appear in facts.",
    "Do not invent facts, numbers, routes, or free-text answers.",
    'Example shape: {"topic":"일반","factIDs":["arrival","transfers"]}',
  ].join("\n")
}

function buildUserPayload(fixture: Fixture): object {
  return {
    version: API_VERSION,
    kind: "openQuestion",
    question: fixture.question,
    topics: fixture.topics,
    facts: fixture.facts,
  }
}

function parseModelJson(content: string): SlotResponse | { error: string } {
  let parsed: unknown
  try {
    parsed = JSON.parse(content.trim())
  } catch {
    return { error: "bad_json" }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    return { error: "bad_shape" }
  }
  const record = parsed as Record<string, unknown>
  if (typeof record.topic !== "string") return { error: "bad_shape" }
  const topic = record.topic.trim()
  if (!Array.isArray(record.factIDs)) return { error: "bad_shape" }
  const factIDs: string[] = []
  for (const id of record.factIDs) {
    if (typeof id !== "string") return { error: "bad_shape" }
    factIDs.push(id.trim())
  }
  return { topic, factIDs }
}

/** Mirrors OpenQuestionSlotAnswer.valid in core-excerpt/OpenQuestionModelSlot.swift */
function validateSlot(
  response: SlotResponse,
  topics: string[],
  facts: Fact[],
): { ok: true } | { ok: false; reason: string } {
  if (!topics.includes(response.topic)) {
    return { ok: false, reason: "unknown_topic" }
  }
  if (response.factIDs.length > MAX_FACT_IDS) {
    return { ok: false, reason: "too_many_fact_ids" }
  }
  if (new Set(response.factIDs).size !== response.factIDs.length) {
    return { ok: false, reason: "duplicate_fact_id" }
  }
  const available = new Set(facts.map((f) => f.id))
  for (const id of response.factIDs) {
    if (!available.has(id)) {
      return { ok: false, reason: "unknown_fact_id" }
    }
  }
  return { ok: true }
}

function renderFromFixture(fixture: Fixture, factIDs: string[]): string {
  const byId = new Map(fixture.facts.map((f) => [f.id, f.text]))
  const texts = factIDs.map((id) => byId.get(id) ?? id)
  return fixture.renderTemplate.replace("{facts}", texts.join(" · "))
}

function extractContent(body: unknown): string | null {
  if (!body || typeof body !== "object") return null
  const choices = (body as { choices?: unknown }).choices
  if (!Array.isArray(choices) || choices.length === 0) return null
  const message = (choices[0] as { message?: { content?: unknown } }).message
  const content = message?.content
  return typeof content === "string" ? content : null
}

function usageLine(body: unknown): string | null {
  if (!body || typeof body !== "object") return null
  const usage = (body as { usage?: Record<string, unknown> }).usage
  if (!usage) return null
  const total = usage.total_tokens
  const prompt = usage.prompt_tokens
  const completion = usage.completion_tokens
  if (typeof total === "number") return `tokens total=${total}`
  if (typeof prompt === "number" && typeof completion === "number") {
    return `tokens prompt=${prompt} completion=${completion}`
  }
  return null
}

async function main(): Promise<void> {
  const dryRun = process.argv.includes("--dry-run")
  const apiKey = process.env.LLM_API_KEY?.trim()
  const model = process.env.LLM_MODEL?.trim()
  const baseUrl = process.env.LLM_BASE_URL?.trim() || "https://api.x.ai/v1"

  const fixture = loadFixture()
  const system = buildSystemPrompt()
  const userPayload = buildUserPayload(fixture)
  const requestBody = {
    model,
    temperature: 0,
    response_format: { type: "json_object" },
    messages: [
      { role: "system", content: system },
      { role: "user", content: JSON.stringify(userPayload) },
    ],
  }

  if (dryRun) {
    const dryModel = model || "<set LLM_MODEL>"
    const body = { ...requestBody, model: dryModel }
    console.log(JSON.stringify({ url: chatUrl(baseUrl), body }, null, 2))
    return
  }

  if (!apiKey) {
    console.error("Missing LLM_API_KEY. Set it in your environment and retry.")
    process.exit(1)
  }
  if (!model) {
    console.error("Missing LLM_MODEL. Set it to the Grok model id you use and retry.")
    process.exit(1)
  }

  const started = performance.now()
  let response: Response
  try {
    response = await fetch(chatUrl(baseUrl), {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify(requestBody),
    })
  } catch {
    console.error("Network request failed.")
    process.exit(1)
  }
  const latencyMs = Math.round(performance.now() - started)

  const rawText = await response.text()
  let payload: unknown
  try {
    payload = JSON.parse(rawText)
  } catch {
    console.error(`Upstream returned non-JSON (HTTP ${response.status}).`)
    process.exit(1)
  }

  console.log(`latency_ms=${latencyMs}`)
  const usage = usageLine(payload)
  if (usage) console.log(usage)

  if (!response.ok) {
    console.log(`REJECTED http_${response.status}`)
    process.exit(1)
  }

  const content = extractContent(payload)
  if (!content) {
    console.log("REJECTED no_model_content")
    process.exit(1)
  }

  const parsed = parseModelJson(content)
  if ("error" in parsed) {
    console.log(`REJECTED ${parsed.error}`)
    process.exit(1)
  }

  const verdict = validateSlot(parsed, fixture.topics, fixture.facts)
  if (!verdict.ok) {
    console.log(`REJECTED ${verdict.reason}`)
    console.log(`model topic=${JSON.stringify(parsed.topic)} factIDs=${JSON.stringify(parsed.factIDs)}`)
    process.exit(1)
  }

  console.log("ACCEPTED")
  console.log(`topic=${JSON.stringify(parsed.topic)} factIDs=${JSON.stringify(parsed.factIDs)}`)
  console.log(`render=${renderFromFixture(fixture, parsed.factIDs)}`)
}

main().catch((err: unknown) => {
  console.error(err instanceof Error ? err.message : "Unexpected error")
  process.exit(1)
})