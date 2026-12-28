import SwiftUI

/// The pasta of the logo, only for empty lists. An elbow whose open end points down on the right.
struct Macaroni: View {
    var thickness: CGFloat = 26

    var body: some View {
        let size = thickness * 2.7

        ZStack {
            bend(radius: thickness * 0.85, from: 170, to: 372)
                .stroke(
                    LinearGradient(colors: Theme.Pasta.body, startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: thickness, lineCap: .round)
                )
            bend(radius: thickness * 1.08, from: 205, to: 290)
                .stroke(.white.opacity(0.6), style: StrokeStyle(lineWidth: thickness * 0.12, lineCap: .round))
            Ellipse()
                .fill(Theme.Pasta.rim)
                .overlay(Ellipse().fill(Theme.Pasta.hole).padding(thickness * 0.17))
                .frame(width: thickness * 1.04, height: thickness * 0.74)
                .rotationEffect(.degrees(12))
                .position(x: size / 2 + thickness * 0.78, y: size / 2 + thickness * 0.36)
        }
        .frame(width: size, height: size)
    }

    private func bend(radius: CGFloat, from start: Double, to end: Double) -> some Shape {
        Path { path in
            path.addArc(
                center: CGPoint(x: thickness * 1.35, y: thickness * 1.35), radius: radius,
                startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false
            )
        }
    }
}

/// Keycaps in a little pasta.
struct PastaKeycaps: View {
    let keys: [String]

    var body: some View {
        Keycaps(parts: keys, height: Theme.Size.heroKeycap)
        .background(alignment: .topLeading) {
            Macaroni().rotationEffect(.degrees(100)).offset(x: -42, y: -30)
        }
        .background(alignment: .bottomTrailing) {
            Macaroni(thickness: 22).rotationEffect(.degrees(-75)).offset(x: 38, y: 20)
        }
        .overlay(alignment: .topTrailing) {
            HStack(alignment: .bottom, spacing: 5) {
                Circle().frame(width: 5, height: 5)
                Circle().frame(width: 8, height: 8).offset(y: -9)
            }
            .foregroundColor(Theme.accent)
            .offset(x: 18, y: -16)
        }
        .padding(.vertical, 30)
        .accessibilityHidden(true)
    }
}
