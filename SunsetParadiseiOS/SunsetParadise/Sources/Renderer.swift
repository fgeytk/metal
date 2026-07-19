import MetalKit
import QuartzCore

// Miroir exact du struct Uniforms de Shader.metal : mêmes champs, même
// ordre, mêmes offsets (float2 s'aligne sur 8 octets côté GPU ->
// res(0), time(8), touchActive(12), touch(16)).
struct Uniforms {
    var resX: Float
    var resY: Float
    var time: Float
    var touchActive: Float = 0
    var touchX: Float = 0.5
    var touchY: Float = 0.35
}

final class Renderer: NSObject, MTKViewDelegate {
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState
    let start = CACurrentMediaTime()

    // Mis à jour depuis les callbacks tactiles de MetalTouchView.
    var touch = CGPoint(x: 0.5, y: 0.35)
    var touchActive: Float = 0

    init(device: MTLDevice) throws {
        queue = device.makeCommandQueue()!
        // Contrairement à la version macOS (compilation du source au runtime),
        // ici Shader.metal fait partie de la target Xcode : il est précompilé
        // en default.metallib au build, ce qui est le chemin normal pour une
        // vraie app.
        let lib = try device.makeDefaultLibrary(bundle: .main)
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = lib.makeFunction(name: "vmain")
        desc.fragmentFunction = lib.makeFunction(name: "fmain")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try device.makeRenderPipelineState(descriptor: desc)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let rpd = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let cb = queue.makeCommandBuffer(),
              let enc = cb.makeRenderCommandEncoder(descriptor: rpd) else { return }

        var u = Uniforms(resX: Float(view.drawableSize.width),
                         resY: Float(view.drawableSize.height),
                         time: Float(CACurrentMediaTime() - start),
                         touchActive: touchActive,
                         touchX: Float(touch.x), touchY: Float(touch.y))
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        cb.present(drawable)
        cb.commit()
    }
}
