import HerdrNotchCore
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

struct NotchView: View {
    @ObservedObject var model: NotchModel
    let expand: () -> Void
    let focus: (PresentedAgent) -> Void
    let dismiss: (PresentedAgent) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            if let layout = model.layout,
                let primaryExpression = model.state.avatar ?? model.state.agents.first?.status.avatarExpression
            {
                let primary = Expression(primaryExpression)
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

    private func compact(_ primary: Expression, layout: NotchLayout) -> some View {
        HStack(spacing: 0) {
            CapriAvatar(
                expression: primary,
                width: min(42, layout.topHeight * 4 / 3),
                startedAt: model.startedAt
            )
            .frame(width: 72)
            Spacer(minLength: layout.notchWidth)
            HStack(spacing: 5) {
                ForEach(Expression.allCases, id: \.self) { expression in
                    let count = model.state.agents.count {
                        !$0.isDismissed && $0.status.avatarExpression == expression.avatarExpression
                    }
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

    private func expanded(_ primary: Expression, layout: NotchLayout) -> some View {
        HStack(spacing: 12) {
            VStack(spacing: 4) {
                CapriAvatar(expression: primary, width: 88, startedAt: model.startedAt)
                Text(primary.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(primary.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(primary.color.opacity(0.13), in: Capsule())
            }
            .frame(width: 108)
            Rectangle()
                .fill(.white.opacity(0.13))
                .frame(width: 1)
                .padding(.vertical, 6)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(model.state.agents) { agent in
                        AgentRow(
                            agent: agent,
                            fallbackStartedAt: model.startedAt,
                            focus: { focus(agent) },
                            dismiss: { dismiss(agent) }
                        )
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
    let agent: PresentedAgent
    let fallbackStartedAt: Date
    let focus: () -> Void
    let dismiss: () -> Void

    private var expression: Expression {
        Expression(agent.status.avatarExpression ?? .working)
    }

    private var subtitle: String {
        if agent.tabName.isEmpty {
            return agent.programName
        }
        return "\(agent.programName) · \(agent.tabName)"
    }

    private var originDate: Date {
        if let since = agent.since {
            return Date(timeIntervalSince1970: since / 1000)
        }
        return fallbackStartedAt
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: focus) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(expression.color)
                        .frame(width: 8, height: 8)
                        .frame(width: 16)
                        .accessibilityLabel(expression.title)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(agent.spaceName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    TimelineView(.periodic(from: originDate, by: 1)) { context in
                        let elapsed = Int(max(0, context.date.timeIntervalSince(originDate)))
                        Text(elapsed < 60 ? "\(elapsed)s" : "\(elapsed / 60)m")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.56))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Focus \(agent.spaceName)")
            if agent.isDismissible {
                Button(action: dismiss) {
                    Text("×")
                        .font(.system(size: 14))
                        .frame(width: 20, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.68))
                .accessibilityLabel("Dismiss \(agent.spaceName)")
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
