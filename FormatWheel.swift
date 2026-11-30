import SwiftUI

/// A ring slice between two angles.
struct Wedge: Shape {
    var start: Angle
    var end: Angle
    var innerRatio: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false)
        p.addArc(center: c, radius: r * innerRatio, startAngle: end, endAngle: start, clockwise: true)
        p.closeSubpath()
        return p
    }
}

struct FormatWheel: View {
    let formats: [TargetFormat]
    let highlighted: Int?
    let size: CGFloat
    let innerRatio: CGFloat
    let title: String
    let subtitle: String
    let isTargeted: Bool
    let isEnabled: Bool
    var onSelect: (TargetFormat) -> Void

    private var step: Double { 360 / Double(max(formats.count, 1)) }
    private let gap: Double = 1.5

    var body: some View {
        ZStack {
            if formats.isEmpty {
                Circle()
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary)
            } else {
                ForEach(Array(formats.enumerated()), id: \.element.id) { i, format in
                    slice(i, format)
                }
            }
            center
        }
        .frame(width: size, height: size)
        .scaleEffect(isTargeted ? 1.03 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isTargeted)
        .animation(.easeOut(duration: 0.12), value: highlighted)
    }

    @ViewBuilder
    private func slice(_ i: Int, _ format: TargetFormat) -> some View {
        // Slice 0 starts at 12 o'clock and slices go clockwise.
        let start = -90 + Double(i) * step + gap / 2
        let end = start + step - gap
        let mid = (start + end) / 2 * .pi / 180
        let labelRadius = size / 2 * (1 + innerRatio) / 2
        let isOn = highlighted == i

        Wedge(start: .degrees(start), end: .degrees(end), innerRatio: innerRatio)
            .fill(isOn ? Color.accentColor : Color.primary.opacity(0.08))
            .onTapGesture { if isEnabled { onSelect(format) } }

        Text(format.label)
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(isOn ? Color.white : Color.primary)
            .position(x: size / 2 + cos(mid) * labelRadius,
                      y: size / 2 + sin(mid) * labelRadius)
            .allowsHitTesting(false)
    }

    private var center: some View {
        VStack(spacing: 6) {
            Image(systemName: formats.isEmpty ? "arrow.down.doc" : "doc.fill")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(width: size * innerRatio * 0.8)
        .allowsHitTesting(false)
    }
}
