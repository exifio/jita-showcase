# Architecture

High-level view of Jita as described in the private app documentation. This showcase repo does not contain application source.

## System diagram

```mermaid
flowchart TB
  subgraph Client["iPhone app"]
    UI["SwiftUI · tabs: Chat · Appointments · Profile"]
    VM["Feature models · conversation · guidance"]
  end

  subgraph Core["JitaCore (Swift package)"]
    PRE["Presentation · copy and UI-facing state"]
    ENG["Engine · routes, hub, compare, arrival judge"]
    DS["DataSources · Gyeonggi · Seoul · Kakao clients"]
    MOD["Models"]
    SUP["Support · Clock · HTTP · secrets"]
  end

  subgraph Transit["Transit data providers"]
    GG["Gyeonggi bus API"]
    SB["Seoul bus / subway API"]
    KK["Kakao transit & local search"]
    MK["Apple MapKit tiles"]
  end

  subgraph Proxy["Answer proxy (Vercel, planned)"]
    API["POST /api/answer"]
    ENV["LLM_BASE_URL · LLM_MODEL · LLM_API_KEY"]
    LLM["LLM provider slot"]
  end

  UI --> VM
  VM --> PRE
  VM --> ENG
  PRE --> MOD
  ENG --> MOD
  ENG --> DS
  DS --> SUP
  DS --> GG
  DS --> SB
  DS --> KK
  UI --> MK

  VM -. "optional DEBUG / future release" .-> API
  API --> ENV
  ENV --> LLM
```

Solid arrows are the main data path for routing and UI. The dashed line is the **optional remote LLM slot** (planned; **not wired** in the current app build, including Grok): bounded JSON (`openQuestion`, `routeSummary`, `tripQuery`) in, fact IDs or parsed fields out. The app renders user-visible text from engine facts and templates.

## Module responsibilities

| Layer | Responsibility |
|-------|----------------|
| **App** | Screens, user input, on-device storage, guidance location session, Live Activity |
| **JitaCore · Engine** | Journey search, hub and catch-up logic, recommendation and comparison, appointment verdicts |
| **JitaCore · DataSources** | HTTP to public transit and Kakao APIs; parsing into models |
| **JitaCore · Presentation** | Human-readable times, banners, route summary facts, delay notices, conversation answers |
| **Proxy** | Rate limits, cache, pick LLM from environment, validate model JSON against allow-lists |

## On-device vs server intelligence

| Concern | Where it runs |
|---------|----------------|
| Route and arrival math | JitaCore on device |
| Question intent (supported iOS) | On-device Foundation Models |
| Answer numbers and schedules | Engine only; validators reject free-form model numbers |
| Topic / fact ID choice, route-summary ordering, trip sentence parsing | Optional server LLM via proxy contract (not connected today) |
| Transit API access | **Planned:** credentials behind a server proxy before public release; the app would call the proxy only |

## Request flow (typical trip search)

1. User enters destination (and optional appointment) in Chat.
2. App resolves origin from confirmed location or user-chosen place.
3. JitaCore loads Kakao baseline route(s) and snapshots arrivals within call budgets.
4. Engine builds candidate journeys, compares, selects one recommendation.
5. Presentation builds cards, timelines, and templated chat answers.
6. When a remote slot is added later, a follow-up question could call the proxy; the response would be merged only after validation. That path is not enabled in the current build.

Guidance mode adds a location stream **only while guidance is active** to refine stage prompts and alight alerts; that stream is processed on device.