import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    // The website's palette (globals.css).
    static let page = Color(hex: 0xFBFAF8)
    static let ink = Color(hex: 0x1C1917)
    static let edge = Color(hex: 0xE7E5E4)
    static let muted = Color(hex: 0x78716C)
}

/// Card tints matching src/lib/kinds.ts.
struct Tint {
    let fill, border, chip, chipText: Color

    static func of(_ kind: String) -> Tint {
        func t(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32) -> Tint {
            Tint(fill: Color(hex: a), border: Color(hex: b), chip: Color(hex: c), chipText: Color(hex: d))
        }
        return switch kind {
        case "flight": t(0xF0F9FF, 0xBAE6FD, 0xE0F2FE, 0x0C4A6E)
        case "train": t(0xECFDF5, 0xA7F3D0, 0xD1FAE5, 0x064E3B)
        case "hotel": t(0xF5F3FF, 0xDDD6FE, 0xEDE9FE, 0x4C1D95)
        case "car": t(0xFFFBEB, 0xFDE68A, 0xFEF3C7, 0x78350F)
        case "ferry": t(0xECFEFF, 0xA5F3FC, 0xCFFAFE, 0x164E63)
        case "activity": t(0xFDF2F8, 0xFBCFE8, 0xFCE7F3, 0x831843)
        case "pet": t(0xF0FDFA, 0x99F6E4, 0xCCFBF1, 0x134E4A)
        default: t(0xFFFFFF, 0xE7E5E4, 0xF1F5F9, 0x0F172A)
        }
    }
}

extension View {
    func card(fill: Color = .white, border: Color = .edge) -> some View {
        background(fill, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(border))
    }
}

struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(.caption.weight(.medium)).tracking(0.5).foregroundStyle(Color.muted)
    }
}

struct Badge: View {
    let companion: Companion
    var body: some View {
        let (fill, text): (UInt32, UInt32) = switch companion.id {
        case "xiao": (0xFFE4E6, 0x9F1239)
        case "hanyang": (0xE0F2FE, 0x075985)
        case "zero": (0xCCFBF1, 0x115E59)
        case "totoro": (0xECFCCB, 0x3F6212)
        default: (0xF5F5F4, 0x44403C)
        }
        Text(companion.initial)
            .font(.caption2.bold())
            .frame(minWidth: 20, minHeight: 20)
            .foregroundStyle(Color(hex: text))
            .background(Color(hex: fill), in: .circle)
            .accessibilityLabel(companion.name)
    }
}
