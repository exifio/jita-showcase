import Foundation

/// 카드 여정에서 열린 질문 도구가 쓸 사실을 만든다. 이미 계산된 값과 번들만 쓴다. (T-0763 제안)
public enum OpenQuestionFacts {
  // swiftlint:disable:next function_parameter_count
  public static func make(
    journey: Journey,
    arrivals: [BusArrival],
    now: Date,
    appointmentAt: Date?,
    alternatives: [Journey],
    network: TransitNetwork,
    bundled: BundledOperatingHours?,
    destinationName: String? = nil
  ) -> (facts: [OpenQuestionFact], tools: [String: [String]]) {
    let choice = JourneyChoice(journey)
    let arrival = "\(KoreaTime.hourMinute(journey.arrivalAt)) 도착 예상"
    let transfer = choice.transferCount == 0 ? "환승 없음" : "환승 \(choice.transferCount)번"
    let walk = choice.totalWalkSeconds.map { "걷기 \(Int(ceil($0 / 60)))분" } ?? "걷기 미확인"
    var facts = [
      OpenQuestionFact(
        id: "journey", text: ConversationAnswerPresenter.journeySummaryText(journey).text),
      OpenQuestionFact(id: "arrival", text: arrival),
      OpenQuestionFact(id: "transfers", text: transfer),
      OpenQuestionFact(id: "walk", text: walk),
    ]
    let destination = destinationName ?? journey.legs.last?.endName
    if let destination, !destination.isEmpty {
      facts.append(OpenQuestionFact(id: "destination", text: destination))
    }
    var tools: [String: [String]] = [
      "journey": ["journey", "arrival", "transfers", "walk"]
    ]

    let ride = journey.legs.first { $0.kind != .walk }
    if let routeName = ride?.routeName, !routeName.isEmpty {
      if let next = nextBusFact(routeName: routeName, arrivals: arrivals, now: now) {
        facts.append(next)
        tools["nextBus"] = ["next"]
      }
    }
    let last = JourneyOperatingHoursPresenter.answerText(
      journey: journey, network: network, bundled: bundled, now: now)
    if let last {
      facts.append(OpenQuestionFact(id: "last", text: last.text, risk: last.risk))
      tools["lastBus"] = ["last"]
    }
    if let alternative = alternativeFact(recommended: journey, candidates: alternatives) {
      facts.append(alternative)
      tools["alternative"] = ["alternative"]
    }
    if let appointmentAt {
      let appointment = appointmentFact(journey: journey, appointmentAt: appointmentAt)
      facts.append(appointment)
      tools["appointment"] = ["appointment"]
    }
    return (facts, tools)
  }

  private static func nextBusFact(
    routeName: String, arrivals: [BusArrival], now: Date
  ) -> OpenQuestionFact? {
    let wanted = normalized(routeName)
    let matching = arrivals.filter { normalized($0.routeName) == wanted }
    let upcoming =
      matching
      .flatMap { arrival in
        [arrival.first, arrival.second].compactMap { $0 }.compactMap { vehicle in
          RecommendationCardPresenter.arrivalTime(vehicle, in: arrival).map {
            (at: $0, receivedAt: arrival.receivedAt)
          }
        }
      }
      .filter { $0.at > ($0.receivedAt ?? now) }
      .min { $0.at < $1.at }
    guard let upcoming else {
      return OpenQuestionFact(
        id: "next", text: "\(wanted)번 도착 정보 없음", risk: .noResult)
    }
    let remaining = max(0, Int(upcoming.at.timeIntervalSince(now) / 60))
    let when = remaining < 1 ? "곧" : "약 \(remaining)분 뒤"
    let stamp = upcoming.receivedAt.map { KoreaTime.hourMinute($0) }
    let basis = stamp.map { " · \($0) 조회 기준" } ?? ""
    return OpenQuestionFact(id: "next", text: "\(wanted)번 \(when) 도착 예상\(basis)")
  }

  private static func alternativeFact(
    recommended: Journey, candidates: [Journey]
  ) -> OpenQuestionFact? {
    guard
      let candidate = candidates.filter({ $0 != recommended })
        .min(by: { $0.arrivalAt < $1.arrivalAt })
    else { return nil }
    let choice = JourneyChoice(candidate)
    let names = candidate.legs.filter { $0.kind != .walk }.compactMap(\.routeName).map {
      $0.hasSuffix("번") || $0.hasSuffix("선") ? $0 : "\($0)번"
    }
    let route = names.isEmpty ? "다른 길" : names.joined(separator: " → ")
    var text = "\(route) \(KoreaTime.hourMinute(candidate.arrivalAt)) 도착 예상"
    if let walk = choice.totalWalkSeconds {
      text += " · 걷기 \(Int(ceil(walk / 60)))분"
    }
    text += choice.transferCount == 0 ? " · 환승 없음" : " · 환승 \(choice.transferCount)번"
    if choice.includesEstimates { text += " · 일부 추정" }
    return OpenQuestionFact(id: "alternative", text: text)
  }

  private static func appointmentFact(journey: Journey, appointmentAt: Date) -> OpenQuestionFact {
    let judgement = ArrivalJudge.judge(
      arrivalAt: journey.arrivalAt, appointmentAt: appointmentAt)
    if judgement.slackMinutes >= 0 {
      return OpenQuestionFact(
        id: "appointment",
        text: "약속까지 \(judgement.slackMinutes)분 여유 (예상)",
        risk: judgement.verdict == .tight ? .appointmentTight : .none)
    }
    return OpenQuestionFact(
      id: "appointment",
      text: "약속보다 \(-judgement.slackMinutes)분 늦음 (예상)",
      risk: .appointmentLate)
  }

  private static func normalized(_ raw: String) -> String {
    var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if name.hasSuffix("번") { name.removeLast() }
    return name
  }
}
