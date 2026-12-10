import Foundation

/// 답을 모델에 맡겨도 되는지 나타내는 엔진 상태. (D-102)
public enum AnswerRisk: String, Sendable, Equatable, Comparable {
  case none
  case appointmentTight
  case appointmentLate
  case noResult
  case lookupFailed
  case lastRunPossiblyEnded
  case lastRunEnded
  case transferLastRunMiss
  case reminderCancelled

  public var blocksModel: Bool { self != .none }

  public static func < (lhs: AnswerRisk, rhs: AnswerRisk) -> Bool {
    lhs.rank < rhs.rank
  }

  private var rank: Int {
    switch self {
    case .none: 0
    case .appointmentTight: 1
    case .appointmentLate: 2
    case .noResult: 3
    case .lookupFailed: 4
    case .lastRunPossiblyEnded: 5
    case .lastRunEnded: 6
    case .transferLastRunMiss: 7
    case .reminderCancelled: 8
    }
  }
}

/// 답 템플릿과 엔진 상태·구조화한 시각·분·기준을 함께 돌려준다.
public struct AnswerText: Sendable, Equatable {
  public let text: String
  public let risk: AnswerRisk
  public let times: [AnswerFacts.TimeFact]
  public let minutes: [AnswerFacts.MinuteFact]
  public let basis: [String]

  public init(
    text: String, risk: AnswerRisk = .none, times: [AnswerFacts.TimeFact] = [],
    minutes: [AnswerFacts.MinuteFact] = [], basis: [String] = []
  ) {
    self.text = text
    self.risk = risk
    self.times = times
    self.minutes = minutes
    self.basis = basis
  }
}

/// 답 문장을 만들 때 쓰는 사실 묶음. 엔진·번들·실시간 결과에서 만든 값만 담는다. (D-102)
public struct AnswerFacts: Sendable, Equatable {
  public enum Label: String, CaseIterable, Sendable, Equatable {
    case scheduled = "예정"
    case estimated = "예상"
    case realtime = "실시간"
    case arrival = "도착"
    case soon = "곧"
  }

  public struct TimeFact: Sendable, Equatable {
    public let text: String
    public let labels: Set<Label>

    public init(text: String, labels: Set<Label>) {
      self.text = text
      self.labels = labels
    }
  }

  public struct MinuteFact: Sendable, Equatable {
    public let value: Int
    public let labels: Set<Label>

    public init(value: Int, labels: Set<Label>) {
      self.value = value
      self.labels = labels
    }
  }

  public let template: String
  public let names: [String]
  public let warnings: [String]
  public let risk: AnswerRisk
  public let times: [TimeFact]
  public let minutes: [MinuteFact]
  public let basis: [String]
  public let labels: Set<Label>

  /// 시각·분·라벨·기준은 만든 곳에서 넘긴다. 이름만 템플릿 밖에서 보탠다.
  public init(
    template: String, names: [String] = [], warnings: [String] = [],
    basis: [String] = [], times: [TimeFact] = [], minutes: [MinuteFact] = [],
    risk: AnswerRisk = .none
  ) {
    self.template = template
    self.names = Self.uniqueNames(names)
    self.warnings = warnings
    self.risk = risk
    self.times = times
    self.minutes = minutes
    self.basis = basis
    self.labels = Set(times.flatMap(\.labels)).union(minutes.flatMap(\.labels))
  }

  /// `AnswerText`의 구조화한 값을 그대로 받는다.
  public init(
    _ answer: AnswerText, names: [String] = [], warnings: [String] = []
  ) {
    self.init(
      template: answer.text, names: names, warnings: warnings, basis: answer.basis,
      times: answer.times, minutes: answer.minutes, risk: answer.risk)
  }

  /// 모델에 주는 사실 설명. 템플릿 밖의 값을 만들지 않게 같은 사실을 글로 나열한다.
  public var modelDescription: String {
    var lines = ["기존 답: \(template)"]
    if !times.isEmpty {
      lines.append(
        "시각: "
          + times.map { "\($0.text)(\($0.labels.map(\.rawValue).sorted().joined(separator: "·")))" }
          .joined(separator: ", "))
    }
    if !minutes.isEmpty {
      lines.append(
        "분: "
          + minutes.map {
            "\($0.value)분(\($0.labels.map(\.rawValue).sorted().joined(separator: "·")))"
          }
          .joined(separator: ", "))
    }
    if !names.isEmpty { lines.append("이름: " + names.joined(separator: ", ")) }
    if !warnings.isEmpty { lines.append("꼭 넣을 경고: " + warnings.joined(separator: " / ")) }
    if !basis.isEmpty { lines.append("기준 표기: " + basis.joined(separator: " / ")) }
    return lines.joined(separator: "\n")
  }

  private static func uniqueNames(_ names: [String]) -> [String] {
    var seen = Set<String>()
    return names.compactMap { raw in
      let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !name.isEmpty, seen.insert(name).inserted else { return nil }
      return name
    }
  }
}

/// 답 문장 생성기. 템플릿은 기존 문구를 그대로 쓰고, 모델은 사실 묶음만 받는다. (D-102)
public protocol AnswerComposer: Sendable {
  func compose(question: String, facts: AnswerFacts) async -> String?
}

public struct TemplateAnswerComposer: AnswerComposer {
  public init() {}

  public func compose(question: String, facts: AnswerFacts) async -> String? {
    facts.template
  }
}

public enum AnswerValidationFailure: String, Sendable, Equatable {
  case empty
  case tooLong
  case time
  case minute
  case name
  case label
  case warning
  case basis
  case number
  case speculation
}

/// 모델 문장이 사실 묶음 밖의 값이나 바뀐 라벨을 쓰면 폐기한다. (D-102)
public enum AnswerValidator {
  public static func validate(
    _ sentence: String, facts: AnswerFacts, maxLength: Int? = 120,
    lexicon: TransitNameLexicon = .bundled
  ) -> AnswerValidationFailure? {
    let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
    if let failure = basicFailure(in: trimmed, maxLength: maxLength) { return failure }
    if let failure = timeFailure(in: trimmed, facts: facts) { return failure }
    if let failure = minuteFailure(in: trimmed, facts: facts) { return failure }
    if trimmed.contains("곧"), !facts.template.contains("곧") { return .minute }
    if let failure = nameFailure(in: trimmed, facts: facts) { return failure }
    if let failure = dictionaryNameFailure(in: trimmed, facts: facts, lexicon: lexicon) {
      return failure
    }
    if let failure = numberFailure(in: trimmed, facts: facts) { return failure }
    if let failure = labelFailure(in: trimmed, facts: facts) { return failure }
    for warning in facts.warnings where !trimmed.contains(warning) { return .warning }
    for basis in facts.basis where !trimmed.contains(basis) { return .basis }
    return nil
  }

  private static func basicFailure(
    in text: String, maxLength: Int?
  ) -> AnswerValidationFailure? {
    guard !text.isEmpty else { return .empty }
    if let maxLength, text.count > maxLength { return .tooLong }
    if ["아마", "보통", "쯤", "것 같", "듯이", "듯해", "모르겠"].contains(where: text.contains) {
      return .speculation
    }
    return nil
  }

  private static func timeFailure(
    in text: String, facts: AnswerFacts
  ) -> AnswerValidationFailure? {
    for range in matches(#"[0-2]?[0-9]:[0-5][0-9]"#, in: text) {
      guard let swiftRange = Range(range, in: text) else { continue }
      let value = String(text[swiftRange])
      let matching = facts.times.filter { $0.text == value }
      guard !matching.isEmpty else { return .time }
      let allowed = matching.reduce(into: Set<AnswerFacts.Label>()) {
        $0.formUnion($1.labels)
      }
      for label in labels(near: range, in: text) where !allowed.contains(label) {
        return .label
      }
    }
    return nil
  }

  private static func minuteFailure(
    in text: String, facts: AnswerFacts
  ) -> AnswerValidationFailure? {
    for range in matches(#"([0-9]+)[[:space:]]*분"#, in: text) {
      guard let swiftRange = Range(range, in: text) else { continue }
      let token = String(text[swiftRange])
      guard let value = Int(token.prefix { $0.isNumber }) else { continue }
      guard let fact = facts.minutes.first(where: { $0.value == value }) else { return .minute }
      for label in labels(near: range, in: text) where !fact.labels.contains(label) {
        return .label
      }
    }
    return nil
  }

  private static func nameFailure(
    in text: String, facts: AnswerFacts
  ) -> AnswerValidationFailure? {
    for name in candidateNames(in: text) where !isKnownName(name, in: facts) {
      return .name
    }
    return nil
  }

  private static func numberFailure(
    in text: String, facts: AnswerFacts
  ) -> AnswerValidationFailure? {
    let allowed = Set(digits(in: facts.template) + facts.names.flatMap(digits))
    for number in digits(in: text) where !allowed.contains(number) {
      return .number
    }
    return nil
  }

  private static func labelFailure(
    in text: String, facts: AnswerFacts
  ) -> AnswerValidationFailure? {
    for label in AnswerFacts.Label.allCases
    where text.contains(label.rawValue) && !facts.labels.contains(label) {
      return .label
    }
    return nil
  }

  private static func labels(near range: NSRange, in text: String) -> Set<AnswerFacts.Label> {
    let textStorage = text as NSString
    let start = max(0, range.location - 14)
    let end = min(textStorage.length, range.location + range.length + 14)
    let window = textStorage.substring(with: NSRange(location: start, length: end - start))
    return Set(AnswerFacts.Label.allCases.filter { window.contains($0.rawValue) })
  }

  private static func dictionaryNameFailure(
    in text: String, facts: AnswerFacts, lexicon: TransitNameLexicon
  ) -> AnswerValidationFailure? {
    let normalizedText = TransitNameLexicon.normalized(text)
    let commonWords: Set<String> = [
      "출발", "도착", "버스", "정류장", "지하철", "막차", "첫차", "환승", "노선", "시간",
    ]
    for name in lexicon.names where name.count >= 3 {
      let key = TransitNameLexicon.normalized(name)
      guard key.count >= 3, !commonWords.contains(key) else { continue }
      guard normalizedText.contains(key) else { continue }
      if isKnownName(name, in: facts) { continue }
      if facts.names.contains(where: { TransitNameLexicon.normalized($0).contains(key) }) {
        continue
      }
      return .name
    }
    return nil
  }

  private static func candidateNames(in text: String) -> [String] {
    let patterns = [
      #"[0-9]+(?:-[0-9]+)?번"#, #"[0-9]+호선"#, #"[A-Za-z][0-9]+번"#,
      #"[가-힣0-9()]+역"#, #"[가-힣0-9()]+(?:정류장|정류소|출구|입구)"#,
    ]
    return patterns.flatMap { matches($0, in: text) }.compactMap { range in
      Range(range, in: text).map { String(text[$0]) }
    }
  }

  private static func isKnownName(_ candidate: String, in facts: AnswerFacts) -> Bool {
    facts.names.contains { name in
      candidate == name
        || (candidate.hasSuffix("번") && candidate.dropLast() == name)
        || (candidate.hasSuffix("역") && candidate.dropLast() == name)
        || (name.hasSuffix("번") && name.dropLast() == candidate)
        || (name.hasSuffix("역") && name.dropLast() == candidate)
    }
  }

  private static func digits(in text: String) -> [String] {
    matches(#"[0-9]+"#, in: text).compactMap { range in
      Range(range, in: text).map { String(text[$0]) }
    }
  }

  private static func matches(_ pattern: String, in text: String) -> [NSRange] {
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
    let range = NSRange(text.startIndex..<text.endIndex, in: text)
    return regex.matches(in: text, range: range).map(\.range)
  }
}
