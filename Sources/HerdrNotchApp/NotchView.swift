import SwiftUI

struct NotchSurface: Shape {
    let hasPhysicalNotch: Bool
    let expansion: CGFloat

    func path(in rect: CGRect) -> Path {
        let bottom = min(12 + expansion * 8, rect.height / 2, rect.width / 2)
        let top = hasPhysicalNotch ? 0 : bottom
        return UnevenRoundedRectangle(
            topLeadingRadius: top,
            bottomLeadingRadius: bottom,
            bottomTrailingRadius: bottom,
            topTrailingRadius: top
        ).path(in: rect)
    }
}

struct PreviewAgent: Identifiable {
    let expression: Expression
    let startedAt: Date
    let isDismissed: Bool
    var id: Expression { expression }

    init(expression: Expression, startedAt: Date, isDismissed: Bool = false) {
        self.expression = expression
        self.startedAt = startedAt
        self.isDismissed = isDismissed
    }

    var address: String {
        "preview/\(space)"
    }

    var space: String {
        switch expression {
        case .blocked: "herdr-notch"
        case .done: "herdr-core"
        case .working: "docs-site"
        }
    }

    var program: String {
        switch expression {
        case .blocked: "claude · notch panel"
        case .done: "codex · unit tests"
        case .working: "claude · update guide"
        }
    }

    var elapsedAtStart: Int {
        switch expression {
        case .blocked: 120
        case .done: 12
        case .working: 48
        }
    }
}

struct NotchView: View {
    @ObservedObject var model: NotchModel
    let expand: () -> Void
    let focus: (PreviewAgent) -> Void
    let dismiss: (PreviewAgent) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            if let primary = model.agents.first, let layout = model.layout {
                let surface = NotchSurface(
                    hasPhysicalNotch: layout.hasPhysicalNotch,
                    expansion: layout.expansion
                )
                ZStack(alignment: .top) {
                    surface.fill(.black)
                    compact(primary, layout: layout)
                        .opacity(1 - layout.expansion)
                        .allowsHitTesting(!layout.isExpanded)
                        .accessibilityHidden(layout.isExpanded)
                    if layout.expansion > 0 {
                        expanded(primary, layout: layout)
                            .opacity(layout.expansion)
                            .allowsHitTesting(layout.isExpanded)
                            .accessibilityHidden(!layout.isExpanded)
                    }
                }
                .frame(width: layout.size.width, height: layout.size.height, alignment: .top)
                .clipShape(surface)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func compact(_ primary: PreviewAgent, layout: NotchLayout) -> some View {
        HStack(spacing: 0) {
            CapriAvatar(
                expression: primary.expression,
                width: min(42, layout.topHeight * 4 / 3),
                startedAt: primary.startedAt
            )
            .frame(width: 72)
            Spacer(minLength: layout.notchWidth)
            HStack(spacing: 5) {
                ForEach(Expression.allCases, id: \.self) { expression in
                    let count = model.agents.count { $0.expression == expression }
                    if count > 0 {
                        Text("\(expression.symbol) \(count)")
                            .foregroundStyle(expression.color)
                            .accessibilityLabel("\(count) \(expression.title)")
                    }
                }
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .frame(width: 72)
        }
        .frame(width: layout.notchWidth + 144, height: layout.topHeight)
        .contentShape(Rectangle())
        .onTapGesture(perform: expand)
    }

    private func expanded(_ primary: PreviewAgent, layout: NotchLayout) -> some View {
        HStack(spacing: 12) {
            VStack(spacing: 4) {
                CapriAvatar(expression: primary.expression, width: 88, startedAt: primary.startedAt)
                Text(primary.expression.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(primary.expression.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(primary.expression.color.opacity(0.13), in: Capsule())
            }
            .frame(width: 108)
            Rectangle()
                .fill(.white.opacity(0.13))
                .frame(width: 1)
                .padding(.vertical, 6)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(model.agents) { agent in
                        AgentRow(agent: agent, focus: { focus(agent) }, dismiss: { dismiss(agent) })
                    }
                }
            }
        }
        .frame(width: layout.expandedWidth - 28, height: 100)
        .padding(.top, layout.topHeight)
        .frame(width: layout.size.width, alignment: .center)
    }
}

private struct AgentRow: View {
    let agent: PreviewAgent
    let focus: () -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: focus) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(agent.expression.color)
                        .frame(width: 8, height: 8)
                        .frame(width: 16)
                        .accessibilityLabel(agent.expression.title)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(agent.space)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(agent.program)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    TimelineView(.periodic(from: agent.startedAt, by: 1)) { context in
                        let elapsed =
                            agent.elapsedAtStart + Int(max(0, context.date.timeIntervalSince(agent.startedAt)))
                        Text(elapsed < 60 ? "\(elapsed)s" : "\(elapsed / 60)m")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.56))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Focus \(agent.space)")
            if agent.expression != .working {
                Button(action: dismiss) {
                    Text("×")
                        .font(.system(size: 14))
                        .frame(width: 20, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.68))
                .accessibilityLabel("Dismiss \(agent.space)")
            } else {
                Color.clear.frame(width: 20, height: 22)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .opacity(agent.isDismissed ? 0.5 : 1)
    }
}
