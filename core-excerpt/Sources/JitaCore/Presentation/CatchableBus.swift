import Foundation

/// 같은 정류장에서 목적지 쪽으로 가는 노선과, 걸어서 맞출 수 있는 실시간 버스. (D-099, DESIGN 5.2)
/// 마지막 도착 목록만 쓰고 새로 조회하지 않는다.
public struct CatchableBus: Sendable, Equatable {
  public enum Source: String, Sendable {
    case realtime
    case expected
    case estimated

    public var label: String {
      switch self {
      case .realtime: return "실시간"
      case .expected: return "예정"
      case .estimated: return "예상"
      }
    }
  }

  public let routeName: String
  public let arrivesAt: Date
  /// 걸어서 닿은 뒤 남는 여유가 `tightSeconds`보다 적다. 칩 앞에 "서두르면"을 붙인다.
  public let isTight: Bool
  /// 도착 목록에서 온 값은 실시간이다. 예정·예상과 섞지 않는다.
  public let source: Source

  public static let title = "다른 버스"
  public static let limit = 2
  /// 도착 시각을 정하지 않은 카드의 칩 줄 제목.
  public static let boardableTitle = "탈 수 있는 버스"
  /// "탈 수 있는 버스" 줄은 노선이 섞여도 최대 3개다.
  public static let boardableLimit = 3
  /// 정류장에 닿고 차가 오기까지 이보다 덜 남으면 빠듯하다. (T-0770 제안값)
  public static let tightSeconds: TimeInterval = 120
  /// 걷는 시간에 이 값을 더한 뒤에 오는 차만 "탈 수 있는 버스"로 본다. (제안)
  public static let boardableSlackSeconds: TimeInterval = 60

  public init(
    routeName: String, arrivesAt: Date, isTight: Bool = false, source: Source = .realtime
  ) {
    self.routeName = routeName
    self.arrivesAt = arrivesAt
    self.isTight = isTight
    self.source = source
  }

  /// 목적지 도착 시각은 계산값이 없어 보이지 않고 대기 분과 출처만 보인다. (R3·R4)
  public func text(now: Date) -> String {
    let minutes = Int(arrivesAt.timeIntervalSince(now) / 60)
    let base = minutes <= 0 ? "\(routeName)번 곧" : "\(routeName)번 \(minutes)분 뒤"
    let line = isTight ? "서두르면 \(base)" : base
    return "\(line) · \(source.label)"
  }

  /// 추천 노선을 먼저 두고, 같은 정류장에서 같은 목적지 쪽으로 가는 노선을 모두 칩으로 만든다.
  public static func routeNames(routes: [String], main: JourneyLeg) -> [String] {
    let mainName = RecommendationCardPresenter.firstRoute(main)
    var seen: Set<String> = []
    var result: [String] = []
    for raw in [mainName] + routes {
      for part in raw.split(separator: "/") {
        let name = String(part).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, seen.insert(name).inserted else { continue }
        result.append(name)
      }
    }
    return result
  }

  /// 도착 시각이 없을 때 카드의 "탈 수 있는 버스" 줄.
  /// `routes`의 노선 중 고른 정류장에서 걷는 시간 + 1분 뒤에 오는 차만 시간순 최대 3개로 만든다.
  public static func boardable(
    routes: [String], main: JourneyLeg, arrivals: (main: [BusArrival], others: [BusArrival]),
    walk: TimeInterval, now: Date
  ) -> [CatchableBus] {
    let allowed = Set(routeNames(routes: routes, main: main))
    let selectedStopID = main.boardingStopID ?? arrivals.main.first?.stopID
    let pool =
      selectedStopID.map { id in
        (arrivals.main + arrivals.others).filter { $0.stopID == id }
      } ?? arrivals.main
    var seen: Set<String> = []
    var found: [CatchableBus] = []
    for arrival in pool where allowed.contains(arrival.routeName) {
      for vehicle in [arrival.first, arrival.second].compactMap({ $0 }) {
        guard let time = RecommendationCardPresenter.arrivalTime(vehicle, in: arrival),
          time.timeIntervalSince(now) >= walk + boardableSlackSeconds
        else { continue }
        let key =
          "\(arrival.stopID)-\(arrival.routeID)-\(arrival.routeName)-"
          + "\(vehicle.vehicleID.map(String.init) ?? "nil")-\(time.timeIntervalSince1970)"
        guard seen.insert(key).inserted else { continue }
        let spare = time.timeIntervalSince(now) - walk
        found.append(
          CatchableBus(
            routeName: arrival.routeName, arrivesAt: time, isTight: spare < tightSeconds))
      }
    }
    let sorted = found.sorted { ($0.arrivesAt, $0.routeName) < ($1.arrivesAt, $1.routeName) }
    return Array(sorted.prefix(boardableLimit))
  }

  /// 노선마다 걸어서 맞출 수 있는 가장 빠른 차 하나를 골라 도착 빠른 순으로 최대 2개.
  public static func list(
    routes: [String], main: JourneyLeg, arrivals: [BusArrival], walk: TimeInterval, now: Date
  ) -> [CatchableBus] {
    let mainName = RecommendationCardPresenter.firstRoute(main)
    var best: [String: Date] = [:]
    let others = arrivals.filter { routes.contains($0.routeName) && $0.routeName != mainName }
    for arrival in others {
      for vehicle in [arrival.first, arrival.second].compactMap({ $0 }) {
        guard let time = RecommendationCardPresenter.arrivalTime(vehicle, in: arrival),
          RecommendationCardPresenter.canCatch(boardingAt: time, walk: walk, now: now)
        else { continue }
        best[arrival.routeName] = min(best[arrival.routeName] ?? time, time)
      }
    }
    let sorted = best.map { CatchableBus(routeName: $0.key, arrivesAt: $0.value) }.sorted {
      ($0.arrivesAt, $0.routeName) < ($1.arrivesAt, $1.routeName)
    }
    return Array(sorted.prefix(limit))
  }
}
