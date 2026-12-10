import Foundation
import Testing

@testable import JitaCore

@Suite("열린 질문 사실 문구")
struct OpenQuestionFactsTests {
  private let now = FixedClock("2026-12-07T09:00:00+09:00").now()

  private func journey(
    arrivalMinutes: Int, walkMinutes: Int, route: String
  ) -> Journey {
    let arrival = now.addingTimeInterval(TimeInterval(arrivalMinutes * 60))
    let walk = JourneyLeg(
      kind: .walk, routeName: nil, startName: "집", endName: "정류장",
      endAt: now.addingTimeInterval(TimeInterval(walkMinutes * 60)),
      walkDurationSeconds: TimeInterval(walkMinutes * 60), walkingSource: .apple)
    let ride = JourneyLeg(
      kind: .bus, routeName: route, startName: "정류장", endName: "도착",
      endAt: arrival, boardingStopID: 1)
    return Journey(
      kind: .baseline, arrivalAt: arrival, legs: [walk, ride], isEstimated: false,
      minTransferGapSeconds: nil)
  }

  @Test("여정 사실은 도착·환승·걷기를 명사구로 만든다")
  func journeyFactsAreNounPhrases() {
    // 준비
    let journey = journey(arrivalMinutes: 41, walkMinutes: 8, route: "35")
    let network = TransitNetwork(
      data: TransitNetworkData(
        generatedAt: "2026-12-07", scope: "시험", busStops: [], busRoutes: [],
        subwayLines: []))

    // 실행
    let result = OpenQuestionFacts.make(
      journey: journey, arrivals: [], now: now, appointmentAt: nil, alternatives: [],
      network: network, bundled: nil)

    // 확인
    let values = Dictionary(uniqueKeysWithValues: result.facts.map { ($0.id, $0.text) })
    #expect(values["journey"] == "09:41 도착 예상 · 환승 없음 · 걷기 8분")
    #expect(values["arrival"] == "09:41 도착 예상")
    #expect(values["transfers"] == "환승 없음")
    #expect(values["walk"] == "걷기 8분")
    #expect(values["destination"] == "도착")
    #expect(!result.facts.contains { $0.text.contains("이에요") })
  }

  @Test("다음 차 사실은 조회 기준 도착 예상으로 쓴다")
  func nextBusFactUsesLookupBasis() {
    // 준비
    let journey = journey(arrivalMinutes: 41, walkMinutes: 8, route: "35")
    let network = TransitNetwork(
      data: TransitNetworkData(
        generatedAt: "2026-12-07", scope: "시험", busStops: [], busRoutes: [],
        subwayLines: []))
    let arrival = BusArrival(
      stopID: 1, routeID: 35, routeName: "35", direction: "상행", staOrder: 1,
      first: VehicleArrival(expectedAt: now.addingTimeInterval(180)), second: nil,
      receivedAt: now)

    // 실행
    let result = OpenQuestionFacts.make(
      journey: journey, arrivals: [arrival], now: now, appointmentAt: nil,
      alternatives: [], network: network, bundled: nil)

    // 확인
    #expect(
      result.facts.first { $0.id == "next" }?.text
        == "35번 약 3분 뒤 도착 예상 · 09:00 조회 기준")
  }

  @Test("약속 여유는 남은 분과 예상 표시를 함께 쓴다")
  func appointmentFactUsesSlack() {
    // 준비
    let journey = journey(arrivalMinutes: 41, walkMinutes: 8, route: "35")
    let network = TransitNetwork(
      data: TransitNetworkData(
        generatedAt: "2026-12-07", scope: "시험", busStops: [], busRoutes: [],
        subwayLines: []))
    let appointment = journey.arrivalAt.addingTimeInterval(6 * 60)

    // 실행
    let result = OpenQuestionFacts.make(
      journey: journey, arrivals: [], now: now, appointmentAt: appointment,
      alternatives: [], network: network, bundled: nil)

    // 확인
    #expect(
      result.facts.first { $0.id == "appointment" }?.text == "약속까지 6분 여유 (예상)")
  }
}
