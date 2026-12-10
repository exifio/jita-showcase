# Jita (지타)

**English** · [한국어](#지타-jita)

<table>
  <tr>
    <td><img src="docs/screenshots/home-chat.png" width="200" alt="Chat home" /></td>
    <td><img src="docs/screenshots/answer-recommendation.png" width="200" alt="Recommendation" /></td>
    <td><img src="docs/screenshots/appointment-week.png" width="200" alt="Appointments week" /></td>
    <td><img src="docs/screenshots/guidance-live-activity.png" width="200" alt="Live Activity" /></td>
  </tr>
</table>

## One line

Jita is an iPhone transit assistant that helps you choose **what to do next** at the bus stop — for example, whether to wait for the recommended bus or board an earlier one — using real-time arrival data and a single clear recommendation with reasons.

## Problem

Map apps show several routes and leave the tradeoffs to you. When an appointment is tight, comparing wait time, walking, transfers, and arrival margin is tiring. Jita focuses on **one recommendation with reasons**, plus the other buses at your stop, and alternatives when moving first may widen realistic boarding options (a hypothesis under validation, not a proven outcome).

## Core capabilities (device-tested focus)

Based on the current private app build:

- Destination input, transit route calculation, and **one primary recommendation** with alternatives when the engine finds them
- Real-time bus and subway arrival where APIs respond; estimates are labeled separately from live data
- Appointment time judgment (comfortable / tight / difficult) and calendar read (when the user enables it)
- Chat-style UI with quick chips (today’s appointments, home, work, recents)
- Trip guidance after “start guidance”: lock screen **Live Activity** / Dynamic Island updates, boarding and transfer hints, alight-one-stop-before using **on-device location during guidance only**
- On-device conversation: question understanding and templated answers grounded in **engine numbers only** (unsupported devices use rule-based flows)
- Provider baseline route card (e.g. Kakao Map transit) shown **separately** from Jita-calculated suggestions when an experiment branch applies

Items still being validated on real devices include some search flows and core product hypotheses — see **Status**.

## Tech stack

| Area | Choice |
|------|--------|
| Platform | iPhone, **iOS 17+** (app); on-device generative features target **iOS 26+** where available |
| UI | **SwiftUI**, system SF fonts, Dynamic Type |
| Language | **Swift 6**, **XcodeGen** for the Xcode project |
| Core logic | Swift package **`JitaCore`** (engine, APIs, presentation helpers), testable without the app |
| Guidance | Core Location while-in-use during guidance; **Live Activity** for trip status |
| Dependencies | No third-party Swift packages in the core product description |
| Server (planned) | **Vercel** serverless **proxy** for API key protection and **swappable LLM** backends (skeleton in `examples/proxy/`) |

## Architecture (summary)

```
iPhone app (SwiftUI)
    → JitaCore (engine, transit clients, presentation)
    → Public transit APIs (Gyeonggi / Seoul bus & subway, Kakao transit & local search)
    → Optional: answer proxy (Vercel) → LLM provider chosen by environment variables
```

On-device models interpret questions and may phrase answers; **times, routes, and arrivals come from the engine**, with validation that drops hallucinated numbers. See [docs/architecture.md](docs/architecture.md).

## Privacy principles

Privacy principles reflected in the app today:

- **Location** is used to pick origin and nearby stops and for **guidance** (e.g. alight alert). The guidance location stream is compared **on the device**; Jita does not offer automatic location or route sharing to other people.
- **Route and place APIs** receive what those providers require (e.g. origin/destination coordinates for Kakao transit search; stop IDs for public APIs). **Before public release**, transit API access is planned to sit behind a server proxy so the app talks only to that proxy.
- **Apple MapKit** loads map tiles; external walking route providers are **off** in v1 — walking times use on-device straight-line estimates unless the user opts into later Apple walking features.
- Conversations, appointments, and comparison records stay **on device** within documented retention (e.g. chat threads up to seven service days); no login or cloud sync in the current test phase.

## Grok integration plan

**Today:** the current app build does **not** call Grok, the showcase proxy, or any other remote generative API for answers. Question understanding uses **on-device Foundation Models** on supported hardware, with rule-based fallbacks. Numeric answers are composed from engine facts and templates.

A runnable **[`openQuestion` demo](examples/grok-demo/)** calls an OpenAI-compatible endpoint (e.g. Grok) from your terminal; **the iOS app still does not call Grok.**

**Planned uses of a server LLM** (contract sketched in the private proxy; examples in `examples/proxy/`):

| Kind | Role of the model |
|------|-------------------|
| `openQuestion` | Pick one topic and up to two fact IDs from a fixed list — **no new numbers or routes** |
| `routeSummary` | Choose which fact IDs to show first on the recommendation card (e.g. last train, appointment risk, arrival) |
| `tripQuery` | Parse time, arrival vs departure basis, and preferences from natural language — **not** destination names or coordinates |

The proxy selects the upstream model via environment variables (`LLM_BASE_URL`, `LLM_MODEL`, `LLM_API_KEY`). Changing the model does not require an app release.

**If selected for Grok for Builders:** set **Grok as the default** `LLM_MODEL` on the proxy, keep the same contracts and validators, and compare latency, cost, and answer quality against cheaper cloud models and on-device routing. App-side behavior stays fact-grounded; failed validation still falls back to templates.

## Status

- **Solo developer** project; **real iPhone** testing in progress (no external testers or App Store listing yet).
- **Application source** lives in a **private** repository; this repo is the **public showcase** only.
- This showcase repository was created on **2026-12-10**; development history (commits, decisions, tests) lives in the **private app repository**.
- Core product hypotheses are still under validation.

## Screenshots

| File | Content |
|------|---------|
| `docs/screenshots/home-chat.png` | Chat home: greeting; home, work, and recent-search chips; origin and arrival-time chips in the input bar |
| `docs/screenshots/answer-recommendation.png` | One recommendation card, route chips, **Start guidance** |
| `docs/screenshots/appointment-week.png` | Appointments tab, week view |
| `docs/screenshots/guidance-live-activity.png` | Lock screen Live Activity while guiding: walk → wait → board → alight → arrive |

## Code excerpt

A curated, unmodified excerpt of the private `JitaCore` engine (recommendation logic, boarding rules, and the model-slot validators) is in [core-excerpt/](core-excerpt/). It may not build standalone; see its README.

## Contact

- X (DM): [@exifio](https://x.com/exifio)
- GitHub: [@exifio](https://github.com/exifio)

## Further reading in this repo

- [docs/architecture.md](docs/architecture.md) — structure diagram and short module notes  
- [examples/proxy/](examples/proxy/) — redacted proxy env and request contracts  

---

# 지타 (Jita)

**한국어** · [English](#jita-지타)

## 한 문장

지타는 실시간 도착 정보와 **추천 하나·이유**로, 정류장에서 **다음에 무엇을 할지**(예: 추천 버스를 기다릴지, 먼저 오는 버스를 탈지) 고르는 수고를 줄이려는 iPhone 대중교통 비서입니다.

## 해결하려는 문제

지도 앱은 경로를 여러 개 보여 주고 비교를 사용자에게 맡깁니다. 약속이 빠듯할 때 대기·도보·환승·도착 여유를 동시에 보기 어렵습니다. 지타는 **추천 하나와 이유**, 같은 정류장의 다른 버스, 그리고 먼저 이동했을 때 실제로 탈 수 있는 선택이 넓어질 수 있는 대안(검증 중인 가설이며, 효과가 입증됐다는 뜻은 아님)에 초점을 둡니다.

## 핵심 기능 (실기기 중심)

비공개 앱 기준으로 동작·검증 중인 것 위주입니다.

- 목적지 입력, 대중교통 경로 계산, **추천 하나**와 엔진이 찾은 **대안**
- API 응답이 있을 때 버스·지하철 도착 정보; 실시간이 없으면 표시하지 않고, 추정은 **추정**으로 표기
- 약속 시각 판단(갈 수 있음 / 빠듯함 / 어려움), 사용자가 연결한 경우 iPhone 캘린더 읽기
- 채팅형 UI, 오늘 약속·집·회사·최근 목적지 칩
- **안내 시작** 후 잠금 화면 **Live Activity**·승차·환승·하차(1정거장 전) 안내 — **안내 중에만** 기기 위치 사용
- 기기 안 대화: 질문 이해 + **엔진 숫자만** 쓰는 답(미지원 기기는 규칙형)
- 실험 브랜치: 공급자(예: 카카오맵) 기본 경로 카드를 지타 계산 제안과 **섞지 않고** 표시

제품 가설은 **아직 검증 중**입니다. 일부 검색·연결 흐름은 실기기 확인이 남아 있습니다.

## 기술 스택

| 영역 | 내용 |
|------|------|
| 플랫폼 | iPhone, **iOS 17+**; 생성형 질문 이해는 **iOS 26+** 기기 안 모델(지원 시) |
| UI | **SwiftUI**, SF, Dynamic Type |
| 언어 | **Swift 6**, **XcodeGen** |
| 코어 | **`JitaCore`** 패키지(엔진·API·표시용 계산), 앱 없이 테스트 |
| 안내 | 안내 중 When In Use 위치, **Live Activity** |
| 의존성 | 코어 제품 설명상 외부 Swift 패키지 없음 |
| 서버(예정) | **Vercel** 서버리스 **프록시**(키 보호·**LLM 교체**), 예시는 `examples/proxy/` |

## 구조 요약

```
iPhone 앱 (SwiftUI)
    → JitaCore (엔진, 교통 API, Presentation)
    → 공공·카카오 교통 API
    → (선택) 답변 프록시 → 환경변수로 고른 LLM
```

숫자·노선·시각은 엔진 결과에서만 나오게 하고, 검증에 실패하면 템플릿으로 돌아갑니다. [docs/architecture.md](docs/architecture.md)를 보세요.

## 개인정보 원칙

앱에 반영 중인 개인정보 원칙:

- **위치**는 출발·근처 정류장·**안내**(하차 판단 등)에 쓰이며, 안내용 위치 스트림은 **기기 안**에서 비교합니다. 상대방에게 위치·경로·도착을 **자동 공유하지 않습니다**.
- 경로·장소 API에는 각 공급자가 요구하는 값(예: 카카오 대중교통의 출발·도착 좌표, 공공 API의 정류장 ID)이 전달됩니다. **공개 출시 전**에는 교통 API 키를 서버 프록시 뒤로 옮기는 것이 계획입니다.
- **MapKit** 지도 타일; v1 외부 도보 API는 **끔** — 도보는 기기 안 추정 위주.
- 대화·약속·기록은 **기기 저장**(대화는 서비스일 기준 보관 등); 현재 테스트 단계에 로그인·서버 동기화 없음.

## Grok 연동 계획

**현재:** 지금 빌드는 Grok, 이 저장소의 프록시 예시, 그 밖의 원격 생성 API를 **실제로 호출하지 않습니다**. 질문 이해는 지원 기기의 **Foundation Models**, 미지원은 규칙형입니다. 답 숫자는 엔진·템플릿입니다.

터미널에서 돌리는 **[`openQuestion` 데모](examples/grok-demo/)** 로 OpenAI 호환 API(예: Grok)를 시험할 수 있습니다. **iOS 앱은 여전히 Grok을 호출하지 않습니다.**

**프록시에서 쓰려는 LLM 역할** (`examples/proxy/`에 계약 예시):

| kind | 모델이 하는 일 |
|------|----------------|
| `openQuestion` | 정해진 주제·사실 ID 중 고르기(숫자·경로 창작 없음) |
| `routeSummary` | 카드 맨 앞에 쓸 사실 ID 고르기(막차·약속·도착 등) |
| `tripQuery` | 말로 검색 — 시각·도착/출발 기준·선호만 정리, **목적지·좌표 없음** |

모델 공급자는 서버 환경변수(`LLM_BASE_URL`, `LLM_MODEL`, `LLM_API_KEY`)로 바꿉니다.

**Grok for Builders 선정 시:** 프록시 기본 `LLM_MODEL`을 **Grok**으로 두고, 같은 계약·검증을 유지한 채 저렴한 클라우드 모델·기기 안 처리와 **비교**할 계획입니다. 검증 실패 시 템플릿 폴백은 그대로입니다.

## 상태

- **개인 개발** 중, **iPhone 실기기** 테스트 중.
- **앱 소스**는 **비공개** 저장소, 이 저장소는 **공개 소개용**만 담습니다.
- 이 소개 저장소는 **2026-12-10**에 만들었고, 개발 이력(커밋·결정·테스트)은 **비공개 앱 저장소**에 있습니다.
- 제품 가설은 아직 검증 중입니다.

## 스크린샷

| 파일 | 내용 |
|------|------|
| `docs/screenshots/home-chat.png` | 채팅 홈: 인사, 입력창의 집·회사·최근 검색 칩, 출발지·도착 시각 칩 |
| `docs/screenshots/answer-recommendation.png` | 추천 카드 하나, 노선 칩, **안내 시작** 버튼 |
| `docs/screenshots/appointment-week.png` | 약속 탭 주 보기 |
| `docs/screenshots/guidance-live-activity.png` | 안내 중 잠금 화면 Live Activity(걷기 → 대기 → 탑승 → 하차 → 도착) |

## 코드 발췌

비공개 `JitaCore` 엔진의 일부(추천 로직, 탑승 규칙, 모델 자리 검증)를 수정 없이 고른 발췌가 [core-excerpt/](core-excerpt/)에 있습니다. 단독 빌드는 안 될 수 있으니 그 README를 보세요.

## 문의

- X DM: [@exifio](https://x.com/exifio)
- GitHub: [@exifio](https://github.com/exifio)

## 이 저장소 문서

- [docs/architecture.md](docs/architecture.md)  
- [examples/proxy/](examples/proxy/)  