import SwiftUI
import NotchmeCore

/// The "working" ring. Core Animation turns it: it is always on screen, so it must not cost our process a frame.
struct Spinner: NSViewRepresentable {
    let size: CGFloat
    let lineWidth: CGFloat
    let color: Color             // an input, so that a theme change reaches updateNSView
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> SpinnerView { SpinnerView(size: size, lineWidth: lineWidth) }

    func updateNSView(_ view: SpinnerView, context: Context) {
        view.color = NSColor(color)
        view.spins = !reduceMotion
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SpinnerView, context: Context) -> CGSize? {
        CGSize(width: size, height: size)
    }
}

final class SpinnerView: NSView {
    var spins = false {
        didSet { if spins != oldValue { animate() } }
    }

    /// Only the stroke changes: the animation goes on.
    var color = NSColor.clear {
        didSet {
            guard color != oldValue else { return }

            CATransaction.begin()
            CATransaction.setDisableActions(true)
            track.strokeColor = color.withAlphaComponent(0.3).cgColor
            arc.strokeColor = color.cgColor
            CATransaction.commit()
        }
    }

    private let track = CAShapeLayer()
    private let arc = CAShapeLayer()

    init(size: CGFloat, lineWidth: CGFloat) {
        let bounds = CGRect(x: 0, y: 0, width: size, height: size)
        super.init(frame: bounds)
        wantsLayer = true

        // A ring of radius 9.8 on the 24 x 24 grid of StatusBadge. The arc runs 270 degrees clockwise from the top.
        let center = CGPoint(x: size / 2, y: size / 2), radius = size * 9.8 / 24
        let circle = CGMutablePath(), part = CGMutablePath()
        circle.addArc(center: center, radius: radius, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
        part.addArc(center: center, radius: radius, startAngle: .pi / 2, endAngle: .pi, clockwise: true)

        for (shape, path) in [(track, circle), (arc, part)] {
            shape.frame = bounds
            shape.path = path
            shape.fillColor = nil
            shape.lineWidth = lineWidth
            shape.lineCap = .round
            layer?.addSublayer(shape)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Clicks go to the row under it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// A layer that leaves its window loses its animations.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        viewDidChangeBackingProperties()
        animate()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()

        for shape in [track, arc] { shape.contentsScale = window?.backingScaleFactor ?? 2 }
    }

    private func animate() {
        arc.removeAllAnimations()
        guard spins, window != nil else { return }

        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.toValue = -2 * Double.pi
        turn.duration = Config.spinnerPeriod
        turn.repeatCount = .infinity
        turn.isRemovedOnCompletion = false
        arc.add(turn, forKey: "spin")
    }
}
