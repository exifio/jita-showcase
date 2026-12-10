# Grok `openQuestion` demo

**English** · [한국어](#한국어)

## What this shows

A **standalone terminal script** that exercises the same **`openQuestion` contract** as [`examples/proxy/contracts.ts`](../proxy/contracts.ts) and the validator in [`core-excerpt/`](../../core-excerpt/): the model may only return a **topic** and up to **two fact IDs** from a fixed list. The script does **not** show model prose to the user—it prints the **fixture template** filled with the chosen fact texts.

The **iOS app does not call Grok** yet; this demo is for reviewers and local testing only.

## How to run

From the repository root, in **your own terminal** (do not commit secrets):

```sh
export LLM_API_KEY='your-key-here'
export LLM_MODEL='your-grok-model-id'
# optional; defaults to https://api.x.ai/v1
export LLM_BASE_URL='https://api.x.ai/v1'

npx tsx examples/grok-demo/run.ts
```

Inspect the request without calling the network:

```sh
npx tsx examples/grok-demo/run.ts --dry-run
```

Requires **Node 18+** (global `fetch`). No `npm install`; `npx tsx` fetches the runner when needed.

## Sample output

(to be filled from a real run)

---

# 한국어

## 무엇을 보여 주나

**터미널에서만** 돌아가는 스크립트로, [`examples/proxy/contracts.ts`](../proxy/contracts.ts)와 [`core-excerpt/`](../../core-excerpt/) 검증기와 같은 **`openQuestion` 계약**을 시험합니다. 모델은 정해진 **주제**와 **사실 ID(최대 2개)** 만 돌려줄 수 있고, 화면에 쓸 문장은 **픽스처 템플릿**과 사실 문장으로만 만듭니다.

**iOS 앱은 아직 Grok을 호출하지 않습니다.** 심사·로컬 확인용입니다.

## 실행 방법

저장소 루트에서 **본인 터미널**에 (키는 커밋하지 마세요):

```sh
export LLM_API_KEY='여기에-키'
export LLM_MODEL='사용하는-grok-모델-id'
# 선택. 기본 https://api.x.ai/v1
export LLM_BASE_URL='https://api.x.ai/v1'

npx tsx examples/grok-demo/run.ts
```

네트워크 없이 요청 본문만 보려면:

```sh
npx tsx examples/grok-demo/run.ts --dry-run
```

**Node 18+** 필요. 의존성 설치 없이 `npx tsx`로 실행합니다.

## 샘플 출력

(실제 실행 결과로 채울 예정)