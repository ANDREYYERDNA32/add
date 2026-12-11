import SwiftUI

enum TileKind: String, CaseIterable, Identifiable {
    case speed, rpm, instant, avgCons, avgSpeed, distance, fuel

    var id: String { rawValue }

    var defaultSize: TileSize {
        switch self {
        case .speed, .rpm, .fuel: return .medium
        default: return .small
        }
    }
}

enum TileSize: Int, CaseIterable, Identifiable {
    case small = 0, medium, large, xl

    var id: Int { rawValue }

    var short: String { ["S", "M", "L", "XL"][rawValue] }
    var title: String { ["S — малая", "M — средняя", "L — большая", "XL — максимум"][rawValue] }
    var rows: Int { [1, 1, 2, 3][rawValue] }

    func geometry(columns: Int) -> TileGeometry {
        switch self {
        case .small:  return TileGeometry(span: 1, rows: 1)
        case .medium: return TileGeometry(span: 2, rows: 1)
        case .large:  return TileGeometry(span: 2, rows: 2)
        case .xl:     return TileGeometry(span: columns, rows: 3)
        }
    }
}

/// Все пользовательские настройки (сохраняются в UserDefaults).
final class AppSettings: ObservableObject {
    private let d = UserDefaults.standard

    @Published var host: String { didSet { d.set(host, forKey: "host") } }
    @Published var port: String { didSet { d.set(port, forKey: "port") } }
    @Published var autoConnect: Bool { didSet { d.set(autoConnect, forKey: "autoConnect") } }

    @Published var styleIndex: Int { didSet { d.set(styleIndex, forKey: "styleIndex") } }
    @Published var tileSizes: [String: Int] { didSet { d.set(tileSizes, forKey: "tileSizes") } }

    @Published var rpmYellow: Double { didSet { d.set(rpmYellow, forKey: "rpmYellow") } }
    @Published var rpmRed: Double { didSet { d.set(rpmRed, forKey: "rpmRed") } }
    @Published var consLow: Double { didSet { d.set(consLow, forKey: "consLow") } }
    @Published var consHigh: Double { didSet { d.set(consHigh, forKey: "consHigh") } }

    @Published var displacement: Double { didSet { d.set(displacement, forKey: "displacement") } }
    @Published var volEff: Double { didSet { d.set(volEff, forKey: "volEff") } }
    @Published var calibration: Double { didSet { d.set(calibration, forKey: "calibration") } }

    init() {
        host = d.string(forKey: "host") ?? "192.168.0.10"
        port = d.string(forKey: "port") ?? "35000"
        autoConnect = d.object(forKey: "autoConnect") as? Bool ?? true
        styleIndex = d.object(forKey: "styleIndex") as? Int ?? 0
        tileSizes = d.dictionary(forKey: "tileSizes") as? [String: Int] ?? [:]
        rpmYellow = d.object(forKey: "rpmYellow") as? Double ?? 3000
        rpmRed = d.object(forKey: "rpmRed") as? Double ?? 5000
        consLow = d.object(forKey: "consLow") as? Double ?? 7
        consHigh = d.object(forKey: "consHigh") as? Double ?? 10
        displacement = d.object(forKey: "displacement") as? Double ?? 2.0
        volEff = d.object(forKey: "volEff") as? Double ?? 0.80
        calibration = d.object(forKey: "calibration") as? Double ?? 1.0
    }

    var style: DashStyle { DashStyle(rawValue: styleIndex) ?? .neon }

    func size(of kind: TileKind) -> TileSize {
        TileSize(rawValue: tileSizes[kind.rawValue] ?? kind.defaultSize.rawValue) ?? .small
    }

    func resize(_ kind: TileKind, by delta: Int) {
        let cur = size(of: kind).rawValue
        tileSizes[kind.rawValue] = min(max(cur + delta, 0), TileSize.allCases.count - 1)
    }

    func setSize(_ kind: TileKind, _ size: TileSize) {
        tileSizes[kind.rawValue] = size.rawValue
    }

    func resetSizes() { tileSizes = [:] }
}
