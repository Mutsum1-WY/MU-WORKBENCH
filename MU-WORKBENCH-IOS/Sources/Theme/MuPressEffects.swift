import SwiftUI
import UIKit

enum MuHaptic {
    static func light() {
        let g = UIImpactFeedbackGenerator(style: .light)
        g.impactOccurred()
    }
    static func medium() {
        let g = UIImpactFeedbackGenerator(style: .medium)
        g.impactOccurred()
    }
}

struct MuTactileButtonStyle: ButtonStyle {
    @Environment(\.muColors) private var mu
    var haptic: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        let p = configuration.isPressed
        let sx: CGFloat = {
            guard p else { return 1 }
            switch mu.style {
            case .p5r: return 0.93
            case .p3r: return 0.945
            case .ios, .glass: return 0.96
            case .minimal, .oled: return 0.97
            case .bento: return 0.95
            case .brutal, .construct: return 1.0
            case .clay: return 1.035
            }
        }()
        let sy: CGFloat = (p && mu.style == .clay) ? 0.93 : sx
        let dx: CGFloat = (p && (mu.style == .brutal || mu.style == .construct)) ? 2.5 : 0
        let dy: CGFloat = {
            guard p else { return 0 }
            switch mu.style {
            case .brutal, .construct: return 2.5
            case .p5r: return 1.5
            default: return 0
            }
        }()
        let rot: Double = (p && mu.style == .p5r) ? -0.7 : 0
        let anim: Animation = {
            switch mu.style {
            case .clay: return .spring(response: 0.28, dampingFraction: 0.45)
            case .p5r, .p3r, .bento: return .spring(response: 0.22, dampingFraction: 0.65)
            default: return .spring(response: 0.18, dampingFraction: 0.88)
            }
        }()

        return configuration.label
            .overlay(
                Group {
                    if p {
                        switch mu.style {
                        case .p5r:
                            mu.accent.opacity(0.22)
                                .overlay(Rectangle().stroke(Color.white.opacity(0.8), lineWidth: 1.5))
                        case .p3r:
                            mu.p3Cyan.opacity(0.20)
                                .overlay(Rectangle().stroke(mu.p3Cyan.opacity(0.75), lineWidth: 1.5))
                        case .glass:
                            Color.white.opacity(mu.isDark ? 0.12 : 0.22)
                        case .brutal:
                            mu.accent2.opacity(0.22)
                        case .construct:
                            mu.accent.opacity(0.20)
                                .overlay(alignment: .leading) {
                                    Rectangle().fill(mu.accent2).frame(width: 4)
                                }
                        case .minimal:
                            mu.ink.opacity(0.06)
                        case .oled:
                            mu.accent.opacity(0.14)
                        default:
                            Color.white.opacity(0.14)
                        }
                    }
                }
                .allowsHitTesting(false)
            )
            .scaleEffect(x: sx, y: sy)
            .offset(x: dx, y: dy)
            .rotationEffect(.degrees(rot))
            .animation(anim, value: p)
            .onChange(of: p) { newVal in
                if newVal && haptic { MuHaptic.light() }
            }
    }
}

struct MuTactileButton<Label: View>: View {
    var haptic: Bool = true
    var action: () -> Void
    @ViewBuilder var label: () -> Label

    var body: some View {
        Button(action: action) {
            label()
        }
        .buttonStyle(MuTactileButtonStyle(haptic: haptic))
    }
}
