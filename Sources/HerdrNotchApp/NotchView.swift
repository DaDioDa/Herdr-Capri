import HerdrNotchCore
import SwiftUI

struct NotchSurface: Shape {
    let hasPhysicalNotch: Bool
    var expansion: CGFloat

    var animatableData: CGFloat {
        get { expansion }
        set { expansion = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let bottom = max(0, min(12 + max(0, expansion) * 8, rect.height / 2, rect.width / 2))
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
            if let geometry = model.geometry,
                let primaryExpression = model.state.avatar ?? model.state.agents.first?.status.avatarExpression
            {
                NotchAnimatedContent(
                    geometry: geometry,
                    primary: Expression(primaryExpression),
                    agents: model.state.agents,
                    startedAt: model.startedAt,
                    isExpanded: model.isExpanded,
                    expansion: model.isExpanded ? 1 : 0,
                    visibility: model.isVisible ? 1 : 0,
                    expand: expand,
                    focus: focus,
                    dismiss: dismiss
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct NotchAnimatedContent: View, @preconcurrency Animatable {
    let geometry: NotchGeometry
    let primary: Expression
    let agents: [PresentedAgent]
    let startedAt: Date
    let isExpanded: Bool
    var expansion: CGFloat
    var visibility: CGFloat
    let expand: () -> Void
    let focus: (PresentedAgent) -> Void
    let dismiss: (PresentedAgent) -> Void

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(expansion, visibility) }
        set {
            expansion = newValue.first
            visibility = newValue.second
        }
    }

    var body: some View {
        let currentSize = geometry.size(expansion: expansion, visibility: visibility)
        let surface = NotchSurface(
            hasPhysicalNotch: geometry.hasPhysicalNotch,
            expansion: expansion
        )
        let compactOpacity = min(1, max(0, (1 - expansion) * visibility))
        let expandedOpacity = min(1, max(0, expansion * visibility))
        let containerOpacity =
            geometry.hasPhysicalNotch
            ? min(1, max(0, visibility * 3))
            : min(1, max(0, visibility))

        ZStack(alignment: .top) {
            surface.fill(.black)
            compact
                .opacity(compactOpacity)
                .allowsHitTesting(!isExpanded && visibility >= 0.95)
                .accessibilityHidden(isExpanded)
            if expansion > 0.001 {
                expanded(currentWidth: currentSize.width)
                    .opacity(expandedOpacity)
                    .allowsHitTesting(isExpanded && visibility >= 0.95)
                    .accessibilityHidden(!isExpanded)
            }
        }
        .frame(width: currentSize.width, height: currentSize.height, alignment: .top)
        .clipShape(surface)
        .opacity(containerOpacity)
    }

    private var compact: some View {
        let slideOffset = geometry.hasPhysicalNotch ? (1 - max(0, visibility)) * geometry.earWidth : 0
        return HStack(spacing: 0) {
            CapriAvatar(
                expression: primary,
                width: min(42, geometry.topHeight * 4 / 3),
                startedAt: startedAt
            )
            .frame(width: 72)
            .offset(x: slideOffset)
            Spacer(minLength: geometry.notchWidth)
            HStack(spacing: 5) {
                ForEach(Expression.allCases, id: \.self) { expression in
                    let count = agents.count {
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
            .offset(x: -slideOffset)
        }
        .frame(width: geometry.notchWidth + 144, height: geometry.topHeight)
        .offset(y: geometry.hasPhysicalNotch ? 0 : -(1 - max(0, visibility)) * geometry.topHeight * 0.5)
        .contentShape(Rectangle())
        .onTapGesture(perform: expand)
    }

    private func expanded(currentWidth: CGFloat) -> some View {
        HStack(spacing: 12) {
            VStack(spacing: 4) {
                CapriAvatar(expression: primary, width: 88, startedAt: startedAt)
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
                    ForEach(agents) { agent in
                        AgentRow(
                            agent: agent,
                            fallbackStartedAt: startedAt,
                            focus: { focus(agent) },
                            dismiss: { dismiss(agent) }
                        )
                    }
                }
            }
        }
        .frame(width: geometry.expandedWidth - 28, height: 100)
        .padding(.top, geometry.topHeight)
        .frame(width: currentWidth, alignment: .center)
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
