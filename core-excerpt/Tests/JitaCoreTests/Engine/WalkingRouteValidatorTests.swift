import Foundation
import Testing

@testable import JitaCore

@Suite("도보 응답 검증")
struct WalkingRouteValidatorTests {
  private let origin = MapCoordinate(latitude: 37.0, longitude: 127.0)
  private let destination = MapCoordinate(latitude: 37.001, longitude: 127.001)

  private var straightMeters: Double {
    TransitNetwork.haversineMeters(
      lat1: origin.latitude, lon1: origin.longitude,
      lat2: destination.latitude, lon2: destination.longitude
    )
  }

  private func route(
    coordinates: [MapCoordinate], distance: Double, seconds: Double
  ) -> WalkingRoute {
    WalkingRoute(
      coordinates: coordinates, distanceMeters: distance, durationSeconds: seconds,
      source: .apple, quality: .routed)
  }

  @Test("끝점이 맞고 거리·도형이 비슷하면 유효하다")
  func acceptsReasonableRoute() {
    let value = route(
      coordinates: [origin, destination], distance: straightMeters * 1.1,
      seconds: straightMeters * 1.1 / 1.2)
    #expect(
      WalkingRouteValidator().validate(value, origin: origin, destination: destination) == .valid)
  }

  @Test("직선보다 50m 넘게 짧으면 무효다")
  func rejectsTooShortDistance() {
    let value = route(
      coordinates: [origin, destination], distance: straightMeters - 50, seconds: 100)
    #expect(
      WalkingRouteValidator().validate(value, origin: origin, destination: destination) == .invalid)
  }

  @Test("끝점이 30m 넘게 어긋나면 무효다")
  func rejectsFarEndpoint() {
    let far = MapCoordinate(latitude: origin.latitude + 0.001, longitude: origin.longitude)
    let value = route(coordinates: [far, destination], distance: straightMeters, seconds: 120)
    #expect(
      WalkingRouteValidator().validate(value, origin: origin, destination: destination) == .invalid)
  }

  @Test("거리와 도형이 20% 넘게 다르면 의심이다")
  func suspectsGeometryMismatch() {
    let value = route(
      coordinates: [origin, destination], distance: straightMeters * 1.6,
      seconds: straightMeters * 1.6 / 1.2)
    #expect(
      WalkingRouteValidator().validate(value, origin: origin, destination: destination) == .suspect)
  }

  @Test("같은 좌표의 0m·0초는 유효하다")
  func acceptsSamePoint() {
    let value = WalkingRoute(
      coordinates: [], distanceMeters: 0, durationSeconds: 0, source: .straightFallback,
      quality: .straightEstimate)
    #expect(WalkingRouteValidator().validate(value, origin: origin, destination: origin) == .valid)
  }

  @Test("진단 사유에는 끝점 간격(m)만 넣고 좌표는 넣지 않는다")
  func diagnoseEndpointGapWithoutCoordinates() {
    // 준비: 출발 끝점이 약 111m 어긋난 경로
    let far = MapCoordinate(latitude: origin.latitude + 0.001, longitude: origin.longitude)
    let value = route(
      coordinates: [far, destination], distance: straightMeters * 1.2, seconds: 200)

    // 실행
    let result = WalkingRouteValidator().diagnose(value, origin: origin, destination: destination)

    // 확인
    #expect(result.verdict == .invalid)
    #expect(result.reason == "endpointGap(start=111m,end=0m)")
    #expect(!result.reason.contains("37."))
  }

  @Test("진단 로그 실패 사유는 시간 초과와 지도 오류 코드를 가른다")
  func diagnosisSeparatesTimeoutAndCode() {
    // 실행 / 확인
    #expect(WalkingRouteSelector.diagnosis(of: WalkingRouteError.timeout) == "timeout")
    #expect(
      WalkingRouteSelector.diagnosis(of: WalkingRouteError.appleDirections(code: 2))
        == "gatewayError(2)")
  }
}
