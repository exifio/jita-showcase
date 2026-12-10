import Foundation

/// 추천한 이유. 추천 이유 문구를 고른다. (docs/DECISIONS.md D-031)
public enum RecommendationReason: Sendable, Equatable {
  /// 도착이 더 이른 길이다. 약속시각이 없을 때도 이렇다
  case fastest
  /// 더 빠른 길이 있지만, 위험 표시가 없고 안전선 안인 이 길을 골랐다
  case calmerWithinMargin
  /// 다른 길은 모두 안전선 밖이다
  case onlyWithinMargin
  /// 안전선 안인 길이 없어 가장 빠른 길을 골랐다
  case noneWithinMargin
  case earliestArrival
  case comfortable
  case tight(comfortableArrivalAt: Date)
}

public struct JourneyComparison: Sendable, Equatable {
  public let baseline: Journey
  /// 허브 경유(B). 만들 수 없으면 `nil`
  public let viaHub: Journey?
  /// 따라잡기(B). 만들 수 없으면 `nil` (D-046)
  public let catchUp: Journey?
  /// 카카오가 준 다른 경로. 없으면 빈 배열 (docs/DECISIONS.md D-033)
  public let alternatives: [Journey]
  public let recommendedJourney: Journey
  /// 추천한 길을 뺀 나머지 후보. 후보 순서(기존 추천, 다른 길, B)를 따른다
  public let others: [Journey]
  /// 추천한 길이 기존 추천보다 빠른 분(내림). 기존 추천이 추천이거나 더 빠르지 않으면 0
  public let minutesSaved: Int
  public let reason: RecommendationReason
  /// 기존 추천이 확인된 후보였는지. false면 후보 중 첫 확인된 길을 기준으로 비교했다.
  public let hasOriginalBaseline: Bool
  /// 추천은 아니지만 도착이 5분 안으로 늦은 갈아타는 길 한 줄. 없으면 `nil`. (제안)
  public var transferAlternativeText: String?

  public var recommended: JourneyKind { recommendedJourney.kind }

  /// 모든 후보 중 가장 이른 예상 도착시각. 기록 모드의 도착 판단은 이 값으로 한다. (docs/ARCHITECTURE.md 5.4)
  public var earliestArrivalAt: Date {
    ([baseline, recommendedJourney] + [catchUp, viaHub].compactMap { $0 } + alternatives)
      .map(\.arrivalAt).min() ?? baseline.arrivalAt
  }
}

/// 기존 추천(A), 카카오가 준 다른 길, 허브 경유(B) 중 추천을 정한다. (docs/ARCHITECTURE.md 5.4)
public struct JourneyComparator: Sendable {
  /// 이만큼 확실히 빠르고 걷기가 적으면 환승이 있어도 그 길을 먼저 고른다. 처음 값이다. (D-113)
  public static let clearFasterMarginSeconds: TimeInterval = 180
  /// 환승이 이 횟수만큼 더 있어도 도착이 같거나 빠르고 총 걷기가 `walkSavingMarginSeconds` 이상 짧으면 그 길을 먼저 고른다. 처음 값이다. (제안)
  public static let walkSavingExtraTransfers = 1
  /// 환승이 늘어도 총 걷기가 이만큼 줄면 그 길을 먼저 고른다. 처음 값이다. (제안)
  public static let walkSavingMarginSeconds: TimeInterval = 180
  /// 추천에 오르지 못한 갈아타는 길도 도착 차이가 이 값 안이면 대안 한 줄로 알린다. 처음 값이다. (제안)
  public static let transferAlternativeMaxSeconds: TimeInterval = 300
  /// 도착 차이가 이 값 이하면 "비슷하게 걸려요"로 쓴다. (제안)
  public static let transferAlternativeSimilarSeconds: TimeInterval = 60

  public init() {}

  /// 후보 순서는 기존 추천, 다른 길, B다. `observedAt`이 있으면 도보·환승과 약속 여유로 고른다 (D-059).
  /// 없으면 약속시각이 없을 때 먼저 나온 후보를 두고 뒤 후보가 1분 이상 일찍 도착할 때만 바꾼다.
  /// 약속시각이 있으면 안전선 안이고 위험 표시가 없는 길, 안전선 안인 길, 모든 길 순서로 묶음을 정하고,
  /// 그 묶음에서 같은 규칙으로 고른다. (docs/DECISIONS.md D-031, D-033)
  /// `walkSavingCandidates`는 확인되지 않았지만 걷기 절감 비교가 가능한 길이다. 일반 추천 순서는 바꾸지 않는다.
  public func compare(
    baseline: Journey, viaHub: Journey?, catchUp: Journey? = nil,
    alternatives: [Journey] = [], appointmentAt: Date? = nil, observedAt: Date? = nil,
    hasOriginalBaseline: Bool = true, walkSavingCandidates: [Journey] = []
  ) -> JourneyComparison {
    let normal =
      [baseline] + alternatives + (catchUp.map { [$0] } ?? []) + (viaHub.map { [$0] } ?? [])
    let extra = walkSavingCandidates.filter { !normal.contains($0) }
    let candidates = normal + extra
    var index = fastestIndex(in: Array(normal.indices), of: candidates)
    var reason = RecommendationReason.fastest
    let choice = observedAt.flatMap {
      JourneyPreference.choose(normal, at: $0, appointmentAt: appointmentAt)
    }
    if let choice {
      index = normal.firstIndex(of: choice.journey) ?? index
      reason = choice.reason
    } else if let appointmentAt, normal.count > 1 {
      (index, reason) = choose(normal, appointmentAt: appointmentAt)
    }
    if let better = clearlyFasterAndLessWalking(normal, than: index) {
      index = better
      reason = .fastest
    }
    if let better = walkSavingIndex(candidates, than: index) {
      index = better
      reason = .comfortable
    }
    let saved = Int(baseline.arrivalAt.timeIntervalSince(candidates[index].arrivalAt) / 60)
    let others =
      index < normal.count
      ? normal.enumerated().filter { $0.offset != index }.map(\.element)
      : normal
    let recommended = candidates[index]
    return JourneyComparison(
      baseline: baseline, viaHub: viaHub, catchUp: catchUp, alternatives: alternatives,
      recommendedJourney: recommended,
      others: others,
      minutesSaved: hasOriginalBaseline && index != 0 ? max(0, saved) : 0, reason: reason,
      hasOriginalBaseline: hasOriginalBaseline,
      transferAlternativeText: transferAlternativeText(in: candidates, recommended: recommended))
  }

  private func choose(
    _ candidates: [Journey], appointmentAt: Date
  ) -> (Int, RecommendationReason) {
    let all = Array(candidates.indices)
    let safe = all.filter { isWithinMargin(candidates[$0], appointmentAt) }
    let calm = safe.filter { isCalm(candidates[$0]) }
    let index = fastestIndex(in: [calm, safe, all].first { !$0.isEmpty } ?? all, of: candidates)

    let others = all.filter { $0 != index }
    let skippedFasterRiskyJourney =
      isCalm(candidates[index])
      && others.contains {
        safe.contains($0) && !isCalm(candidates[$0])
          && isFasterByAMinute(candidates[$0], than: candidates[index])
      }
    let reason: RecommendationReason
    if safe.isEmpty {
      reason = .noneWithinMargin
    } else if others.allSatisfy({ !safe.contains($0) }) {
      reason = .onlyWithinMargin
    } else if skippedFasterRiskyJourney {
      reason = .calmerWithinMargin
    } else {
      reason = .fastest
    }
    return (index, reason)
  }

  /// 묶음에서 먼저 나온 후보를 두고 뒤 후보가 1분 이상 빠를 때만 바꾼다
  private func fastestIndex(in pool: [Int], of candidates: [Journey]) -> Int {
    pool.dropFirst().reduce(pool.first ?? 0) { best, next in
      isFasterByAMinute(candidates[next], than: candidates[best]) ? next : best
    }
  }

  private func isFasterByAMinute(_ journey: Journey, than other: Journey) -> Bool {
    Int(other.arrivalAt.timeIntervalSince(journey.arrivalAt) / 60) >= 1
  }

  /// 예상 여유가 안전선(5분) 이상인가
  private func isWithinMargin(_ journey: Journey, _ appointmentAt: Date) -> Bool {
    ArrivalJudge.judge(arrivalAt: journey.arrivalAt, appointmentAt: appointmentAt).verdict
      == .onTime
  }

  private func isCalm(_ journey: Journey) -> Bool {
    RiskFlag.flags(for: journey, realtimeReceived: true).isEmpty
  }

  /// 환승이 `walkSavingExtraTransfers`만큼 더 있어도 도착이 같거나 빠르고
  /// 총 걷기가 `walkSavingMarginSeconds` 이상 짧은 길을 고른다. (제안)
  private func walkSavingIndex(_ candidates: [Journey], than index: Int) -> Int? {
    let reference = candidates[index]
    let referenceChoice = JourneyChoice(reference)
    guard let referenceWalk = referenceChoice.totalWalkSeconds else { return nil }
    var best: Int?
    for candidateIndex in candidates.indices where candidateIndex != index {
      let candidate = candidates[candidateIndex]
      let choice = JourneyChoice(candidate)
      guard JourneyUsability.isWalkSavingEligible(candidate),
        RiskFlag.grade(for: candidate) <= RiskFlag.grade(for: reference),
        let walk = choice.totalWalkSeconds,
        candidate.arrivalAt <= reference.arrivalAt,
        walk <= referenceWalk - Self.walkSavingMarginSeconds,
        choice.transferCount <= referenceChoice.transferCount + Self.walkSavingExtraTransfers
      else { continue }
      if let current = best {
        let currentChoice = JourneyChoice(candidates[current])
        let currentWalk = currentChoice.totalWalkSeconds ?? .greatestFiniteMagnitude
        let isShorterWalk = walk < currentWalk
        let isSameWalkEarlier =
          walk == currentWalk && candidate.arrivalAt < candidates[current].arrivalAt
        if isShorterWalk || isSameWalkEarlier {
          best = candidateIndex
        }
      } else {
        best = candidateIndex
      }
    }
    return best
  }

  /// 확실히 확인된 후보 중, 지금 고른 길보다 기준 이상 빠르고 걷기가 적은 길.
  /// "환승 없음"보다 도착·걷기 이득이 큰 경우에만 바꾼다. (D-113)
  private func clearlyFasterAndLessWalking(_ candidates: [Journey], than index: Int) -> Int? {
    let reference = candidates[index]
    let referenceWalk = JourneyChoice(reference).totalWalkSeconds ?? .greatestFiniteMagnitude
    return candidates.indices
      .filter { candidate in
        candidate != index && JourneyUsability.isConfirmed(candidates[candidate])
          && RiskFlag.grade(for: candidates[candidate]) <= RiskFlag.grade(for: reference)
          && candidates[candidate].arrivalAt.timeIntervalSince(reference.arrivalAt)
            <= -Self.clearFasterMarginSeconds
          && (JourneyChoice(candidates[candidate]).totalWalkSeconds ?? .greatestFiniteMagnitude)
            < referenceWalk
      }
      .min { candidates[$0].arrivalAt < candidates[$1].arrivalAt }
  }

  /// 추천에 오르지 못한 갈아타는 길 중 같은 출발 정류장에서 타고 도착이 5분 안으로 늦은 길.
  /// 새 조회 없이 이미 받은 후보만 본다. 3분 추천 규칙은 바꾸지 않는다. (제안)
  private func transferAlternativeText(in candidates: [Journey], recommended: Journey) -> String? {
    guard let base = firstRide(recommended), base.kind == .bus else { return nil }
    let eligible = candidates.filter { candidate in
      guard candidate != recommended,
        let first = firstRide(candidate), first.kind == .bus,
        candidate.legs.filter({ $0.kind != .walk }).count > 1,
        sameBoardingStop(base, first)
      else { return false }
      let gap = candidate.arrivalAt.timeIntervalSince(recommended.arrivalAt)
      return gap >= 0 && gap <= Self.transferAlternativeMaxSeconds
    }
    guard let candidate = eligible.min(by: { $0.arrivalAt < $1.arrivalAt }),
      let first = firstRide(candidate)
    else { return nil }
    let names = routeNames(first.routeName)
    guard !names.isEmpty else { return nil }
    let gap = candidate.arrivalAt.timeIntervalSince(recommended.arrivalAt)
    let detail =
      gap <= Self.transferAlternativeSimilarSeconds
      ? "비슷하게 걸려요"
      : "약 \(max(1, Int((gap / 60).rounded())))분 더 걸려요"
    return "\(names.joined(separator: "·"))번 타고 갈아타도 돼요 · \(detail)"
  }

  private func firstRide(_ journey: Journey) -> JourneyLeg? {
    journey.legs.first { $0.kind != .walk }
  }

  private func sameBoardingStop(_ lhs: JourneyLeg, _ rhs: JourneyLeg) -> Bool {
    if let left = lhs.boardingStopID, let right = rhs.boardingStopID { return left == right }
    let left = lhs.startName.trimmingCharacters(in: .whitespacesAndNewlines)
    let right = rhs.startName.trimmingCharacters(in: .whitespacesAndNewlines)
    return !left.isEmpty && left == right
  }

  private func routeNames(_ raw: String?) -> [String] {
    (raw ?? "").split(separator: "/").compactMap { part in
      var name = String(part).trimmingCharacters(in: .whitespacesAndNewlines)
      if name.hasSuffix("번") { name = String(name.dropLast()) }
      return name.isEmpty ? nil : name
    }
  }
}
