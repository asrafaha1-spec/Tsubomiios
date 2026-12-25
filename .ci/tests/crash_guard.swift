import Foundation

// Crash Guard over several runs of the app. It never asked anything from its first day: opening the library cleared
// the game that had been running before the crash report was read

struct GameApp { let titleId: String }
func L(_ text: String) -> String { text }
func v3k_log_ui(_ text: String) { print("    \(text)") }

@main struct Test {
    static var failed = false
    static func check(_ ok: Bool, _ what: String) {
        print("  \(ok ? "ok" : "FAILED"): \(what)")
        if !ok { failed = true }
    }
    /// What the library does when Hinoki is opened, and a moment later when it looks for a report
    static func open(crashed: Bool, launching: String? = nil) {
        CrashGuard.appOpened()
        if let launching { CrashGuard.gameStarted(launching) }
        if crashed { CrashGuard.noteCrash() }
    }
    static func played(_ seconds: Double) {
        let defaults = UserDefaults.standard
        defaults.set(defaults.double(forKey: "hinoki.crashGuard.started") + seconds, forKey: "hinoki.crashGuard.alive")
    }

    static func main() {
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("hinoki.crashGuard") {
            UserDefaults.standard.removeObject(forKey: key)
        }
        open(crashed: false)
        CrashGuard.gameStarted("A"); open(crashed: true)
        check(CrashGuard.pending("A")?.early == true, "a game that crashed while starting is asked about")
        CrashGuard.answered("A")
        check(CrashGuard.pending("A") == nil, "once")
        CrashGuard.gameStarted("A"); played(600); open(crashed: true)
        check(CrashGuard.pending("A")?.early == false, "a crash later in the game is told apart")
        CrashGuard.gameStarted("A"); open(crashed: true)
        check(CrashGuard.pending("A")?.count == 2, "crashes in a row are counted")
        CrashGuard.gameStarted("A"); CrashGuard.gameEnded()
        check(CrashGuard.pending("A") == nil, "a session that ends normally clears it")
        CrashGuard.gameStarted("B"); open(crashed: false)
        check(CrashGuard.pending("B") == nil, "a game that was swiped away did not crash")
        open(crashed: true)
        check(CrashGuard.pending("B") == nil, "nor is it blamed for a crash of the library afterwards")
        CrashGuard.gameStarted("A"); open(crashed: true, launching: "C")
        check(CrashGuard.pending("A") != nil && CrashGuard.pending("C") == nil, "a game started before the report was read is not blamed")
        print(failed ? "FAILED" : "All good")
        exit(failed ? 1 : 0)
    }
}
