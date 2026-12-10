import Foundation

public enum GuidancePlanBuilder {
  public static func make(
    route: BaselineRoute,
    network: TransitNetwork,
    journey: Journey? = nil
  ) -> GuidancePlan {
    var overlay = GuidanceJourneyOverlay(journey)
    let matcher = TransitNameMatcher(network: network)
    var segments: [GuidancePlanSegment] = []
    appendLeadingWalk(route: route, overlay: overlay, network: network, into: &segments)
    appendRouteLegs(
      route: route, matcher: matcher, network: network, overlay: &overlay, into: &segments)
    appendTrailingWalk(route: route, overlay: overlay, into: &segments)
    return GuidancePlan(segments: segments, arrivalAt: journey?.arrivalAt)
  }

  public static func exitText(from guidance: String?) -> String? {
    guard let guidance, guidance.contains("출구") else { return nil }
    guard
      let match = guidance.range(
        of: #"[0-9]+번 출구"#, options: .regularExpression)
    else { return nil }
    return String(guidance[match])
  }

  public static func pathIntervalCount(stopNames: [String]) -> Int? {
    guard stopNames.count >= 2 else { return nil }
    return stopNames.count - 1
  }
}

extension GuidancePlanBuilder {
  static func firstRide(in legs: [Leg]) -> Leg? {
    legs.first { $0.kind != .walk }
  }

  static func nextRide(after index: Int, in legs: [Leg]) -> Leg? {
    legs.suffix(from: index + 1).first { $0.kind != .walk }
  }

  static func previousRide(before index: Int, in legs: [Leg]) -> Leg? {
    legs.prefix(index).last { $0.kind != .walk }
  }

  static func walkRole(index: Int, legs: [Leg]) -> GuidanceWalkRole {
    let hasRideBefore = legs.prefix(index).contains { $0.kind != .walk }
    let hasRideAfter = legs.suffix(from: index + 1).contains { $0.kind != .walk }
    if hasRideBefore, hasRideAfter { return .transfer }
    if hasRideBefore { return .toDestination }
    return .toBoard
  }

  static func walkSource(_ leg: JourneyLeg) -> GuidanceWalkSource {
    leg.walkingSource == .straightFallback ? .straightEstimate : .path
  }

  static func stopNames(on leg: Leg) -> [String] {
    if !leg.stopNames.isEmpty { return leg.stopNames }
    return [leg.startName, leg.endName].filter { !$0.isEmpty }
  }

  static func walkSegment(_ build: GuidanceWalkBuild) -> GuidanceWalkSegment {
    GuidanceWalkSegment(
      fromName: build.fromName, toName: build.toName,
      durationSeconds: build.durationSeconds, distanceMeters: build.distanceMeters,
      source: build.source, role: build.role,
      exitText: exitText(from: build.guidance), rawGuidance: build.guidance,
      nextRouteName: build.nextRide?.routes.first, nextRouteKind: build.nextRide?.kind,
      destination: build.destination, previousKind: build.previousRide?.kind)
  }

  static func location(
    stopID: StopID?, network: TransitNetwork, name: String, routeNames: [String]
  ) -> GuidanceLocationCapability {
    if let stopID, let stop = network.stop(id: stopID) {
      return capability(stop: stop, confirmed: true)
    }
    let stops = TransitNameMatcher(network: network).busStops(
      named: name, routeNames: routeNames)
    if stops.count == 1, let stop = stops.first {
      return capability(stop: stop, confirmed: true)
    }
    return GuidanceLocationCapability(stopIDConfirmed: false, coordinateAvailable: false)
  }

  static func capability(stop: Stop, confirmed: Bool) -> GuidanceLocationCapability {
    GuidanceLocationCapability(
      stopIDConfirmed: confirmed, coordinateAvailable: hasStopCoordinate(stop),
      latitude: stop.latitude, longitude: stop.longitude)
  }

  static func capability(station: SubwayStation) -> GuidanceLocationCapability {
    GuidanceLocationCapability(
      stopIDConfirmed: false, coordinateAvailable: hasStationCoordinate(station),
      latitude: station.latitude, longitude: station.longitude)
  }

  static func hasStopCoordinate(_ stop: Stop) -> Bool {
    stop.latitude != 0 || stop.longitude != 0
  }

  static func hasStationCoordinate(_ station: SubwayStation) -> Bool {
    station.latitude != 0 || station.longitude != 0
  }
}

extension GuidancePlanBuilder {
  private static func appendLeadingWalk(
    route: BaselineRoute, overlay: GuidanceJourneyOverlay, network: TransitNetwork,
    into segments: inout [GuidancePlanSegment]
  ) {
    guard let leading = overlay.leadingWalk(routeFirst: route.legs.first) else { return }
    let next = firstRide(in: route.legs)
    segments.append(
      .walk(
        walkSegment(
          GuidanceWalkBuild(
            fromName: leading.startName, toName: leading.endName,
            durationSeconds: Int(leading.walkDurationSeconds ?? 0),
            distanceMeters: 0, source: walkSource(leading), role: .toBoard,
            guidance: nil, nextRide: next, previousRide: nil,
            destination: location(
              stopID: overlay.stopID(forWalkEnd: leading), network: network,
              name: leading.endName, routeNames: next?.routes ?? [])))))
  }

  private static func appendTrailingWalk(
    route: BaselineRoute, overlay: GuidanceJourneyOverlay,
    into segments: inout [GuidancePlanSegment]
  ) {
    guard let trailing = overlay.trailingWalk(routeLast: route.legs.last) else { return }
    segments.append(
      .walk(
        walkSegment(
          GuidanceWalkBuild(
            fromName: trailing.startName, toName: trailing.endName,
            durationSeconds: Int(trailing.walkDurationSeconds ?? 0),
            distanceMeters: 0, source: walkSource(trailing), role: .toDestination,
            guidance: nil, nextRide: nil,
            previousRide: route.legs.last { $0.kind != .walk },
            destination: GuidanceLocationCapability(
              stopIDConfirmed: false, coordinateAvailable: false)))))
  }

  private static func appendRouteLegs(
    route: BaselineRoute, matcher: TransitNameMatcher, network: TransitNetwork,
    overlay: inout GuidanceJourneyOverlay, into segments: inout [GuidancePlanSegment]
  ) {
    for (index, leg) in route.legs.enumerated() {
      switch leg.kind {
      case .walk:
        segments.append(
          routeWalk(leg, index: index, route: route, overlay: &overlay, network: network))
      case .bus, .subway:
        segments.append(
          .ride(rideSegment(leg, matcher: matcher, network: network, overlay: &overlay)))
      }
    }
  }

  private static func routeWalk(
    _ leg: Leg, index: Int, route: BaselineRoute, overlay: inout GuidanceJourneyOverlay,
    network: TransitNetwork
  ) -> GuidancePlanSegment {
    let next = nextRide(after: index, in: route.legs)
    let previous = previousRide(before: index, in: route.legs)
    let journeyWalk = overlay.takeWalk(start: leg.startName, end: leg.endName)
    let role = walkRole(index: index, legs: route.legs)
    // 마지막 도보의 도착지는 정류장 이름으로 추정하지 않는다. 실제 좌표는 앱이 따로 준다. (제안)
    let destination =
      role == .toDestination
      ? GuidanceLocationCapability(stopIDConfirmed: false, coordinateAvailable: false)
      : location(
        stopID: journeyWalk.flatMap { overlay.stopID(forWalkEnd: $0) },
        network: network, name: leg.endName, routeNames: next?.routes ?? [])
    return .walk(
      walkSegment(
        GuidanceWalkBuild(
          fromName: leg.startName, toName: leg.endName,
          durationSeconds: journeyWalk.flatMap(\.walkDurationSeconds).map(Int.init)
            ?? leg.time,
          distanceMeters: leg.distance, source: journeyWalk.map(walkSource) ?? .path,
          role: role,
          guidance: leg.guidance, nextRide: next, previousRide: previous,
          destination: destination)))
  }
}
