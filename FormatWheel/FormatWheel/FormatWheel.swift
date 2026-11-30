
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

    @State private var mouseOver: Int?

    private var step: Double { 360 / Double(max(formats.count, 1)) }
    private let gap: Double = 2
    private var ringWidth: CGFloat { size / 2 * (1 - innerRatio) }
    private var active: Int? { highlighted ?? mouseOver }

    /// Evenly spaced rainbow, so every wheel is a full colour circle.
    private func color(_ i: Int, of count: Int) -> Color {
        Color(hue: Double(i) / Double(max(count, 1)), saturation: 0.55, brightness: 0.97)
    }

    private var rainbow: [Color] {
        (0...12).map { Color(hue: Double($0 % 12) / 12, saturation: 0.55, brightness: 0.97) }
    }

    var body: some View {
        ZStack {
            if formats.isEmpty {
                emptyRing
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
        .animation(.spring(response: 0.25, dampingFraction: 0.75), value: active)
        .animation(.easeOut(duration: 0.25), value: formats)
    }

    /// Before a file arrives: a soft rainbow ring that brightens when a file hovers.
    private var emptyRing: some View {
        Circle()
            .strokeBorder(
                AngularGradient(colors: rainbow, center: .center, angle: .degrees(-90)),
                lineWidth: ringWidth
            )
            .opacity(isTargeted ? 0.95 : 0.45)
    }

    @ViewBuilder
    private func slice(_ i: Int, _ format: TargetFormat) -> some View {
        // Slice 0 starts at 12 o'clock and slices go clockwise.
        let start = -90 + Double(i) * step + gap / 2
        let end = start + step - gap
        let mid = (start + end) / 2 * .pi / 180
        let labelRadius = size / 2 * (1 + innerRatio) / 2
        let isOn = active == i
        let isDimmed = active != nil && !isOn
        let push: CGFloat = isOn ? 10 : 0      // the chosen slice pops outward

        Group {
            Wedge(start: .degrees(start), end: .degrees(end), innerRatio: innerRatio)
                .fill(color(i, of: formats.count))
                .overlay(
                    Wedge(start: .degrees(start), end: .degrees(end), innerRatio: innerRatio)
                        .stroke(Color.white, lineWidth: isOn ? 3 : 0)
                )
                .shadow(color: .black.opacity(isOn ? 0.25 : 0), radius: 8, y: 3)
                .onTapGesture { if isEnabled { onSelect(format) } }
                .onHover { inside in mouseOver = inside ? i : (mouseOver == i ? nil : mouseOver) }

            Text(format.label)
                .font(.system(size: isOn ? 17 : 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color.black.opacity(0.78))
                .position(x: size / 2 + cos(mid) * labelRadius,
                          y: size / 2 + sin(mid) * labelRadius)
                .allowsHitTesting(false)
        }
        .opacity(isDimmed ? 0.4 : 1)
        .offset(x: cos(mid) * push, y: sin(mid) * push)
        .zIndex(isOn ? 1 : 0)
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
