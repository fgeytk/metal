import MetalKit
import UIKit

final class GameViewController: UIViewController {
    private var renderer: Renderer!

    override func loadView() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            fatalError("Metal n'est pas disponible sur cet appareil")
        }
        let view = MetalTouchView(frame: .zero, device: device)
        view.colorPixelFormat = .bgra8Unorm
        // Clampé par le système au vrai taux de rafraîchissement de l'écran :
        // 60 fps sur un écran classique, 120 sur ProMotion.
        view.preferredFramesPerSecond = 120
        self.view = view
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let view = self.view as? MetalTouchView, let device = view.device else { return }

        do {
            renderer = try Renderer(device: device)
        } catch {
            fatalError("Erreur de compilation du shader :\n\(error)")
        }
        view.delegate = renderer
        view.onTouch = { [weak self] p in
            self?.renderer.touch = p
            self?.renderer.touchActive = 1
        }
        view.onTouchEnd = { [weak self] in
            self?.renderer.touchActive = 0
        }
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
}
