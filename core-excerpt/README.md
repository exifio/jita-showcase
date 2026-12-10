# JitaCore code excerpt

**English** · [한국어](#jitacore-코드-발췌)

This folder is a **selected subset of `JitaCore`**, the Swift package that holds the engine of the private Jita iOS app. The files were copied **unmodified** from branch `test` of the private app repository at commit `d6cdfe1`. Test fixtures that reference the author's own neighborhood were left out on purpose, so a few source files below have no test file here.

- **It may not build standalone.** The files depend on other `JitaCore` types (models, journey types, and so on) that are not included. Read it, don't expect `swift build` to pass.
- **The full app repository is private.** This showcase repo only holds documentation, screenshots, and this excerpt.
- **Grok is not wired in yet.** Nothing here calls Grok or any remote model. The model-facing files show the *boundary* where a model (on-device now, a server LLM later) plugs in, and the validators that make it safe.

## What to look at

The central idea: **times, routes, and arrivals come from the engine; a model may only choose among facts the engine already computed, and anything it adds is thrown away.**

### Model boundary and validation

| File | What it does |
|------|--------------|
| `Sources/JitaCore/Presentation/OpenQuestionModelSlot.swift` | The "model slot": a protocol where an on-device model, a server LLM, or a small model can all plug in. The model gets a question, a fixed topic list, and fact IDs; it may return one topic and up to two fact IDs. The sentence is built by the app's template. Invalid output or a timeout falls back to a template answer. |
| `Sources/JitaCore/Presentation/AnswerComposition.swift` | Answer composition from structured facts, plus `AnswerValidator`, which discards a model sentence if it uses times, minutes, numbers, names, or labels that are not in the fact set. |
| `Sources/JitaCore/Presentation/OpenQuestionFacts.swift` | Builds the fact list for open questions from values the engine already computed (no new lookups). |
| `Sources/JitaCore/Presentation/OpenQuestionScope.swift` | Rule-only router that sorts a question into scopes and answers emergencies first. It never calls a model. |

### Recommendation and boarding logic

| File | What it does |
|------|--------------|
| `Sources/JitaCore/Engine/JourneyComparator.swift` | Chooses the recommended journey among the baseline, alternatives, and catch-up candidates, with margin-based rules and a recommendation reason. |
| `Sources/JitaCore/Presentation/CatchableBus.swift` | "Buses you can catch": real-time arrivals that still work after walking time plus one minute, at most three, with a "hurry" flag. Real-time is never mixed with scheduled or estimated values. |
| `Sources/JitaCore/Presentation/BoardingStageGate.swift` | Announces boarding stages once per session (two stops away, one stop away, now), and only says "board now" when within about 100 m of the stop. |
| `Sources/JitaCore/Engine/WalkingRouteValidator.swift` | Numeric sanity checks on a walking route returned by a provider (bad numbers, gaps at the endpoints, a route shorter than the straight line). Returns a short reason without coordinates. |

### Guidance plan and script

| File | What it does |
|------|--------------|
| `Sources/JitaCore/Engine/GuidancePlanBuilder.swift` | Builds a guidance plan (walk, ride, and walk segments) from a baseline route and the transit network, optionally enriched by the displayed journey. |
| `Sources/JitaCore/Engine/GuidancePlanBuilder+Journey.swift` | Builds the plan from the journey the card actually shows; refuses to build one rather than switching to a different route. |
| `Sources/JitaCore/Presentation/GuidanceScript.swift` | Types for the guidance chat script: events, reply options, map pins, and context. The message text lives in other files not included here. |

### Tests (Swift Testing)

| File | Covers |
|------|--------|
| `Tests/JitaCoreTests/Presentation/CatchableBusTests.swift` | Catchable-bus rules, the three-bus limit, the walk plus one minute skip |
| `Tests/JitaCoreTests/Engine/JourneyComparatorTests.swift` | Recommendation choice, margins, and tie rules |
| `Tests/JitaCoreTests/Engine/WalkingRouteValidatorTests.swift` | Walking route validation |
| `Tests/JitaCoreTests/Engine/GuidancePlanBuilder+JourneyTests.swift` | Plan building from the displayed journey |
| `Tests/JitaCoreTests/Presentation/OpenQuestionModelSlotTests.swift` | Model slot validation, timeout, and fallback to template |
| `Tests/JitaCoreTests/Presentation/OpenQuestionFactsTests.swift` | Fact building for open questions |
| `Tests/JitaCoreTests/Presentation/OpenQuestionScopeTests.swift` | Scope routing and emergency answers |
| `Tests/JitaCoreTests/Presentation/AnswerCompositionTests.swift` | Fact-grounded composition and rejection of invented values |
| `Tests/JitaCoreTests/Presentation/BoardingStageGateTests.swift` | Boarding stage announcements and the 100 m rule |

Comments in the code are mostly in Korean and sometimes cite internal decision or task IDs (for example `D-099`, `T-0770`) from the private repo's docs. Those documents are not published.

---

# JitaCore 코드 발췌

**한국어** · [English](#jitacore-code-excerpt)

이 폴더는 비공개 Jita iOS 앱의 엔진을 담은 Swift 패키지 **`JitaCore`에서 고른 일부**입니다. 비공개 앱 저장소의 `test` 브랜치 커밋 `d6cdfe1`에서 **수정 없이** 복사했습니다. 작성자 동네가 드러나는 테스트 자료는 일부러 뺐기 때문에, 아래 일부 소스 파일에는 짝이 되는 테스트 파일이 없습니다.

- **단독으로 빌드되지 않을 수 있습니다.** 여기에 없는 `JitaCore`의 다른 타입(모델, 여정 타입 등)에 기대고 있습니다. `swift build` 통과가 아니라 읽어 보는 용도입니다.
- **전체 앱 저장소는 비공개**입니다. 이 공개 저장소에는 문서, 스크린샷, 이 발췌만 있습니다.
- **Grok은 아직 연결하지 않았습니다.** 여기 있는 어떤 코드도 Grok이나 원격 모델을 호출하지 않습니다. 모델 관련 파일은 모델(지금은 기기 안, 나중에 서버 LLM)이 꽂히는 **경계**와 그 안전장치(검증)를 보여 줍니다.

## 볼 만한 곳

핵심 생각: **시각·노선·도착은 엔진에서만 나오고, 모델은 엔진이 이미 계산한 사실 중에서 고르기만 할 수 있으며, 그 밖의 값은 버립니다.**

### 모델 경계와 검증

| 파일 | 하는 일 |
|------|---------|
| `Sources/JitaCore/Presentation/OpenQuestionModelSlot.swift` | "모델 자리": 기기 안 모델, 서버 LLM, 작은 모델이 모두 꽂힐 수 있는 프로토콜. 모델은 질문, 고정된 주제 목록, 사실 ID를 받아 주제 1개와 사실 ID 최대 2개만 돌려줍니다. 문장은 앱 템플릿이 만들고, 잘못된 출력이나 시간 초과는 템플릿 답으로 돌아갑니다. |
| `Sources/JitaCore/Presentation/AnswerComposition.swift` | 구조화한 사실로 답을 만들고, `AnswerValidator`가 사실 묶음에 없는 시각·분·숫자·이름·라벨을 쓴 모델 문장을 폐기합니다. |
| `Sources/JitaCore/Presentation/OpenQuestionFacts.swift` | 이미 계산된 엔진 값만으로 열린 질문용 사실 목록을 만듭니다(새로 조회하지 않음). |
| `Sources/JitaCore/Presentation/OpenQuestionScope.swift` | 질문을 범위로 가르고 위급 상황을 먼저 답하는 규칙형 라우터. 모델을 부르지 않습니다. |

### 추천·탑승 로직

| 파일 | 하는 일 |
|------|---------|
| `Sources/JitaCore/Engine/JourneyComparator.swift` | 기존 추천, 대안, 따라잡기 후보 중 여유 기준 규칙으로 추천을 정하고 이유를 붙입니다. |
| `Sources/JitaCore/Presentation/CatchableBus.swift` | "탈 수 있는 버스": 걷는 시간 + 1분 뒤에도 맞는 실시간 도착을 최대 3개, "서두르면" 표시와 함께. 실시간은 예정·예상과 섞지 않습니다. |
| `Sources/JitaCore/Presentation/BoardingStageGate.swift` | 탑승 단계(2정거장 전, 1정거장 전, 지금)를 세션당 한 번씩 알리고, 정류장 약 100m 안일 때만 "지금 타세요"라고 합니다. |
| `Sources/JitaCore/Engine/WalkingRouteValidator.swift` | 공급자가 준 도보 경로의 수치 점검(잘못된 숫자, 양 끝점 어긋남, 직선보다 짧은 경로). 좌표 없이 짧은 사유만 돌려줍니다. |

### 안내 계획·스크립트

| 파일 | 하는 일 |
|------|---------|
| `Sources/JitaCore/Engine/GuidancePlanBuilder.swift` | 기본 경로와 노선망으로 안내 계획(걷기·탑승·걷기 구간)을 만들고, 표시 중인 여정으로 보강할 수 있습니다. |
| `Sources/JitaCore/Engine/GuidancePlanBuilder+Journey.swift` | 카드가 실제로 보여 주는 여정으로 계획을 만들고, 다른 경로로 바꾸느니 만들지 않습니다. |
| `Sources/JitaCore/Presentation/GuidanceScript.swift` | 안내 대화 스크립트의 타입(사건, 답 선택지, 지도 핀, 맥락). 문구 본문은 여기 포함하지 않은 다른 파일에 있습니다. |

### 테스트 (Swift Testing)

위 영문 표와 같은 순서로 `CatchableBusTests`, `JourneyComparatorTests`, `WalkingRouteValidatorTests`, `GuidancePlanBuilder+JourneyTests`, `OpenQuestionModelSlotTests`, `OpenQuestionFactsTests`, `OpenQuestionScopeTests`, `AnswerCompositionTests`, `BoardingStageGateTests`가 `Tests/JitaCoreTests/` 아래에 있습니다.

코드 주석은 대부분 한국어이며, 비공개 저장소 문서의 결정·작업 번호(예: `D-099`, `T-0770`)가 가끔 적혀 있습니다. 그 문서는 공개하지 않습니다.
