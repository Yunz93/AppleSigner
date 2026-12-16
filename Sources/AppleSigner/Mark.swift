import SwiftUI

extension Color {
    static let ink = Color(red: 0.13, green: 0.40, blue: 0.95)
    static let fineLine = Color.primary.opacity(0.09)
}

struct Mark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 23, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.31, green: 0.75, blue: 1), .ink,
                            Color(red: 0.14, green: 0.20, blue: 0.82),
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .strokeBorder(.white.opacity(0.28), lineWidth: 1.4))
            Image(systemName: "signature")
                .resizable().scaledToFit().frame(width: 69)
                .fontWeight(.medium).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.13), radius: 1, y: 2)
                .offset(x: -1, y: -3)
        }
        .frame(width: 100, height: 100)
    }
}

struct Emblem: View {
    let verify: Bool
    var body: some View {
        ZStack {
            ForEach(0..<2) { i in
                Ellipse().stroke(Color.ink.opacity(0.12), lineWidth: 1)
                    .frame(width: 172 + CGFloat(i * 46), height: 54 + CGFloat(i * 18))
                    .rotationEffect(.degrees(-9))
            }
            ForEach(0..<6) { i in
                let coords: [(CGFloat, CGFloat)] = [(-85, -25), (92, -26), (68, 30), (-73, 24), (116, 6), (-116, -3)]
                Image(systemName: i < 3 ? "sparkle" : "circle.fill")
                    .font(.system(size: [14, 10, 8, 5, 4, 4][i])).foregroundStyle(Color.ink.opacity(i < 3 ? 0.53 : 0.3))
                    .offset(x: coords[i].0, y: coords[i].1)
            }
            RoundedRectangle(cornerRadius: 15).fill(.white)
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.ink.opacity(0.12)))
                .frame(width: 64, height: 68).rotationEffect(.degrees(-17))
                .shadow(color: .ink.opacity(0.17), radius: 5, y: 3)
                .offset(x: -10, y: -2)
            Mark().scaleEffect(0.66).rotationEffect(.degrees(9))
                .shadow(color: .ink.opacity(0.35), radius: 6, y: 6)
                .offset(x: 3, y: 1)
            Image(systemName: verify ? "magnifyingglass.circle.fill" : "checkmark.seal.fill")
                .font(.system(size: 30, weight: .semibold))
                .symbolRenderingMode(.palette).foregroundStyle(.white, Color(red: 0.02, green: 0.72, blue: 0.52))
                .background(Circle().fill(.white).padding(-1))
                .shadow(color: .black.opacity(0.1), radius: 3, y: 2)
                .offset(x: 32, y: 25)
        }.frame(height: 88).accessibilityHidden(true)
    }
}
