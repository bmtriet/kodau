import SwiftUI

enum Aura {
    static let base = Color(hex: 0x0B0D1B)
    static let ice = Color(hex: 0x71E9FF)
    static let iris = Color(hex: 0xAEADFF)
    static let lilac = Color(hex: 0xC498FF)
    static let rose = Color(hex: 0xFF97D8)
    static let mint = Color(hex: 0x62EAC6)
    static let muted = Color(hex: 0xACB5D2)
    static let dim = Color(hex: 0x939DBE)
    static let well = Color(hex: 0x080D20).opacity(0.74)
    static let spectrum = LinearGradient(colors: [ice, iris, rose], startPoint: .leading, endPoint: .trailing)
    static let button = LinearGradient(colors: [Color(hex: 0x376CE4), Color(hex: 0x7053E8), Color(hex: 0x974CCB)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    init(hex: Int) {
        self.init(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
}

struct AuraBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x10172F), Aura.base, Color(hex: 0x141027)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color(hex: 0x485CBB).opacity(0.29), .clear], center: UnitPoint(x: 0.44,y: 0.04), startRadius: 2, endRadius: 445)
            RadialGradient(colors: [Color(hex: 0x9A4089).opacity(0.24), .clear], center: UnitPoint(x: 0.99,y: 0.15), startRadius: 10, endRadius: 365)
            RadialGradient(colors: [Color(hex: 0x195A84).opacity(0.24), .clear], center: UnitPoint(x: 0.2,y: 1.02), startRadius: 8, endRadius: 400)
        }.ignoresSafeArea().allowsHitTesting(false)
    }
}

struct AuraPanel: ViewModifier {
    var radius: CGFloat
    var highlight: Bool
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                shape.fill(LinearGradient(colors: [Color(hex: 0x424F80).opacity(highlight ? 0.50 : 0.30),
                    Color(hex: 0x222641).opacity(0.52), Color(hex: 0x453066).opacity(highlight ? 0.40 : 0.26)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
                    .background(shape.fill(Aura.base.opacity(0.36)))
                    .shadow(color: Color.black.opacity(0.18), radius: 14, y: 7)
            }
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [Aura.ice.opacity(highlight ? 0.55 : 0.23),
                    .white.opacity(0.09), Aura.lilac.opacity(highlight ? 0.34 : 0.17)],
                    startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                .allowsHitTesting(false)
            }
    }
}

extension View {
    func auraPanel(_ radius: CGFloat = 18, highlight: Bool = false) -> some View {
        modifier(AuraPanel(radius: radius, highlight: highlight))
    }
    func auraSheet() -> some View {
        background(AuraBackdrop()).preferredColorScheme(.dark).tint(Aura.iris)
    }
}

struct AuraButton: ButtonStyle {
    var primary = true
    var compact = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: compact ? 9 : 12, style: .continuous)
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .semibold))
            .foregroundStyle(primary ? .white : Color(hex: 0xDEE5FF))
            .padding(.horizontal, compact ? 11 : 16)
            .frame(height: compact ? 30 : 37)
            .background {
                if primary {
                    shape.fill(Aura.button).shadow(color: Color.indigo.opacity(enabled ? 0.42 : 0), radius: 10, y: 4)
                } else { shape.fill(.white.opacity(0.07)) }
            }
            .overlay(shape.strokeBorder(.white.opacity(primary ? 0.26 : 0.13)))
            .opacity(enabled ? (configuration.isPressed ? 0.72 : 1) : 0.57)
            .contentShape(shape)
    }
}

struct AuraSegments<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.self) { item in
                let selected = selection == item
                Button { selection = item } label: {
                    Text(title(item)).font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(selected ? .white : Aura.muted).lineLimit(1)
                        .padding(.horizontal, 12).frame(minHeight: 28)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [Color(hex: 0x334B7F),Color(hex: 0x57428A)],startPoint: .leading,endPoint: .trailing))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Aura.spectrum.opacity(0.47)))
                            }
                        }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(3).background(Aura.well, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(.white.opacity(0.09)))
    }
}

/// The strands share endpoints and rotate in depth as they cross the sphere.
struct AuraArtwork: View {
    var orbOnly = false
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.controlActiveState) private var activity

    var body: some View {
        let still = reduce || !animated || activity != .key
        TimelineView(.animation(minimumInterval: 1.0/22.0, paused: still)) { moment in
            Canvas { ctx, size in
                let t = still ? 0.6 : moment.date.timeIntervalSinceReferenceDate * 0.60
                let r = min(size.width, size.height) * (orbOnly ? 0.45 : 0.308)
                let x = orbOnly ? size.width * 0.5 : size.width * 0.683
                let y = size.height * 0.50
                if !orbOnly {
                    halo(&ctx, x - r*1.5, y, r*2.65, Color(hex: 0x1E8BF2), 0.23)
                    halo(&ctx, x + r, y, r*2.45, Color(hex: 0xAB42F2), 0.30)
                    strands(&ctx, size, t, front: false)
                }
                ctx.drawLayer { layer in
                    layer.translateBy(x: x, y: y)
                    layer.scaleBy(x: r, y: r)
                    orb(&layer, t)
                }
                if !orbOnly { strands(&ctx, size, t, front: true) }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }

    private func halo(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color, _ alpha: Double) {
        let spot = CGPoint(x:x, y:y)
        ctx.fill(Path(ellipseIn: CGRect(x:x-r, y:y-r, width:r*2, height:r*2)),
            with: .radialGradient(Gradient(colors: [color.opacity(alpha),color.opacity(alpha*0.35), .clear]), center: spot, startRadius: 0, endRadius:r))
    }

    private func strands(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double, front: Bool) {
        let w = size.width, h = size.height
        let colors: [Color] = [.clear, Aura.ice, Color(hex: 0x739FFF), Aura.lilac, Aura.rose, .clear]
        let silk = GraphicsContext.Shading.linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x:w, y:0))
        ctx.drawLayer { g in
            g.blendMode = .plusLighter
            for row in 0...24 {
                let v = CGFloat(row)/24.0
                var path = Path()
                for i in 0...85 {
                    let u = CGFloat(i)/85
                    let drift = 0.36 * sin(t + u*4.4)
                    let phase = u * 10.75 + drift + v * 2.35
                    let center = 0.52 + 0.15 * sin(u*7.7 + t*0.5)
                    let sweep = sin(phase) * (front ? 0.126 : 0.185)
                    let v2 = center + sweep + (v - 0.5)*0.21 * cos(6*u+t)
                    let height = front ? 0.69 + 0.14*sin(u*11.2+0.6+drift) + 0.16*(v-0.5)*sin(12*u+t) : v2
                    let p = CGPoint(x: u*w, y: h*height)
                    if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                let rim = row == 0 || row == 24
                g.opacity = (rim ? 0.60 : (0.075 + 0.13*v)) * (front ? 0.57 : 1)
                g.stroke(path, with: silk, lineWidth: rim ? 1.15 : 0.62)
            }
            if !front {
                for i in 0..<34 {
                    let x = w*(0.14 + 0.82*CGFloat((i*37)%101)/101)
                    let y = h*(0.1 + 0.8*CGFloat((i*71)%103)/103)
                    let s: CGFloat = i%7 == 0 ? 1.8 : 0.9
                    g.opacity = 0.38 + 0.27 * sin(Double(i)+t*2)
                    g.fill(Path(ellipseIn: CGRect(x:x,y:y,width:s,height:s)), with: .color(.white))
                }
            }
        }
    }

    private func ringPath(_ ring: Int, time t: Double) -> Path {
        let f = Double(ring)
        let height = 0.70 + 0.14 * cos(f + t * 0.7)
        let rotation = f * 0.86 + 0.48 * sin(t + f)
        let c = cos(rotation), s = sin(rotation)
        var path = Path()
        for i in 0...96 {
            let a = Double(i) * Double.pi / 48
            let wave = 0.11 * sin(3 * a + t + f * 1.7)
            let radius = 0.74 + wave + 0.1 * cos(2 * a - t + f)
            let x = cos(a) * radius
            let y = sin(a) * radius * height
            let point = CGPoint(x: x * c - y * s, y: y * c + x * s)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    private func orb(_ ctx: inout GraphicsContext, _ t: Double) {
        let ball = Path(ellipseIn: CGRect(x:-1,y:-1,width:2,height:2))
        halo(&ctx, 0,0,1.6,Aura.iris,0.7)
        ctx.fill(ball, with: .linearGradient(Gradient(colors: [Color(hex:0xCBFFFF), Color(hex:0x3169C8),Color(hex:0x191750),Color(hex:0x763DA2),Color(hex:0xFFD6FE)]), startPoint: CGPoint(x:-0.55,y:-0.87), endPoint: CGPoint(x:0.62,y:0.90)))
        ctx.drawLayer { g in
            g.clip(to: ball)
            g.blendMode = .screen
            halo(&g, -0.51, 0.48, 0.88, Color(hex:0x13E4FF), 1)
            halo(&g, 0.55, -0.35, 0.92, Color(hex:0xFA69D6), 0.95)
            for ring in 0..<4 {
                let tint = [Aura.ice, Aura.rose, Aura.iris, Color.white][ring]
                let path = ringPath(ring, time: t)
                let colors: [Color] = [
                    .white.opacity(0.95), tint.opacity(0.16), tint.opacity(0.95), .white.opacity(0.68)
                ]
                let fill = GraphicsContext.Shading.linearGradient(
                    Gradient(colors: colors),
                    startPoint: CGPoint(x: -0.75, y: -0.55),
                    endPoint: CGPoint(x: 0.7, y: 0.5)
                )
                g.stroke(path, with:.color(tint.opacity(0.16)), lineWidth:0.16)
                g.stroke(path, with:fill, lineWidth:ring == 3 ? 0.022 : 0.062)
            }
            halo(&g, -0.34,-0.69,0.31,.white,0.91)
            halo(&g, 0.46,0.68,0.31,Aura.rose,0.88)
        }
        ctx.stroke(ball, with:.color(.white.opacity(0.69)), lineWidth:0.025)
    }
}
