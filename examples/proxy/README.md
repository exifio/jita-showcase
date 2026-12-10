# Proxy example (showcase)

Redacted excerpts from the private Vercel serverless proxy. They show:

1. **Model provider selection** via environment variables.
2. **Request contracts** for `openQuestion`, `routeSummary`, and `tripQuery`.

This folder is documentation-only. It is not wired to a deployment.

## Environment variables

| Name | Purpose |
|------|---------|
| `JITA_PROXY_ENABLED` | Must be `true` to accept traffic |
| `LLM_BASE_URL` | Base URL before `/chat/completions` |
| `LLM_MODEL` | Upstream model name (swap providers here) |
| `LLM_API_KEY` | Bearer token; never log or return to clients |
| `LLM_JSON_MODE` | Request JSON output when supported |
| `LLM_REASONING_EFFORT` | Optional reasoning knob for compatible APIs |
| `RATE_LIMIT_PER_MIN` | Per install ID, sliding minute (default 5) |
| `RATE_LIMIT_PER_DAY` | Per install ID, sliding 24h (default 50) |

## Endpoint

`POST /api/answer` with headers `Content-Type: application/json` and `X-Jita-Install: <uuid>`.

See `contracts.ts` for shapes. Full behavior (caching, prompts, tests) lives in the private repo’s `proxy/` tree.