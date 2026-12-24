import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = Color(rgb: 0x15161a)
    static let muted = Color(rgb: 0x656970)
    static let paper = Color(rgb: 0xf4f4f5)
}

struct Surface: ViewModifier {
    var radius: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background(LinearGradient(colors: [.white.opacity(0.92), Color(rgb: 0xfafafa).opacity(0.76)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing), in: shape)
            .overlay(shape.stroke(.white.opacity(0.8), lineWidth: 1))
            .shadow(color: .black.opacity(0.035), radius: 2, y: 1)
    }
}
extension View {
    func surface(_ radius: CGFloat = 17) -> some View { modifier(Surface(radius: radius)) }
    func inputField() -> some View {
        textFieldStyle(.plain).padding(.horizontal, 13).frame(height: 41)
            .background(.white, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(.black.opacity(0.07)))
    }
}
struct Raised: ButtonStyle {
    var dark = false
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        configuration.label.font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 14).frame(height: 35)
            .foregroundStyle(dark ? Color.white : .ink)
            .background(LinearGradient(colors: dark ? [Color(rgb: 0x36383b), .black] : [.white, Color(rgb: 0xf2f2f3)],
                                       startPoint: .top, endPoint: .bottom), in: shape)
            .overlay(shape.stroke(.black.opacity(0.06))).shadow(color: .black.opacity(0.1), radius: 1.2, y: 1.5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}
struct Key: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 12, weight: .medium)).padding(.horizontal, 8).frame(minWidth: 29, minHeight: 24)
            .background(.white, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.black.opacity(0.08)))
            .shadow(color: .black.opacity(0.17), radius: 0.6, y: 1.5)
    }
}
struct Wordmark: View {
    var body: some View {
        HStack(spacing: 8) {
            TinyOrb()
            Text("Sotto").tracking(-1.1).font(.system(size: 30, weight: .bold, design: .rounded))
        }.foregroundStyle(.black).accessibilityLabel("Sotto")
    }
}

struct Orb: View {
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(rgb: 0x6e9ee6), Color(rgb: 0x2765c7), Color(rgb: 0x85e5ff), .white],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(RadialGradient(colors: [.white, .cyan.opacity(0.24), .clear], center: UnitPoint(x: 0.27, y: 0.8),
                                         startRadius: 0, endRadius: 60))
            Circle().stroke(LinearGradient(colors: [.white, .clear, .white], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
            Ellipse().fill(LinearGradient(colors: [.white.opacity(0.95), .clear], startPoint: .top, endPoint: .bottom))
                .scaleEffect(x: 0.76, y: 0.44).offset(y: -19).rotationEffect(.degrees(-20))
            HStack(spacing: 4.5) {
                ForEach([13,28,43,32,18], id: \.self) { height in
                    Capsule().fill(.white).frame(width: 5, height: CGFloat(height))
                }
            }.shadow(color: .blue.opacity(0.44), radius: 4, y: 2)
        }.frame(width: 94, height: 94)
            .shadow(color: Color(rgb: 0x4088c8).opacity(0.3), radius: 16, y: 11)
    }
}
struct Sky: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(rgb: 0xe3f1f8),Color(rgb: 0xc3e2f7), Color(rgb: 0x96c7f7)],
                           startPoint: .bottomLeading, endPoint: .topTrailing)
            RadialGradient(colors: [.white.opacity(0.88), .clear], center: .bottom, startRadius: 5, endRadius: 220)
            Canvas { ctx, size in
                for i in 0..<56 {
                    let t = CGFloat(i) / 55.0
                    let w = size.width, h = size.height
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: h * 0.86))
                    path.addCurve(to: CGPoint(x: w, y: h * (0.36 + t * 0.61)),
                                  control1: CGPoint(x: w * 0.54, y: h * (1.66 - t * 0.8)),
                                  control2: CGPoint(x: w * 0.70, y: h * (t * 1.76 - 0.60)))
                    ctx.stroke(path, with: .color(.white.opacity(0.48 - 0.26 * t)), lineWidth: 0.8)
                }
            }
        }
    }
}

