// Vita3K emulator project
// Copyright (C) 2026 Vita3K team
// SPDX-License-Identifier: GPL-2.0-or-later

// What belongs to a Switch game besides its file: updates and DLC (Eden/addons/<library ID>/), cheats
// (Eden/cheats/<library ID>.json, handed to the core as Eden/mods/<library ID>/cheat_hinoki.txt) and its save
// (Eden/nand/user/save/). The core reads all of it when the game starts. No screens here, so the Mac test
// (.ci/tests/switch_content.swift) runs this file as it is.

import Foundation

enum SwitchFolders {
    /// (the test uses a folder of its own)
    nonisolated(unsafe) static var root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Eden", isDirectory: true)
}

/// Title IDs. A game's ends in 0 to 1FFF = 0; its update adds 0x800, its DLC 0x1000 and up.
enum SwitchID {
    enum Kind: Equatable { case game, update, dlc }

    static func kind(_ id: UInt64) -> Kind {
        let low = id & 0x1FFF
        return low == 0x800 ? .update : low >= 0x1000 ? .dlc : .game
    }

    static func same(_ first: UInt64, _ second: UInt64) -> Bool { first & ~0x1FFF == second & ~0x1FFF }

    static func parse(_ text: String) -> UInt64? {
        guard text.count == 16, text.hasPrefix("01"), text.allSatisfy(\.isHexDigit) else { return nil }
        return UInt64(text, radix: 16)
    }

    /// The ID in a file's name, like "Game [0100ABCDEF012800][v65536].nsp"
    static func inName(_ name: String) -> UInt64? {
        guard let range = name.range(of: #"\[01[0-9A-Fa-f]{14}\]"#, options: .regularExpression) else { return nil }
        return parse(String(name[range].dropFirst().dropLast()))
    }

    /// An .nsp starts with a plain list of its files: every title has one ".cnmt.nca", and a ticket is named after
    /// its title. nil: not such a file.
    static func contents(_ url: URL) -> (tickets: Set<UInt64>, titles: Int)? {
        guard url.pathExtension.lowercased() == "nsp", let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        guard let head = try? file.read(upToCount: 16), head.count == 16, head.prefix(4) == Data("PFS0".utf8) else { return nil }
        let number = { (at: Int) -> Int in (0..<4).reduce(0) { $0 | Int(head[head.startIndex + at + $1]) << (8 * $1) } }
        let files = number(4), names = number(8)
        guard files > 0, files <= 65536, names > 0, names <= 1 << 23,
              (try? file.seek(toOffset: UInt64(16 + files * 24))) != nil,
              let table = try? file.read(upToCount: names) else { return nil }
        var tickets = Set<UInt64>(), titles = 0
        for name in table.split(separator: 0).map({ String(decoding: $0, as: UTF8.self).lowercased() }) {
            if name.hasSuffix(".cnmt.nca") { titles += 1 }
            if name.hasSuffix(".tik"), let id = parse(String(name.prefix(16))) { tickets.insert(id) }
        }
        return (tickets, titles)
    }

    /// The game this file is an update or DLC for (any ID of its family). nil: it's a game, or it can't be told:
    /// then it is treated as a game, as before.
    static func addon(_ url: URL) -> UInt64? {
        if let named = inName(url.lastPathComponent) { return kind(named) == .game ? nil : named }
        guard let inside = contents(url), let first = inside.tickets.first,
              inside.tickets.count == inside.titles, // (a game without a ticket could hide beside its update's)
              inside.tickets.allSatisfy({ kind($0) != .game && same($0, first) }) else { return nil }
        return first
    }
}

/// An update or DLC file of a game
struct SwitchAddon: Identifiable, Hashable {
    let file: URL
    let enabled: Bool
    let bytes: Int64
    let kind: SwitchID.Kind?
    var id: String { file.path }
    /// Without the [title ID][v65536] that dumps carry in their names
    var name: String {
        let whole = file.deletingPathExtension().lastPathComponent
        let short = whole.replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? whole : short
    }
    /// The version in the file's name, as dumps write it: [v131072] is the second update
    var version: String? {
        file.lastPathComponent.range(of: #"\[v\d+\]"#, options: [.regularExpression, .caseInsensitive]).map { String(file.lastPathComponent[$0].dropFirst().dropLast()) }
    }
}

enum SwitchAddons {
    static func folder(_ gameID: String, enabled: Bool = true) -> URL {
        SwitchFolders.root.appendingPathComponent(enabled ? "addons" : "addons-off", isDirectory: true)
            .appendingPathComponent(gameID, isDirectory: true)
    }

    static func isPackage(_ url: URL) -> Bool { ["nsp", "xci"].contains(url.pathExtension.lowercased()) }

    static func list(_ gameID: String) -> [SwitchAddon] {
        [true, false].flatMap { enabled -> [SwitchAddon] in
            ((try? FileManager.default.contentsOfDirectory(at: folder(gameID, enabled: enabled), includingPropertiesForKeys: [.fileSizeKey],
                                                           options: .skipsHiddenFiles)) ?? [])
                .filter(isPackage)
                .map { file in
                    let id = SwitchID.inName(file.lastPathComponent) ?? SwitchID.contents(file)?.tickets.min()
                    return SwitchAddon(file: file, enabled: enabled, bytes: Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0),
                                       kind: id.map(SwitchID.kind))
                }
        }
        .sorted { $0.file.lastPathComponent.localizedStandardCompare($1.file.lastPathComponent) == .orderedAscending }
    }

    /// Copies the file to the game. A half copied file never has the name of a package.
    static func add(_ picked: URL, to gameID: String) throws {
        let fm = FileManager.default
        guard isPackage(picked), !gameID.isEmpty, !gameID.contains("/") else { throw CocoaError(.fileReadUnsupportedScheme) }
        let access = picked.startAccessingSecurityScopedResource()
        defer { if access { picked.stopAccessingSecurityScopedResource() } }
        let folder = folder(gameID)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let staging = folder.appendingPathComponent(".copy-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: staging) }
        try fm.copyItem(at: picked, to: staging)
        for old in [true, false].map({ self.folder(gameID, enabled: $0).appendingPathComponent(picked.lastPathComponent) }) {
            try? fm.removeItem(at: old)
        }
        try fm.moveItem(at: staging, to: folder.appendingPathComponent(picked.lastPathComponent))
    }

    static func set(_ addon: SwitchAddon, of gameID: String, enabled: Bool) throws {
        guard addon.enabled != enabled else { return }
        let fm = FileManager.default
        let to = folder(gameID, enabled: enabled)
        try fm.createDirectory(at: to, withIntermediateDirectories: true)
        let target = to.appendingPathComponent(addon.file.lastPathComponent)
        try? fm.removeItem(at: target)
        try fm.moveItem(at: addon.file, to: target)
    }

    static func removeAll(_ gameID: String) {
        guard !gameID.isEmpty, !gameID.contains("/") else { return }
        for enabled in [true, false] { try? FileManager.default.removeItem(at: folder(gameID, enabled: enabled)) }
    }
}

/// A cheat in the format of Atmosphère: a name, and lines of 8-digit codes
struct SwitchCheat: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var code: String
    var enabled = true
}

enum SwitchCheats {
    static func store(_ gameID: String) -> URL { SwitchFolders.root.appendingPathComponent("cheats/\(gameID).json") }
    static func handed(_ gameID: String) -> URL { SwitchFolders.root.appendingPathComponent("mods/\(gameID)/cheat_hinoki.txt") }

    static func list(_ gameID: String) -> [SwitchCheat] {
        guard let data = try? Data(contentsOf: store(gameID)) else { return [] }
        return (try? JSONDecoder().decode([SwitchCheat].self, from: data)) ?? []
    }

    static func save(_ cheats: [SwitchCheat], for gameID: String) throws {
        guard !gameID.isEmpty, !gameID.contains("/") else { throw CocoaError(.fileWriteInvalidFileName) }
        let fm = FileManager.default
        let file = store(gameID), out = handed(gameID)
        try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(cheats).write(to: file, options: .atomic)
        let text = text(cheats)
        if text.isEmpty {
            try? fm.removeItem(at: out)
        } else {
            try fm.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: out, options: .atomic)
        }
    }

    /// What the core reads. Its names hold 63 bytes, and a cheat 256 codes.
    static func text(_ cheats: [SwitchCheat]) -> String {
        cheats.filter(\.enabled).compactMap { cheat -> String? in
            guard let codes = codes(cheat.code) else { return nil }
            let name = String(decoding: cheat.name.utf8.filter { $0 >= 32 && $0 < 127 && $0 != 91 && $0 != 93 }.prefix(60), as: UTF8.self)
            return "[\(name.trimmingCharacters(in: .whitespaces).isEmpty ? "Cheat" : name)]\n" + codes.joined(separator: "\n") + "\n"
        }.joined(separator: "\n")
    }

    /// The code's lines, tidied up. nil: something in it isn't a code.
    static func codes(_ text: String) -> [String]? {
        var lines: [String] = [], words = 0
        for line in text.split(whereSeparator: \.isNewline) {
            let line = line.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("//") { continue }
            let parts = line.split(separator: " ").map { $0.uppercased() }
            guard parts.allSatisfy({ $0.count == 8 && $0.allSatisfy(\.isHexDigit) }) else { return nil }
            words += parts.count
            lines.append(parts.joined(separator: " "))
        }
        return lines.isEmpty || words > 1024 || lines.count > 256 ? nil : lines
    }

    /// A pasted list or a cheat file: [Name] followed by its codes, any number of times. Without a name in it, the
    /// whole text is one cheat.
    static func parse(_ text: String, name: String) -> [SwitchCheat] {
        var found: [SwitchCheat] = []
        var title: String?, body: [String] = []
        func close() {
            let code = body.joined(separator: "\n")
            if let codes = codes(code) {
                found.append(SwitchCheat(name: title ?? (name.isEmpty ? "Cheat" : name), code: codes.joined(separator: "\n")))
            }
            body = []
        }
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if let first = line.first, first == "[" || first == "{", let last = line.lastIndex(of: first == "[" ? "]" : "}") {
                close()
                title = String(line[line.index(after: line.startIndex)..<last])
            } else {
                body.append(line)
            }
        }
        close()
        return found
    }
}

/// A game's save: nand/user/save/0000000000000000/<player>/<title ID>/. Games that save for the console instead of a
/// player have theirs below a player of zeros.
enum SwitchSaves {
    static let console = String(repeating: "0", count: 32)
    private static var base: URL { SwitchFolders.root.appendingPathComponent("nand/user/save/0000000000000000", isDirectory: true) }

    private static func names(_ folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    }

    static func hasFiles(_ folder: URL) -> Bool {
        guard let all = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey]) else { return false }
        while let url = all.nextObject() as? URL {
            if url.lastPathComponent.hasPrefix(".") { continue } // (the core notes the size of a save it hasn't used yet)
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true { return true }
        }
        return false
    }

    /// The player's folder name: the first of the console's profiles, as the core writes it
    static func player() -> String? {
        let file = SwitchFolders.root.appendingPathComponent("nand/system/save/8000000000000010/su/avators/profiles.dat")
        if let data = try? Data(contentsOf: file), data.count >= 32 {
            let bytes = [UInt8](data[data.startIndex + 16 ..< data.startIndex + 32])
            let word = { (at: Int) in (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[at + $1]) << (8 * UInt64($1)) } }
            if word(0) != 0 || word(8) != 0 { return String(format: "%016llX%016llX", word(8), word(0)) }
        }
        return names(base).first { $0.count == 32 && $0 != console }
    }

    /// Every folder with a save of this game, the players' before the console's
    static func folders(_ title: UInt64) -> [URL] {
        names(base).filter { $0.count == 32 }.sorted { ($0 == console ? 1 : 0, $0) < ($1 == console ? 1 : 0, $1) }.flatMap { player in
            let folder = base.appendingPathComponent(player, isDirectory: true)
            return names(folder).filter { SwitchID.parse($0).map { SwitchID.same($0, title) } == true }
                .map { folder.appendingPathComponent($0, isDirectory: true) }
        }
        .filter(hasFiles)
    }

    /// Where its save is, or will be. nil: no Switch game was played here yet, so there is no player.
    static func folder(_ title: UInt64) -> URL? {
        if let own = folders(title).first { return own }
        guard let player = player() else { return nil }
        return base.appendingPathComponent(player, isDirectory: true).appendingPathComponent(String(format: "%016llX", title), isDirectory: true)
    }

    static func isConsole(_ folder: URL) -> Bool { folder.deletingLastPathComponent().lastPathComponent == console }

    /// All of a game's save in one folder: player/ and console/
    static func collect(_ title: UInt64, into target: URL) throws -> Bool {
        let fm = FileManager.default
        var taken = Set<String>()
        for folder in folders(title) {
            let part = isConsole(folder) ? "console" : "player"
            guard taken.insert(part).inserted else { continue } // (another player's: the first one's counts)
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
            try fm.copyItem(at: folder, to: target.appendingPathComponent(part, isDirectory: true))
        }
        return !taken.isEmpty
    }

    /// The parts of a save in a folder somebody picked: one made by `collect`, or the bare files of a save, possibly
    /// inside a folder or more (JKSV, Checkpoint, other emulators). `like`: the save that is here now, which knows
    /// whether a lone folder is a part of it. nil: nothing there.
    static func parts(in picked: URL, like: URL? = nil) -> [(source: URL, console: Bool)]? {
        let known: Set<String> = ["nand", "user", "save", "eden", "yuzu", "bis"]
        let here = like.map { Set(names($0)) } ?? []
        var folder = picked
        for depth in 0..<9 {
            let entries = names(folder).filter { $0 != "__MACOSX" }
            let own = entries.filter { ["player", "console"].contains($0) && isFolder(folder.appendingPathComponent($0)) }
            if !own.isEmpty, own.count == entries.count {
                let parts = own.map { (source: folder.appendingPathComponent($0, isDirectory: true), console: $0 == "console") }.filter { hasFiles($0.source) }
                return parts.isEmpty ? nil : parts
            }
            guard entries.count == 1, let name = entries.first, isFolder(folder.appendingPathComponent(name)), !here.contains(name) else { break }
            let title = SwitchID.parse(name) != nil
            let path = known.contains(name.lowercased()) || (name.count >= 16 && name.allSatisfy(\.isHexDigit))
            guard depth == 0 || title || path else { break }
            folder = folder.appendingPathComponent(name, isDirectory: true)
            if title { break }
        }
        return hasFiles(folder) ? [(folder, false)] : nil
    }

    private static func isFolder(_ url: URL) -> Bool { (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }

    /// Puts a save in place; the one it replaces is kept in `backups`. nil: done, else why not.
    static func restore(_ parts: [(source: URL, console: Bool)], title: UInt64, name: String, backups: URL, stamp: String) -> String? {
        guard let main = folder(title) else { return L("Start any Switch game once, then import the save again.") }
        let fm = FileManager.default
        for part in parts {
            // bare files go where the game keeps its save
            let id = main.lastPathComponent
            let target = parts.count == 1 && !part.console ? main
                : base.appendingPathComponent(part.console ? console : (isConsole(main) ? player() ?? console : main.deletingLastPathComponent().lastPathComponent), isDirectory: true)
                    .appendingPathComponent(id, isDirectory: true)
            let incoming = target.deletingLastPathComponent().appendingPathComponent(id + ".importing", isDirectory: true)
            defer { try? fm.removeItem(at: incoming) }
            do {
                try? fm.removeItem(at: incoming)
                try fm.createDirectory(at: incoming.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: part.source, to: incoming)
            } catch {
                return error.localizedDescription
            }
            if let problem = SaveSwap.replace(target, with: incoming, keeping: backups, as: "\(CloudSync.safe(name)) (\(id)) \(stamp)") { return problem }
        }
        return nil
    }

    static func delete(_ title: UInt64) -> Bool {
        let all = folders(title)
        for folder in all { try? FileManager.default.removeItem(at: folder) }
        return !all.isEmpty && folders(title).isEmpty
    }
}
