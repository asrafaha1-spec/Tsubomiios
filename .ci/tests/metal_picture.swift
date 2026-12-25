import Metal
import QuartzCore
import UIKit

// Does drawHierarchy see what a CAMetalLayer shows? (SwitchTools.picture)
final class MetalView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
}

@main final class App: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    let game = MetalView()
    var queue: MTLCommandQueue!
    var ticks = 0

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds), controller = UIViewController()
        game.frame = window.bounds
        controller.view.addSubview(game)
        // something over it, like the game menu: not in the picture
        let menu = UIView(frame: window.bounds)
        menu.backgroundColor = .blue
        controller.view.addSubview(menu)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
        let layer = game.layer as! CAMetalLayer
        layer.device = MTLCreateSystemDefaultDevice()
        layer.framebufferOnly = true
        layer.drawableSize = CGSize(width: 640, height: 360)
        queue = layer.device!.makeCommandQueue()
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in self.tick(layer) }
        return true
    }

    func tick(_ layer: CAMetalLayer) {
        ticks += 1
        if ticks < 20, let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = drawable.texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 1, green: 0.5, blue: 0, alpha: 1)
            commands.makeRenderCommandEncoder(descriptor: pass)?.endEncoding()
            commands.present(drawable)
            commands.commit()
        }
        guard ticks == 30 else { return }
        var drawn = false
        let image = UIGraphicsImageRenderer(size: game.bounds.size).image { _ in drawn = game.drawHierarchy(in: game.bounds, afterScreenUpdates: false) }
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        print("drawn \(drawn), colour \(pixel)")
        print(drawn && pixel[0] > 200 && pixel[1] > 80 && pixel[1] < 200 && pixel[2] < 60 ? "PICTURE ok" : "PICTURE missing")
        fflush(stdout)
    }
}
