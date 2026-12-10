import Foundation
import Testing

@testable import JitaCore

@Suite("탈 수 있는 다른 버스")
struct CatchableBusTests {
  private let now = FixedClock("2026-11-21T08:00:00+09:00").now()

  private var main: JourneyLeg {
    JourneyLeg(
      kind: .bus, routeName: "25-1", startName: "정류장", endName: "도착",
      endAt: now.addingTimeInterval(1_800), vehicleID: 7, routeID: 1,
      boardingAt: now.addingTimeInterval(600))
  }

  private func arrival(_ route: String, _ seconds: [Int]) -> BusArrival {
    let vehicles = seconds.enumerated().map { index, value in
      VehicleArrival(
        vehicleID: VehicleID(100 + index), plateNumber: nil, predictMinutes: value / 60,
        predictSeconds: value, stopsAway: 3, currentStationName: nil,
        expectedAt: now.addingTimeInterval(TimeInterval(value)))
    }
    return BusArrival(
      stopID: 10, routeID: RouteID(route.count), routeName: route, direction: "", staOrder: 1,
      first: vehicles.first, second: vehicles.dropFirst().first, receivedAt: now)
  }

  @Test("묶음 노선 중 걸어서 맞출 수 있는 실시간 차만 도착 빠른 순으로 두 개까지 고른다")
  func picksCatchable() {
    // 준비: 걷기 5분. 7번은 3분 뒤(못 맞춤)·14분 뒤, 35번 9분 뒤, 39번 12분 뒤, 묶음 밖 100번 6분 뒤
    let arrivals = [
      arrival("7", [180, 840]), arrival("35", [540]), arrival("39", [720]),
      arrival("100", [360]), arrival("25-1", [600]),
    ]

    // 실행
    let list = CatchableBus.list(
      routes: ["25-1", "7", "35", "39"], main: main, arrivals: arrivals, walk: 300, now: now)

    // 확인
    #expect(list.map { $0.text(now: now) } == ["35번 9분 뒤 · 실시간", "39번 12분 뒤 · 실시간"])
  }

  @Test("탈 수 있는 버스는 노선을 섞어 빠른 순으로 세 개까지 보인다")
  func boardableMixesRoutesAndLimitsToThree() {
    // 준비: 걷기 5분. 35번 7분, 25-1번 10분, 39번 12분, 25-1번 15분, 1-7번 19분
    let main = [arrival("25-1", [600, 900])]
    let others = [
      arrival("35", [420]), arrival("39", [720]), arrival("1-7", [1_140]),
    ]

    // 실행
    let list = CatchableBus.boardable(
      routes: ["25-1", "35", "39", "1-7"], main: self.main, arrivals: (main, others),
      walk: 300, now: now)

    // 확인
    #expect(
      list.map { $0.text(now: now) } == [
        "35번 7분 뒤 · 실시간", "25-1번 10분 뒤 · 실시간", "39번 12분 뒤 · 실시간",
      ])
    #expect(CatchableBus.boardableLimit == 3)
  }

  @Test("걷는 시간 1분 안에 오는 첫 차는 못 타는 차로 빼고 다음 차를 보인다")
  func boardableSkipsFirstInsideWalkPlusOneMinute() {
    // 준비: 걷기 5분. 첫 차 4분 뒤(기준 6분보다 이름), 다음 차 10분 뒤
    let main = [arrival("25-1", [240, 600])]

    // 실행
    let list = CatchableBus.boardable(
      routes: ["25-1"], main: self.main, arrivals: (main, []), walk: 300, now: now)

    // 확인
    #expect(list.map { $0.text(now: now) } == ["25-1번 10분 뒤 · 실시간"])
  }

  @Test("노선 칩은 추천 노선을 먼저 두고 같은 정류장의 다른 노선을 모두 담는다")
  func routeNamesIncludeAllRoutesOnce() {
    // 실행
    let names = CatchableBus.routeNames(
      routes: ["1-7", "35", "25-1", "35"], main: main)

    // 확인
    #expect(names == ["25-1", "1-7", "35"])
  }

  @Test("주 노선은 타는 정류장 도착만 쓴다. 같은 이름 다른 정류장의 같은 번호는 넣지 않는다")
  func boardableReadsMainOnlyFromBoardingStop() {
    // 준비: 같은 이름 맞은편 정류장 목록에만 25-1번 8분 뒤가 있다
    let others = [arrival("25-1", [480])]

    // 실행
    let list = CatchableBus.boardable(
      routes: ["25-1"], main: main, arrivals: ([], others), walk: 300, now: now)

    // 확인
    #expect(list.isEmpty)
  }

  @Test("실시간 차가 없거나 모두 못 맞추면 목록이 비어 줄을 숨긴다")
  func emptyWhenNothingCatchable() {
    // 실행
    let list = CatchableBus.list(
      routes: ["25-1", "7", "35"], main: main, arrivals: [arrival("7", [120])], walk: 300, now: now)

    // 확인
    #expect(list.isEmpty)
  }

  @Test("시간이 지나면 같은 도착 예정 시각으로 분이 줄고, 걷는 시간보다 적게 남으면 빠진다")
  func freshensWithTime() {
    // 준비: 걷기 5분. 35번 9분 뒤, 39번 6분 뒤 도착 예정(조회 시각 + 남은 초)
    let arrivals = [arrival("35", [540]), arrival("39", [360])]
    let routes = ["25-1", "35", "39"]

    // 실행: 조회 직후와 2분 뒤
    let fresh = CatchableBus.list(
      routes: routes, main: main, arrivals: arrivals, walk: 300, now: now)
    let later = now.addingTimeInterval(120)
    let aged = CatchableBus.list(
      routes: routes, main: main, arrivals: arrivals, walk: 300, now: later)

    // 확인: 39번은 4분 남아 걷기 5분보다 적어 빠지고, 35번은 9분 → 7분
    #expect(
      fresh.map { $0.text(now: now) } == ["39번 6분 뒤 · 실시간", "35번 9분 뒤 · 실시간"])
    #expect(aged.map { $0.text(now: later) } == ["35번 7분 뒤 · 실시간"])
  }
}
