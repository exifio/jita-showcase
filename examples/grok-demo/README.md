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

## Dry-run output (not yet run against Grok — no API key)

A live Grok run has **not** been done yet. Nothing below is a model answer—only the HTTP request the script would send when `LLM_MODEL` is set.

```
{
  "url": "https://api.x.ai/v1/chat/completions",
  "body": {
    "model": "<set LLM_MODEL>",
    "temperature": 0,
    "response_format": {
      "type": "json_object"
    },
    "messages": [
      {
        "role": "system",
        "content": "You choose one topic and up to two fact IDs for a transit assistant.\nReply with JSON only. Keys: topic, factIDs.\ntopic must be exactly one string from the topics list in the user message.\nfactIDs must be an array of 0, 1, or 2 strings; each id must appear in facts.\nDo not invent facts, numbers, routes, or free-text answers.\nExample shape: {\"topic\":\"일반\",\"factIDs\":[\"arrival\",\"transfers\"]}"
      },
      {
        "role": "user",
        "content": "{\"version\":1,\"kind\":\"openQuestion\",\"question\":\"단풍로 정류장에서 12번 말고 환승이 더 적은 길이 있어?\",\"topics\":[\"아이와 함께\",\"짐이 많을 때\",\"천천히 걸을 때\",\"편의점에 들를 때\",\"집에 가는 길\",\"일반\",\"범위 밖\"],\"facts\":[{\"id\":\"arrival\",\"text\":\"별빛시청 방향 도착 예상 · 약 09:12\"},{\"id\":\"transfers\",\"text\":\"환승 1회 · M-3번 → 별빛선 7번\"},{\"id\":\"walk\",\"text\":\"도보 합계 약 11분\"},{\"id\":\"appointment\",\"text\":\"약속까지 여유 약 18분\"},{\"id\":\"nextBus\",\"text\":\"12번 · 단풍로 정류장 · 조회 기준 약 4분 뒤\"}]}"
      }
    ]
  }
}
```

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

## 드라이런 출력 (Grok 실호출 전 — API 키 없음)

아직 Grok에 **실제로 호출하지 않았습니다.** 아래는 모델 답이 아니라, `LLM_MODEL`을 설정했을 때 보낼 요청 본문만 담습니다.

```
{
  "url": "https://api.x.ai/v1/chat/completions",
  "body": {
    "model": "<set LLM_MODEL>",
    "temperature": 0,
    "response_format": {
      "type": "json_object"
    },
    "messages": [
      {
        "role": "system",
        "content": "You choose one topic and up to two fact IDs for a transit assistant.\nReply with JSON only. Keys: topic, factIDs.\ntopic must be exactly one string from the topics list in the user message.\nfactIDs must be an array of 0, 1, or 2 strings; each id must appear in facts.\nDo not invent facts, numbers, routes, or free-text answers.\nExample shape: {\"topic\":\"일반\",\"factIDs\":[\"arrival\",\"transfers\"]}"
      },
      {
        "role": "user",
        "content": "{\"version\":1,\"kind\":\"openQuestion\",\"question\":\"단풍로 정류장에서 12번 말고 환승이 더 적은 길이 있어?\",\"topics\":[\"아이와 함께\",\"짐이 많을 때\",\"천천히 걸을 때\",\"편의점에 들를 때\",\"집에 가는 길\",\"일반\",\"범위 밖\"],\"facts\":[{\"id\":\"arrival\",\"text\":\"별빛시청 방향 도착 예상 · 약 09:12\"},{\"id\":\"transfers\",\"text\":\"환승 1회 · M-3번 → 별빛선 7번\"},{\"id\":\"walk\",\"text\":\"도보 합계 약 11분\"},{\"id\":\"appointment\",\"text\":\"약속까지 여유 약 18분\"},{\"id\":\"nextBus\",\"text\":\"12번 · 단풍로 정류장 · 조회 기준 약 4분 뒤\"}]}"
      }
    ]
  }
}
```