import Foundation

extension GuidancePlanBuilder {
  /// 화면의 카드가 보여 주는 여정으로 계획을 만든다. 카카오 원본은 탑승 순서가 같을 때만 써서 출구·정류장 정보를 빌린다.
  /// 탑승 노선이나 타고 내릴 곳 이름이 없으면 만들지 않는다. 다른 경로로 바꾸지 않는다. (R3)
  public static func make(
    showing journey: Journey, providerRoute: BaselineRoute?, network: TransitNetwork
  ) -> GuidancePlan? {
    let rides = journey.legs.filter { $0.kind != .walk }
    guard !rides.isEmpty,
      rides.allSatisfy({
        !routeNames($0).isEmpty && !$0.startName.isEmpty && !$0.endName.isEmpty
      })
    else { return nil }
    if let providerRoute, sameRides(providerRoute, rides) {
      return make(route: providerRoute, network: network, journey: journey)
    }
    return make(route: route(from: journey), network: network, journey: journey)
  }

  /// 앱을 다시 열면 카카오 원본이 없다. 첫 탑승 시각이 지난 여정은 만들지 않는다. (T-0764 A안)
  public static func make(
    restoring journey: Journey, network: TransitNetwork, now: Date
  ) -> GuidancePlan? {
    guard ConversationValidity.state(guiding: false, journey: journey, now: now) == .current
    else { return nil }
    return make(showing: journey, providerRoute: nil, network: network)
  }

  private static func sameRides(_ route: BaselineRoute, _ shown: [JourneyLeg]) -> Bool {
    let provider = route.legs.filter { $0.kind != .walk }
    return provider.count == shown.count
      && zip(provider, shown).allSatisfy { leg, ride in
        leg.kind == ride.kind && leg.startName == ride.startName && leg.endName == ride.endName
          && !Set(leg.routes).isDisjoint(with: routeNames(ride))
      }
  }

  private static func routeNames(_ leg: JourneyLeg) -> [String] {
    leg.routeName?.split(separator: "/").map(String.init) ?? []
  }

  private static func route(from journey: Journey) -> BaselineRoute {
    let legs = journey.legs.map { leg in
      let ride = leg.boardingAt.map { leg.endAt.timeIntervalSince($0) }
      return Leg(
        kind: leg.kind, time: Int(leg.walkDurationSeconds ?? ride ?? 0), distance: 0,
        startName: leg.startName, endName: leg.endName, routes: routeNames(leg), guidance: nil)
    }
    return BaselineRoute(totalTime: 0, transfers: 0, fare: nil, distance: 0, legs: legs)
  }
}
