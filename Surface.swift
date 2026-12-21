// SPDX-License-Identifier: AGPL-3.0-or-later
import AppKit

final class Overlay: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class Surface: NSView {
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    var padMode = false
    var calibrating = false
    var onFrame: ([Finger]) -> Void = { _ in }
    var onCorner: (CGPoint) -> Void = { _ in }
    var onCancel: () -> Void = {}
    private var slots = Slots<NSObject>()
    private var dragging = false
    private var pair = false
    var dots = [Finger]() { didSet { needsDisplay = true } }

    func clear() {
        slots = Slots()
        dragging = false
        dots = []
    }
    override func draw(_ dirtyRect: NSRect) {
        // A completely clear window passes mouse events through on macOS.
        NSColor.black.withAlphaComponent(0.02).setFill()
        bounds.fill()
        (calibrating ? NSColor.systemOrange : NSColor.systemMint).setStroke()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        edge.lineWidth = 2
        edge.stroke()
        for p in dots {
            let x = bounds.width * CGFloat(p.x) / 10000
            let y = bounds.height * CGFloat(p.y) / 10000
            NSColor.systemMint.withAlphaComponent(0.55).setFill()
            NSBezierPath(ovalIn: CGRect(x: x-12, y: y-12, width: 24, height: 24)).fill()
        }
    }
    override func mouseDown(with e: NSEvent) {
        if calibrating { onCorner(convert(e.locationInWindow, from: nil)); return }
        guard !padMode else { return }
        dragging = true
        pair = e.modifierFlags.contains(.option)
        mouseDragged(with: e)
    }
    override func mouseDragged(with e: NSEvent) {
        guard dragging else { return }
        let p = convert(e.locationInWindow, from: nil)
        let x = p.x / bounds.width, y = p.y / bounds.height
        var f = [Finger(0,x,y)]
        if pair { f.append(Finger(1,1-x,1-y)) }
        onFrame(f)
    }
    override func mouseUp(with e: NSEvent) {
        if dragging { dragging = false; onFrame([]) }
    }
    private func report(_ e: NSEvent) {
        guard padMode && !calibrating else { return }
        let touches = e.touches(matching: .touching, in: self)
        var positions = [NSObject:CGPoint]()
        for t in touches {
            guard let key = t.identity as? NSObject else { onCancel(); return }
            positions[key] = t.normalizedPosition
        }
        guard slots.update(Array(positions.keys)) else { onCancel(); return }
        onFrame(positions.compactMap { key, p -> Finger? in
            guard let id = slots.ids[key] else { return nil }
            return Finger(id, p.x, 1-p.y)
        }.sorted { $0.id < $1.id })
    }
    override func touchesBegan(with event: NSEvent) { report(event) }
    override func touchesMoved(with event: NSEvent) { report(event) }
    override func touchesEnded(with event: NSEvent) { report(event) }
    override func touchesCancelled(with event: NSEvent) { if padMode { onCancel() } }
}
