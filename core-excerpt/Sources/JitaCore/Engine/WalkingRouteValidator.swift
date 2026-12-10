import Foundation

public enum WalkingRouteValidation: Sendable, Equatable {
  case valid
  case suspect
  case invalid
}

/// 공급자 응답의 수치 이상을 잡는다. 실제 보행 가능성·건물 관통은 판정하지 못한다.
/// 모든 임계값은 승인 전 제안값이다. (설계 4.3)
public struct WalkingRouteValidator: Sendable {
  public init() {}

  public func validate(
    _ route: WalkingRoute,
    origin: MapCoordinate,
    destination: MapCoordinate
  ) -> WalkingRouteValidation {
    diagnose(route, origin: origin, destination: destination).verdict
  }

  /// 판정과 함께 짧은 사유를 돌려준다. 사유에는 거리(m)와 배수만 넣고 좌표는 넣지 않는다. (T-0770 진단)
  public func diagnose(
    _ route: WalkingRoute,
    origin: MapCoordinate,
    destination: MapCoordinate
  ) -> (verdict: WalkingRouteValidation, reason: String) {
    guard Self.isValid(origin), Self.isValid(destination),
      route.distanceMeters.isFinite, route.durationSeconds.isFinite,
      route.distanceMeters >= 0, route.durationSeconds >= 0
    else { return (.invalid, "badNumbers") }

    let straightMeters = TransitNetwork.haversineMeters(
      lat1: origin.latitude, lon1: origin.longitude,
      lat2: destination.latitude, lon2: destination.longitude
    )
    if straightMeters < 1 {
      return route.distanceMeters == 0 && route.durationSeconds == 0 && route.coordinates.isEmpty
        ? (.valid, "samePoint") : (.invalid, "samePointWithRoute")
    }
    guard route.coordinates.count >= 2, route.coordinates.allSatisfy(Self.isValid),
      route.durationSeconds > 0
    else { return (.invalid, "fewPoints") }
    let gaps = endpointGaps(route, origin: origin, destination: destination)
    guard gaps.start <= 30, gaps.end <= 30 else {
      return (.invalid, "endpointGap(start=\(Int(gaps.start))m,end=\(Int(gaps.end))m)")
    }
    guard route.distanceMeters >= straightMeters - max(20, straightMeters * 0.05) else {
      return (.invalid, "shorterThanStraight")
    }

    let geometryDifference = abs(geometryMeters(route.coordinates) - route.distanceMeters)
    if geometryDifference > max(30, route.distanceMeters * 0.2) {
      return (.suspect, "geometryMismatch(\(Int(geometryDifference))m)")
    }
    return distanceVerdict(route, straightMeters: straightMeters)
  }

  private func endpointGaps(
    _ route: WalkingRoute, origin: MapCoordinate, destination: MapCoordinate
  ) -> (start: Double, end: Double) {
    guard let first = route.coordinates.first, let last = route.coordinates.last else {
      return (.infinity, .infinity)
    }
    let startGap = TransitNetwork.haversineMeters(
      lat1: origin.latitude, lon1: origin.longitude, lat2: first.latitude, lon2: first.longitude)
    let endGap = TransitNetwork.haversineMeters(
      lat1: last.latitude, lon1: last.longitude,
      lat2: destination.latitude, lon2: destination.longitude)
    return (startGap, endGap)
  }

  /// 여러 LineString의 경계 정보는 모델에 없어 연속 점 간격으로 끊김을 판정하지 않는다.
  private func geometryMeters(_ coordinates: [MapCoordinate]) -> Double {
    var total = 0.0
    for index in 1..<coordinates.count {
      let previous = coordinates[index - 1]
      let current = coordinates[index]
      total += TransitNetwork.haversineMeters(
        lat1: previous.latitude, lon1: previous.longitude,
        lat2: current.latitude, lon2: current.longitude)
    }
    return total
  }

  private func distanceVerdict(
    _ route: WalkingRoute, straightMeters: Double
  ) -> (verdict: WalkingRouteValidation, reason: String) {
    let ratio = String(format: "%.1f", route.distanceMeters / straightMeters)
    if straightMeters >= 50, route.distanceMeters > straightMeters * 3 {
      return (.suspect, "detour(x\(ratio))")
    }
    if straightMeters < 50 {
      if route.distanceMeters > max(150, straightMeters * 3) {
        return (.invalid, "detourShort(x\(ratio))")
      }
      let speed = route.distanceMeters / route.durationSeconds
      if speed < 0.3 || speed > 2.5 { return (.suspect, "speed") }
    }
    return (.valid, "valid")
  }

  private static func isValid(_ coordinate: MapCoordinate) -> Bool {
    coordinate.latitude.isFinite && coordinate.longitude.isFinite
      && (-90.0...90.0).contains(coordinate.latitude)
      && (-180.0...180.0).contains(coordinate.longitude)
  }
}
