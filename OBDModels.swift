import Foundation

struct PIDDef: Identifiable {
    let id: String          // hex PID, например "0C"
    let name: String
    let unit: String
    let min: Double
    let max: Double
    let bytes: Int
    let decode: ([UInt8]) -> Double
}

/// Стандартные PID OBD-II (SAE J1979). Мазда 3 BK отдаёт их по CAN 500 кбит/с.
enum PIDCatalog {
    static let rpm   = PIDDef(id: "0C", name: "Обороты", unit: "об/мин", min: 0, max: 7000, bytes: 2) {
        (Double($0[0]) * 256 + Double($0[1])) / 4
    }
    static let speed = PIDDef(id: "0D", name: "Скорость", unit: "км/ч", min: 0, max: 220, bytes: 1) {
        Double($0[0])
    }

    static let others: [PIDDef] = [
        PIDDef(id: "05", name: "Охлаждающая жидкость", unit: "°C", min: -40, max: 130, bytes: 1) { Double($0[0]) - 40 },
        PIDDef(id: "0F", name: "Воздух на впуске", unit: "°C", min: -40, max: 80, bytes: 1) { Double($0[0]) - 40 },
        PIDDef(id: "04", name: "Нагрузка двигателя", unit: "%", min: 0, max: 100, bytes: 1) { Double($0[0]) * 100 / 255 },
        PIDDef(id: "11", name: "Дроссель", unit: "%", min: 0, max: 100, bytes: 1) { Double($0[0]) * 100 / 255 },
        PIDDef(id: "10", name: "Расход воздуха MAF", unit: "г/с", min: 0, max: 100, bytes: 2) {
            (Double($0[0]) * 256 + Double($0[1])) / 100
        },
        PIDDef(id: "0B", name: "Давление впуска MAP", unit: "кПа", min: 0, max: 255, bytes: 1) { Double($0[0]) },
        PIDDef(id: "0E", name: "Угол опережения (УОЗ)", unit: "°", min: -64, max: 64, bytes: 1) { Double($0[0]) / 2 - 64 },
        PIDDef(id: "06", name: "Коррекция топлива (кратк.)", unit: "%", min: -25, max: 25, bytes: 1) { Double($0[0]) * 100 / 128 - 100 },
        PIDDef(id: "07", name: "Коррекция топлива (долг.)", unit: "%", min: -25, max: 25, bytes: 1) { Double($0[0]) * 100 / 128 - 100 },
        PIDDef(id: "42", name: "Напряжение ЭБУ", unit: "В", min: 0, max: 16, bytes: 2) {
            (Double($0[0]) * 256 + Double($0[1])) / 1000
        },
        PIDDef(id: "2F", name: "Уровень топлива", unit: "%", min: 0, max: 100, bytes: 1) { Double($0[0]) * 100 / 255 },
    ]

    static var all: [PIDDef] { [rpm, speed] + others }
}

struct DTC: Identifiable {
    let id = UUID()
    let code: String
}

enum DTCDecoder {
    static func decode(b1: UInt8, b2: UInt8) -> String? {
        if b1 == 0 && b2 == 0 { return nil }
        let letters = ["P", "C", "B", "U"]
        let letter = letters[Int(b1 >> 6)]
        let digit = (b1 >> 4) & 0x3
        return letter + String(digit) + String(format: "%X%02X", b1 & 0x0F, b2)
    }
}
