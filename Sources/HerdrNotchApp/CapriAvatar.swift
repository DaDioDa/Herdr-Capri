import HerdrNotchCore
import SwiftUI

struct CapriAvatar: View {
    let expression: AvatarExpression
    let width: CGFloat
    let startedAt: Date

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1.0 / CapriSprites.framesPerSecond)) { context in
            if let frames = CapriSprites.frames[expression], frames.count == CapriSprites.frameCount {
                let elapsed = max(0, context.date.timeIntervalSince(startedAt))
                let index = Int(elapsed * CapriSprites.framesPerSecond) % frames.count
                Image(decorative: frames[index], scale: 1)
                    .resizable()
                    .interpolation(.high)
            }
        }
        .frame(width: width, height: width * 3 / 4)
        .accessibilityLabel("Capri, \(expression.title)")
    }
}
