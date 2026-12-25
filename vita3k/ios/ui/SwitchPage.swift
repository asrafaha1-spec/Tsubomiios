// Vita3K emulator project
// Copyright (C) 2026 Vita3K team
// SPDX-License-Identifier: GPL-2.0-or-later

// The parts of a Switch game's page (SwitchGameSettings): what it is, updates and DLC, cheats, and its save.

import SwiftUI
import UniformTypeIdentifiers

/// Icon, title ID, play time and the last session, and the ways to start it
struct SwitchGameHeader: View {
    let game: GameApp
    let title: String
    let play: () -> Void
    @State private var linkCopied = false

    var body: some View {
        Section {
            HStack(spacing: 14) {
                Group {
                    if let icon = game.icon {
                        Image(uiImage: icon).resizable().scaledToFill()
                    } else {
                        Image(systemName: "gamecontroller.fill").font(.title).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text("Nintendo Switch" + (SwitchTitle.id(of: game).map { " · " + $0 } ?? "")).font(.caption).foregroundStyle(.secondary)
                    Text(game.playTimeText).font(.caption).foregroundStyle(.secondary)
                    if let recap = SessionRecap.last(for: game.titleId) {
                        Label { Text(L("Last session: ") + recap.summary) } icon: { Image(systemName: "flag.checkered") }
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Button(action: play) { Label("Play", systemImage: "play.fill") }
            Button {
                UIPasteboard.general.string = "vita3k://launch/\(game.titleId)"
                linkCopied = true
            } label: { Label("Add to Home Screen…", systemImage: "plus.app") }
        }
        .alert("Launch link copied", isPresented: $linkCopied) {
            Button("Open Shortcuts") {
                if let url = URL(string: "shortcuts://create-shortcut") { UIApplication.shared.open(url) }
            }
            Button("Done", role: .cancel) {}
        } message: {
            Text(L("In Shortcuts, add the Open URLs action, paste the link, then tap Share › Add to Home Screen and pick the game's icon."))
        }
    }
}

struct SwitchAddonsView: View {
    let game: GameApp
    @State private var addons: [SwitchAddon] = []
    @State private var picking = false
    @State private var working = false
    @State private var message: String?

    private func load() {
        let id = game.titleId
        Task { addons = await Task.detached { SwitchAddons.list(id) }.value }
    }

    private func label(_ addon: SwitchAddon) -> String {
        let kind = addon.kind == .update ? L("Update") : addon.kind == .dlc ? L("DLC") : L("Update or DLC")
        return [kind, addon.version, ByteCountFormatter.string(fromByteCount: addon.bytes, countStyle: .file)].compactMap { $0 }.joined(separator: " · ")
    }

    private func add(_ urls: [URL]) {
        working = true
        let id = game.titleId, own = SwitchTitle.number(of: game)
        Task {
            var problems: [String] = []
            for url in urls {
                let name = url.lastPathComponent
                guard SwitchAddons.isPackage(url) else {
                    problems.append(name + ": " + L("Choose an .nsp or .xci file."))
                    continue
                }
                if let own, let other = LibraryModel.scoped(url, SwitchID.addon), !SwitchID.same(own, other) {
                    problems.append(name + ": " + L("This belongs to another game."))
                    continue
                }
                do {
                    try await Task.detached { try SwitchAddons.add(url, to: id) }.value
                } catch {
                    problems.append(name + ": " + error.localizedDescription)
                }
            }
            working = false
            if !problems.isEmpty { message = problems.joined(separator: "\n") }
            load()
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(addons) { addon in
                    Toggle(isOn: Binding(get: { addon.enabled }, set: { on in
                        do { try SwitchAddons.set(addon, of: game.titleId, enabled: on) } catch { message = error.localizedDescription }
                        load()
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: addon.name)
                            Text(verbatim: label(addon)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets { try? FileManager.default.removeItem(at: addons[index].file) }
                    load()
                }
                if addons.isEmpty { Text(L("No updates or DLC yet.")).foregroundStyle(.secondary) }
                if working { HStack { ProgressView(); Text(L("Copying…")).foregroundStyle(.secondary) } }
            } header: {
                Text("Installed")
            } footer: {
                Text(L("The newest update that is on is used. Changes apply the next time the game starts. Swipe a file to delete it."))
            }
            Section {
                Button { picking = true } label: { Label(L("Add an update or DLC (.nsp, .xci)"), systemImage: "plus.circle") }.disabled(working)
            } footer: {
                Text(L("Dump them from your own console. They are copied into Hinoki, so there has to be room for them. Update and DLC files you import in the library go to their game by themselves when Hinoki recognizes them."))
            }
        }
        .navigationTitle(L("Updates & DLC"))
        .navigationBarTitleDisplayMode(.inline)
        .hinokiImporter(isPresented: $picking, types: [.item], multiple: true, purpose: .install) { add($0) }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK", role: .cancel) {} }
        .onAppear(perform: load)
    }
}

struct SwitchCheatsView: View {
    let game: GameApp
    @State private var cheats: [SwitchCheat] = []
    @State private var editing: SwitchCheat?
    @State private var picking = false
    @State private var message: String?

    private func store() {
        do { try SwitchCheats.save(cheats, for: game.titleId) } catch { message = error.localizedDescription }
    }

    private func take(_ found: [SwitchCheat]) {
        guard !found.isEmpty else {
            message = L("No cheats found in that text. A cheat is a [Name] followed by lines of 8-digit codes.")
            return
        }
        cheats += found
        store()
    }

    var body: some View {
        List {
            Section {
                ForEach($cheats) { $cheat in
                    Toggle(isOn: Binding(get: { cheat.enabled }, set: { cheat.enabled = $0; store() })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: cheat.name)
                            Text(verbatim: cheat.code.split(separator: "\n").first.map(String.init) ?? "").font(.caption.monospaced()).foregroundStyle(.secondary)
                        }
                    }
                    .contextMenu { Button { editing = cheat } label: { Label("Edit", systemImage: "pencil") } }
                }
                .onDelete { cheats.remove(atOffsets: $0); store() }
                if cheats.isEmpty { Text("No cheats yet.").foregroundStyle(.secondary) }
            } header: {
                Text("Cheats")
            } footer: {
                Text(L("Codes in the format of Atmosphère. They only fit the exact version of the game they were made for, updates included: with another one they do nothing or crash the game. Changes apply the next time the game starts. Swipe a cheat to delete it, hold it to edit it."))
            }
            Section {
                Button { editing = SwitchCheat(name: "", code: "") } label: { Label(L("New cheat"), systemImage: "plus.circle") }
                Button { take(SwitchCheats.parse(UIPasteboard.general.string ?? "", name: L("Pasted cheat"))) } label: { Label(L("Paste cheats"), systemImage: "doc.on.clipboard") }
                Button { picking = true } label: { Label(L("Import a cheat file (.txt)"), systemImage: "square.and.arrow.down") }
            }
        }
        .navigationTitle("Cheats")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { cheat in
            SwitchCheatEditor(cheat: cheat) { done in
                if let index = cheats.firstIndex(where: { $0.id == done.id }) { cheats[index] = done } else { cheats.append(done) }
                store()
            }
        }
        .hinokiImporter(isPresented: $picking, types: [.plainText, .item], multiple: false, purpose: .cheat) { urls in
            guard let url = urls.first else { return }
            let data = LibraryModel.scoped(url) { try? Data(contentsOf: $0) } ?? Data()
            take(data.count > 1 << 20 ? [] : SwitchCheats.parse(String(decoding: data, as: UTF8.self), name: url.deletingPathExtension().lastPathComponent))
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK", role: .cancel) {} }
        .onAppear { cheats = SwitchCheats.list(game.titleId) }
    }
}

private struct SwitchCheatEditor: View {
    @State var cheat: SwitchCheat
    let save: (SwitchCheat) -> Void
    @Environment(\.dismiss) private var dismiss

    private var codes: [String]? { SwitchCheats.codes(cheat.code) }

    var body: some View {
        CompatNavigationStack {
            Form {
                Section("Name") { TextField("Name", text: $cheat.name) }
                Section {
                    TextEditor(text: $cheat.code)
                        .font(.body.monospaced()).frame(minHeight: 160)
                        .autocorrectionDisabled().textInputAutocapitalization(.characters)
                } header: {
                    Text(L("Codes"))
                } footer: {
                    if codes == nil && !cheat.code.isEmpty {
                        Text(L("Every line has to be made of 8-digit codes, like 04000000 01234567 00000001.")).foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle("Cheats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        cheat.code = codes?.joined(separator: "\n") ?? cheat.code
                        save(cheat)
                        dismiss()
                    }
                    .disabled(codes == nil || cheat.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

/// Export, import and delete the save, and take the game out of the library
struct SwitchDataSection: View {
    let game: GameApp
    let removed: () -> Void
    @EnvironmentObject private var model: LibraryModel
    @State private var exported: ShareItem?
    @State private var importing = false
    @State private var confirmDelete = false
    @State private var confirmRemove = false
    @State private var working = false
    @State private var message: String?

    private var title: UInt64? { SwitchTitle.number(of: game) }

    private static func stamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        return formatter.string(from: Date())
    }

    private func ready() -> UInt64? {
        if SwitchTeardown.shared.closing {
            message = L("The game is still closing. Try again in a moment.")
            return nil
        }
        guard let title else {
            message = L("Hinoki doesn't know this game's title ID yet. Start the game once, then try again.")
            return nil
        }
        return title
    }

    private func export() {
        guard let title = ready() else { return }
        working = true
        let name = CloudSync.safe(game.title) + " " + Self.stamp()
        Task {
            let result = await Task.detached { () -> Result<URL?, Error> in
                let fm = FileManager.default
                let work = fm.temporaryDirectory.appendingPathComponent("switch-save-\(UUID().uuidString)", isDirectory: true)
                defer { try? fm.removeItem(at: work) }
                let folder = work.appendingPathComponent(name, isDirectory: true)
                do {
                    guard try SwitchSaves.collect(title, into: folder) else { return .success(nil) }
                    var made: Result<URL?, Error> = .success(nil), problem: NSError?
                    NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &problem) { zip in
                        let out = fm.temporaryDirectory.appendingPathComponent(name + ".zip")
                        try? fm.removeItem(at: out)
                        do { try fm.copyItem(at: zip, to: out); made = .success(out) } catch { made = .failure(error) }
                    }
                    if let problem { return .failure(problem) }
                    return made
                } catch {
                    return .failure(error)
                }
            }.value
            working = false
            switch result {
            case .success(let url?): exported = ShareItem(url: url)
            case .success(nil): message = L("This game has no save yet.")
            case .failure(let error): message = error.localizedDescription
            }
        }
    }

    private func take(_ url: URL) {
        guard let title = ready() else { return }
        working = true
        let name = game.title, stamp = Self.stamp()
        Task {
            let problem = await Task.detached { () -> String? in
                let fm = FileManager.default
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let work = fm.temporaryDirectory.appendingPathComponent("switch-save-\(UUID().uuidString)", isDirectory: true)
                defer { try? fm.removeItem(at: work) }
                var folder = url
                if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true {
                    var text: UnsafeMutablePointer<CChar>?
                    guard v3k_unzip(url.path, work.path, &text) else { return takeString(text) ?? L("The file could not be opened.") }
                    _ = takeString(text)
                    folder = work
                }
                guard let parts = SwitchSaves.parts(in: folder, like: SwitchSaves.folders(title).first) else { return L("No save found there.") }
                let backups = fm.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Save Backups", isDirectory: true)
                return SwitchSaves.restore(parts, title: title, name: name, backups: backups, stamp: stamp)
            }.value
            working = false
            message = problem ?? L("Save imported. The one it replaced is in Files › Hinoki › Save Backups.")
        }
    }

    var body: some View {
        Section {
            Button(action: export) { Label("Export save data", systemImage: "square.and.arrow.up") }.disabled(working)
            Button { importing = true } label: { Label(L("Import save data (zip or folder)"), systemImage: "square.and.arrow.down") }.disabled(working)
            Button(role: .destructive) { confirmDelete = true } label: { Label("Delete save data", systemImage: "externaldrive.badge.minus") }.disabled(working)
            Button(role: .destructive) { confirmRemove = true } label: { Label("Remove from library", systemImage: "trash") }
        } header: {
            Text("Data")
        } footer: {
            Text(L("Import takes a save from JKSV, Checkpoint or another Switch emulator. The save it replaces is kept in Files › Hinoki › Save Backups. With cloud saves on, Switch saves sync like those of the other systems."))
        }
        .hinokiImporter(isPresented: $importing, types: [.zip, .folder], multiple: false, purpose: .save) { urls in
            if let first = urls.first { take(first) }
        }
        .sheet(item: $exported) { item in ShareSheet(items: [item.url]) }
        .confirmationDialog("Delete the save data of \(game.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { model.deleteSaveData(game); message = model.lastMessage; model.lastMessage = nil }
        } message: { Text("This can't be undone.") }
        .background {
            // (a view takes one dialog of a kind on older systems)
            Color.clear
                .confirmationDialog("Remove \(game.title)?", isPresented: $confirmRemove, titleVisibility: .visible) {
                    Button("Remove", role: .destructive) { removed(); model.delete(game) }
                } message: {
                    Text(SwitchCatalog.ownsFile(game) ? "The game's file in Hinoki, its updates and its DLC are deleted. Save data is kept."
                        : "The game's own file stays where it is. Updates and DLC you added are deleted, save data is kept.")
                }
                .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK", role: .cancel) {} }
        }
    }
}
