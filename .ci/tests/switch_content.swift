import Foundation

// Updates, DLC, cheats and saves of Switch games, with made up files in a folder of its own

func L(_ key: String) -> String { key }

@main struct Test {
    static let fm = FileManager.default
    static var failed = false
    static func check(_ ok: Bool, _ what: String) {
        print("  \(ok ? "ok" : "FAILED"): \(what)")
        if !ok { failed = true }
    }
    static func write(_ url: URL, _ text: String) {
        try! fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try! Data(text.utf8).write(to: url)
    }
    static func read(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }
    static func package(_ url: URL, _ names: [String]) {
        var table = Data(), entries = Data()
        for name in names {
            entries += Data(count: 16) + withUnsafeBytes(of: UInt32(table.count).littleEndian) { Data($0) } + Data(count: 4)
            table += Data(name.utf8) + [0]
        }
        let number = { (n: Int) in withUnsafeBytes(of: UInt32(n).littleEndian) { Data($0) } }
        try! (Data("PFS0".utf8) + number(names.count) + number(table.count) + Data(count: 4) + entries + table).write(to: url)
    }

    static func main() throws {
        let base = fm.temporaryDirectory.appendingPathComponent("switch-content-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: base) }
        SwitchFolders.root = base.appendingPathComponent("Eden", isDirectory: true)
        let picked = base.appendingPathComponent("picked", isDirectory: true)
        try fm.createDirectory(at: picked, withIntermediateDirectories: true)
        let game: UInt64 = 0x0100ABCDEF012000
        let key = "0000000000000010"
        let file = { picked.appendingPathComponent($0) }

        print("What a file is")
        package(file("update.nsp"), ["a.cnmt.nca", "b.nca", "0100abcdef012800\(key).tik", "0100abcdef012800\(key).cert"])
        package(file("dlc.nsp"), ["a.cnmt.nca", "b.cnmt.nca", "0100abcdef013001\(key).tik", "0100abcdef013002\(key).tik"])
        package(file("game.nsp"), ["a.cnmt.nca", "0100abcdef012000\(key).tik"])
        package(file("plain.nsp"), ["a.cnmt.nca", "b.nca"])
        package(file("merged.nsp"), ["a.cnmt.nca", "b.cnmt.nca", "0100abcdef012800\(key).tik"])
        write(file("text.nsp"), "nothing")
        write(file("Game [0100ABCDEF012800][v65536].xci"), "x")
        write(file("Game [0100ABCDEF012000].nsp"), "x")
        check(SwitchID.addon(file("update.nsp")).map { SwitchID.same($0, game) && SwitchID.kind($0) == .update } == true, "an update by its ticket")
        check(SwitchID.addon(file("dlc.nsp")).map { SwitchID.same($0, game) && SwitchID.kind($0) == .dlc } == true, "a DLC pack by its tickets")
        check(SwitchID.addon(file("Game [0100ABCDEF012800][v65536].xci")) != nil, "an update by its name")
        for name in ["game.nsp", "plain.nsp", "merged.nsp", "text.nsp", "Game [0100ABCDEF012000].nsp"] {
            check(SwitchID.addon(file(name)) == nil, "\(name) stays a game")
        }

        print("Updates and DLC")
        try SwitchAddons.add(file("update.nsp"), to: "NX1")
        try SwitchAddons.add(file("update.nsp"), to: "NX1")
        try SwitchAddons.add(file("dlc.nsp"), to: "NX1")
        check(SwitchAddons.list("NX1").map(\.kind) == [.dlc, .update] && SwitchAddons.list("NX2").isEmpty, "each once, for its game only")
        let named = SwitchAddon(file: file("Kite Island [0100ABCDEF012800][v65536].nsp"), enabled: true, bytes: 0, kind: .update)
        check(named.name == "Kite Island" && named.version == "v65536", "a file's name without its tags: \(named.name), \(named.version ?? "-")")
        try SwitchAddons.set(SwitchAddons.list("NX1")[1], of: "NX1", enabled: false)
        check(try fm.contentsOfDirectory(atPath: SwitchAddons.folder("NX1").path) == ["dlc.nsp"], "off: the core doesn't see it")
        check(SwitchAddons.list("NX1").map(\.enabled) == [true, false], "but it is still listed")
        SwitchAddons.removeAll("NX1")
        check(SwitchAddons.list("NX1").isEmpty, "gone with the game")
        check(((try? SwitchAddons.add(file("update.nsp"), to: "../x")) == nil), "never outside its folder")

        print("Cheats")
        let list = "{Master}\n580f0000 01234567\n[Infinite [hearts]]\n04000000 00ABCDEF 00000001\n\n04000000 00ABCDF0 00000002\n[Broken]\nhello\n[Coins]\n  04000000 11111111 0000270F  "
        let cheats = SwitchCheats.parse(list, name: "file")
        check(cheats.map(\.name) == ["Master", "Infinite [hearts]", "Coins"], "a list: \(cheats.map(\.name))")
        check(SwitchCheats.parse("04000000 11111111 0000270F", name: "file").map(\.name) == ["file"], "codes without a name")
        check(SwitchCheats.codes("0400000 1") == nil && SwitchCheats.codes("") == nil, "what isn't a code")
        try SwitchCheats.save(cheats, for: "NX1")
        check(read(SwitchCheats.handed("NX1"))?.contains("[Infinite hearts]\n04000000 00ABCDEF 00000001\n04000000 00ABCDF0 00000002") == true, "the core's file")
        check(SwitchCheats.list("NX1") == cheats, "kept")
        try SwitchCheats.save(cheats.map { var c = $0; c.enabled = false; return c }, for: "NX1")
        check(!fm.fileExists(atPath: SwitchCheats.handed("NX1").path) && SwitchCheats.list("NX1").count == 3, "all off: no file for the core")

        print("Saves")
        let backups = base.appendingPathComponent("Save Backups", isDirectory: true)
        let saves = SwitchFolders.root.appendingPathComponent("nand/user/save/0000000000000000", isDirectory: true)
        check(SwitchSaves.folder(game) == nil, "nothing played yet: no place for a save")
        let bytes: [UInt8] = Array(0x11...0x20)
        try fm.createDirectory(at: SwitchFolders.root.appendingPathComponent("nand/system/save/8000000000000010/su/avators"), withIntermediateDirectories: true)
        try (Data(count: 16) + Data(bytes) + Data(count: 1600)).write(to: SwitchFolders.root.appendingPathComponent("nand/system/save/8000000000000010/su/avators/profiles.dat"))
        let player = "201F1E1D1C1B1A191817161514131211"
        check(SwitchSaves.player() == player, "the player's folder: \(SwitchSaves.player() ?? "none")")
        let own = saves.appendingPathComponent("\(player)/0100ABCDEF012000", isDirectory: true)
        check(SwitchSaves.folder(game)?.path == own.path, "where a save will be")
        write(own.appendingPathComponent(".yuzu_save_size"), "x")
        check(SwitchSaves.folders(game).isEmpty, "a save that was only reserved is none")
        write(own.appendingPathComponent("slot/data.bin"), "first")
        write(saves.appendingPathComponent("\(SwitchSaves.console)/0100ABCDEF012000/shared.bin"), "shared")
        write(saves.appendingPathComponent("\(player)/0100ABCDEF014000/other.bin"), "other game")
        check(SwitchSaves.folders(game).map { SwitchSaves.isConsole($0) } == [false, true], "both of its folders, the player's first")
        let out = base.appendingPathComponent("out", isDirectory: true)
        check(try SwitchSaves.collect(game, into: out) && read(out.appendingPathComponent("player/slot/data.bin")) == "first"
            && read(out.appendingPathComponent("console/shared.bin")) == "shared", "exported")
        write(own.appendingPathComponent("slot/data.bin"), "second")
        let wrapped = base.appendingPathComponent("zip", isDirectory: true)
        try fm.createDirectory(at: wrapped, withIntermediateDirectories: true)
        try fm.copyItem(at: out, to: wrapped.appendingPathComponent("My Game 2026"))
        let parts = SwitchSaves.parts(in: wrapped)
        check(parts?.count == 2, "found again inside the folder a zip makes")
        check(SwitchSaves.restore(parts ?? [], title: game, name: "My/Game", backups: backups, stamp: "now") == nil && read(own.appendingPathComponent("slot/data.bin")) == "first", "imported")
        let kept = try fm.contentsOfDirectory(atPath: backups.path)
        check(kept.contains { read(backups.appendingPathComponent("\($0)/slot/data.bin")) == "second" }, "the replaced one is kept: \(kept.sorted())")
        // bare files, in the ways other tools pack them
        for (index, path) in ["", "JKSV save/", "0100ABCDEF012000/", "nand/user/save/0000000000000000/0123456789ABCDEF0123456789ABCDEF/0100ABCDEF012000/"].enumerated() {
            let from = base.appendingPathComponent("tool\(index)", isDirectory: true)
            write(from.appendingPathComponent(path + "a.bin"), "tool \(index)")
            write(from.appendingPathComponent(path + "b/c.bin"), "c")
            let parts = SwitchSaves.parts(in: from, like: own) ?? []
            check(SwitchSaves.restore(parts, title: game, name: "Game", backups: backups, stamp: "tool") == nil && read(own.appendingPathComponent("a.bin")) == "tool \(index)"
                && read(own.appendingPathComponent("b/c.bin")) == "c" && read(own.appendingPathComponent("slot/data.bin")) == nil, "from '\(path)'")
        }
        // a save that is one folder: it isn't taken for a wrapper
        try fm.removeItem(at: own)
        write(own.appendingPathComponent("slot/data.bin"), "here")
        let one = base.appendingPathComponent("one", isDirectory: true)
        write(one.appendingPathComponent("slot/data.bin"), "one folder")
        check(SwitchSaves.restore(SwitchSaves.parts(in: one, like: own) ?? [], title: game, name: "Game", backups: backups, stamp: "one") == nil && read(own.appendingPathComponent("slot/data.bin")) == "one folder", "a save of a single folder")
        check(SwitchSaves.parts(in: base.appendingPathComponent("missing")) == nil, "nothing to import")
        check(read(saves.appendingPathComponent("\(player)/0100ABCDEF014000/other.bin")) == "other game", "other games are left alone")
        check(SwitchSaves.delete(game) && SwitchSaves.folders(game).isEmpty && !SwitchSaves.delete(game), "deleted, once")

        // The cloud: up from here, down on a phone with another player
        write(own.appendingPathComponent("slot/data.bin"), "cloud")
        let cloud = base.appendingPathComponent("cloud", isDirectory: true)
        try fm.createDirectory(at: cloud, withIntermediateDirectories: true)
        let item = { CloudSaveItem(system: "Switch", id: "0100ABCDEF012000", title: "Game", local: SwitchSaves.folder(game)!, device: $0) }
        let store = { UserDefaults(suiteName: "switch-content-\(UUID().uuidString)")! }
        _ = CloudSync(root: cloud, defaults: store(), backups: backups).sync(item("one"), gate: CloudGate())
        SwitchFolders.root = base.appendingPathComponent("Second", isDirectory: true)
        write(SwitchFolders.root.appendingPathComponent("nand/user/save/0000000000000000/0123456789ABCDEF0123456789ABCDEF/0100000000099000/x"), "x")
        _ = CloudSync(root: cloud, defaults: store(), backups: backups).sync(item("two"), gate: CloudGate())
        check(read(SwitchSaves.folder(game)!.appendingPathComponent("slot/data.bin")) == "cloud", "a save arrives on the other phone, for its own player")

        print(failed ? "FAILED" : "All good")
        exit(failed ? 1 : 0)
    }
}
