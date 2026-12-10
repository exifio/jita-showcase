import Foundation

public enum GuidanceScriptEvent: Sendable, Equatable {
  case started
  case nearStop
  case arrivedAtStop
  case boarded(auto: Bool)
  case alightSoon
  case alighted(auto: Bool)
  case arrived
  /// 대기 중 계획한 버스를 놓쳤을 때. 상세 재료는 `GuidanceScriptContext.missedBus`에 둔다. (D-119)
  case missedBus
  /// 사용자가 다른 버스를 탔다고 했을 때. 상세 재료는 `GuidanceScriptContext.otherRide`에 둔다. (D-119)
  case otherRideBoarded
}

public struct GuidanceReplyOption: Sendable, Equatable, Identifiable {
  public let id: String
  public let text: String

  public init(id: String, text: String) {
    self.id = id
    self.text = text
  }
}

public struct GuidanceMapPin: Sendable, Equatable {
  public enum Kind: Sendable, Equatable {
    case stop
    case alightStop
    case destination
  }

  public let name: String
  public let latitude: Double
  public let longitude: Double
  public let kind: Kind

  public init(name: String, latitude: Double, longitude: Double, kind: Kind) {
    self.name = name
    self.latitude = latitude
    self.longitude = longitude
    self.kind = kind
  }
}

public struct GuidanceArrivingBus: Sendable, Equatable, Identifiable {
  public let id: String
  public let routeName: String
  public let minutes: Int?
  /// "실시간 2분 뒤"처럼 기존 규칙으로 만든 완성 문구. 자료가 없으면 빈 문자열이다.
  public let timeLabel: String
  public let isRecommended: Bool
  /// 계획 구간의 노선(대표·대체)인지. 아니면 "다른 버스"로 접고 누를 수 없다. (T-0772)
  public let isPlanned: Bool

  public init(
    id: String, routeName: String, minutes: Int?, timeLabel: String, isRecommended: Bool,
    isPlanned: Bool = true
  ) {
    self.id = id
    self.routeName = routeName
    self.minutes = minutes
    self.timeLabel = timeLabel
    self.isRecommended = isRecommended
    self.isPlanned = isPlanned || isRecommended
  }
}

public enum GuidanceScriptAttachment: Sendable, Equatable {
  case miniMap(showsUser: Bool, pins: [GuidanceMapPin])
  case arrivingBuses([GuidanceArrivingBus])
  case externalWalk(name: String, latitude: Double, longitude: Double)
}

public struct GuidanceScriptMessage: Sendable, Equatable {
  public let text: String
  public let attachments: [GuidanceScriptAttachment]
  public let options: [GuidanceReplyOption]

  public init(
    text: String, attachments: [GuidanceScriptAttachment], options: [GuidanceReplyOption]
  ) {
    self.text = text
    self.attachments = attachments
    self.options = options
  }
}

public struct GuidanceScriptContext: Sendable, Equatable {
  public var now: Date
  public var originAreaName: String?
  public var arrivals: [GuidanceArrivingBus]
  public var alternateStop: String?
  /// 다중 구간 안내에서 지금 말하는 탑승 구간. (추가)
  public var rideIndex: Int
  /// 다른 정류장까지 걷는 전체 분. `alternateStop`이 null이면 쓰지 않는다. (추가)
  public var alternateStopWalkMinutes: Int?
  /// 도착지 이름·좌표. 미니 지도와 외부 지도 버튼에 쓴다. (추가)
  public var destinationName: String?
  public var destinationLatitude: Double?
  public var destinationLongitude: Double?
  /// 같은 노선을 다른 길로 바꿔 탈 후보(덜 걷는 길·환승 적은 길)가 있는지. 없으면 그 선택지를 보이지 않는다. (A-3)
  public var hasAlternateRoutes: Bool
  /// 놓친 버스 판단 결과. `.missedBus` 사건에서만 쓴다. (D-119)
  public var missedBus: GuidanceMissedBusNotice?
  /// 다른 버스 탑승 확인 결과. `.otherRideBoarded` 사건에서만 쓴다. (D-119)
  public var otherRide: GuidanceOtherRideNotice?

  public init(
    now: Date,
    originAreaName: String? = nil,
    arrivals: [GuidanceArrivingBus] = [],
    alternateStop: String? = nil,
    rideIndex: Int = 0,
    alternateStopWalkMinutes: Int? = nil,
    destinationName: String? = nil,
    destinationLatitude: Double? = nil,
    destinationLongitude: Double? = nil,
    hasAlternateRoutes: Bool = false,
    missedBus: GuidanceMissedBusNotice? = nil,
    otherRide: GuidanceOtherRideNotice? = nil
  ) {
    self.now = now
    self.originAreaName = originAreaName
    self.arrivals = arrivals
    self.alternateStop = alternateStop
    self.rideIndex = rideIndex
    self.alternateStopWalkMinutes = alternateStopWalkMinutes
    self.destinationName = destinationName
    self.destinationLatitude = destinationLatitude
    self.destinationLongitude = destinationLongitude
    self.hasAlternateRoutes = hasAlternateRoutes
    self.missedBus = missedBus
    self.otherRide = otherRide
  }
}

public enum GuidanceSoundCue: Sendable, Equatable {
  case start
  case end
}
