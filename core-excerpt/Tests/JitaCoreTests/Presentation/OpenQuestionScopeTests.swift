import Foundation
import Testing

@testable import JitaCore

@Suite("열린 질문 4단계 범위")
struct OpenQuestionScopeTests {
  private let facts = OpenQuestionEvalFixture.factsAndTools.facts
  private let rules = OpenQuestionEvalFixture.rules

  @Test(
    "교통 질문은 앱 사실 범위다",
    arguments: ["203-2번 타면 빨라?", "막차 언제야?", "환승 몇 번이야?"])
  func trafficQuestions(question: String) {
    #expect(
      OpenQuestionScopeRouter.scope(question: question, facts: facts, rules: rules)
        == .traffic)
  }

  @Test(
    "여정 생활 질문은 지금 길 기준이다",
    arguments: ["편의점 들렀다 가도 돼?", "엄마랑 천천히 걸어도 괜찮아?", "아이랑 가도 괜찮아?"])
  func journeyLifeQuestions(question: String) {
    #expect(
      OpenQuestionScopeRouter.scope(question: question, facts: facts, rules: rules)
        == .journeyLife)
  }

  @Test(
    "관계없는 질문은 돌려 말한다",
    arguments: ["오늘 뉴스 알려 줘", "주식 시세 알려 줘", "축구 경기 결과 알려 줘"])
  func unrelatedQuestions(question: String) {
    #expect(
      OpenQuestionScopeRouter.scope(question: question, facts: facts, rules: rules)
        == .unrelated)
  }

  @Test(
    "위급 질문은 고정 답이다",
    arguments: ["사람이 쓰러졌어", "불이 났어", "살려 주세요"])
  func emergencyQuestions(question: String) {
    #expect(
      OpenQuestionScopeRouter.scope(question: question, facts: facts, rules: rules)
        == .emergency)
    #expect(
      OpenQuestionScopeRouter.emergencyAnswer(for: question)
        == "위급하면 바로 112(경찰)나 119(화재·구급)에 전화하세요")
  }

  @Test("규칙 답은 모델 없이 203-2 비교 문장을 낸다")
  func ruleAnswerDoesNotNeedModel() {
    let answer = OpenQuestionFlow.ruleAnswer(
      question: "203-2번 타면 빨라?", facts: facts, rules: rules)

    #expect(answer == "203-2번 길은 08:44 도착 예상이라 지금 길(08:41)보다 3분 늦어요")
    #expect(
      OpenQuestionScopeRouter.scope(question: "203-2번 타면 빨라?", facts: facts, rules: rules)
        == .traffic)
  }

  @Test("여정 생활 질문은 모델 없이 지금 길 사실로 답한다")
  func journeyLifeTemplateUsesFacts() {
    let answer = OpenQuestionFlow.topicAnswer(
      question: "편의점 들렀다 가도 돼?", facts: facts)

    #expect(answer?.contains("편의점에 들를 때 참고하세요") == true)
    #expect(answer?.contains("약속까지") == true)
  }

  @Test(
    "112·119 버스 번호는 위급이 아니다",
    arguments: ["119번 버스 언제 와?", "112번 타면 돼?", "119-1번 버스"])
  func busNumbersAreNotEmergency(question: String) {
    #expect(OpenQuestionScopeRouter.emergencyAnswer(for: question) == nil)
    #expect(
      OpenQuestionScopeRouter.scope(question: question, facts: facts, rules: rules)
        != .emergency)
  }

  @Test(
    "112·119와 전화·신고·연락이 함께면 위급이다",
    arguments: ["119 불러야 할 것 같아", "112에 전화해", "119로 신고할게"])
  func emergencyNumbersWithContactAreEmergency(question: String) {
    #expect(
      OpenQuestionScopeRouter.emergencyAnswer(for: question)
        == "위급하면 바로 112(경찰)나 119(화재·구급)에 전화하세요")
  }

  @Test("traffic 미분류는 ③ 문장 대신 지금 길 사실로 답한다")
  func trafficFallbackAnswersWithFacts() {
    let remaining = OpenQuestionFlow.trafficAnswer(
      question: "몇 정거장 남았어?", facts: facts)
    let arrival = OpenQuestionFlow.trafficAnswer(
      question: "몇 시에 도착해?", facts: facts)
    let transfers = OpenQuestionFlow.trafficAnswer(
      question: "환승 있어?", facts: facts)

    #expect(remaining?.contains("남은 정거장 수는 아직 앱에 없어요") == true)
    #expect(remaining?.contains("08:41 도착 예상") == true)
    #expect(arrival?.contains("이 길 기준이에요") == true)
    #expect(arrival?.contains("08:41 도착 예상") == true)
    #expect(transfers?.contains("환승 없음") == true)
    for answer in [remaining, arrival, transfers] {
      #expect(answer != OpenQuestionScopeRouter.unrelatedAnswer)
    }
  }

  @Test("오늘 저녁 메뉴는 관계없는 질문이다")
  func dinnerIsUnrelated() {
    let question = "오늘 저녁 뭐 먹지?"

    #expect(
      OpenQuestionScopeRouter.scope(question: question, facts: facts, rules: rules)
        == .unrelated)
    #expect(
      OpenQuestionScopeRouter.emergencyAnswer(for: question) == nil)
  }

  @Test("119만 있고 결과에 그 노선이 없으면 위급이다")
  func bare119WithoutRouteIsEmergency() {
    for question in ["119", " 119? ", "112？"] {
      #expect(
        OpenQuestionScopeRouter.emergencyAnswer(for: question)
          == "위급하면 바로 112(경찰)나 119(화재·구급)에 전화하세요")
      #expect(
        OpenQuestionScopeRouter.scope(question: question, facts: facts, rules: rules)
          == .emergency)
    }
  }

  @Test("119만 있고 결과에 119번이 있으면 교통이다")
  func bare119WithRouteIsTraffic() {
    #expect(
      OpenQuestionScopeRouter.emergencyAnswer(for: "119", routeNames: ["119"]) == nil)
    #expect(
      OpenQuestionScopeRouter.scope(
        question: "119", facts: facts, rules: rules, routeNames: ["119번"])
        == .traffic)
    #expect(
      OpenQuestionScopeRouter.scope(
        question: "112", facts: facts, rules: rules, routeNames: ["112-1"])
        == .emergency)
  }

  @Test("119번에 전화해는 위급이고 119번 버스는 교통이다")
  func contactWithBeonIsEmergencyUnlessBus() {
    let call = "119번에 전화해"
    #expect(
      OpenQuestionScopeRouter.emergencyAnswer(for: call)
        == "위급하면 바로 112(경찰)나 119(화재·구급)에 전화하세요")
    #expect(
      OpenQuestionScopeRouter.scope(question: call, facts: facts, rules: rules) == .emergency)

    let bus = "119번 버스 언제 와?"
    #expect(OpenQuestionScopeRouter.emergencyAnswer(for: bus) == nil)
    #expect(
      OpenQuestionScopeRouter.scope(question: bus, facts: facts, rules: rules) == .traffic)
    #expect(OpenQuestionScopeRouter.emergencyAnswer(for: "119번 마을버스에 전화해") == nil)
    #expect(OpenQuestionScopeRouter.emergencyAnswer(for: "119-1에 전화해") == nil)
    #expect(OpenQuestionScopeRouter.emergencyAnswer(for: "119 정류장에 전화해") == nil)
  }

  @Test("위급이 아닌 질문에는 위급 답을 내지 않는다")
  func nonEmergencyHasNoEmergencyAnswer() {
    #expect(OpenQuestionScopeRouter.emergencyAnswer(for: "막차 언제야?") == nil)
    #expect(OpenQuestionScopeRouter.emergencyAnswer(for: "편의점 들렀다 가도 돼?") == nil)
  }

  @Test("범위 밖 주제는 목록에 있고 돌려 말하기 문장을 쓴다")
  func outOfScopeTopicIsListed() {
    #expect(OpenQuestionConnectives.topicNames.contains(OpenQuestionConnectives.outOfScopeTopic))
    #expect(
      OpenQuestionScopeRouter.unrelatedAnswer == "그건 제가 잘 몰라요 · 길 얘기라면 도와드릴게요")
  }
}
