import HerdrNotchCore
import SwiftUI

struct NotchView: View {
    @ObservedObject var model: NotchModel
    let expand: () -> Void
    let focus: (PresentedAgent) -> Void
    let dismiss: (PresentedAgent) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            if let geometry = model.geometry,
                let primary = model.state.primaryAvatar
            {
                NotchAnimatedContent(
                    geometry: geometry,
                    primary: primary,
                    state: model.state,
                    startedAt: model.startedAt,
                    isExpanded: model.isExpanded,
                    expansion: model.isExpanded ? 1 : 0,
                    reveal: model.isVisible ? 1 : 0,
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
    let primary: AvatarExpression
    let state: NotchState
    let startedAt: Date
    let isExpanded: Bool
    var expansion: CGFloat
    var reveal: CGFloat
    let expand: () -> Void
    let focus: (PresentedAgent) -> Void
    let dismiss: (PresentedAgent) -> Void

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(expansion, reveal) }
        set {
            expansion = newValue.first
            reveal = newValue.second
        }
    }

    private func clamped01(_ value: CGFloat) -> CGFloat {
        min(1, max(0, value))
    }

    var body: some View {
        let currentSize = geometry.size(expansion: expansion, reveal: reveal)
        let surface = NotchSurface(
            hasPhysicalNotch: geometry.hasPhysicalNotch,
            expansion: expansion
        )
        let compactOpacity = clamped01((1 - expansion) * reveal)
        let expandedOpacity = clamped01(expansion * reveal)
        let containerOpacity =
            geometry.hasPhysicalNotch
            ? clamped01(reveal * 3)
            : clamped01(reveal)

        ZStack(alignment: .top) {
            surface.fill(.black)
            compact
                .opacity(compactOpacity)
                .allowsHitTesting(!isExpanded && reveal >= 0.95)
                .accessibilityHidden(isExpanded)
            if expansion > 0.001 {
                expanded(currentWidth: currentSize.width)
                    .opacity(expandedOpacity)
                    .allowsHitTesting(isExpanded && reveal >= 0.95)
                    .accessibilityHidden(!isExpanded)
            }
        }
        .frame(width: currentSize.width, height: currentSize.height, alignment: .top)
        .clipShape(surface)
        .opacity(containerOpacity)
    }

    private var compact: some View {
        let slideOffset = geometry.hasPhysicalNotch ? (1 - max(0, reveal)) * geometry.earWidth : 0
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
                ForEach(AvatarExpression.summaryCases, id: \.self) { expression in
                    let count = state.activeCount(for: expression)
                    if count > 0 {
                        Text("\(expression.symbol) \(count)")
                            .foregroundStyle(expression.color)
                            .accessibilityLabel("\(count) \(expression.title)")
                    }
                }
                if state.criticalContextCount > 0 {
                    Text("▲ \(state.criticalContextCount)")
                        .foregroundStyle(ContextUsageLevel.critical.color)
                        .accessibilityLabel("\(state.criticalContextCount) high context usage")
                }
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(width: 72)
            .offset(x: -slideOffset)
        }
        .frame(width: geometry.notchWidth + 144, height: geometry.topHeight)
        .offset(y: geometry.hasPhysicalNotch ? 0 : -(1 - max(0, reveal)) * geometry.topHeight * 0.5)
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
            if state.agents.isEmpty {
                Text(state.connection == .connected ? "No active agents" : "Waiting for Herdr")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.56))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(state.agents) { agent in
                            AgentRow(
                                agent: agent,
                                originDate: agent.startedAt ?? startedAt,
                                focus: { focus(agent) },
                                dismiss: { dismiss(agent) }
                            )
                        }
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
    let originDate: Date
    let focus: () -> Void
    let dismiss: () -> Void

    private var expression: AvatarExpression {
        agent.status.avatarExpression ?? .working
    }

    private var subtitle: String {
        if agent.tabName.isEmpty {
            return agent.programName
        }
        return "\(agent.programName) · \(agent.tabName)"
    }

    private var accessibilityTargetName: String {
        agent.tabName.isEmpty ? agent.programName : agent.tabName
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
                    if let contextUsage = agent.contextUsage {
                        Text("\(contextUsage)%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(ContextUsageLevel(percentage: contextUsage).color)
                            .accessibilityLabel("Context usage \(contextUsage) percent")
                    }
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
            .accessibilityLabel("Focus \(accessibilityTargetName)")
            if agent.isDismissible {
                Button(action: dismiss) {
                    Text("×")
                        .font(.system(size: 14))
                        .frame(width: 20, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.68))
                .accessibilityLabel("Dismiss \(accessibilityTargetName)")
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
