import Foundation
import Network

enum ELMError: LocalizedError {
    case notConnected, timeout, noData, connectionFailed(String)

    var errorDescription: String? {
        switch self {
        case .notConnected: return "Нет соединения с адаптером"
        case .timeout: return "Адаптер не ответил вовремя"
        case .noData: return "Нет данных от ЭБУ (включите зажигание)"
        case .connectionFailed(let m): return "Не удалось подключиться: \(m)"
        }
    }
}

/// Минимальный клиент ELM327 по Wi-Fi (TCP). Команды нужно отправлять строго по одной.
final class ELM327Client {
    private var connection: NWConnection?
    private let queue = DispatchQueue(label: "elm327.queue")
    private var buffer = ""

    // MARK: - Соединение

    func connect(host: String, port: UInt16, timeout: TimeInterval = 6) async throws {
        disconnect()
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            throw ELMError.connectionFailed("неверный порт")
        }
        let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
        connection = conn
        do {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                var done = false
                func finish(_ r: Result<Void, Error>) {
                    if done { return }
                    done = true
                    conn.stateUpdateHandler = nil
                    cont.resume(with: r)
                }
                conn.stateUpdateHandler = { state in
                    switch state {
                    case .ready:
                        finish(.success(()))
                    case .failed(let e), .waiting(let e):
                        finish(.failure(ELMError.connectionFailed(e.localizedDescription)))
                    default: break
                    }
                }
                queue.asyncAfter(deadline: .now() + timeout) { finish(.failure(ELMError.timeout)) }
                conn.start(queue: queue)
            }
        } catch {
            conn.cancel()
            connection = nil
            throw error
        }
    }

    func disconnect() {
        connection?.cancel()
        connection = nil
    }

    // MARK: - Низкий уровень

    func send(_ command: String, timeout: TimeInterval = 4) async throws -> String {
        guard let conn = connection else { throw ELMError.notConnected }
        queue.sync { buffer = "" }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            conn.send(content: (command + "\r").data(using: .ascii),
                      completion: .contentProcessed { err in
                if let err { cont.resume(throwing: err) } else { cont.resume() }
            })
        }
        return try await readUntilPrompt(conn, timeout: timeout)
    }

    private func readUntilPrompt(_ conn: NWConnection, timeout: TimeInterval) async throws -> String {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
            var finished = false
            func finish(_ r: Result<String, Error>) {
                if finished { return }
                finished = true
                cont.resume(with: r)
            }
            queue.asyncAfter(deadline: .now() + timeout) { finish(.failure(ELMError.timeout)) }

            func receiveMore() {
                conn.receive(minimumIncompleteLength: 1, maximumLength: 1024) { [weak self] data, _, isComplete, error in
                    guard let self, !finished else { return }
                    if let error { finish(.failure(error)); return }
                    if let data, let s = String(data: data, encoding: .ascii) { self.buffer += s }
                    if self.buffer.contains(">") { finish(.success(self.buffer)); return }
                    if isComplete { finish(.failure(ELMError.notConnected)); return }
                    receiveMore()
                }
            }
            receiveMore()
        }
    }

    // MARK: - Разбор

    static func lines(_ raw: String) -> [String] {
        raw.replacingOccurrences(of: ">", with: "")
            .replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    static func hexBytes(_ hex: String) -> [UInt8] {
        var result: [UInt8] = []
        var idx = hex.startIndex
        while idx < hex.endIndex {
            guard let next = hex.index(idx, offsetBy: 2, limitedBy: hex.endIndex),
                  let b = UInt8(hex[idx..<next], radix: 16) else { break }
            result.append(b)
            idx = next
        }
        return result
    }

    // MARK: - Высокий уровень

    /// Инициализация адаптера. Возвращает строку версии (ELM327 v1.5 и т.п.).
    func initialize() async throws -> String {
        let v = try await send("ATZ", timeout: 5)
        for cmd in ["ATE0", "ATL0", "ATS0", "ATH0", "ATAT1", "ATSP0"] {
            _ = try await send(cmd)
        }
        return Self.lines(v).last ?? "ELM327"
    }

    /// Запрос PID режима 01. Возвращает только байты данных.
    func queryPID(_ pid: String, timeout: TimeInterval = 4) async throws -> [UInt8] {
        let raw = try await send("01" + pid, timeout: timeout)
        let prefix = "41" + pid
        for line in Self.lines(raw) {
            let hex = line.replacingOccurrences(of: " ", with: "").uppercased()
            if hex.contains("NODATA") || hex.contains("UNABLE") || hex.contains("ERROR") || hex.contains("?") {
                throw ELMError.noData
            }
            if hex.hasPrefix(prefix) {
                return Self.hexBytes(String(hex.dropFirst(prefix.count)))
            }
        }
        throw ELMError.noData
    }

    /// Какие PID поддерживает ЭБУ (маски 00/20/40).
    func supportedPIDs() async throws -> Set<String> {
        var result = Set<String>()
        var base = 0x00
        while base <= 0x40 {
            let pid = String(format: "%02X", base)
            guard let bytes = try? await queryPID(pid, timeout: 12), bytes.count >= 4 else { break }
            for i in 0..<4 {
                for j in 0..<8 where bytes[i] & (0x80 >> UInt8(j)) != 0 {
                    result.insert(String(format: "%02X", base + i * 8 + j + 1))
                }
            }
            if !result.contains(String(format: "%02X", base + 0x20)) { break }
            base += 0x20
        }
        if result.isEmpty { throw ELMError.noData }
        return result
    }

    /// Напряжение на разъёме OBD (измеряет сам адаптер).
    func batteryVoltage() async throws -> Double {
        let raw = try await send("ATRV")
        for line in Self.lines(raw) {
            let s = line.uppercased().replacingOccurrences(of: "V", with: "")
            if let v = Double(s) { return v }
        }
        throw ELMError.noData
    }

    /// Чтение сохранённых кодов неисправностей (режим 03).
    func readDTCs() async throws -> [DTC] {
        let proto = Self.lines(try await send("ATDPN")).last?.uppercased() ?? ""
        let isCAN = proto.last.map { "6789".contains($0) } ?? false   // у Mazda 3 BK — CAN (протокол 6)

        let raw = try await send("03", timeout: 8)
        var bytes: [UInt8] = []
        for line in Self.lines(raw) {
            var hex = line.replacingOccurrences(of: " ", with: "").uppercased()
            if hex.contains("NODATA") { return [] }
            if let colon = hex.firstIndex(of: ":") {          // многокадровый ответ "0: 43 ..."
                hex = String(hex[hex.index(after: colon)...])
            } else if hex.count <= 3 {                         // заголовок длины
                continue
            }
            bytes += Self.hexBytes(hex)
        }
        guard bytes.first == 0x43 else { return [] }
        bytes.removeFirst()
        if isCAN, !bytes.isEmpty { bytes.removeFirst() }       // байт «количество кодов»

        var result: [DTC] = []
        var i = 0
        while i + 1 < bytes.count {
            if let code = DTCDecoder.decode(b1: bytes[i], b2: bytes[i + 1]) {
                result.append(DTC(code: code))
            }
            i += 2
        }
        return result
    }

    /// Сброс ошибок (режим 04). Также гасит Check Engine.
    func clearDTCs() async throws {
        let raw = try await send("04", timeout: 6)
        guard raw.contains("44") else { throw ELMError.noData }
    }
}
