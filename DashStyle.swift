import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

enum ZoneRole { case good, warn, bad }

struct Palette {
    var text: Color
    var sub: Color
    var accent: Color
    var track: Color
    var good: Color
    var warn: Color
    var bad: Color
    var design: Font.Design
    var weight: Font.Weight
    var italic: Bool = false
    var upper: Bool = false
    var glow: Bool = false
    var squareBars: Bool = false

    func color(_ r: ZoneRole) -> Color {
        switch r {
        case .good: return good
        case .warn: return warn
        case .bad: return bad
        }
    }
}

struct CutCornerShape: Shape {
    var cut: CGFloat = 12
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + cut, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - cut))
        p.addLine(to: CGPoint(x: r.maxX - cut, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + cut))
        p.closeSubpath()
        return p
    }
}

struct GridLines: View {
    var step: CGFloat
    var color: Color
    var vertical: Bool = true

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            if vertical {
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            ctx.stroke(path, with: .color(color), lineWidth: 1)
        }
    }
}

/// 10 стилей: от футуристичного до минимализма.
enum DashStyle: Int, CaseIterable, Identifiable {
    case neon, hud, sport, glass, retro, lcd, oled, cards, blueprint, minimal

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .neon: return "Неон (футуризм)"
        case .hud: return "HUD-проекция"
        case .sport: return "Спорт-карбон"
        case .glass: return "Стекло"
        case .retro: return "Ретро-янтарь"
        case .lcd: return "LCD-дисплей"
        case .oled: return "OLED-тёмный"
        case .cards: return "Светлые карточки"
        case .blueprint: return "Чертёж"
        case .minimal: return "Минимализм"
        }
    }

    var palette: Palette {
        switch self {
        case .neon:
            return Palette(text: Color(hex: 0xE8FBFF), sub: Color(hex: 0x6FB7D1), accent: Color(hex: 0x00E5FF),
                           track: Color(hex: 0x00E5FF, alpha: 0.15),
                           good: Color(hex: 0x00FFA3), warn: Color(hex: 0xFFE600), bad: Color(hex: 0xFF2E63),
                           design: .monospaced, weight: .bold, upper: true, glow: true)
        case .hud:
            return Palette(text: Color(hex: 0x39FF6A), sub: Color(hex: 0x1FA84A), accent: Color(hex: 0x39FF6A),
                           track: Color(hex: 0x39FF6A, alpha: 0.18),
                           good: Color(hex: 0x39FF6A), warn: Color(hex: 0xFFD400), bad: Color(hex: 0xFF3B30),
                           design: .monospaced, weight: .medium, upper: true, glow: true, squareBars: true)
        case .sport:
            return Palette(text: .white, sub: Color(hex: 0xA0A0A0), accent: Color(hex: 0xE10600),
                           track: Color.white.opacity(0.12),
                           good: Color(hex: 0x2ECC71), warn: Color(hex: 0xF1C40F), bad: Color(hex: 0xFF2A1F),
                           design: .default, weight: .heavy, italic: true, upper: true)
        case .glass:
            return Palette(text: .white, sub: Color.white.opacity(0.75), accent: .white,
                           track: Color.white.opacity(0.22),
                           good: Color(hex: 0x5CFFB0), warn: Color(hex: 0xFFE066), bad: Color(hex: 0xFF6B81),
                           design: .rounded, weight: .semibold)
        case .retro:
            return Palette(text: Color(hex: 0xFFB43A), sub: Color(hex: 0xB07A2A), accent: Color(hex: 0xFFB43A),
                           track: Color(hex: 0xFFB43A, alpha: 0.18),
                           good: Color(hex: 0x8BC34A), warn: Color(hex: 0xFFB300), bad: Color(hex: 0xE53935),
                           design: .monospaced, weight: .regular, upper: true, glow: true)
        case .lcd:
            return Palette(text: Color(hex: 0x1B2A12), sub: Color(hex: 0x3F5230), accent: Color(hex: 0x1B2A12),
                           track: Color(hex: 0x1B2A12, alpha: 0.18),
                           good: Color(hex: 0x2E6B1E), warn: Color(hex: 0x8A6A00), bad: Color(hex: 0x9B1C1C),
                           design: .monospaced, weight: .bold, upper: true, squareBars: true)
        case .oled:
            return Palette(text: .white, sub: Color(hex: 0x8E8E93), accent: Color(hex: 0x0A84FF),
                           track: Color.white.opacity(0.12),
                           good: Color(hex: 0x30D158), warn: Color(hex: 0xFFD60A), bad: Color(hex: 0xFF453A),
                           design: .default, weight: .light)
        case .cards:
            return Palette(text: .primary, sub: .secondary, accent: Color(hex: 0x0A84FF),
                           track: Color.gray.opacity(0.22),
                           good: Color(hex: 0x34C759), warn: Color(hex: 0xFF9500), bad: Color(hex: 0xFF3B30),
                           design: .rounded, weight: .bold)
        case .blueprint:
            return Palette(text: .white, sub: Color.white.opacity(0.7), accent: .white,
                           track: Color.white.opacity(0.2),
                           good: Color(hex: 0x7CFFB2), warn: Color(hex: 0xFFE066), bad: Color(hex: 0xFF8A80),
                           design: .monospaced, weight: .regular, upper: true, squareBars: true)
        case .minimal:
            return Palette(text: Color(hex: 0x111111), sub: Color(hex: 0x7A7A7A), accent: Color(hex: 0x111111),
                           track: Color.black.opacity(0.10),
                           good: Color(hex: 0x2E7D32), warn: Color(hex: 0xF9A825), bad: Color(hex: 0xC62828),
                           design: .default, weight: .light, squareBars: true)
        }
    }

    @ViewBuilder
    func screenBackground() -> some View {
        switch self {
        case .neon:
            ZStack {
                LinearGradient(colors: [Color(hex: 0x03040C), Color(hex: 0x0B0628), Color(hex: 0x14093A)],
                               startPoint: .top, endPoint: .bottom)
                GridLines(step: 34, color: Color.cyan.opacity(0.07))
            }
        case .hud:
            ZStack {
                Color.black
                GridLines(step: 4, color: Color.green.opacity(0.05), vertical: false)
            }
        case .sport:
            ZStack {
                LinearGradient(colors: [Color(hex: 0x0B0B0B), Color(hex: 0x1C1C1E)], startPoint: .top, endPoint: .bottom)
                GridLines(step: 6, color: Color.white.opacity(0.025))
                RadialGradient(colors: [Color(hex: 0xE10600, alpha: 0.28), .clear], center: .top, startRadius: 10, endRadius: 420)
            }
        case .glass:
            ZStack {
                LinearGradient(colors: [Color(hex: 0x4A1D7A), Color(hex: 0x1E3C72), Color(hex: 0x0F7B8A)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(Color(hex: 0xFF4D8D)).frame(width: 280, height: 280).blur(radius: 80).offset(x: -130, y: -240)
                Circle().fill(Color(hex: 0x38E8FF)).frame(width: 300, height: 300).blur(radius: 90).offset(x: 140, y: 260)
            }
        case .retro:
            RadialGradient(colors: [Color(hex: 0x2E1C0F), Color(hex: 0x0D0704)], center: .center, startRadius: 20, endRadius: 650)
        case .lcd:
            Color(hex: 0x8FA37C)
        case .oled:
            Color.black
        case .cards:
            Color(UIColor.systemGroupedBackground)
        case .blueprint:
            ZStack {
                Color(hex: 0x0B3D91)
                GridLines(step: 24, color: Color.white.opacity(0.10))
            }
        case .minimal:
            Color(hex: 0xFAFAFA)
        }
    }

    @ViewBuilder
    func tileBackground() -> some View {
        switch self {
        case .neon:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: 0x0A1128, alpha: 0.85))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x00E5FF), lineWidth: 1.5))
                .shadow(color: Color(hex: 0x00E5FF, alpha: 0.55), radius: 8)
        case .hud:
            CutCornerShape(cut: 14).fill(Color.black.opacity(0.45))
                .overlay(CutCornerShape(cut: 14).stroke(Color(hex: 0x39FF6A), lineWidth: 1.2))
        case .sport:
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x2B2B2E), Color(hex: 0x121214)], startPoint: .top, endPoint: .bottom))
                .overlay(HStack { Rectangle().fill(Color(hex: 0xE10600)).frame(width: 5); Spacer() }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous)))
        case .glass:
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.3), lineWidth: 1))
        case .retro:
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x24150B), Color(hex: 0x120A05)], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: 0x7A5230), lineWidth: 3))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x2A1A0E), lineWidth: 1).padding(5))
        case .lcd:
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(hex: 0xB4C49F))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color(hex: 0x25331A), lineWidth: 2))
        case .oled:
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(white: 0.09))
        case .cards:
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(UIColor.secondarySystemGroupedBackground))
                .shadow(color: Color.black.opacity(0.08), radius: 8, y: 3)
        case .blueprint:
            Rectangle().fill(Color.white.opacity(0.04))
                .overlay(Rectangle().stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.2, dash: [6, 4])))
        case .minimal:
            VStack(spacing: 0) {
                Spacer()
                Rectangle().fill(Color.black.opacity(0.15)).frame(height: 1)
            }
        }
    }
}
