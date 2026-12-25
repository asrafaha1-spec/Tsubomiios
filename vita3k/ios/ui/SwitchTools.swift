// Vita3K emulator project
// Copyright (C) 2026 Vita3K team
// SPDX-License-Identifier: GPL-2.0-or-later

// The game menu's tools while a Switch game runs: its picture for screenshots and translation, notes over the game,
// its speed, and the session recap. The Switch core draws into a view of its own (EdenMetalLayerView).

import Photos
import SwiftUI
import UIKit

@MainActor
enum SwitchTools {
    // MARK: The picture

    static func gameView() -> UIView? {
        func search(_ view: UIView) -> UIView? {
            if String(describing: type(of: view)).hasSuffix("EdenMetalLayerView") { return view }
            for next in view.subviews { if let found = search(next) { return found } }
            return nil
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { if let found = search(window) { return found } }
        }
        return nil
    }

    /// What the game shows now (the menu over it is not in it), cut to the console's 16:9. nil: nothing to see
    static func picture(width: CGFloat? = nil) -> UIImage? {
        guard let view = gameView(), view.bounds.width > 1, view.bounds.height > 1 else { return nil }
        let bounds = view.bounds
        let wide = min(bounds.width, bounds.height * 16 / 9), high = wide * 9 / 16
        let area = CGRect(x: (bounds.width - wide) / 2, y: (bounds.height - high) / 2, width: wide, height: high)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = width.map { $0 / wide } ?? (view.window?.screen.scale ?? UIScreen.main.scale)
        var drawn = false
        let image = UIGraphicsImageRenderer(size: area.size, format: format).image { _ in
            drawn = view.drawHierarchy(in: CGRect(x: -area.minX, y: -area.minY, width: bounds.width, height: bounds.height), afterScreenUpdates: false)
        }
        return drawn && !isBlank(image) ? image : nil
    }

    private static func isBlank(_ image: UIImage) -> Bool {
        guard let source = image.cgImage else { return true }
        var small = [UInt8](repeating: 0, count: 32 * 18 * 4)
        let seen = small.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: 32, height: 18, bitsPerComponent: 8, bytesPerRow: 32 * 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(source, in: CGRect(x: 0, y: 0, width: 32, height: 18))
            return true
        }
        guard seen else { return true }
        return !small.enumerated().contains { $0.offset % 4 != 3 && $0.element > 3 }
    }

    static func screenshot() {
        guard let image = picture(), let data = image.pngData() else {
            note(L("Couldn't take a picture of the game"))
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { note(L("Hinoki may not add to Photos. Allow it in the Settings app.")) }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            } completionHandler: { done, _ in
                DispatchQueue.main.async { note(done ? L("Screenshot saved to Photos") : L("The screenshot couldn't be saved")) }
            }
        }
    }

    // MARK: Notes

    private static weak var shownNote: UIView?

    /// A short text over the game, gone by itself
    static func note(_ text: String) {
        guard let window = gameView()?.window ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.windows.first(where: \.isKeyWindow) else { return }
        shownNote?.removeFromSuperview()
        let label = UILabel()
        label.text = text
        label.textColor = .white
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.numberOfLines = 0
        label.textAlignment = .center
        let box = UIView()
        box.backgroundColor = UIColor.black.withAlphaComponent(0.8)
        box.layer.cornerRadius = 14
        box.isUserInteractionEnabled = false
        box.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(label)
        window.addSubview(box)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 16), label.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -16),
            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 10), label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            box.centerXAnchor.constraint(equalTo: window.centerXAnchor), box.bottomAnchor.constraint(equalTo: window.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            box.widthAnchor.constraint(lessThanOrEqualTo: window.widthAnchor, multiplier: 0.8),
        ])
        shownNote = box
        UIAccessibility.post(notification: .announcement, argument: text)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            UIView.animate(withDuration: 0.3, animations: { box.alpha = 0 }) { _ in box.removeFromSuperview() }
        }
    }

    // MARK: Speed

    static let speeds = [25, 50, 75, 100, 150, 200, 300, 400, 0]
    private(set) static var speed = 100

    static func speedName(_ percent: Int) -> String {
        percent == 0 ? L("Unlimited") : percent == 100 ? L("Normal (100%)") : "\(percent)%"
    }

    static func setSpeed(_ percent: Int) {
        speed = percent
        NotificationCenter.default.post(name: Notification.Name("HinokiSwitchSpeed"), object: NSNumber(value: percent))
    }

    /// The core starts every game at its normal speed, also one picked in the HOME Menu
    static let newGame = NotificationCenter.default.addObserver(forName: Notification.Name("HinokiSwitchPlayback"), object: nil, queue: .main) { note in
        let starts = (note.object as? NSNumber)?.boolValue ?? false
        MainActor.assumeIsolated {
            speed = 100
            if !starts { LiveTranslator.shared.stop() }
        }
    }

    /// The view on top of a window, for what has to stay when the menu closes
    static func top(of window: UIWindow) -> UIView {
        var top = window.rootViewController
        while let next = top?.presentedViewController, !(next is UIAlertController) { top = next }
        return top?.view ?? window
    }

    // MARK: A session

    private static var rates: NSObjectProtocol?

    /// A game was started from the library, and the library hasn't cleaned up after it yet
    private(set) static var playing = false

    static func started(_ game: GameApp) {
        playing = true
        speed = 100
        SessionRecap.shared.start(titleId: game.titleId, title: game.title, is3DS: false, system: "switch")
        InstantReplay.shared.gameStarted()
        guard rates == nil else { return }
        rates = NotificationCenter.default.addObserver(forName: Notification.Name("HinokiSwitchRate"), object: nil, queue: .main) { note in
            let fps = note.userInfo?["fps"] as? Double ?? 0, shown = note.userInfo?["shown"] as? Double ?? 0
            MainActor.assumeIsolated { SessionRecap.shared.sample(fps: fps, outputFPS: shown, peakGapMs: 0) }
        }
    }

    /// Back in the library. Only the first call counts: the next game may be running at the second
    static func ended(_ model: LibraryModel) {
        guard playing else { return }
        playing = false
        MenuMusic.shared.switchPlayback(false)
        CrashGuard.gameEnded()
        defer { model.reload() }
        LiveTranslator.shared.stop()
        InstantReplay.shared.gameEnded()
        shownNote?.removeFromSuperview()
        speed = 100
        if let recap = SessionRecap.shared.finish(), SessionRecap.enabled { model.recap = recap }
        // (its save goes to the cloud when the core is done with it: SwitchTeardown)
        if !SwitchTeardown.shared.closing { CloudSaves.shared.gameEnded() }
    }
}
