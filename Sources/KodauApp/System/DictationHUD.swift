import AppKit
import KodauCore

@MainActor
final class DictationHUD {
    enum Phase { case preview, listening, processing, success, message, protection }
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 272, height: 86),
        styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
    private let surface = AuraSurface()
    private var timeout: Timer?
    private var animation: Timer?
    private var startTime = 0.0
    private var audio = 0.0
    private var positionKey = "dictationHUD.position.v1"
    var cancelButton: NSButton { surface.cross }

    init() {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = surface
        surface.didDrag = { [weak self] in self?.savePosition() }
        NotificationCenter.default.addObserver(self, selector: #selector(reposition),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    private func id(_ screen: NSScreen) -> String {
        guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
              let uuid = CGDisplayCreateUUIDFromDisplayID(n.uint32Value)?.takeRetainedValue() else { return "" }
        return CFUUIDCreateString(nil, uuid) as String
    }

    private func savePosition() {
        guard let screen = panel.screen else { return }
        let point = DictationPlacement.fractions(panel.frame.origin, size: panel.frame.size, in: screen.visibleFrame)
        UserDefaults.standard.set(["screen": id(screen), "x": point.x, "y": point.y], forKey: positionKey)
        reposition()
    }

    @objc private func reposition() {
        let saved = UserDefaults.standard.dictionary(forKey: positionKey)
        let match = NSScreen.screens.first { id($0) == saved?["screen"] as? String }
        guard let screen = match ?? NSScreen.main ?? NSScreen.screens.first else { return }
        var point: CGPoint?
        if match != nil, let x = saved?["x"] as? Double, let y = saved?["y"] as? Double {
            point = CGPoint(x: x, y: y)
        }
        panel.setFrameOrigin(DictationPlacement.origin(point, size: panel.frame.size, in: screen.visibleFrame))
    }

    func resetPosition() {
        UserDefaults.standard.removeObject(forKey: positionKey)
        reposition()
    }

    func update(_ text: String) {
        surface.text = text
        surface.setAccessibilityLabel(text)
    }

    func meter(seconds: TimeInterval, decibels: Float, holding: Bool) {
        audio = min(1, max(0, (Double(decibels) + 55) / 43))
        surface.seconds = Int(seconds)
        let title = holding ? "Thả để dừng" : "Đang nghe"
        if surface.text != title { update(title) }
    }

    func show(_ text: String, phase: Phase = .message) {
        timeout?.invalidate()
        animation?.invalidate()
        surface.phase = phase
        surface.seconds = 0
        surface.amplitude = 0
        audio = 0
        update(text)
        reposition()
        startTime = ProcessInfo.processInfo.systemUptime
        surface.time = 0
        surface.needsDisplay = true
        panel.orderFrontRegardless()
        if [.listening, .processing, .preview, .protection].contains(phase) {
            let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            let clock = Timer(timeInterval: reduced ? 0.2 : 1/30.0, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    let t = ProcessInfo.processInfo.systemUptime - self.startTime
                    let view = self.surface
                    view.time = reduced ? 0 : t
                    if phase == .preview {
                        view.seconds = Int(t)
                        self.audio = 0.52 + 0.22 * sin(t * 4) + 0.18 * sin(t * 9)
                    }
                    view.amplitude += (self.audio - view.amplitude) * (self.audio > view.amplitude ? 0.62 : 0.17)
                    view.needsDisplay = true
                }
            }
            animation = clock
            RunLoop.main.add(clock, forMode: .common)
        }
        if [.success, .message, .preview].contains(phase) {
            let duration = phase == .preview ? 25.0 : (phase == .success ? 2.6 : 4.5)
            timeout = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.hide() }
            }
        }
    }

    func hide() {
        animation?.invalidate()
        timeout?.invalidate()
        panel.orderOut(nil)
    }
}

@MainActor
private final class AuraSurface: NSView {
    let cross = NSButton()
    var phase = DictationHUD.Phase.message
    var text = "" { didSet { needsDisplay = true } }
    var time = 0.0
    var seconds = 0
    var amplitude = 0.0
    var didDrag: (() -> Void)?
    private var dragOffset: NSPoint?
    private let space = CGColorSpaceCreateDeviceRGB()

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 272, height: 86))
        wantsLayer = true
        cross.frame = NSRect(x: 220, y: 29, width: 28, height: 28)
        cross.isBordered = false
        cross.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Đóng hoặc hủy")?
            .withSymbolConfiguration(.init(pointSize: 10, weight: .bold))
        cross.contentTintColor = .white
        cross.toolTip = "Đóng hoặc hủy"
        addSubview(cross)
        setAccessibilityRole(.group)
        toolTip = "Kéo để đổi vị trí"
    }

    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) {
        dragOffset = event.locationInWindow
    }
    override func mouseDragged(with event: NSEvent) {
        guard let window, let offset = dragOffset else { return }
        let point = NSEvent.mouseLocation
        window.setFrameOrigin(NSPoint(x: point.x - offset.x, y: point.y - offset.y))
    }
    override func mouseUp(with event: NSEvent) {
        guard dragOffset != nil else { return }
        dragOffset = nil
        didDrag?()
    }

    private func color(_ hex: Int, _ alpha: Double = 1) -> CGColor {
        CGColor(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
                blue: Double(hex & 255) / 255, alpha: alpha)
    }

    private func linear(_ ctx: CGContext, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
        guard let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil) else { return }
        ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private func glow(_ ctx: CGContext, _ x: Double, _ y: Double, _ radius: Double, _ hex: Int, _ opacity: Double) {
        let center = CGPoint(x: x, y: y)
        let stops = [color(hex, opacity), color(hex, opacity * 0.46), color(hex, 0)]
        guard let g = CGGradient(colorsSpace: space, colors: stops as CFArray, locations: nil) else { return }
        ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }

    private func pill(_ rect: CGRect) -> CGPath {
        CGPath(roundedRect: rect, cornerWidth: rect.height/2, cornerHeight: rect.height/2, transform: nil)
    }

    private func orb(_ ctx: CGContext, _ cyan: Int, _ pink: Int) {
        ctx.saveGState()
        ctx.translateBy(x: 47, y: 43)
        let s = 1 + amplitude * 0.08
        ctx.scaleBy(x: s, y: s)
        let t = time * 1.65
        let ball = CGRect(x: -19, y: -19, width: 38, height: 38)
        ctx.saveGState()
        ctx.addEllipse(in: ball)
        ctx.clip()
        linear(ctx, [color(0x92EEFF), color(0x3347A6), color(0x241951), color(0xB988FF)],
               from: CGPoint(x: -11, y: 19), to: CGPoint(x: 12, y: -20))
        ctx.setBlendMode(.screen)
        glow(ctx, -10 + 6*cos(t), -7 + 6*sin(t), 18, cyan, 0.95)
        glow(ctx, 10 + 4*sin(t), 7 + 6*cos(t), 16, pink, 0.96)
        for ring in 0..<4 {
            ctx.saveGState()
            ctx.rotate(by: 0.65 * sin(t * 0.7 + Double(ring)) + Double(ring) * 0.8)
            let path = CGMutablePath()
            for i in 0...64 {
                let a = Double(i) * .pi / 32
                let r = 13.2 + 2.7*sin(3*a + t + Double(ring)) + 1.9*cos(2*a - t)
                let pt = CGPoint(x: cos(a)*r, y: sin(a)*r*0.76)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            ctx.addPath(path)
            ctx.setLineWidth(1 + Double(ring % 2))
            ctx.setStrokeColor(color(ring % 2 == 0 ? cyan : pink, 0.72))
            ctx.setShadow(offset: .zero, blur: 4, color: color(cyan, 0.8))
            ctx.strokePath()
            ctx.restoreGState()
        }
        glow(ctx, -6, 13, 7, 0xFFFFFF, 0.88)
        glow(ctx, 8, -14, 6, 0xFFE6FF, 0.8)
        ctx.restoreGState()
        ctx.setStrokeColor(color(0xF4FFFF, 0.55))
        ctx.setLineWidth(0.8)
        ctx.strokeEllipse(in: ball)
        if phase == .success || phase == .protection || phase == .message {
            ctx.setFillColor(color(0x071228, 0.68))
            ctx.fillEllipse(in: ball.insetBy(dx: 6, dy: 6))
            let symbol = phase == .success ? "checkmark" : (phase == .protection ? "lock.fill" : "info")
            if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(paletteColors: [.white])) {
                image.draw(in: CGRect(x: -7, y: -7, width: 14, height: 14))
            }
        }
        ctx.restoreGState()
    }

    private func waves(_ ctx: CGContext, _ cyan: Int, _ pink: Int) {
        let t = time * 5.3
        let energy = phase == .processing ? 0.43 : amplitude
        ctx.saveGState()
        ctx.translateBy(x: 77, y: 33)
        ctx.setBlendMode(.screen)
        ctx.setLineJoin(.round)
        for i in 0..<9 {
            let a = Double(i) / 8.0
            let path = CGMutablePath()
            for n in 0...96 {
                let u = Double(n)/96
                let envelope = pow(sin(.pi*u), 1.1)
                let ripple = sin(u*15.6 - t + a*3.4) + 0.48 * cos(u*25 + t*0.62 - a*1.6)
                let y = envelope * (2.2 + energy*6.4) * ripple
                let p = CGPoint(x: u*132, y: y)
                if n == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            ctx.saveGState()
            ctx.addPath(path)
            ctx.setLineWidth(i == 0 || i == 8 ? 1.35 : 0.85)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            let opacity = i == 0 || i == 8 ? 0.98 : 0.39
            linear(ctx, [color(cyan, opacity), color(0x9FBFFF, opacity), color(pink, opacity)],
                   from: .zero, to: CGPoint(x: 132, y: 0))
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        let cyan = phase == .success ? 0x48FFD4 : 0x36E7FF
        let pink = phase == .success ? 0x29CFC3 : 0xFF73DD
        let body = CGRect(x: 14, y: 13, width: 244, height: 60)
        let shape = pill(body)
        let t = time * 1.65
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 10, color: color(0x12152F, 0.53))
        ctx.addPath(shape)
        ctx.setFillColor(color(0x0C1023, 0.96))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        for (shade, x) in [(cyan, 56.0), (0x7C66FF, 128.0), (pink, 207.0)] {
            ctx.saveGState()
            ctx.translateBy(x: x + 16*sin(t + x), y: 43)
            ctx.scaleBy(x: 1.7, y: 1)
            glow(ctx, 0, 0, 43, shade, 0.39 + 0.21*amplitude)
            ctx.restoreGState()
        }
        ctx.setBlendMode(.destinationIn)
        let fade = [color(0, 0), color(0), color(0), color(0, 0)] as CFArray
        if let mask = CGGradient(colorsSpace: space, colors: fade, locations: [0, 0.068, 0.932, 1]) {
            ctx.drawLinearGradient(mask, start: .zero, end: CGPoint(x: bounds.width, y: 0), options: [])
        }
        ctx.endTransparencyLayer()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        linear(ctx, [color(0x303351,0.98), color(0x12172E,0.97), color(0x0C1020,0.98)],
               from: CGPoint(x: 100, y: 73), to: CGPoint(x: 100, y: 13))
        glow(ctx, 38, 31 + 10*sin(t), 62, cyan, 0.32)
        glow(ctx, 134 + 45*cos(t), 6, 70, 0x6154FA, 0.37)
        glow(ctx, 224, 63 + 12*cos(t), 65, pink, 0.20)
        linear(ctx, [color(0xFFFFFF,0.18),color(0xFFFFFF,0.01)],
               from: CGPoint(x: 0, y: 73), to: CGPoint(x: 0, y: 64))
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.setLineWidth(1.1)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        linear(ctx, [color(cyan,0.96), color(0xE8FCFF,0.8), color(0x8073EA,0.55), color(pink,0.83)],
               from: CGPoint(x: 15, y: 56), to: CGPoint(x: 252, y: 19))
        ctx.restoreGState()
        orb(ctx, cyan, pink)
        ctx.setFillColor(color(0xFFFFFF, 0.12))
        ctx.fillEllipse(in: cross.frame.insetBy(dx: 2, dy: 2))
        ctx.setLineWidth(0.6)
        ctx.setStrokeColor(color(0xFFFFFF, 0.24))
        ctx.strokeEllipse(in: cross.frame.insetBy(dx: 2, dy: 2))

        let live = phase == .listening || phase == .preview
        if live || phase == .processing {
            waves(ctx, cyan, pink)
            let title = phase == .processing ? "Đang chép lời…" : text
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor.white]
            if phase == .listening {
                ctx.setFillColor(color(0xFF677C))
                ctx.fillEllipse(in: CGRect(x: 77, y: 51, width: 6, height: 6))
            }
            (title as NSString).draw(at: CGPoint(x: phase == .listening ? 88 : 77, y: 46), withAttributes: attrs)
            if live {
                let clock = String(format: "%02d:%02d", seconds / 60, seconds % 60) as NSString
                clock.draw(at: CGPoint(x: 174, y: 46), withAttributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium),
                    .foregroundColor: NSColor(white: 1, alpha: 0.88)])
            }
        } else {
            let p = NSMutableParagraphStyle()
            p.lineBreakMode = .byWordWrapping
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: text.count > 50 ? 11 : 12, weight: .medium),
                .foregroundColor: NSColor.white, .paragraphStyle: p]
            let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
            let h = min(46, ceil((text as NSString).boundingRect(with: CGSize(width: 142, height: 100), options: options, attributes: attrs).height))
            (text as NSString).draw(with: CGRect(x: 74, y: 43 - h/2, width: 142, height: h), options: options, attributes: attrs)
        }
    }
}
