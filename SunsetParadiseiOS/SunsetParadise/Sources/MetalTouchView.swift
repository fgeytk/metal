import MetalKit
import UIKit

// Équivalent iOS de DemoView (main.swift) : là où macOS reçoit mouseMoved
// en continu, iOS ne connaît que le contact — touchesBegan/Moved/Ended.
// La loupe est donc active uniquement pendant que le doigt touche l'écran.
final class MetalTouchView: MTKView {
    var onTouch: ((CGPoint) -> Void)?
    var onTouchEnd: (() -> Void)?

    private func normalizedPoint(from touches: Set<UITouch>) -> CGPoint? {
        guard let t = touches.first, bounds.width > 0, bounds.height > 0 else { return nil }
        let p = t.location(in: self)
        // UIKit a l'origine en haut à gauche, y vers le bas : on flip le y
        // pour retrouver la même convention que le shader (y vers le haut,
        // identique à celle utilisée côté macOS).
        return CGPoint(x: p.x / bounds.width, y: 1 - p.y / bounds.height)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let p = normalizedPoint(from: touches) { onTouch?(p) }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let p = normalizedPoint(from: touches) { onTouch?(p) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        onTouchEnd?()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        onTouchEnd?()
    }
}
