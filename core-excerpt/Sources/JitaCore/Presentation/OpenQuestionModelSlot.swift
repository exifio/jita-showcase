import Foundation

/// 모델 자리에 넣는 사실. 좌표·주소 원문은 넣지 않는다.
public struct OpenQuestionSlotFact: Sendable, Equatable {
  public let id: String
  public let text: String

  public init(id: String, text: String) {
    self.id = id
    self.text = String(text.prefix(120))
  }
}

/// 모델 자리의 입력. 질문·주제 목록·사실 목록만 담는다. (D-108 제안)
public struct OpenQuestionSlotRequest: Sendable, Equatable {
  public let question: String
  public let topics: [String]
  public let facts: [OpenQuestionSlotFact]

  public init(
    question: String, topics: [String] = OpenQuestionConnectives.topicNames,
    facts: [OpenQuestionFact]
  ) {
    self.question = String(question.prefix(200))
    self.topics = topics
    self.facts = facts.prefix(12).map {
      OpenQuestionSlotFact(id: $0.id, text: $0.text)
    }
  }
}

/// 모델 자리의 출력. 주제 1개와 사실 ID 최대 2개다.
public struct OpenQuestionSlotResponse: Sendable, Equatable {
  public let topic: String
  public let factIDs: [String]

  public init(topic: String, factIDs: [String]) {
    self.topic = topic
    self.factIDs = factIDs
  }
}

/// 기기 안·서버·SLM이 같은 자리에 들어가는 경계. 문장은 앱 틀이 만든다.
public protocol OpenQuestionModelSlot: Sendable {
  func answer(_ request: OpenQuestionSlotRequest) async throws -> OpenQuestionSlotResponse?
}

/// 기존 `OpenQuestionPlanning`(기기 안 Apple 모델)을 모델 자리에 맞춘다.
public struct OpenQuestionPlanningSlot: OpenQuestionModelSlot {
  private let planner: any OpenQuestionPlanning

  public init(planner: any OpenQuestionPlanning) {
    self.planner = planner
  }

  public func answer(
    _ request: OpenQuestionSlotRequest
  ) async throws -> OpenQuestionSlotResponse? {
    let facts = request.facts.map { OpenQuestionFact(id: $0.id, text: $0.text) }
    var tools: [String: [String]] = ["journey": facts.map(\.id)]
    if facts.contains(where: { $0.id == "last" }) { tools["lastBus"] = ["last"] }
    if facts.contains(where: { $0.id == "alternative" }) {
      tools["alternative"] = ["alternative"]
    }
    let toolbox = OpenQuestionToolbox(
      facts: facts, tools: tools, maxTools: 1, seedBaseline: true)
    guard let plan = try await planner.plan(question: request.question, toolbox: toolbox) else {
      return nil
    }
    return OpenQuestionSlotResponse(topic: plan.topic, factIDs: plan.factIDs)
  }
}

/// 모델 응답을 검증하고 앱 틀 문장으로 채운다. 실패하면 템플릿으로 돌아간다.
public enum OpenQuestionSlotAnswer {
  public static func answer(
    question: String, facts: [OpenQuestionFact], slot: any OpenQuestionModelSlot,
    scope: OpenQuestionScope, timeout: TimeInterval = 4
  ) async -> OpenQuestionAnswer {
    let request = OpenQuestionSlotRequest(question: question, facts: facts)
    let response = await withTimeout(timeout) {
      try? await slot.answer(request)
    }
    let deflects = response?.topic == OpenQuestionConnectives.outOfScopeTopic
    // 규칙이 여정 생활로 분류한 질문은 모델의 범위 밖 판단을 쓰지 않고 아래 템플릿으로 답한다.
    if deflects, scope != .journeyLife {
      return .answered(OpenQuestionScopeRouter.unrelatedAnswer)
    }
    if !deflects, let response, valid(response, request: request) {
      if let filled = await filled(response, facts: facts, question: question) {
        return .answered(filled)
      }
    }
    if scope == .unrelated {
      return .answered(OpenQuestionScopeRouter.unrelatedAnswer)
    }
    if let template = OpenQuestionFlow.topicAnswer(question: question, facts: facts) {
      return .answered(template)
    }
    if let arrival = facts.first(where: { $0.id == "arrival" }) {
      return .answered(
        OpenQuestionConnectives.sentence(
          topic: OpenQuestionConnectives.generalTopic, factTexts: [arrival.text]))
    }
    return .fallback(chips: OpenQuestionFlow.fallbackChips(facts))
  }

  private static func valid(
    _ response: OpenQuestionSlotResponse, request: OpenQuestionSlotRequest
  ) -> Bool {
    guard request.topics.contains(response.topic) else { return false }
    guard response.factIDs.count <= 2, Set(response.factIDs).count == response.factIDs.count
    else { return false }
    let available = Set(request.facts.map(\.id))
    return response.factIDs.allSatisfy(available.contains)
  }

  private static func filled(
    _ response: OpenQuestionSlotResponse, facts: [OpenQuestionFact], question: String
  ) async -> String? {
    let toolbox = OpenQuestionToolbox(
      facts: facts, tools: ["journey": facts.map(\.id)], maxTools: 1, seedBaseline: true)
    await toolbox.allow(response.factIDs)
    let plan = OpenQuestionPlan(topic: response.topic, factIDs: response.factIDs)
    guard
      await OpenQuestionPlanValidator.validate(
        plan, toolbox: toolbox, question: question) == nil
    else { return nil }
    return await OpenQuestionPlanValidator.fill(plan, toolbox: toolbox, question: question)
  }

  private static func withTimeout(
    _ seconds: TimeInterval, operation: @escaping @Sendable () async -> OpenQuestionSlotResponse?
  ) async -> OpenQuestionSlotResponse? {
    guard seconds > 0 else { return await operation() }
    return await withTaskGroup(of: OpenQuestionSlotResponse?.self) { group in
      group.addTask { await operation() }
      group.addTask {
        try? await Task.sleep(for: .seconds(seconds))
        return nil
      }
      let first = await group.next() ?? nil
      group.cancelAll()
      return first
    }
  }
}
