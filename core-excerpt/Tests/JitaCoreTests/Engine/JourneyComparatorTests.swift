import Foundation
import Testing

@testable import JitaCore

@Suite("여정 비교")
struct JourneyComparatorTests {
  private let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 2_400)

  @Test("기존 추천이 확인되지 않아 다른 길을 기준으로 삼으면 아낀 분을 말하지 않는다")
  func promotedBaselineDoesNotClaimSavings() {
    // 준비
    let anchor = Journey.fixture(kind: .alternative, arrivalSeconds: 2_400)
    let faster = Journey.fixture(kind: .alternative, arrivalSeconds: 2_200)
    // 실행
    let result = JourneyComparator().compare(
      baseline: anchor, viaHub: nil, alternatives: [faster], hasOriginalBaseline: false)
    // 확인
    #expect(result.recommendedJourney == faster)
    #expect(result.hasOriginalBaseline == false)
    #expect(result.minutesSaved == 0)
  }

  @Test("따라잡기 길이 기존 추천보다 빠르면 따라잡기를 고른다")
  func picksCatchUpWhenFaster() {
    // 준비
    let catchUp = Journey.fixture(kind: .catchUp, arrivalSeconds: 2_100)

    // 실행
    let result = JourneyComparator().compare(baseline: baseline, viaHub: nil, catchUp: catchUp)

    // 확인
    #expect(result.recommended == .catchUp)
    #expect(result.minutesSaved == 5)
    #expect(result.earliestArrivalAt == catchUp.arrivalAt)
  }

  @Test("다른 길과 따라잡기의 차이가 1분 미만이면 다른 길을 고른다")
  func prefersEarlierCandidateWhenCatchUpSavesLessThanAMinute() {
    // 준비
    let alternative = Journey.fixture(kind: .alternative, arrivalSeconds: 2_130)
    let catchUp = Journey.fixture(kind: .catchUp, arrivalSeconds: 2_100)

    // 실행
    let result = JourneyComparator().compare(
      baseline: baseline, viaHub: nil, catchUp: catchUp, alternatives: [alternative])

    // 확인
    #expect(result.recommended == .alternative)
    #expect(result.others.map(\.kind) == [.baseline, .catchUp])
  }

  @Test("허브 경유가 기존 추천보다 빠르면 허브 경로를 고르고 아낀 분을 센다")
  func picksHubJourneyWhenFaster() {
    // 준비
    let viaHub = Journey.fixture(arrivalSeconds: 2_100)

    // 실행
    let result = JourneyComparator().compare(baseline: baseline, viaHub: viaHub)

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.minutesSaved == 5)
    #expect(result.recommendedJourney == viaHub)
  }

  @Test("1분 미만 차이는 내림해서 1분 미만이면 기존 추천을 고른다", arguments: [0, 30, 59, -120])
  func picksBaselineWhenNotFasterByAMinute(secondsFaster: Int) {
    // 준비
    let viaHub = Journey.fixture(arrivalSeconds: 2_400 - secondsFaster)

    // 실행
    let result = JourneyComparator().compare(baseline: baseline, viaHub: viaHub)

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.minutesSaved == 0)
  }

  @Test("정확히 1분 빠르면 허브 경로를 고르고 119초는 1분으로 센다", arguments: [60, 119])
  func picksHubJourneyAtOneMinute(secondsFaster: Int) {
    // 준비
    let viaHub = Journey.fixture(arrivalSeconds: 2_400 - secondsFaster)

    // 실행
    let result = JourneyComparator().compare(baseline: baseline, viaHub: viaHub)

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.minutesSaved == 1)
  }

  @Test("허브 경유를 만들 수 없으면 기존 추천만 남긴다")
  func keepsBaselineWithoutHubJourney() {
    // 실행
    let result = JourneyComparator().compare(baseline: baseline, viaHub: nil)

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.minutesSaved == 0)
    #expect(result.recommendedJourney == baseline)
  }

  @Test("도착 판단에 쓰는 가장 이른 도착은 A와 B 중 이른 쪽이다")
  func earliestArrivalIsTheEarlierJourney() {
    // 준비: B가 30초 빨라 A가 추천되더라도 가장 이른 도착은 B다
    let viaHub = Journey.fixture(arrivalSeconds: 2_370)

    // 실행
    let result = JourneyComparator().compare(baseline: baseline, viaHub: viaHub)

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.earliestArrivalAt == viaHub.arrivalAt)
  }

  // 약속시각이 있을 때의 추천 (docs/DECISIONS.md D-031). 약속 3,600초, 안전선은 3,300초 이전 도착이다.
  private let appointmentAt = Date(timeIntervalSince1970: 3_600)

  private func compare(
    _ baseline: Journey, _ viaHub: Journey?, alternatives: [Journey] = []
  ) -> JourneyComparison {
    JourneyComparator().compare(
      baseline: baseline, viaHub: viaHub, alternatives: alternatives, appointmentAt: appointmentAt)
  }

  @Test("약속시각이 없으면 위험 표시와 상관없이 더 빠른 길을 고른다")
  func ignoresRiskWithoutAppointment() {
    // 준비: B가 5분 빠르고 환승 놓칠 위험이 있다
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_000)
    let viaHub = Journey.fixture(arrivalSeconds: 2_700, gapSeconds: 120)

    // 실행
    let result = JourneyComparator().compare(baseline: baseline, viaHub: viaHub)

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.reason == .fastest)
  }

  @Test("둘 다 안전선 안이면 위험 표시가 없는 길을 더 빠른 위험 길보다 먼저 고른다")
  func prefersCalmJourneyWithinMargin() {
    // 준비: A는 위험 표시가 없고, B는 5분 빠르지만 환승 놓칠 위험이 있다
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_000)
    let viaHub = Journey.fixture(arrivalSeconds: 2_700, gapSeconds: 120)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.reason == .calmerWithinMargin)
    #expect(result.minutesSaved == 0)
  }

  @Test("둘 다 안전선 안이고 위험 표시가 없으면 더 빠른 길을 고른다")
  func picksFasterWhenBothCalm() {
    // 준비
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_000)
    let viaHub = Journey.fixture(arrivalSeconds: 2_700)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.reason == .fastest)
    #expect(result.minutesSaved == 5)
  }

  @Test("안전선 안인 길이 위험 표시가 있어도 안전선 밖인 길보다 먼저 고른다")
  func picksRiskyJourneyWhenOtherIsOutsideMargin() {
    // 준비: A는 위험 표시가 없지만 100초 여유라 빠듯하다
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_500)
    let viaHub = Journey.fixture(arrivalSeconds: 3_000, gapSeconds: 120)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.reason == .onlyWithinMargin)
    #expect(result.minutesSaved == 8)
  }

  @Test("안전선 밖인 길이 1분 미만으로 앞서도 안전선 안인 길을 고른다")
  func marginBeatsTheOneMinuteRule() {
    // 준비: A는 299초 여유(밖), B는 A보다 11초 빠르고 안전선 안
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_301)
    let viaHub = Journey.fixture(arrivalSeconds: 3_290, gapSeconds: 120)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.reason == .onlyWithinMargin)
    #expect(result.minutesSaved == 0)
  }

  @Test(
    "정확히 5분 여유까지가 안전선 안이다",
    arguments: [(3_300, JourneyKind.baseline), (3_301, JourneyKind.viaHub)])
  func marginBoundary(baselineSeconds: Int, expected: JourneyKind) {
    // 준비: B는 항상 안전선 안이고 위험 표시가 있다
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: baselineSeconds)
    let viaHub = Journey.fixture(arrivalSeconds: 3_000, gapSeconds: 120)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == expected)
  }

  @Test("안전선 안인 길이 없으면 가장 빠른 길을 고른다")
  func picksFastestWhenNoneWithinMargin() {
    // 준비
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_500)
    let viaHub = Journey.fixture(arrivalSeconds: 3_400, gapSeconds: 120)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.reason == .noneWithinMargin)
    #expect(result.minutesSaved == 1)
  }

  @Test("안전선 안인 길이 없고 차이가 1분 미만이면 기존 추천을 고른다")
  func keepsBaselineWhenNoneWithinMarginAndCloseCall() {
    // 준비
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_500)
    let viaHub = Journey.fixture(arrivalSeconds: 3_480)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.reason == .noneWithinMargin)
  }

  @Test("위험 길이 1분 미만으로만 빠르면 위험 표시가 없는 길을 고르고 이유는 가장 빠른 길이다")
  func closeCallIsStillFastest() {
    // 준비: B가 40초 빠르지만 위험 표시가 있다
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_290)
    let viaHub = Journey.fixture(arrivalSeconds: 3_250, gapSeconds: 120)

    // 실행
    let result = compare(baseline, viaHub)

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.reason == .fastest)
  }

  @Test("약속시각이 있어도 허브 경유가 없으면 기존 추천만 남긴다")
  func keepsBaselineWithAppointmentWithoutHub() {
    // 실행
    let result = compare(baseline, nil)

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.reason == .fastest)
  }

  // 카카오가 준 다른 경로(.alternative)까지 후보일 때 (docs/DECISIONS.md D-033). 후보 순서는 A, 다른 길, B다.
  @Test("약속시각이 없으면 다른 길도 1분 이상 빠를 때 고른다")
  func picksFasterAlternativeWithoutAppointment() {
    // 준비
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_000)
    let alternative = Journey.fixture(kind: .alternative, arrivalSeconds: 2_700)

    // 실행
    let result = JourneyComparator().compare(
      baseline: baseline, viaHub: nil, alternatives: [alternative])

    // 확인
    #expect(result.recommended == .alternative)
    #expect(result.recommendedJourney == alternative)
    #expect(result.minutesSaved == 5)
    #expect(result.reason == .fastest)
  }

  @Test("먼저 나온 후보를 두고 1분 미만 빠른 다른 길로 바꾸지 않는다")
  func keepsBaselineWhenAlternativeIsOnlySlightlyFaster() {
    // 준비
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_000)
    let alternative = Journey.fixture(kind: .alternative, arrivalSeconds: 2_950)

    // 실행
    let result = JourneyComparator().compare(
      baseline: baseline, viaHub: nil, alternatives: [alternative])

    // 확인
    #expect(result.recommended == .baseline)
    #expect(result.minutesSaved == 0)
  }

  @Test("더 빠른 위험 길보다 위험 표시가 없는 다른 길을 먼저 고른다")
  func prefersCalmAlternativeWithinMargin() {
    // 준비: A는 5분 빠르지만 환승 놓칠 위험이 있고, 다른 길은 위험 표시가 없다
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 2_700, gapSeconds: 120)
    let alternative = Journey.fixture(kind: .alternative, arrivalSeconds: 3_000)

    // 실행
    let result = compare(baseline, nil, alternatives: [alternative])

    // 확인
    #expect(result.recommended == .alternative)
    #expect(result.reason == .calmerWithinMargin)
    #expect(result.minutesSaved == 0)
    #expect(result.others == [baseline])
  }

  @Test("후보 셋 중 안전선 안인 길이 하나뿐이면 그 길을 고른다")
  func picksTheOnlyJourneyWithinMarginAmongThree() {
    // 준비
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_500)
    let alternative = Journey.fixture(kind: .alternative, arrivalSeconds: 3_400)
    let viaHub = Journey.fixture(arrivalSeconds: 3_000, gapSeconds: 120)

    // 실행
    let result = compare(baseline, viaHub, alternatives: [alternative])

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.reason == .onlyWithinMargin)
    #expect(result.minutesSaved == 8)
    #expect(result.others == [baseline, alternative])
  }

  @Test("후보 셋이 모두 안전선 밖이면 먼저 나온 후보에서 1분 이상 빠른 쪽으로만 바꾼다")
  func picksFastestAmongThreeWhenNoneWithinMargin() {
    // 준비: 다른 길은 A보다 50초 빠르고(바꾸지 않음), B는 100초 빠르다
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_500)
    let alternative = Journey.fixture(kind: .alternative, arrivalSeconds: 3_450)
    let viaHub = Journey.fixture(arrivalSeconds: 3_400)

    // 실행
    let result = compare(baseline, viaHub, alternatives: [alternative])

    // 확인
    #expect(result.recommended == .viaHub)
    #expect(result.reason == .noneWithinMargin)
    #expect(result.minutesSaved == 1)
  }

  @Test("가장 이른 도착은 다른 길까지 포함해서 센다")
  func earliestArrivalIncludesAlternatives() {
    // 준비
    let baseline = Journey.fixture(kind: .baseline, arrivalSeconds: 3_000)
    let alternative = Journey.fixture(kind: .alternative, arrivalSeconds: 2_000)

    // 실행
    let result = JourneyComparator().compare(
      baseline: baseline, viaHub: nil, alternatives: [alternative])

    // 확인
    #expect(result.earliestArrivalAt == alternative.arrivalAt)
  }
}
