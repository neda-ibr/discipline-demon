import DisciplineCore
import SwiftUI

/// The soft, calm palette: warm paper, white cards, and pastel blocks.
enum Theme {
    static let paper = Color(hex: "#FBF8F3")
    static let sidebar = Color(hex: "#F4EFE7")
    static let card = Color.white
    static let ink = Color(hex: "#3A3530")
    static let muted = Color(hex: "#8F877D")
    static let line = Color(hex: "#E9E2D7")
    static let accent = Color(hex: "#D9805F")

    static let hourHeight: CGFloat = 60
    static let snapMinutes = 15
    static let corner: CGFloat = 10

    /// Fill and ink for one kind of block.
    struct Tint {
        let fill: Color
        let ink: Color
    }

    static let task = Tint(fill: Color(hex: "#FBE4D8"), ink: Color(hex: "#C8714F"))
    static let fixedRoutine = Tint(fill: Color(hex: "#ECE6F8"), ink: Color(hex: "#8B78C9"))
    static let dailyRoutine = Tint(fill: Color(hex: "#E1EFE3"), ink: Color(hex: "#5F9B6C"))
    static let weeklyRoutine = Tint(fill: Color(hex: "#DFECF7"), ink: Color(hex: "#5E93C2"))

    static func tint(for kind: RoutineKind?) -> Tint {
        switch kind {
        case .flexibleDaily?: dailyRoutine
        case .weekly?: weeklyRoutine
        default: fixedRoutine
        }
    }

    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// A quiet white capsule button; `isOn` fills it with the accent.
struct SoftButtonStyle: ButtonStyle {
    var isOn = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.rounded(13, .medium))
            .foregroundStyle(isOn ? Color.white : Theme.ink)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(isOn ? Theme.accent : Theme.card, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? Color.clear : Theme.line))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

/// A round white icon button.
struct SoftIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .frame(width: 30, height: 30)
            .background(Theme.card, in: Circle())
            .overlay(Circle().strokeBorder(Theme.line))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Circle())
    }
}

/// Rounded section title for the sidebar, with an optional count.
struct SectionTitle: View {
    let text: String
    var count = 0

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(text).font(Theme.rounded(17, .semibold)).foregroundStyle(Theme.ink)
            if count > 0 {
                Text("\(count)").font(Theme.rounded(12, .medium)).foregroundStyle(Theme.muted)
            }
            Spacer()
        }
    }
}

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(s, radix: 16) ?? 0x4A90E2
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension Color {
    /// "#RRGGBB" in sRGB.
    var hexString: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .systemBlue
        return String(format: "#%02X%02X%02X", Int(c.redComponent * 255), Int(c.greenComponent * 255), Int(c.blueComponent * 255))
    }
}
