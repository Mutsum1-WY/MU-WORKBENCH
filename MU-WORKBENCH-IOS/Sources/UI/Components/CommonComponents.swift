import SwiftUI

struct MuPageBackground: View {
    @Environment(\.muColors) private var mu
    var chapterNumber: String = "01"

    var body: some View {
        ZStack {
            mu.paper.ignoresSafeArea()
            if mu.skin == .p5r {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    Path { p in
                        p.move(to: CGPoint(x: w * 0.68, y: 0))
                        p.addLine(to: CGPoint(x: w, y: 0))
                        p.addLine(to: CGPoint(x: w, y: h))
                        p.addLine(to: CGPoint(x: w * 0.42, y: h))
                        p.closeSubpath()
                    }
                    .fill(mu.accent.opacity(mu.isDark ? 0.10 : 0.065))
                }
                .ignoresSafeArea()
            } else if mu.skin == .p3r {
                ZStack(alignment: .bottomTrailing) {
                    GeometryReader { geo in
                        let w = geo.size.width
                        let h = geo.size.height
                        RadialGradient(
                            colors: [mu.p3Cyan.opacity(mu.isDark ? 0.16 : 0.18), .clear],
                            center: UnitPoint(x: 0.92, y: 0.0),
                            startRadius: 0,
                            endRadius: w * 0.85
                        )
                        RadialGradient(
                            colors: [mu.accent.opacity(mu.isDark ? 0.25 : 0.10), .clear],
                            center: UnitPoint(x: 0.0, y: 0.15),
                            startRadius: 0,
                            endRadius: w * 0.7
                        )
                        Path { p in
                            let step: CGFloat = 28
                            var x: CGFloat = -h * 0.45
                            while x < w + h {
                                p.move(to: CGPoint(x: x, y: 0))
                                p.addLine(to: CGPoint(x: x + h * 0.45, y: h))
                                x += step
                            }
                        }
                        .stroke(mu.isDark ? mu.p3Cyan.opacity(0.05) : Color(hex: 0x031F64).opacity(0.035), lineWidth: 1)
                    }
                    .ignoresSafeArea()

                    Text(chapterNumber)
                        .font(.system(size: 138, weight: .black))
                        .italic()
                        .foregroundColor(mu.ink.opacity(mu.isDark ? 0.06 : 0.05))
                        .padding(.trailing, 8)
                        .padding(.bottom, 76)
                        .allowsHitTesting(false)
                }
            } else {
                switch mu.style {
                case .glass:
                    GeometryReader { geo in
                        let w = geo.size.width
                        RadialGradient(
                            colors: [mu.accent.opacity(mu.isDark ? 0.35 : 0.50), .clear],
                            center: UnitPoint(x: 0.10, y: 0.05),
                            startRadius: 0,
                            endRadius: max(40, w * 0.9)
                        )
                        RadialGradient(
                            colors: [mu.accent2.opacity(mu.isDark ? 0.28 : 0.42), .clear],
                            center: UnitPoint(x: 0.95, y: 0.35),
                            startRadius: 0,
                            endRadius: max(40, w * 0.8)
                        )
                        RadialGradient(
                            colors: [Color(hex: 0xFF7AC6).opacity(mu.isDark ? 0.25 : 0.36), .clear],
                            center: UnitPoint(x: 0.20, y: 0.85),
                            startRadius: 0,
                            endRadius: max(40, w * 0.9)
                        )
                    }
                    .ignoresSafeArea()
                case .minimal:
                    GeometryReader { geo in
                        let w = geo.size.width
                        let h = geo.size.height
                        Path { p in
                            let step: CGFloat = 24
                            var x: CGFloat = 0
                            while x <= w {
                                p.move(to: CGPoint(x: x, y: 0))
                                p.addLine(to: CGPoint(x: x, y: h))
                                x += step
                            }
                            var y: CGFloat = 0
                            while y <= h {
                                p.move(to: CGPoint(x: 0, y: y))
                                p.addLine(to: CGPoint(x: w, y: y))
                                y += step
                            }
                        }
                        .stroke(mu.ink.opacity(0.035), lineWidth: 0.5)
                    }
                    .ignoresSafeArea()
                case .clay:
                    GeometryReader { geo in
                        let w = geo.size.width
                        RadialGradient(
                            colors: [mu.accent2.opacity(0.18), .clear],
                            center: UnitPoint(x: 0.88, y: 0.10),
                            startRadius: 0,
                            endRadius: max(40, w * 0.75)
                        )
                        RadialGradient(
                            colors: [mu.accent.opacity(0.12), .clear],
                            center: UnitPoint(x: 0.12, y: 0.85),
                            startRadius: 0,
                            endRadius: max(40, w * 0.75)
                        )
                    }
                    .ignoresSafeArea()
                case .oled:
                    GeometryReader { geo in
                        RadialGradient(
                            colors: [mu.accent.opacity(0.09), .clear],
                            center: .top,
                            startRadius: 0,
                            endRadius: max(40, geo.size.width * 0.9)
                        )
                    }
                    .ignoresSafeArea()
                case .construct:
                    GeometryReader { geo in
                        let w = geo.size.width
                        let h = geo.size.height
                        ZStack {
                            Path { p in
                                p.move(to: CGPoint(x: w * 0.58, y: 0))
                                p.addLine(to: CGPoint(x: w, y: 0))
                                p.addLine(to: CGPoint(x: w, y: h * 0.34))
                                p.addLine(to: CGPoint(x: w * 0.32, y: h * 0.16))
                                p.closeSubpath()
                            }
                            .fill(mu.accent.opacity(mu.isDark ? 0.14 : 0.11))

                            Circle()
                                .fill(mu.accent2.opacity(mu.isDark ? 0.11 : 0.14))
                                .frame(width: w * 0.48, height: w * 0.48)
                                .position(x: w * 0.82, y: h * 0.76)

                            Path { p in
                                p.move(to: CGPoint(x: 0, y: h * 0.72))
                                p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.88))
                                p.addLine(to: CGPoint(x: w * 0.58, y: h * 0.94))
                                p.addLine(to: CGPoint(x: 0, y: h * 0.79))
                                p.closeSubpath()
                            }
                            .fill(mu.ink.opacity(mu.isDark ? 0.10 : 0.08))
                        }
                    }
                    .ignoresSafeArea()
                default:
                    EmptyView()
                }
            }
        }
    }
}

struct MuCard<Content: View>: View {
    @Environment(\.muColors) private var mu
    var backgroundColor: Color? = nil
    var borderColor: Color? = nil
    var padding: CGFloat = 11
    var showCornerAccent: Bool = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        let solidBg: Color = {
            if mu.style == .glass {
                return backgroundColor ?? Color.white.opacity(mu.isDark ? 0.08 : 0.60)
            }
            return backgroundColor ?? mu.surface1
        }()
        let bd = borderColor ?? mu.line
        let effectiveBorderW = borderColor != nil ? max(mu.cardBorderWidth, 1.5) : mu.cardBorderWidth
        let shape = RoundedRectangle(cornerRadius: mu.cardRadius, style: .continuous)

        let cardBody = VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(solidBg)
        .overlay(
            Group {
                if mu.style == .clay {
                    LinearGradient(
                        colors: [Color.white.opacity(mu.isDark ? 0.08 : 0.50), .clear, mu.hardShadowColor.opacity(0.32)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
            }
        )
        .clipShape(shape)
        .overlay(
            Group {
                if mu.style == .glass && borderColor == nil {
                    shape.stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(mu.isDark ? 0.28 : 0.90),
                                Color.white.opacity(mu.isDark ? 0.06 : 0.35)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                } else if effectiveBorderW > 0 {
                    shape.stroke(bd, lineWidth: effectiveBorderW)
                }
            }
        )
        .overlay(alignment: .topTrailing) {
            if showCornerAccent && (mu.skin != .ios || mu.style == .construct) {
                if mu.style == .construct {
                    HStack(alignment: .top, spacing: 0) {
                        Rectangle().fill(mu.accent2).frame(width: 14, height: 4)
                        Rectangle().fill(mu.accent).frame(width: 10, height: 10)
                    }
                } else if mu.skin == .p5r {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 0))
                        p.addLine(to: CGPoint(x: 16, y: 0))
                        p.addLine(to: CGPoint(x: 16, y: 16))
                        p.closeSubpath()
                    }
                    .fill(mu.accent)
                    .frame(width: 16, height: 16)
                } else {
                    LinearGradient(colors: [mu.accent, mu.p3Cyan], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 28, height: 5)
                        .padding(.top, 9)
                        .padding(.trailing, 10)
                }
            }
        }

        if (mu.skin == .p5r || mu.style == .brutal || mu.style == .construct) && mu.hardShadowDp > 0 {
            let shCol = (borderColor != nil && mu.skin == .p5r) ? borderColor! : mu.hardShadowColor
            cardBody
                .background(
                    shape.fill(shCol).offset(x: mu.hardShadowDp, y: mu.hardShadowDp)
                )
                .padding(.trailing, mu.hardShadowDp)
                .padding(.bottom, mu.hardShadowDp)
        } else if mu.skin == .p3r {
            cardBody
                .background(
                    shape.fill(mu.hardShadowColor).offset(x: 1, y: 3)
                )
                .padding(.trailing, 2)
                .padding(.bottom, 3)
        } else if mu.style == .clay {
            cardBody.shadow(color: mu.hardShadowColor, radius: 10, x: 0, y: 5)
        } else if mu.style == .bento {
            cardBody.shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
        } else if mu.style == .ios {
            cardBody.shadow(color: Color.black.opacity(0.06), radius: 3, x: 0, y: 1)
        } else {
            cardBody
        }
    }
}

struct MuSectionHeader: View {
    @Environment(\.muColors) private var mu
    var title: String
    var badge: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if mu.style == .minimal {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(1)
                    .foregroundColor(mu.ink)
                Rectangle()
                    .fill(mu.line)
                    .frame(height: 1)
                    .frame(maxWidth: .infinity)
                if let badge, !badge.isEmpty {
                    Text(badge)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(mu.ink3)
                        .lineLimit(1)
                }
            } else if mu.style == .construct {
                HStack(spacing: 0) {
                    Rectangle().fill(mu.accent).frame(width: 8, height: 24)
                    Text(title)
                        .font(.system(size: 13.5, weight: .black))
                        .tracking(1)
                        .foregroundColor(mu.paper)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(mu.ink)
                }
                Rectangle()
                    .fill(mu.ink)
                    .frame(height: 2)
                    .frame(maxWidth: .infinity)
                if let badge, !badge.isEmpty {
                    Text(badge)
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(mu.accent)
                        .overlay(Rectangle().stroke(mu.ink, lineWidth: 1.5))
                }
            } else if mu.style == .brutal {
                Text(title)
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(mu.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(mu.accent2)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(mu.ink, lineWidth: 2))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .background(RoundedRectangle(cornerRadius: 6).fill(mu.ink).offset(x: 3, y: 3))
                Spacer()
                if let badge, !badge.isEmpty {
                    Text(badge)
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(mu.accent2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(mu.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            } else {
                switch mu.skin {
                case .p5r:
                    Rectangle()
                        .fill(mu.accent)
                        .frame(width: 6, height: 17)
                        .rotationEffect(.degrees(10))
                    Text(title)
                        .font(.system(size: 15.5, weight: .black))
                        .foregroundColor(mu.ink)
                    Spacer()
                    if let badge, !badge.isEmpty {
                        Text(badge)
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(mu.chromeInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(mu.chrome)
                            .overlay(Rectangle().stroke(mu.ink, lineWidth: 1.5))
                    }
                case .p3r:
                    Rectangle().fill(mu.accent).frame(width: 10, height: 10)
                    Text(title)
                        .font(.system(size: 15.5, weight: .black))
                        .foregroundColor(mu.ink)
                    Rectangle()
                        .fill(mu.p3Cyan)
                        .frame(width: 22, height: 2.5)
                        .rotationEffect(.degrees(-25))
                    Spacer()
                    if let badge, !badge.isEmpty {
                        Text(badge)
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(mu.isDark ? mu.surface2 : mu.p3Deep)
                    }
                case .ios:
                    RoundedRectangle(cornerRadius: 2)
                        .fill(mu.accent)
                        .frame(width: 4, height: 16)
                    Text(title)
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(mu.ink)
                    Spacer()
                    if let badge, !badge.isEmpty {
                        Text(badge)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(mu.ink2)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(mu.surface2)
                            .overlay(Capsule().stroke(mu.line2, lineWidth: 1))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct MuSegmentedRow<T: Hashable>: View {
    @Environment(\.muColors) private var mu
    var items: [(T, String)]
    var selected: T
    var onSelect: (T) -> Void

    var body: some View {
        let radius: CGFloat = {
            switch mu.style {
            case .brutal: return 10
            case .construct: return 0
            case .minimal: return 0
            case .clay: return 999
            case .glass: return 14
            default:
                switch mu.skin {
                case .ios: return 12
                case .p3r: return 6
                case .p5r: return 0
                }
            }
        }()
        let bg: Color = {
            switch mu.style {
            case .brutal: return mu.surface1
            case .construct: return mu.surface2
            case .minimal: return .clear
            case .glass: return Color.white.opacity(mu.isDark ? 0.10 : 0.35)
            case .oled: return mu.surface2
            default:
                switch mu.skin {
                case .p5r: return mu.chrome
                case .p3r: return mu.p3Deep
                case .ios: return mu.surface3
                }
            }
        }()

        HStack(spacing: 3) {
            ForEach(items.indices, id: \.self) { idx in
                let item = items[idx]
                let isOn = item.0 == selected
                let itemRadius: CGFloat = {
                    switch mu.style {
                    case .brutal: return 7
                    case .construct: return 0
                    case .minimal: return 2
                    case .clay: return 999
                    case .glass: return 11
                    default:
                        switch mu.skin {
                        case .ios: return 9
                        case .p3r: return 4
                        case .p5r: return 0
                        }
                    }
                }()
                let itemBg: Color = {
                    if mu.style == .minimal { return .clear }
                    if isOn {
                        if mu.style == .brutal { return mu.accent2 }
                        if mu.style == .construct { return mu.accent }
                        if mu.style == .glass { return Color.white.opacity(mu.isDark ? 0.24 : 0.85) }
                        if mu.style == .oled { return mu.accent.opacity(0.22) }
                        if mu.skin == .p5r { return mu.accent }
                        if mu.skin == .p3r { return .white }
                        return mu.surface1
                    }
                    return .clear
                }()
                let txtColor: Color = {
                    if isOn {
                        if mu.style == .brutal { return mu.ink }
                        if mu.style == .construct { return .white }
                        if mu.style == .oled { return mu.accent2 }
                        if mu.skin == .p5r { return .white }
                        if mu.skin == .p3r { return mu.p3Deep }
                        return mu.ink
                    }
                    if mu.skin == .p5r { return mu.chromeSoft }
                    if mu.skin == .p3r { return Color(hex: 0xB8EAFF) }
                    return mu.ink2
                }()

                MuTactileButton(action: { onSelect(item.0) }) {
                    Text(item.1)
                        .font(.system(size: 13, weight: isOn ? .heavy : .semibold))
                        .foregroundColor(txtColor)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(itemBg)
                        .clipShape(RoundedRectangle(cornerRadius: itemRadius, style: .continuous))
                        .overlay(
                            Group {
                                if isOn && mu.style == .brutal {
                                    RoundedRectangle(cornerRadius: itemRadius).stroke(mu.ink, lineWidth: 2)
                                } else if isOn && mu.style == .construct {
                                    Rectangle().stroke(mu.line, lineWidth: 1.5)
                                } else if isOn && mu.style == .minimal {
                                    VStack { Spacer(); Rectangle().fill(mu.ink).frame(height: 2) }
                                }
                            }
                        )
                }
            }
        }
        .padding(3)
        .background(bg)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            Group {
                if mu.style == .brutal {
                    RoundedRectangle(cornerRadius: radius).stroke(mu.ink, lineWidth: 2)
                } else if mu.style == .construct {
                    Rectangle().stroke(mu.line, lineWidth: 2)
                } else if mu.style == .glass {
                    RoundedRectangle(cornerRadius: radius).stroke(Color.white.opacity(mu.isDark ? 0.22 : 0.60), lineWidth: 1)
                } else if mu.style == .minimal {
                    VStack { Spacer(); Rectangle().fill(mu.line).frame(height: 1) }
                }
            }
        )
    }
}

struct MuChip: View {
    @Environment(\.muColors) private var mu
    var text: String
    var bgColor: Color
    var textColor: Color

    var body: some View {
        let radius: CGFloat = (mu.skin == .p5r) ? 0 : (mu.skin == .p3r ? 4 : 999)
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(textColor)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 2.5)
            .background(bgColor)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

struct TodoCardRow: View {
    @Environment(\.muColors) private var mu
    var todo: TodoItem
    var isDone: Bool
    var overdueDays: Int
    var index: Int = 0
    var onToggleDone: () -> Void
    var onToggleSubStep: (String) -> Void
    var onEdit: () -> Void
    var onPostpone: () -> Void
    var onDelete: () -> Void

    var body: some View {
        let showStrip = mu.skin != .ios
        let stripColor: Color = {
            if overdueDays > 0 && !isDone { return mu.danger }
            if isDone { return mu.ink3 }
            return mu.skin == .p3r ? mu.accent : mu.ink
        }()
        let chkRadius: CGFloat = {
            switch mu.style {
            case .minimal: return 3
            case .brutal: return 6
            case .construct: return 0
            default:
                switch mu.skin {
                case .ios: return 999
                case .p3r: return 4
                case .p5r: return 0
                }
            }
        }()
        let chkBorderW: CGFloat = (mu.style == .minimal) ? 1 : ((mu.style == .brutal || mu.style == .construct || mu.skin == .p5r) ? 2 : 1.5)
        let chkBorderCol: Color = isDone ? mu.accent : ((mu.style == .brutal || mu.style == .construct || mu.skin == .p5r) ? mu.ink : mu.ink3)

        MuCard(
            backgroundColor: isDone ? mu.paper2 : mu.surface1,
            borderColor: (overdueDays > 0 && !isDone) ? mu.danger : nil,
            padding: 0,
            showCornerAccent: false
        ) {
            HStack(spacing: 0) {
                if showStrip {
                    ZStack {
                        stripColor
                        Text(String(format: "%02d", index + 1))
                            .font(.system(size: 10, weight: .black))
                            .italic()
                            .foregroundColor(.white)
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: 24)
                }

                HStack(alignment: .top, spacing: 10) {
                    MuTactileButton(action: onToggleDone) {
                        ZStack {
                            RoundedRectangle(cornerRadius: chkRadius, style: .continuous)
                                .fill(isDone ? mu.accent : Color.clear)
                                .frame(width: 22, height: 22)
                            RoundedRectangle(cornerRadius: chkRadius, style: .continuous)
                                .stroke(chkBorderCol, lineWidth: chkBorderW)
                                .frame(width: 22, height: 22)
                            if isDone {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Button(action: onEdit) {
                            Text(todo.title)
                                .font(.system(size: 14.5, weight: .heavy))
                                .foregroundColor(isDone ? mu.ink3 : mu.ink)
                                .strikethrough(isDone)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)

                        HStack(spacing: 6) {
                            if overdueDays > 0 && !isDone {
                                MuChip(text: "逾期 \(overdueDays) 天", bgColor: mu.danger, textColor: .white)
                            }
                            HStack(spacing: 4) {
                                Rectangle()
                                    .fill(Color(hex: todo.priority.colorHex))
                                    .frame(width: 7, height: 7)
                                    .rotationEffect(.degrees(45))
                                Text(todo.priority.label)
                                    .font(.system(size: 11.5, weight: .black))
                                    .foregroundColor(mu.ink2)
                            }
                            MuChip(text: todo.tag, bgColor: mu.accentSoft, textColor: mu.accentInk)
                            if !todo.remindTime.isEmpty {
                                HStack(spacing: 2) {
                                    Image(systemName: "clock")
                                        .font(.system(size: 10))
                                    Text(todo.remindTime)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundColor(mu.ink3)
                            }
                            if todo.type != .once {
                                Text(todo.type.label)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(mu.ink3)
                            }
                        }

                        if !todo.subSteps.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(todo.subSteps) { st in
                                    Button(action: { onToggleSubStep(st.id) }) {
                                        HStack(spacing: 6) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: mu.skin == .p5r ? 0 : 3)
                                                    .fill(st.done ? mu.accent : Color.clear)
                                                    .frame(width: 14, height: 14)
                                                RoundedRectangle(cornerRadius: mu.skin == .p5r ? 0 : 3)
                                                    .stroke(st.done ? mu.accent : mu.ink3, lineWidth: 1.2)
                                                    .frame(width: 14, height: 14)
                                                if st.done {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 8, weight: .bold))
                                                        .foregroundColor(.white)
                                                }
                                            }
                                            Text(st.text)
                                                .font(.system(size: 12))
                                                .foregroundColor(st.done ? mu.ink3 : mu.ink2)
                                                .strikethrough(st.done)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.top, 2)
                        }
                    }

                    if !isDone {
                        MuTactileButton(action: onPostpone) {
                            Text("明天")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(mu.accentInk)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(mu.accentSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button(action: onToggleDone) {
                Label(isDone ? "撤销完成" : "完成", systemImage: "checkmark")
            }
            .tint(mu.ok)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive, action: onDelete) {
                Label("删除", systemImage: "trash")
            }
            .tint(mu.danger)
        }
    }
}
