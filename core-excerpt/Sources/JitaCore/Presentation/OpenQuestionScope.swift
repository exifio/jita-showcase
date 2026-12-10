import Foundation

/// 대화 질문의 네 범위. 위급은 다른 모든 분기보다 먼저 본다. (D-111)
public enum OpenQuestionScope: String, Sendable, Equatable {
  case traffic
  case journeyLife
  case unrelated
  case emergency
}

/// 질문을 4단계 범위와 위급 답으로 가른다. 모델을 부르지 않는 순수 규칙이다.
public enum OpenQuestionScopeRouter {
  public static let emergencyAnswer = "위급하면 바로 112(경찰)나 119(화재·구급)에 전화하세요"
  public static let unrelatedAnswer = "그건 제가 잘 몰라요 · 길 얘기라면 도와드릴게요"

  private static let emergencyWords = [
    "쓰러", "다쳤", "다치", "불이났", "불났", "살려", "위협", "응급",
    "의식이없", "숨을안", "피가", "교통사고", "사고났",
  ]
  private static let emergencyNumbers = ["112", "119"]
  private static let emergencyContactWords = ["전화", "신고", "불러", "연락"]

  public static func routeNames(in journey: Journey) -> [String] {
    journey.legs.compactMap(\.routeName).filter { !$0.isEmpty }
  }

  public static func emergencyAnswer(
    for question: String, routeNames: [String] = []
  ) -> String? {
    isEmergency(question, routeNames: routeNames) ? emergencyAnswer : nil
  }

  public static func isEmergency(_ question: String, routeNames: [String] = []) -> Bool {
    let compact = question.replacingOccurrences(of: " ", with: "")
    if emergencyWords.contains(where: compact.contains) { return true }
    if let number = bareEmergencyNumber(question) {
      return !hasRoute(number, in: routeNames)
    }
    guard emergencyContactWords.contains(where: compact.contains) else { return false }
    return emergencyNumbers.contains { number in
      numberOccurrences(compact, number).contains { !isTransitNumberUse(compact, at: $0) }
    }
  }

  /// 공백과 물음표만 뺀 문장이 `112` 또는 `119`일 때 그 번호.
  private static func bareEmergencyNumber(_ question: String) -> String? {
    let kept = question.unicodeScalars.filter { scalar in
      scalar != "?" && scalar != "？"
        && !CharacterSet.whitespacesAndNewlines.contains(scalar)
    }
    let text = String(String.UnicodeScalarView(kept))
    return emergencyNumbers.contains(text) ? text : nil
  }

  private static func hasRoute(_ number: String, in routeNames: [String]) -> Bool {
    routeNames.contains { name in
      let compact = name.replacingOccurrences(of: " ", with: "")
      return compact == number || compact == "\(number)번"
    }
  }

  private static func numberOccurrences(_ text: String, _ number: String) -> [Range<String.Index>] {
    var ranges: [Range<String.Index>] = []
    var start = text.startIndex
    while let range = text.range(of: number, range: start..<text.endIndex) {
      ranges.append(range)
      start = range.upperBound
    }
    return ranges
  }

  /// 연락 단어가 있을 때 교통으로 남기는 경우. 공백은 이미 빠져 있다.
  private static func isTransitNumberUse(
    _ text: String, at range: Range<String.Index>
  ) -> Bool {
    let suffix = text[range.upperBound...]
    if suffix.hasPrefix("번버스") || suffix.hasPrefix("번마을버스") || suffix.hasPrefix("정류장") {
      return true
    }
    guard suffix.hasPrefix("-"), let digit = suffix.dropFirst().first else { return false }
    return digit.isNumber
  }

  public static func scope(
    question: String, facts: [OpenQuestionFact], rules: RuleBasedConversationInterpreter,
    routeNames: [String] = []
  ) -> OpenQuestionScope {
    if let number = bareEmergencyNumber(question), hasRoute(number, in: routeNames) {
      return .traffic
    }
    if isEmergency(question, routeNames: routeNames) { return .emergency }
    if OpenQuestionConnectives.topic(in: question) != nil { return .journeyLife }
    switch OpenQuestionFlow.expectedPath(question: question, facts: facts, rules: rules) {
    case .fast, .noData:
      return .traffic
    case .intro, .outOfScope, .open:
      return .unrelated
    }
  }
}
