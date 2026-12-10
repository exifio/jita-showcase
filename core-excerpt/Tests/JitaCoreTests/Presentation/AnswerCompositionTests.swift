import Foundation
import Testing

@testable import JitaCore

@Suite("답 문장 조립과 검증")
struct AnswerCompositionTests {
  @Test("구조화한 시각·분·라벨·기준을 그대로 사실로 쓴다")
  func usesStructuredFacts() {
    // 실행
    let facts = AnswerFacts(
      template: "의정부역 막차 00:12 예정 (이 역 기준) · 2분 뒤 도착",
      names: ["7호선", "의정부"],
      basis: ["이 역 기준"],
      times: [time("00:12", [.scheduled])],
      minutes: [minute(2, [.arrival])])

    // 확인
    #expect(facts.times.first?.text == "00:12")
    #expect(facts.times.first?.labels == [.scheduled])
    #expect(facts.minutes.first?.value == 2)
    #expect(facts.basis == ["이 역 기준"])
    #expect(facts.names == ["7호선", "의정부"])
  }

  @Test("사실에 있는 문장은 모델 문장을 쓴다")
  func acceptsValidModelSentence() async {
    // 준비
    let facts = arrivalFacts()
    let composer = FixedComposer(reply: "08:41 도착 예상이에요. 35번으로 가면 돼요.")

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: composer)

    // 확인
    #expect(answer == "08:41 도착 예상이에요. 35번으로 가면 돼요.")
  }

  @Test(
    "사실에 없는 값·라벨·경고·기준은 템플릿으로 돌린다",
    arguments: [
      ("08:50 도착 예상이에요", "없는 시각"),
      ("99번으로 가면 08:41 도착 예상이에요", "없는 노선"),
      ("강남역에서 08:41 도착 예상이에요", "없는 역"),
      ("08:41 실시간 도착이에요", "예상인데 실시간"),
      ("08:41 도착 예상이에요. 3명이에요", "없는 숫자"),
      ("아마 08:41 도착 예상이에요", "추측 표현"),
    ])
  func rejectsInvalidSentence(sentence: String, reason: String) async {
    // 준비
    let facts = arrivalFacts()
    let composer = FixedComposer(reply: sentence)

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: composer)

    // 확인
    #expect(answer == facts.template, "\(reason) 문장을 그대로 쓰면 안 된다")
  }

  @Test("N분 숫자가 틀리면 템플릿으로 돌린다")
  func rejectsWrongMinutes() async {
    // 준비
    let facts = AnswerFacts(
      template: "35번은 약 3분 뒤 도착 예상이에요", names: ["35"],
      minutes: [minute(3, [.estimated, .arrival])])
    let composer = FixedComposer(reply: "35번은 약 7분 뒤 도착 예상이에요")

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "35번 언제 와?", facts: facts, composer: composer)

    // 확인
    #expect(answer == facts.template)
  }

  @Test("같은 시각이라도 붙은 라벨이 다르면 템플릿으로 돌린다")
  func rejectsSwappedLabel() async {
    // 준비
    let facts = AnswerFacts(
      template: "08:41 예정이고 08:45 예상이에요", names: ["35"],
      times: [time("08:41", [.scheduled]), time("08:45", [.estimated])])
    let composer = FixedComposer(reply: "08:41 예상이고 08:45 예상이에요")

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: composer)

    // 확인
    #expect(answer == facts.template)
  }

  @Test("같은 시각에 예정·예상이 함께 있으면 그 라벨만 허용한다")
  func allowsBothLabelsForSameTime() {
    // 준비
    let facts = AnswerFacts(
      template: "08:41 예정 또는 예상이에요",
      times: [time("08:41", [.scheduled]), time("08:41", [.estimated])])

    // 실행
    let allowed = AnswerValidator.validate("08:41 예상이에요", facts: facts)
    let rejected = AnswerValidator.validate("08:41 실시간이에요", facts: facts)

    // 확인
    #expect(allowed == nil)
    #expect(rejected == .label)
  }

  @Test("필수 경고나 기준 표기가 빠지면 템플릿으로 돌린다")
  func requiresWarningsAndBasis() async {
    // 준비
    let warningFacts = AnswerFacts(
      template: "08:41 도착 예상이라 09:00까지 빠듯해요",
      names: ["35"], warnings: ["빠듯해요"],
      times: [time("08:41", [.estimated]), time("09:00", [])])
    let missingWarning = FixedComposer(reply: "08:41 도착 예상이에요")
    let basisFacts = AnswerFacts(
      template: "막차 23:30 예정 (기점 출발 기준)",
      basis: ["기점 출발 기준"], times: [time("23:30", [.scheduled])])
    let missingBasis = FixedComposer(reply: "막차 23:30 예정이에요")

    // 실행
    let warningAnswer = await AnswerPipeline.answer(
      question: "9시까지 갈 수 있어?", facts: warningFacts, composer: missingWarning)
    let basisAnswer = await AnswerPipeline.answer(
      question: "막차 언제야", facts: basisFacts, composer: missingBasis)

    // 확인
    #expect(warningAnswer == warningFacts.template)
    #expect(basisAnswer == basisFacts.template)
  }

  @Test("빈 문장·길이 초과·모델 에러·시간 초과는 템플릿으로 돌린다")
  func fallbacks() async {
    // 준비
    let facts = arrivalFacts()
    let empty = FixedComposer(reply: "   ")
    let long = FixedComposer(reply: String(repeating: "가", count: 80))
    let error = FixedComposer(reply: nil)
    let slow = SlowComposer(delayMilliseconds: 100, reply: "08:41 도착 예상이에요")

    // 실행
    let emptyAnswer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: empty)
    let longAnswer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: long,
      limits: AnswerValidationLimits(maxLength: 20))
    let errorAnswer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: error)
    let timeoutAnswer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: slow,
      limits: AnswerValidationLimits(timeout: 0.01))

    // 확인
    #expect(emptyAnswer == facts.template)
    #expect(longAnswer == facts.template)
    #expect(errorAnswer == facts.template)
    #expect(timeoutAnswer == facts.template)
  }

  @Test("위험 상태는 문구에 위험 키워드가 없어도 모델을 부르지 않는다")
  func riskStateWithoutKeywordSkipsModel() async {
    // 준비
    let facts = AnswerFacts(template: "잠시 뒤 알려 드릴게요", risk: .lastRunEnded)
    let probe = CallProbe()
    let composer = ProbeComposer(probe: probe, reply: "잠시 뒤 알려 드릴게요")

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "막차 언제야", facts: facts, composer: composer)

    // 확인
    #expect(answer == facts.template)
    #expect(await probe.calls() == 0)
  }

  @Test("위험이 아닌 답은 문구에 없어요가 있어도 모델을 부른다")
  func ordinaryAnswerWithNoResultWordUsesModel() async {
    // 준비
    let facts = AnswerFacts(
      template: "지금 추천이 가장 덜 걷는 길이에요. 다른 길은 없어요.",
      names: ["35"],
      times: [time("08:41", [.estimated, .arrival])])
    let probe = CallProbe()
    let composer = ProbeComposer(probe: probe, reply: facts.template)

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "덜 걷는 길 있어?", facts: facts, composer: composer)

    // 확인
    #expect(answer == facts.template)
    #expect(await probe.calls() == 1)
  }

  @Test(
    "위험 답은 모델을 부르지 않고 템플릿만 쓴다",
    arguments: [
      "35번 시간표 막차(22:30)는 지났지만 지금 실시간 도착 정보가 있어요 · 3분 뒤 도착",
      "이수역 7호선 막차 00:44 예정 · 도착 00:50 예상 — 환승 막차를 놓칠 수 있어요",
      "알림이 취소됐어요",
      "지금 막차 시간을 확인하지 못했어요.",
    ])
  func riskUsesTemplateOnly(template: String) async {
    // 준비
    let facts = AnswerFacts(template: template, risk: .lastRunEnded)
    let probe = CallProbe()
    let composer = ProbeComposer(probe: probe, reply: "다른 문장")

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "막차 언제야", facts: facts, composer: composer)

    // 확인
    #expect(answer == facts.template)
    #expect(await probe.calls() == 0)
  }

  @Test("번들에 있는 접미사 없는 정류장 이름을 지어내면 실패한다")
  func rejectsInventedStopName() {
    // 준비
    let lexicon = nameLexicon()
    let facts = arrivalFacts()

    // 실행
    let failure = AnswerValidator.validate(
      "대원여객에서 08:41 도착 예상이에요", facts: facts, lexicon: lexicon)

    // 확인
    #expect(failure == .name)
  }

  @Test("사실에 있는 정류장 이름은 통과한다")
  func acceptsKnownStopName() {
    // 준비
    let lexicon = nameLexicon()
    let facts = AnswerFacts(
      template: "08:41 도착 예상이에요", names: ["35", "대원여객"],
      times: [time("08:41", [.estimated, .arrival])])

    // 실행
    let failure = AnswerValidator.validate(
      "대원여객에서 08:41 도착 예상이에요", facts: facts, lexicon: lexicon)

    // 확인
    #expect(failure == nil)
  }

  @Test("1~2글자 이름과 일반어는 사전 검사에서 오탐하지 않는다")
  func ignoresShortNamesAndCommonWords() {
    // 준비
    let lexicon = nameLexicon()
    let facts = arrivalFacts()

    // 실행
    let short = AnswerValidator.validate(
      "08:41 도착 예상이에요. 이수", facts: facts, lexicon: lexicon)
    let common = AnswerValidator.validate(
      "08:41 도착 예상이에요. 버스", facts: facts, lexicon: lexicon)

    // 확인
    #expect(short == nil)
    #expect(common == nil)
  }

  @Test("이름 사전은 번들 이름을 담고 생성 시간·메모리를 남긴다")
  func lexiconMetadata() {
    // 실행
    let lexicon = nameLexicon()

    // 확인
    #expect(lexicon.names.contains("대원여객"))
    #expect(lexicon.names.contains("35"))
    #expect(lexicon.generationMilliseconds >= 0)
    #expect(lexicon.memoryEstimateBytes > 0)
  }

  @Test("제한값 기본은 2.0초·120자다")
  func defaultLimits() {
    let limits = AnswerValidationLimits()
    #expect(limits.timeout == 2.0)
    #expect(limits.maxLength == 120)
  }

  @Test("모델을 쓸 수 없는 기기는 템플릿을 그대로 쓴다")
  func unsupportedModelUsesTemplate() async {
    // 준비
    let facts = arrivalFacts()

    // 실행
    let answer = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: nil)

    // 확인
    #expect(answer == facts.template)
  }

  @Test("답 문장을 만들어도 검색·도착·막차 호출은 늘지 않는다")
  func composingDoesNotCallAPI() async {
    // 준비
    let clock = FixedClock("2026-12-07T09:00:00+09:00")
    let counter = APICallCounter(clock: clock, storageURL: nil)
    let http = FakeHTTPClient(data: Data())
    let facts = arrivalFacts()
    let composer = FixedComposer(reply: "08:41 도착 예상이에요")

    // 실행
    _ = await AnswerPipeline.answer(
      question: "언제 도착해?", facts: facts, composer: composer)

    // 확인
    #expect(await http.requests.isEmpty)
    #expect(await counter.todayCounts().isEmpty)
  }

  private func arrivalFacts() -> AnswerFacts {
    AnswerFacts(
      template: "08:41 도착 예상이에요", names: ["35", "이수"],
      times: [time("08:41", [.estimated, .arrival])])
  }

  private func time(
    _ text: String, _ labels: Set<AnswerFacts.Label>
  ) -> AnswerFacts.TimeFact {
    AnswerFacts.TimeFact(text: text, labels: labels)
  }

  private func minute(_ value: Int, _ labels: Set<AnswerFacts.Label>) -> AnswerFacts.MinuteFact {
    AnswerFacts.MinuteFact(value: value, labels: labels)
  }

  private func nameLexicon() -> TransitNameLexicon {
    let route = BusRouteInfo(
      id: 35, name: "35", regionName: "의정부", routeType: "일반형시내버스", stops: [])
    let network = TransitNetwork(
      data: TransitNetworkData(
        generatedAt: "2026-12-07", scope: "시험",
        busStops: [
          Stop(
            id: 1, name: "대원여객", mobileNumber: "", regionName: "의정부",
            latitude: 0, longitude: 0),
          Stop(
            id: 2, name: "이수", mobileNumber: "", regionName: "서울", latitude: 0, longitude: 0),
          Stop(
            id: 3, name: "버스", mobileNumber: "", regionName: "서울", latitude: 0, longitude: 0),
        ],
        busRoutes: [route], subwayLines: []))
    return TransitNameLexicon(network: network, bundled: nil)
  }
}

private struct FixedComposer: AnswerComposer {
  let reply: String?

  func compose(question: String, facts: AnswerFacts) async -> String? { reply }
}

private struct SlowComposer: AnswerComposer {
  let delayMilliseconds: Int
  let reply: String?

  func compose(question: String, facts: AnswerFacts) async -> String? {
    try? await Task.sleep(for: .milliseconds(delayMilliseconds))
    return reply
  }
}

private actor CallProbe {
  private var count = 0

  func record() { count += 1 }
  func calls() -> Int { count }
}

private struct ProbeComposer: AnswerComposer {
  let probe: CallProbe
  let reply: String?

  func compose(question: String, facts: AnswerFacts) async -> String? {
    await probe.record()
    return reply
  }
}
