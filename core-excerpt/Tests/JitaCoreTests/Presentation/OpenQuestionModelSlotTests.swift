import Foundation
import Testing

@testable import JitaCore

@Suite("열린 질문 모델 자리")
struct OpenQuestionModelSlotTests {
  private let facts = OpenQuestionEvalFixture.factsAndTools.facts

  @Test("정상 응답은 주제와 사실 ID로 앱 틀 문장을 만든다")
  func validResponseFillsTemplate() async {
    let slot = MockSlot(response: OpenQuestionSlotResponse(topic: "일반", factIDs: ["arrival"]))

    let answer = await OpenQuestionSlotAnswer.answer(
      question: "203-2번 타면 빨라?", facts: facts, slot: slot, scope: .traffic)

    #expect(answer == .answered("이 길 기준이에요 · 08:41 도착 예상"))
  }

  @Test("목록 밖 주제는 템플릿 문장으로 돌아간다")
  func unknownTopicFallsBackToTemplate() async {
    let slot = MockSlot(
      response: OpenQuestionSlotResponse(topic: "없는 주제", factIDs: ["arrival"]))
    let question = "편의점 들렀다 가도 돼?"

    let answer = await OpenQuestionSlotAnswer.answer(
      question: question, facts: facts, slot: slot, scope: .journeyLife)

    #expect(answerText(answer) == OpenQuestionFlow.topicAnswer(question: question, facts: facts))
    #expect(answerText(answer)?.contains("편의점에 들를 때 참고하세요") == true)
  }

  @Test("목록 밖 사실 ID는 템플릿 문장으로 돌아간다")
  func unknownFactFallsBackToTemplate() async {
    let slot = MockSlot(response: OpenQuestionSlotResponse(topic: "일반", factIDs: ["nope"]))

    let answer = await OpenQuestionSlotAnswer.answer(
      question: "203-2번 타면 빨라?", facts: facts, slot: slot, scope: .traffic)

    #expect(answer == .answered("이 길 기준이에요 · 08:41 도착 예상"))
  }

  @Test("사실 ID 3개는 받지 않고 템플릿 문장으로 돌아간다")
  func threeFactIDsFallBackToTemplate() async {
    let slot = MockSlot(
      response: OpenQuestionSlotResponse(topic: "일반", factIDs: ["arrival", "transfers", "walk"]))

    let answer = await OpenQuestionSlotAnswer.answer(
      question: "203-2번 타면 빨라?", facts: facts, slot: slot, scope: .traffic)

    #expect(answer == .answered("이 길 기준이에요 · 08:41 도착 예상"))
  }

  @Test("여정 생활이 아닌 질문의 범위 밖 주제는 짧게 돌려 말한다")
  func outOfScopeTopicDeflects() async {
    let answer = await OpenQuestionSlotAnswer.answer(
      question: "오늘 뉴스 알려 줘", facts: facts, slot: outOfScopeSlot, scope: .unrelated)

    #expect(answer == .answered(OpenQuestionScopeRouter.unrelatedAnswer))
  }

  @Test("편의점 질문에 모델이 범위 밖을 줘도 규칙 분류의 템플릿으로 답한다")
  func ruleClassificationBeatsOutOfScope() async {
    let question = "편의점 들렀다 가도 돼?"

    let answer = await OpenQuestionSlotAnswer.answer(
      question: question, facts: facts, slot: outOfScopeSlot, scope: .journeyLife)

    #expect(answerText(answer) == OpenQuestionFlow.topicAnswer(question: question, facts: facts))
    #expect(answerText(answer)?.contains("편의점에 들를 때 참고하세요") == true)
  }

  private var outOfScopeSlot: MockSlot {
    MockSlot(
      response: OpenQuestionSlotResponse(
        topic: OpenQuestionConnectives.outOfScopeTopic, factIDs: []))
  }

  @Test("모델 실패나 타임아웃은 템플릿 문장으로 돌아간다")
  func failureAndTimeoutFallBackToTemplate() async {
    let failing = MockSlot(response: nil)
    let slow = MockSlot(
      response: OpenQuestionSlotResponse(topic: "일반", factIDs: ["arrival"]), delay: 0.2)
    let question = "편의점 들렀다 가도 돼?"

    let failure = await OpenQuestionSlotAnswer.answer(
      question: question, facts: facts, slot: failing, scope: .journeyLife)
    let timeout = await OpenQuestionSlotAnswer.answer(
      question: question, facts: facts, slot: slow, scope: .journeyLife, timeout: 0.01)

    #expect(answerText(failure)?.contains("편의점에 들를 때 참고하세요") == true)
    #expect(answerText(timeout)?.contains("편의점에 들를 때 참고하세요") == true)
  }

  @Test("관계없는 질문에서 모델이 실패하면 짧게 돌려 말한다")
  func unrelatedFailureDeflects() async {
    let slot = MockSlot(response: nil)

    let answer = await OpenQuestionSlotAnswer.answer(
      question: "오늘 뉴스 알려 줘", facts: facts, slot: slot, scope: .unrelated)

    #expect(answer == .answered(OpenQuestionScopeRouter.unrelatedAnswer))
  }

  @Test("모델 입력은 질문 200자·사실 12개·사실 문장 120자로 자른다")
  func requestIsClamped() {
    let longFacts = (0..<20).map {
      OpenQuestionFact(id: "fact\($0)", text: String(repeating: "가", count: 200))
    }

    let request = OpenQuestionSlotRequest(
      question: String(repeating: "나", count: 250), facts: longFacts)

    #expect(request.question.count == 200)
    #expect(request.facts.count == 12)
    #expect(request.facts.allSatisfy { $0.text.count == 120 })
  }

  private func answerText(_ answer: OpenQuestionAnswer) -> String? {
    if case .answered(let text) = answer { return text }
    return nil
  }
}

private struct MockSlot: OpenQuestionModelSlot {
  let response: OpenQuestionSlotResponse?
  var delay: TimeInterval = 0

  func answer(
    _ request: OpenQuestionSlotRequest
  ) async throws -> OpenQuestionSlotResponse? {
    if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
    return response
  }
}
