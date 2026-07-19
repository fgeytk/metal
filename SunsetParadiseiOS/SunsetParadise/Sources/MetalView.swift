import SwiftUI

// Pont SwiftUI -> UIKit : héberge GameViewController (et son MTKView)
// dans la hiérarchie de vues SwiftUI de l'app.
struct MetalView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> GameViewController {
        GameViewController()
    }

    func updateUIViewController(_ uiViewController: GameViewController, context: Context) {}
}
