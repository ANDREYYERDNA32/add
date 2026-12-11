import SwiftUI

enum ConnState { case disconnected, connecting, connected }

@MainActor
final class OBDViewModel: ObservableObject {
    @Published var host = "192.168.0.10"
    @Published var port = "35000"
    @Published var state: ConnState = .disconnected
    @Published var elmVersion = ""
    @Published var errorText: String?

    @Published var values: [String: Double] = [:]
    @Published var supported: Set<String> = []
    @Published var voltage: Double?
    @Published var fuelLph: Double?
    @Published var fuelL100: Double?

    @Published var dtcs: [DTC] = []
    @Published var dtcMessage: String?

    private let client = ELM327Client()
    private var pollTask: Task<Void, Never>?
    private var jobs: [() async -> Void] = []   // разовые команды (ошибки) выполняются между циклами опроса

    var visibleDefs: [PIDDef] {
        PIDCatalog.others.filter { supported.isEmpty || supported.contains($0.id) }
    }

    // MARK: - Подключение

    func connect() {
        pollTask?.cancel()
        errorText = nil
        state = .connecting
        pollTask = Task {
            do {
                guard let p = UInt16(port) else { throw ELMError.connectionFailed("неверный порт") }
                try await client.connect(host: host, port: p)
                elmVersion = try await client.initialize()
                supported = try await client.supportedPIDs()
                state = .connected
                await pollLoop()
            } catch {
                errorText = error.localizedDescription
                client.disconnect()
                state = .disconnected
            }
        }
    }

    func disconnect() {
        pollTask?.cancel()
        client.disconnect()
        jobs.removeAll()
        state = .disconnected
    }

    // MARK: - Опрос

    private func pollLoop() async {
        let defs = PIDCatalog.all.filter { supported.isEmpty || supported.contains($0.id) }
        var failures = 0
        while !Task.isCancelled {
            while !jobs.isEmpty {
                let job = jobs.removeFirst()
                await job()
            }
            for def in defs {
                if Task.isCancelled { return }
                do {
                    let bytes = try await client.queryPID(def.id)
                    if bytes.count >= def.bytes { values[def.id] = def.decode(bytes) }
                    failures = 0
                } catch ELMError.noData {
                    // параметр временно недоступен — пропускаем
                } catch {
                    failures += 1
                    if failures >= 5 {
                        errorText = "Связь с адаптером потеряна"
                        disconnect()
                        return
                    }
                }
            }
            if let v = try? await client.batteryVoltage() { voltage = v }
            updateFuel()
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }

    /// Расход по MAF: бензин, стехиометрия 14.7, плотность 745 г/л.
    private func updateFuel() {
        guard let maf = values["10"] else { return }
        let lph = maf * 3600 / (14.7 * 745)
        fuelLph = lph
        if let s = values["0D"], s > 3 { fuelL100 = lph / s * 100 } else { fuelL100 = nil }
    }

    // MARK: - Коды ошибок

    func readDTCs() {
        dtcMessage = "Чтение…"
        jobs.append { [weak self] in
            guard let self else { return }
            do {
                self.dtcs = try await self.client.readDTCs()
                self.dtcMessage = self.dtcs.isEmpty ? "Ошибок не найдено" : nil
            } catch {
                self.dtcMessage = error.localizedDescription
            }
        }
    }

    func clearDTCs() {
        jobs.append { [weak self] in
            guard let self else { return }
            do {
                try await self.client.clearDTCs()
                self.dtcs = []
                self.dtcMessage = "Ошибки сброшены"
            } catch {
                self.dtcMessage = error.localizedDescription
            }
        }
    }
}
