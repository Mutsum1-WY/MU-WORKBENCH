import SwiftUI
import CoreText

enum UiSkin { case p5r, p3r, ios }

enum MuFontLoader {
    private static var didRegister = false

    static func registerAll() {
        guard !didRegister else { return }
        didRegister = true
        let urls = (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "fonts") ?? [])
            + (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

struct MuThemeFontSpec {
    let displayName: String?
    let bodyName: String?
    let numName: String?
    let label: String

    func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        if let name = displayName { return .custom(name, size: size) }
        return .system(size: size, weight: weight)
    }

    func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if let name = bodyName { return .custom(name, size: size) }
        return .system(size: size, weight: weight)
    }

    func num(_ size: CGFloat, weight: Font.Weight = .black) -> Font {
        if let name = numName { return .custom(name, size: size) }
        return .system(size: size, weight: weight)
    }
}

func muThemeFontSpec(style: ThemeStyle) -> MuThemeFontSpec {
    switch style {
    case .p5r:
        return MuThemeFontSpec(displayName: "SmileySans-Oblique", bodyName: "SmileySans-Oblique", numName: "SmileySans-Oblique", label: "得意黑 · 斜切锐角")
    case .p3r:
        return MuThemeFontSpec(displayName: "ChakraPetch-Bold", bodyName: "ChakraPetch-SemiBold", numName: "ChakraPetch-BoldItalic", label: "Chakra Petch · 科幻棱角")
    case .ios:
        return MuThemeFontSpec(displayName: nil, bodyName: nil, numName: nil, label: "系统原生 · SF Pro")
    case .minimal:
        return MuThemeFontSpec(displayName: "ZCOOLXiaoWei-Regular", bodyName: "ZCOOLXiaoWei-Regular", numName: "PlayfairDisplay-SemiBold", label: "站酷小薇 + Playfair · 杂志衬线")
    case .glass:
        return MuThemeFontSpec(displayName: "OutfitThin-Medium", bodyName: "OutfitThin-Light", numName: "OutfitThin-Medium", label: "Outfit · 轻盈空气几何")
    case .bento:
        return MuThemeFontSpec(displayName: "SpaceGroteskLight-Bold", bodyName: "SpaceGroteskLight-Medium", numName: "SpaceGroteskLight-Bold", label: "Space Grotesk · 现代几何")
    case .brutal:
        return MuThemeFontSpec(displayName: "ZCOOLKuaiLe-Regular", bodyName: "ZCOOLKuaiLe-Regular", numName: "SpaceGroteskLight-Bold", label: "站酷快乐 + Space Grotesk · 街头波普")
    case .clay:
        return MuThemeFontSpec(displayName: "ZCOOLQingKeHuangYou-Regular", bodyName: "ZCOOLQingKeHuangYou-Regular", numName: "FredokaLight-SemiBold", label: "站酷庆科黄油 + Fredoka · 圆润软萌")
    case .oled:
        return MuThemeFontSpec(displayName: "JetBrainsMono-Bold", bodyName: "JetBrainsMono-Medium", numName: "JetBrainsMono-Bold", label: "JetBrains Mono · 极客等宽")
    case .construct:
        return MuThemeFontSpec(displayName: "AlimamaShuHeiTi", bodyName: "AlimamaShuHeiTi", numName: "RussoOne-Regular", label: "阿里妈妈数黑 + Russo One · 先锋工业")
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    init(argb: UInt32) {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

struct MuColors {
    let style: ThemeStyle
    let skin: UiSkin
    let isDark: Bool
    let accent: Color
    let accent2: Color
    let accent3: Color
    let accentInk: Color
    let accentSoft: Color
    let paper: Color
    let paper2: Color
    let surface1: Color
    let surface2: Color
    let surface3: Color
    let ink: Color
    let ink2: Color
    let ink3: Color
    let line: Color
    let line2: Color
    let chrome: Color
    let chrome2: Color
    let chromeInk: Color
    let chromeSoft: Color
    let p3Cyan: Color
    let p3Pink: Color
    let p3Deep: Color
    let ok: Color
    let warn: Color
    let danger: Color
    let hardShadowColor: Color
    let cardRadius: CGFloat
    let cardBorderWidth: CGFloat
    let hardShadowDp: CGFloat

    var fontSpec: MuThemeFontSpec { muThemeFontSpec(style: style) }
    func displayFont(_ size: CGFloat, weight: Font.Weight = .bold) -> Font { fontSpec.display(size, weight: weight) }
    func bodyFont(_ size: CGFloat, weight: Font.Weight = .regular) -> Font { fontSpec.body(size, weight: weight) }
    func numFont(_ size: CGFloat, weight: Font.Weight = .black) -> Font { fontSpec.num(size, weight: weight) }
}

private struct MuColorsKey: EnvironmentKey {
    static let defaultValue = buildMuColors(style: .p5r, accentStyle: .blue, isDark: false)
}

extension EnvironmentValues {
    var muColors: MuColors {
        get { self[MuColorsKey.self] }
        set { self[MuColorsKey.self] = newValue }
    }
}

func buildMuColors(style: ThemeStyle, accentStyle: AccentStyle, isDark: Bool) -> MuColors {
    let skin: UiSkin = (style == .p5r) ? .p5r : (style == .p3r ? .p3r : .ios)

    let (acc, acc2, acc3): (Color, Color, Color) = {
        switch accentStyle {
        case .blue:
            switch style {
            case .ios: return (Color(hex: 0x007AFF), Color(hex: 0x5AC8FA), Color(hex: 0x0056B3))
            case .p3r: return (Color(hex: 0x015FCC), Color(hex: 0x16CFFB), Color(hex: 0x014CA3))
            case .p5r: return (Color(hex: 0xE4002B), Color(hex: 0xFF3355), Color(hex: 0xB3001F))
            case .minimal:
                return isDark
                    ? (Color(hex: 0x5A5A5E), Color(hex: 0x9A9AA0), Color(hex: 0x3A3A3C))
                    : (Color(hex: 0x2B2B2B), Color(hex: 0x6B6B6B), Color(hex: 0x111111))
            case .glass: return (Color(hex: 0x6C5CE7), Color(hex: 0x00C2FF), Color(hex: 0x4B3FC4))
            case .bento: return (Color(hex: 0xFF6B35), Color(hex: 0xFFB627), Color(hex: 0xD9480F))
            case .brutal: return (Color(hex: 0xFF3D7F), Color(hex: 0xFFE600), Color(hex: 0xC2185B))
            case .clay: return (Color(hex: 0x7C6CF2), Color(hex: 0xFF9EC7), Color(hex: 0x5A4BD1))
            case .oled: return (Color(hex: 0x0A84FF), Color(hex: 0x64D2FF), Color(hex: 0x0060DF))
            case .construct: return (Color(hex: 0xD62828), Color(hex: 0xE8A317), Color(hex: 0x9E1818))
            }
        case .red: return (Color(hex: 0xE4002B), Color(hex: 0xFF5C70), Color(hex: 0xB3001F))
        case .cyan: return (Color(hex: 0x0D7F86), Color(hex: 0x14B8A6), Color(hex: 0x09575C))
        case .violet: return (Color(hex: 0x5B32C9), Color(hex: 0x8B5CF6), Color(hex: 0x3E208E))
        case .mint: return (Color(hex: 0x0F7A4F), Color(hex: 0x22C55E), Color(hex: 0x0A5436))
        case .sunset: return (Color(hex: 0xD94A1E), Color(hex: 0xF59E0B), Color(hex: 0x9C3211))
        case .rose: return (Color(hex: 0xC2185B), Color(hex: 0xFB7185), Color(hex: 0x8A0E40))
        case .p3blue: return (Color(hex: 0x015FCC), Color(hex: 0x16CFFB), Color(hex: 0x014CA3))
        }
    }()

    let p3Cyan = Color(hex: 0x16CFFB)
    let p3Pink = Color(hex: 0xFD77D9)
    let p3Deep = Color(hex: 0x031F64)

    switch style {
    case .ios:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc, accentSoft: acc.opacity(0.13),
                paper: Color(hex: 0xF2F2F7), paper2: Color(hex: 0xE5E5EA),
                surface1: .white, surface2: Color(hex: 0xF9F9FB), surface3: Color(hex: 0xEEEEF4),
                ink: Color(hex: 0x1C1C1E), ink2: Color(hex: 0x3A3A3C), ink3: Color(hex: 0x8E8E93),
                line: Color(argb: 0x1C3C3C43), line2: Color(argb: 0x2E3C3C43),
                chrome: Color(argb: 0xF5FAFAFC), chrome2: .white, chromeInk: Color(hex: 0x1C1C1E), chromeSoft: Color(hex: 0x6C6C70),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x34C759), warn: Color(hex: 0xFF9500), danger: Color(hex: 0xFF3B30),
                hardShadowColor: .clear,
                cardRadius: 18, cardBorderWidth: 0.75, hardShadowDp: 0
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.22),
                paper: .black, paper2: Color(hex: 0x1C1C1E),
                surface1: Color(hex: 0x1C1C1E), surface2: Color(hex: 0x2C2C2E), surface3: Color(hex: 0x3A3A3C),
                ink: .white, ink2: Color(argb: 0xD1EBEBF5), ink3: Color(hex: 0x8E8E93),
                line: Color(argb: 0x1EFFFFFF), line2: Color(argb: 0x30FFFFFF),
                chrome: Color(argb: 0xF51C1C1E), chrome2: Color(hex: 0x2C2C2E), chromeInk: .white, chromeSoft: Color(hex: 0x98989D),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x30D158), warn: Color(hex: 0xFF9F0A), danger: Color(hex: 0xFF453A),
                hardShadowColor: .clear,
                cardRadius: 18, cardBorderWidth: 0.75, hardShadowDp: 0
            )

    case .p3r:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc3, accentSoft: acc.opacity(0.12),
                paper: Color(hex: 0xEEF4FD), paper2: Color(hex: 0xE2ECFB),
                surface1: .white, surface2: Color(hex: 0xF6FAFF), surface3: Color(hex: 0xE9F1FE),
                ink: Color(hex: 0x031F64), ink2: Color(hex: 0x27467E), ink3: Color(hex: 0x5D6A88),
                line: Color(hex: 0xCBD9F1), line2: Color(argb: 0x2E031F64),
                chrome: Color(hex: 0x03164A), chrome2: Color(hex: 0x015FCC), chromeInk: .white, chromeSoft: Color(hex: 0xB8EAFF),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x057A4E), warn: Color(hex: 0xB45309), danger: Color(hex: 0xCF1F36),
                hardShadowColor: Color(argb: 0x1C031F64),
                cardRadius: 7, cardBorderWidth: 1, hardShadowDp: 3
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.24),
                paper: Color(hex: 0x020B20), paper2: Color(hex: 0x051530),
                surface1: Color(hex: 0x0A1E42), surface2: Color(hex: 0x0D2450), surface3: Color(hex: 0x10295A),
                ink: .white, ink2: Color(hex: 0xCFE2FF), ink3: Color(hex: 0x8DABDA),
                line: Color(hex: 0x26457E), line2: Color(argb: 0x428CC3FF),
                chrome: Color(hex: 0x03164A), chrome2: Color(hex: 0x0148A6), chromeInk: .white, chromeSoft: Color(hex: 0xB8EAFF),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x4BE3A2), warn: Color(hex: 0xFFC24D), danger: Color(hex: 0xFF5C74),
                hardShadowColor: Color(argb: 0x80000412),
                cardRadius: 7, cardBorderWidth: 1, hardShadowDp: 3
            )

    case .p5r:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc3, accentSoft: acc.opacity(0.12),
                paper: Color(hex: 0xF7F4EC), paper2: Color(hex: 0xECE7DA),
                surface1: .white, surface2: Color(hex: 0xFAF8F2), surface3: Color(hex: 0xE5DFD0),
                ink: Color(hex: 0x0B0B0C), ink2: Color(hex: 0x2C2C30), ink3: Color(hex: 0x6B6860),
                line: Color(hex: 0x0B0B0C), line2: Color(argb: 0x4D0B0B0C),
                chrome: Color(hex: 0x0B0B0C), chrome2: Color(hex: 0x19191D), chromeInk: Color(hex: 0xF7F4EC), chromeSoft: Color(hex: 0xC4BEB0),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x0F7A4F), warn: Color(hex: 0xB45309), danger: Color(hex: 0xC1121F),
                hardShadowColor: Color(hex: 0x0B0B0C),
                cardRadius: 0, cardBorderWidth: 2, hardShadowDp: 4
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.22),
                paper: Color(hex: 0x0B0B0C), paper2: Color(hex: 0x17171A),
                surface1: Color(hex: 0x141416), surface2: Color(hex: 0x19191D), surface3: Color(hex: 0x232329),
                ink: Color(hex: 0xF2EFE6), ink2: Color(hex: 0xC9C4B8), ink3: Color(hex: 0x918C82),
                line: Color(hex: 0xF2EFE6), line2: Color(argb: 0x57F2EFE6),
                chrome: Color(hex: 0x0B0B0C), chrome2: Color(hex: 0x17171A), chromeInk: Color(hex: 0xF2EFE6), chromeSoft: Color(hex: 0x9E988D),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x22C55E), warn: Color(hex: 0xF59E0B), danger: Color(hex: 0xEF4444),
                hardShadowColor: acc,
                cardRadius: 0, cardBorderWidth: 2, hardShadowDp: 3
            )

    case .minimal:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: Color(hex: 0x111111), accentSoft: acc.opacity(0.10),
                paper: Color(hex: 0xFAFAFA), paper2: Color(hex: 0xF2F2F2),
                surface1: .white, surface2: Color(hex: 0xF7F7F7), surface3: Color(hex: 0xEDEDED),
                ink: Color(hex: 0x111111), ink2: Color(hex: 0x444444), ink3: Color(hex: 0x8A8A8A),
                line: Color(hex: 0xE6E6E6), line2: Color(hex: 0xD0D0D0),
                chrome: .white, chrome2: .white, chromeInk: Color(hex: 0x111111), chromeSoft: Color(hex: 0x8A8A8A),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x1F8A4C), warn: Color(hex: 0xB7791F), danger: Color(hex: 0xC62828),
                hardShadowColor: .clear,
                cardRadius: 4, cardBorderWidth: 1, hardShadowDp: 0
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: Color(hex: 0xE5E5E5), accentSoft: acc.opacity(0.18),
                paper: Color(hex: 0x0B0B0B), paper2: Color(hex: 0x141414),
                surface1: Color(hex: 0x121212), surface2: Color(hex: 0x1A1A1A), surface3: Color(hex: 0x242424),
                ink: Color(hex: 0xF2F2F2), ink2: Color(hex: 0xBDBDBD), ink3: Color(hex: 0x7A7A7A),
                line: Color(hex: 0x262626), line2: Color(hex: 0x3A3A3A),
                chrome: Color(hex: 0x0B0B0B), chrome2: Color(hex: 0x0B0B0B), chromeInk: Color(hex: 0xF2F2F2), chromeSoft: Color(hex: 0x7A7A7A),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x4ADE80), warn: Color(hex: 0xFBBF24), danger: Color(hex: 0xF87171),
                hardShadowColor: .clear,
                cardRadius: 4, cardBorderWidth: 1, hardShadowDp: 0
            )

    case .glass:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc3, accentSoft: acc.opacity(0.14),
                paper: Color(hex: 0xEEF0FF), paper2: Color(hex: 0xE4E7FB),
                surface1: .white, surface2: Color(hex: 0xF6F7FF), surface3: Color(hex: 0xE9EBFA),
                ink: Color(hex: 0x1B1B3A), ink2: Color(hex: 0x3D3F66), ink3: Color(hex: 0x7A7C9E),
                line: Color(argb: 0x1F1B1B3A), line2: Color(argb: 0x331B1B3A),
                chrome: Color(argb: 0xCCFFFFFF), chrome2: .white, chromeInk: Color(hex: 0x1B1B3A), chromeSoft: Color(hex: 0x7A7C9E),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x10B981), warn: Color(hex: 0xF59E0B), danger: Color(hex: 0xEF4444),
                hardShadowColor: .clear,
                cardRadius: 20, cardBorderWidth: 1, hardShadowDp: 0
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.24),
                paper: Color(hex: 0x0B0B1E), paper2: Color(hex: 0x14142B),
                surface1: Color(hex: 0x1A1A33), surface2: Color(hex: 0x222244), surface3: Color(hex: 0x2C2C52),
                ink: Color(hex: 0xF4F4FF), ink2: Color(hex: 0xC9CAEE), ink3: Color(hex: 0x8C8DB5),
                line: Color(argb: 0x26FFFFFF), line2: Color(argb: 0x40FFFFFF),
                chrome: Color(argb: 0xCC12122A), chrome2: Color(hex: 0x1A1A33), chromeInk: Color(hex: 0xF4F4FF), chromeSoft: Color(hex: 0x8C8DB5),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x34D399), warn: Color(hex: 0xFBBF24), danger: Color(hex: 0xF87171),
                hardShadowColor: .clear,
                cardRadius: 20, cardBorderWidth: 1, hardShadowDp: 0
            )

    case .bento:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc3, accentSoft: acc.opacity(0.14),
                paper: Color(hex: 0xF3F1EC), paper2: Color(hex: 0xEAE7E0),
                surface1: .white, surface2: Color(hex: 0xFAF8F4), surface3: Color(hex: 0xEFECE5),
                ink: Color(hex: 0x1A1A1A), ink2: Color(hex: 0x4A4A4A), ink3: Color(hex: 0x8C8880),
                line: Color(argb: 0x14000000), line2: Color(argb: 0x24000000),
                chrome: Color(hex: 0xF3F1EC), chrome2: .white, chromeInk: Color(hex: 0x1A1A1A), chromeSoft: Color(hex: 0x8C8880),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x2F9E44), warn: Color(hex: 0xF08C00), danger: Color(hex: 0xE03131),
                hardShadowColor: .clear,
                cardRadius: 22, cardBorderWidth: 0, hardShadowDp: 0
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.22),
                paper: Color(hex: 0x111111), paper2: Color(hex: 0x1A1A1A),
                surface1: Color(hex: 0x1C1C1E), surface2: Color(hex: 0x232325), surface3: Color(hex: 0x2C2C2E),
                ink: Color(hex: 0xF5F5F5), ink2: Color(hex: 0xC7C7C7), ink3: Color(hex: 0x8E8E8E),
                line: Color(argb: 0x1AFFFFFF), line2: Color(argb: 0x2EFFFFFF),
                chrome: Color(hex: 0x111111), chrome2: Color(hex: 0x1C1C1E), chromeInk: Color(hex: 0xF5F5F5), chromeSoft: Color(hex: 0x8E8E8E),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x51CF66), warn: Color(hex: 0xFFA94D), danger: Color(hex: 0xFF6B6B),
                hardShadowColor: .clear,
                cardRadius: 22, cardBorderWidth: 0, hardShadowDp: 0
            )

    case .brutal:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc3, accentSoft: acc.opacity(0.16),
                paper: Color(hex: 0xFFF6E0), paper2: Color(hex: 0xFFE9B8),
                surface1: .white, surface2: Color(hex: 0xFFFBEF), surface3: Color(hex: 0xFFE9B8),
                ink: Color(hex: 0x111111), ink2: Color(hex: 0x2A2A2A), ink3: Color(hex: 0x5C5C5C),
                line: Color(hex: 0x111111), line2: Color(argb: 0x66111111),
                chrome: Color(hex: 0xFFE600), chrome2: Color(hex: 0xFFE600), chromeInk: Color(hex: 0x111111), chromeSoft: Color(hex: 0x3A3A3A),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x00C46A), warn: Color(hex: 0xFF8A00), danger: Color(hex: 0xFF2E2E),
                hardShadowColor: Color(hex: 0x111111),
                cardRadius: 10, cardBorderWidth: 2.5, hardShadowDp: 4
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.22),
                paper: Color(hex: 0x161616), paper2: Color(hex: 0x222222),
                surface1: Color(hex: 0x1F1F1F), surface2: Color(hex: 0x262626), surface3: Color(hex: 0x333333),
                ink: Color(hex: 0xFFF6E0), ink2: Color(hex: 0xE6DCC4), ink3: Color(hex: 0xA8A08C),
                line: Color(hex: 0xFFF6E0), line2: Color(argb: 0x66FFF6E0),
                chrome: Color(hex: 0x111111), chrome2: Color(hex: 0x111111), chromeInk: Color(hex: 0xFFE600), chromeSoft: Color(hex: 0xE6DCC4),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x22E584), warn: Color(hex: 0xFFA94D), danger: Color(hex: 0xFF5C5C),
                hardShadowColor: acc2,
                cardRadius: 10, cardBorderWidth: 2.5, hardShadowDp: 4
            )

    case .clay:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc3, accentSoft: acc.opacity(0.16),
                paper: Color(hex: 0xEFEAFB), paper2: Color(hex: 0xE6E0F7),
                surface1: Color(hex: 0xF8F5FF), surface2: Color(hex: 0xF2EEFC), surface3: Color(hex: 0xE8E2F8),
                ink: Color(hex: 0x2D2A4A), ink2: Color(hex: 0x55517A), ink3: Color(hex: 0x8F8BB0),
                line: Color(argb: 0x142D2A4A), line2: Color(argb: 0x242D2A4A),
                chrome: Color(hex: 0xEFEAFB), chrome2: Color(hex: 0xF8F5FF), chromeInk: Color(hex: 0x2D2A4A), chromeSoft: Color(hex: 0x8F8BB0),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x34C38F), warn: Color(hex: 0xFFB547), danger: Color(hex: 0xFF6B8B),
                hardShadowColor: Color(argb: 0x405A4BD1),
                cardRadius: 26, cardBorderWidth: 0, hardShadowDp: 0
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.24),
                paper: Color(hex: 0x1E1B2E), paper2: Color(hex: 0x25213A),
                surface1: Color(hex: 0x2A2640), surface2: Color(hex: 0x322D4C), surface3: Color(hex: 0x3B3558),
                ink: Color(hex: 0xF3F0FF), ink2: Color(hex: 0xCEC8EE), ink3: Color(hex: 0x9893BD),
                line: Color(argb: 0x1FFFFFFF), line2: Color(argb: 0x33FFFFFF),
                chrome: Color(hex: 0x1E1B2E), chrome2: Color(hex: 0x2A2640), chromeInk: Color(hex: 0xF3F0FF), chromeSoft: Color(hex: 0x9893BD),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x4ADE9F), warn: Color(hex: 0xFFC46B), danger: Color(hex: 0xFF8FA8),
                hardShadowColor: Color(argb: 0x80000000),
                cardRadius: 26, cardBorderWidth: 0, hardShadowDp: 0
            )

    case .oled:
        return MuColors(
            style: style, skin: skin, isDark: true,
            accent: acc, accent2: acc2, accent3: acc3,
            accentInk: acc2, accentSoft: acc.opacity(0.16),
            paper: .black, paper2: Color(hex: 0x0A0A0A),
            surface1: Color(hex: 0x0D0D0F), surface2: Color(hex: 0x151518), surface3: Color(hex: 0x1E1E22),
            ink: Color(hex: 0xEDEDED), ink2: Color(hex: 0xA8A8AD), ink3: Color(hex: 0x6B6B70),
            line: Color(argb: 0x14FFFFFF), line2: Color(argb: 0x24FFFFFF),
            chrome: .black, chrome2: .black, chromeInk: Color(hex: 0xEDEDED), chromeSoft: Color(hex: 0x6B6B70),
            p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
            ok: Color(hex: 0x30D158), warn: Color(hex: 0xFFD60A), danger: Color(hex: 0xFF453A),
            hardShadowColor: .clear,
            cardRadius: 16, cardBorderWidth: 0.75, hardShadowDp: 0
        )

    case .construct:
        return !isDark
            ? MuColors(
                style: style, skin: skin, isDark: false,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc3, accentSoft: acc.opacity(0.15),
                paper: Color(hex: 0xF1E8D6), paper2: Color(hex: 0xE5D8BE),
                surface1: Color(hex: 0xFBF6EA), surface2: Color(hex: 0xEFE4CE), surface3: Color(hex: 0xDFD1B4),
                ink: Color(hex: 0x111111), ink2: Color(hex: 0x2B2723), ink3: Color(hex: 0x645D52),
                line: Color(hex: 0x111111), line2: Color(argb: 0x66111111),
                chrome: Color(hex: 0x111111), chrome2: Color(hex: 0x23201D), chromeInk: Color(hex: 0xFBF6EA), chromeSoft: Color(hex: 0xD2C4A8),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x1E7E46), warn: Color(hex: 0xD98A00), danger: Color(hex: 0xC81D25),
                hardShadowColor: Color(hex: 0x111111),
                cardRadius: 0, cardBorderWidth: 2.5, hardShadowDp: 4
            )
            : MuColors(
                style: style, skin: skin, isDark: true,
                accent: acc, accent2: acc2, accent3: acc3,
                accentInk: acc2, accentSoft: acc.opacity(0.22),
                paper: Color(hex: 0x131210), paper2: Color(hex: 0x1D1B18),
                surface1: Color(hex: 0x1A1816), surface2: Color(hex: 0x26231F), surface3: Color(hex: 0x342F29),
                ink: Color(hex: 0xF5EDDC), ink2: Color(hex: 0xD4C9B3), ink3: Color(hex: 0x8E8473),
                line: Color(hex: 0xD8CCB4), line2: Color(argb: 0x66D8CCB4),
                chrome: Color(hex: 0x0D0C0B), chrome2: Color(hex: 0x1A1816), chromeInk: Color(hex: 0xF5EDDC), chromeSoft: Color(hex: 0xA89E8B),
                p3Cyan: p3Cyan, p3Pink: p3Pink, p3Deep: p3Deep,
                ok: Color(hex: 0x34C77B), warn: Color(hex: 0xF0B429), danger: Color(hex: 0xFF4D4F),
                hardShadowColor: acc,
                cardRadius: 0, cardBorderWidth: 2.5, hardShadowDp: 4
            )
    }
}
