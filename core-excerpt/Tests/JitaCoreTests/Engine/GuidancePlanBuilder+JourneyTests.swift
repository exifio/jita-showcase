import Foundation
import Testing

@testable import JitaCore

@Suite("카드 여정으로 안내 계획 만들기")
struct GuidancePlanBuilderJourneyTests {
  private let now = Date(timeIntervalSince1970: 1_700_000_000)

  @Test("저장 여정의 걷기·탑승 순서와 예정 시각으로 계획을 만든다")
  func rebuildsFromJourney() throws {
    // 실행
    let plan = try #require(
      GuidancePlanBuilder.make(restoring: journey(), network: TestNetwork.make(), now: now))

    // 확인
    let ride = try #require(plan.rides.first)
    #expect(plan.leadingWalk?.durationSeconds == 240)
    #expect(ride.routeName == "35")
    #expect(ride.durationSeconds == 600)
    #expect(ride.expectedBoardAt == now.addingTimeInterval(300))
    #expect(plan.destinationWalk != nil)
    #expect(plan.arrivalAt == now.addingTimeInterval(1_020))
  }

  @Test("첫 탑승 시각이 지난 여정은 계획을 만들지 않는다")
  func rejectsPastJourney() {
    // 실행
    let plan = GuidancePlanBuilder.make(
      restoring: journey(), network: TestNetwork.make(), now: now.addingTimeInterval(300))

    // 확인
    #expect(plan == nil)
  }

  @Test("카카오 카드는 카카오 원본의 출구 안내를 쓴다")
  func providerCardKeepsProviderGuidance() throws {
    // 준비
    let shown = try card(shownRide(route: "35", from: "출발", end: "도착"))

    // 실행
    let plan = try #require(plan(shown, provider: providerRoute()))

    // 확인
    #expect(
      plan.rides.first?.routeName == shown.routeChips.first.map { String($0.title.dropLast()) })
    #expect(plan.rides.first?.boardName == shown.routeChips.first?.boardingStop)
    #expect(plan.leadingWalk?.rawGuidance == "3번 출구로 나와 걷기")
  }

  @Test("허브 카드는 카카오 원본이 달라도 카드의 노선과 정류장을 안내한다")
  func hubCardFollowsCard() throws {
    // 준비
    let shown = try card(shownRide(route: "201", from: "의정부역", end: "도착", kind: .viaHub))

    // 실행
    let plan = try #require(plan(shown, provider: providerRoute()))

    // 확인
    #expect(plan.rides.first?.routeName == "201")
    #expect(plan.rides.first?.boardName == "의정부역")
    #expect(plan.leadingWalk?.rawGuidance == nil)
  }

  @Test("약속 기준으로 고른 카드는 그 길을 안내한다")
  func appointmentCardFollowsCard() throws {
    // 준비: 기준 길은 약속보다 늦고 다른 길은 약속 안에 도착한다
    let appointment = now.addingTimeInterval(1_500)
    let baseline = shownRide(route: "35", from: "출발", end: "도착", arrival: 2_400)
    let faster = shownRide(
      route: "1-7", from: "서울역앞", end: "도착", arrival: 900, kind: .alternative)
    let comparison = try #require(
      JourneyRecommendation.comparison(
        baseline: baseline, catchUp: nil, hub: nil, alternatives: [faster],
        appointmentAt: appointment))
    let shown = try card(comparison.recommendedJourney, appointmentAt: appointment)

    // 실행
    let plan = try #require(plan(shown, provider: providerRoute()))

    // 확인
    #expect(plan.rides.first?.routeName == "1-7")
    #expect(plan.rides.first?.boardName == "서울역앞")
    #expect(shown.segments.first(where: { $0.source != .walk })?.boardingStop == "서울역앞")
  }

  @Test("탑승 노선을 모르면 계획을 만들지 않는다")
  func rejectsRideWithoutRoute() {
    // 준비
    let unknown = shownRide(route: "", from: "출발", end: "도착")

    // 실행
    let plan = GuidancePlanBuilder.make(
      showing: unknown, providerRoute: providerRoute(), network: TestNetwork.make())

    // 확인
    #expect(plan == nil)
  }

  private func card(
    _ journey: Journey, appointmentAt: Date? = nil
  ) throws -> RecommendationCardPresenter.Card {
    let state = RecommendationCardPresenter.state(
      journey: journey, now: now, observedAt: now, appointmentAt: appointmentAt)
    guard case .card(let card) = state else {
      throw CardMissing()
    }
    return card
  }

  private struct CardMissing: Error {}

  private func plan(
    _ card: RecommendationCardPresenter.Card, provider: BaselineRoute
  ) -> GuidancePlan? {
    GuidancePlanBuilder.make(
      showing: card.journey, providerRoute: provider, network: TestNetwork.make())
  }

  private func providerRoute() -> BaselineRoute {
    let walk = Leg(
      kind: .walk, time: 240, distance: 300, startName: "여기", endName: "출발", routes: [],
      guidance: "3번 출구로 나와 걷기")
    let ride = Leg(
      kind: .bus, time: 600, distance: 1_000, startName: "출발", endName: "도착",
      routes: ["35"], guidance: nil)
    return BaselineRoute(
      totalTime: 840, transfers: 0, fare: nil, distance: 1_300, legs: [walk, ride])
  }

  private func shownRide(
    route: String, from: String, end: String, arrival: TimeInterval = 900,
    kind: JourneyKind = .baseline
  ) -> Journey {
    let walk = JourneyLeg(
      kind: .walk, routeName: nil, startName: "여기", endName: from,
      endAt: now.addingTimeInterval(240), walkDurationSeconds: 240)
    let ride = JourneyLeg(
      kind: .bus, routeName: route, startName: from, endName: end,
      endAt: now.addingTimeInterval(arrival), boardingAt: now.addingTimeInterval(300),
      boardingStopID: 1)
    let exit = JourneyLeg(
      kind: .walk, routeName: nil, startName: end, endName: "회사",
      endAt: now.addingTimeInterval(arrival + 60), walkDurationSeconds: 60)
    return Journey(
      kind: kind, arrivalAt: now.addingTimeInterval(arrival + 60), legs: [walk, ride, exit],
      isEstimated: false, minTransferGapSeconds: nil)
  }

  private func journey() -> Journey {
    let access = JourneyLeg(
      kind: .walk, routeName: nil, startName: "여기", endName: "출발",
      endAt: now.addingTimeInterval(240), walkDurationSeconds: 240)
    let ride = JourneyLeg(
      kind: .bus, routeName: "35", startName: "출발", endName: "도착",
      endAt: now.addingTimeInterval(900), boardingAt: now.addingTimeInterval(300))
    let exit = JourneyLeg(
      kind: .walk, routeName: nil, startName: "도착", endName: "회사",
      endAt: now.addingTimeInterval(1_020), walkDurationSeconds: 120)
    return Journey(
      kind: .baseline, arrivalAt: now.addingTimeInterval(1_020), legs: [access, ride, exit],
      isEstimated: false, minTransferGapSeconds: nil)
  }
}
