import Foundation

/// 앱을 보고 있을 때 첫 탑승이 가까워지는 단계를 세션당 한 번씩 알린다. (D-099, DESIGN 5.2)
/// "OO번이 2정거장 전이에요" → "OO번이 1정거장 전이에요" → 도착 직전 "지금 OO번을 타세요"
/// (정류장 약 100m 안일 때만. 위치를 모르거나 멀면 "OO번이 곧 도착해요").
public struct BoardingStageGate: Sendable, Equatable {
  public enum Stage: Int, Comparable, Sendable {
    case far
    case twoStops
    case oneStop
    case arriving

    public static func < (lhs: Stage, rhs: Stage) -> Bool { lhs.rawValue < rhs.rawValue }
  }

  /// 이 거리 안이면 정류장에 있다고 보고 "지금 타세요"라고 한다.
  public static let atStopMeters = 100.0

  private var vehicle: VehicleID?
  private var announced = Stage.far
  private var primed = false

  public init(restored: Bool = false) { primed = restored }

  /// 첫 탑승 차량의 정거장 수와 탑승까지 남은 시간으로 단계를 정한다.
  /// 행동 줄은 남은 분을 내림해 0분이면 "곧"이므로 60초 미만을 도착 직전으로 본다.
  public static func stage(stopsAway: Int?, secondsToBoarding: TimeInterval) -> Stage {
    if secondsToBoarding < 60 || (stopsAway.map { $0 <= 0 } ?? false) { return .arriving }
    switch stopsAway {
    case 1: return .oneStop
    case 2: return .twoStops
    default: return .far
    }
  }

  /// 지금 위치가 정류장 약 100m 안인가. 위치나 정류장을 모르면 아니라고 본다.
  public static func isAtStop(latitude: Double?, longitude: Double?, stop: Stop?) -> Bool {
    guard let latitude, let longitude, let stop else { return false }
    let meters = TransitNetwork.haversineMeters(
      lat1: latitude, lon1: longitude, lat2: stop.latitude, lon2: stop.longitude)
    return meters <= atStopMeters
  }

  /// 지켜볼 첫 차량이 바뀌면(다시 확인·놓쳐서 다음 차) 처음부터 다시 본다.
  public mutating func follow(vehicle: VehicleID?) {
    guard vehicle != self.vehicle else { return }
    self.vehicle = vehicle
    announced = .far
  }

  /// 도착 직전까지 알렸으면 더 볼 필요가 없다.
  public var isFinished: Bool { announced == .arriving }

  /// 관측 하나로 알릴 문구를 돌려준다. 같은 단계와 이미 지난 단계는 알리지 않고, 차량이 바뀌면 처음부터 다시 본다.
  /// 복원한 세션은 첫 관측의 단계를 이미 지난 것으로 두고 알리지 않는다.
  public mutating func notice(
    stage: Stage, vehicle: VehicleID?, route: String, atStop: Bool
  ) -> String? {
    follow(vehicle: vehicle)
    if primed {
      primed = false
      announced = max(announced, stage)
      return nil
    }
    guard stage > announced else { return nil }
    announced = stage
    let subject = route + Josa.subject(route)
    switch stage {
    case .far: return nil
    case .twoStops: return "\(subject) 2정거장 전이에요"
    case .oneStop: return "\(subject) 1정거장 전이에요"
    case .arriving: return atStop ? "지금 \(route + Josa.object(route)) 타세요" : "\(subject) 곧 도착해요"
    }
  }
}
