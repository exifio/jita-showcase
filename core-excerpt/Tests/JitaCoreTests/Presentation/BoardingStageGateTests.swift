import Foundation
import Testing

@testable import JitaCore

@Suite("앱을 보고 있을 때 탑승 단계 알림")
struct BoardingStageGateTests {
  struct StageCase: Sendable {
    let stops: Int?
    let seconds: Double
    let expected: BoardingStageGate.Stage
  }

  @Test(
    "정거장 수와 남은 시간으로 단계를 정한다",
    arguments: [
      StageCase(stops: 5, seconds: 600, expected: .far),
      StageCase(stops: 3, seconds: 400, expected: .far),
      StageCase(stops: nil, seconds: 400, expected: .far),
      StageCase(stops: 2, seconds: 300, expected: .twoStops),
      StageCase(stops: 1, seconds: 200, expected: .oneStop),
      StageCase(stops: 3, seconds: 59, expected: .arriving),
      StageCase(stops: 0, seconds: 200, expected: .arriving),
    ])
  func stage(_ test: StageCase) {
    // 실행 / 확인
    #expect(
      BoardingStageGate.stage(stopsAway: test.stops, secondsToBoarding: test.seconds)
        == test.expected)
  }

  @Test("2정거장 전 → 1정거장 전 → 정류장에 있으면 지금 타세요를 한 번씩 알린다")
  func announcesEachStageOnce() {
    // 준비
    var gate = BoardingStageGate()

    // 실행
    let two = gate.notice(stage: .twoStops, vehicle: 7, route: "35번", atStop: false)
    let again = gate.notice(stage: .twoStops, vehicle: 7, route: "35번", atStop: false)
    let one = gate.notice(stage: .oneStop, vehicle: 7, route: "35번", atStop: false)
    let now = gate.notice(stage: .arriving, vehicle: 7, route: "35번", atStop: true)

    // 확인
    #expect(two == "35번이 2정거장 전이에요")
    #expect(again == nil)
    #expect(one == "35번이 1정거장 전이에요")
    #expect(now == "지금 35번을 타세요")
    #expect(gate.isFinished)
  }

  @Test("위치를 모르거나 정류장에서 멀면 도착 직전에 곧 도착한다고만 한다")
  func arrivingAwayFromStop() {
    // 준비
    var gate = BoardingStageGate()

    // 실행
    let text = gate.notice(stage: .arriving, vehicle: 7, route: "25-1번", atStop: false)

    // 확인
    #expect(text == "25-1번이 곧 도착해요")
  }

  @Test("처음 관측이 1정거장 전이면 2정거장 전은 건너뛴다")
  func skipsPassedStage() {
    // 준비
    var gate = BoardingStageGate()

    // 실행
    let one = gate.notice(stage: .oneStop, vehicle: 7, route: "35번", atStop: false)
    let two = gate.notice(stage: .twoStops, vehicle: 7, route: "35번", atStop: false)

    // 확인
    #expect(one == "35번이 1정거장 전이에요")
    #expect(two == nil)
  }

  @Test("정류장 100m 안이면 정류장에 있다고 보고, 위치를 모르면 아니라고 본다")
  func atStop() {
    // 준비: 위도 0.0005도 ≈ 56m, 0.002도 ≈ 222m
    let stop = Stop(
      id: 1, name: "정류장", mobileNumber: "", regionName: "의정부", latitude: 37.7, longitude: 127.0)

    // 실행 / 확인
    #expect(BoardingStageGate.isAtStop(latitude: 37.7005, longitude: 127.0, stop: stop))
    #expect(!BoardingStageGate.isAtStop(latitude: 37.702, longitude: 127.0, stop: stop))
    #expect(!BoardingStageGate.isAtStop(latitude: nil, longitude: nil, stop: stop))
  }

  @Test("첫 차량이 바뀌면(놓쳐서 다음 차) 단계를 처음부터 다시 알린다")
  func vehicleChangeResets() {
    // 준비
    var gate = BoardingStageGate()
    _ = gate.notice(stage: .arriving, vehicle: 7, route: "35번", atStop: false)

    // 실행
    let next = gate.notice(stage: .twoStops, vehicle: 9, route: "35번", atStop: false)

    // 확인
    #expect(next == "35번이 2정거장 전이에요")
  }

  @Test("복원 직후 첫 관측의 단계는 이미 지난 것으로 두고 다음 단계만 알린다")
  func restoredSkipsPassedStage() {
    // 준비
    var gate = BoardingStageGate(restored: true)

    // 실행
    let restored = gate.notice(stage: .twoStops, vehicle: 7, route: "35번", atStop: false)
    let one = gate.notice(stage: .oneStop, vehicle: 7, route: "35번", atStop: false)

    // 확인
    #expect(restored == nil)
    #expect(one == "35번이 1정거장 전이에요")
  }

  @Test("도착 직전까지 알린 뒤 지켜볼 차량이 바뀌면 다시 끝나지 않은 상태가 된다")
  func followResetsFinished() {
    // 준비
    var gate = BoardingStageGate()
    _ = gate.notice(stage: .arriving, vehicle: 7, route: "35번", atStop: false)

    // 실행
    gate.follow(vehicle: 9)

    // 확인
    #expect(!gate.isFinished)
  }
}
