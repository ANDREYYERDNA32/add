import SwiftUI

struct ContentView: View {
    @StateObject private var vm = OBDViewModel()

    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Приборы", systemImage: "gauge.with.dots.needle.67percent") }
            DTCView()
                .tabItem { Label("Ошибки", systemImage: "exclamationmark.triangle") }
            ConnectionView()
                .tabItem { Label("Подключение", systemImage: "wifi") }
        }
        .environmentObject(vm)
    }
}

// MARK: - Приборная панель

struct DashboardView: View {
    @EnvironmentObject var vm: OBDViewModel
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if vm.state != .connected {
                        Label(vm.state == .connecting ? "Подключение…" : "Нет подключения — вкладка «Подключение»",
                              systemImage: "wifi.slash")
                            .font(.footnote).foregroundStyle(.secondary)
                    }

                    HStack(spacing: 12) {
                        RingGauge(title: "Обороты", unit: "об/мин",
                                  value: vm.values["0C"], min: 0, max: 7000, color: .orange)
                        RingGauge(title: "Скорость", unit: "км/ч",
                                  value: vm.values["0D"], min: 0, max: 220, color: .blue)
                    }

                    LazyVGrid(columns: columns, spacing: 12) {
                        if let v = vm.voltage {
                            Tile(title: "Напряжение АКБ", value: fmt(v, 1), unit: "В",
                                 color: v < 12.0 ? .red : .primary)
                        }
                        if let l = vm.fuelL100 {
                            Tile(title: "Расход", value: fmt(l, 1), unit: "л/100 км")
                        } else if let l = vm.fuelLph {
                            Tile(title: "Расход", value: fmt(l, 1), unit: "л/ч")
                        }
                        ForEach(vm.visibleDefs) { def in
                            Tile(title: def.name,
                                 value: fmt(vm.values[def.id], def.unit == "г/с" || def.unit == "В" ? 1 : 0),
                                 unit: def.unit,
                                 color: warn(def))
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Mazda 3 BK")
        }
    }

    private func warn(_ def: PIDDef) -> Color {
        guard let v = vm.values[def.id] else { return .primary }
        if def.id == "05" && v > 105 { return .red }
        if (def.id == "06" || def.id == "07") && abs(v) > 15 { return .orange }
        return .primary
    }
}

func fmt(_ v: Double?, _ digits: Int) -> String {
    guard let v else { return "—" }
    return String(format: "%.\(digits)f", v)
}

struct RingGauge: View {
    let title: String
    let unit: String
    let value: Double?
    let min: Double
    let max: Double
    var color: Color = .blue

    private var fraction: Double {
        guard let v = value else { return 0 }
        return Swift.min(Swift.max((v - min) / (max - min), 0), 1)
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().trim(from: 0.1, to: 0.9)
                    .stroke(Color.gray.opacity(0.2), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(90))
                Circle().trim(from: 0.1, to: 0.1 + 0.8 * fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(90))
                    .animation(.easeOut(duration: 0.25), value: fraction)
                VStack(spacing: 0) {
                    Text(fmt(value, 0))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(unit).font(.caption).foregroundStyle(.secondary)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

struct Tile: View {
    let title: String
    let value: String
    let unit: String
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title2.bold()).monospacedDigit().foregroundStyle(color)
                Text(unit).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Ошибки

struct DTCView: View {
    @EnvironmentObject var vm: OBDViewModel
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Считать ошибки") { vm.readDTCs() }
                    Button("Сбросить ошибки", role: .destructive) { confirmClear = true }
                }
                .disabled(vm.state != .connected)

                if let msg = vm.dtcMessage {
                    Section { Text(msg).foregroundStyle(.secondary) }
                }
                if !vm.dtcs.isEmpty {
                    Section("Найденные коды") {
                        ForEach(vm.dtcs) { dtc in
                            Text(dtc.code).font(.system(.body, design: .monospaced).bold())
                        }
                    }
                }
            }
            .navigationTitle("Ошибки")
            .confirmationDialog("Сбросить ошибки и погасить Check Engine?",
                                isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Сбросить", role: .destructive) { vm.clearDTCs() }
            }
        }
    }
}

// MARK: - Подключение

struct ConnectionView: View {
    @EnvironmentObject var vm: OBDViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Адаптер ELM327 Wi-Fi") {
                    TextField("IP-адрес", text: $vm.host)
                        .keyboardType(.numbersAndPunctuation).autocorrectionDisabled()
                    TextField("Порт", text: $vm.port).keyboardType(.numberPad)
                    if vm.state == .connected {
                        Button("Отключиться", role: .destructive) { vm.disconnect() }
                    } else {
                        Button(vm.state == .connecting ? "Подключение…" : "Подключиться") { vm.connect() }
                            .disabled(vm.state == .connecting)
                    }
                }
                Section("Статус") {
                    LabeledContent("Состояние", value: statusText)
                    if !vm.elmVersion.isEmpty { LabeledContent("Адаптер", value: vm.elmVersion) }
                    if !vm.supported.isEmpty { LabeledContent("Параметров ЭБУ", value: "\(vm.supported.count)") }
                    if let e = vm.errorText { Text(e).foregroundStyle(.red) }
                }
                Section("Как подключиться") {
                    Text("1. Вставьте адаптер в OBD-разъём (под панелью слева от руля) и включите зажигание.\n2. В Настройках iPhone → Wi-Fi подключитесь к сети адаптера (обычно «WiFi_OBDII» / «OBDII», пароль 12345678 или без пароля).\n3. Если iOS пишет «нет интернета» — оставайтесь в этой сети.\n4. Вернитесь сюда и нажмите «Подключиться».")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Подключение")
        }
    }

    private var statusText: String {
        switch vm.state {
        case .disconnected: return "Не подключено"
        case .connecting: return "Подключение…"
        case .connected: return "Подключено"
        }
    }
}
