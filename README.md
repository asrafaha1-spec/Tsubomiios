<p align="center">
  <img src="dist/altstore/icon.png" width="112" alt="Hinoki icon: three cypress leaves">
</p>

<h1 align="center">Hinoki</h1>

<p align="center">
  <b>PS Vita, Nintendo 3DS and Nintendo Switch games on iPhone and iPad.</b><br>
  Free and open source. Built on <a href="https://github.com/Vita3K/Vita3K">Vita3K</a>, <a href="https://github.com/azahar-emu/azahar">Azahar</a> and <a href="https://git.eden-emu.dev/eden-emu/eden">Eden</a>.
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/oledz-i/Hinoki?label=release&color=22392E" alt="Latest release"></a>
  <a href="../../actions/workflows/ios.yml"><img src="https://img.shields.io/github/actions/workflow/status/oledz-i/Hinoki/ios.yml?branch=main&label=build" alt="Build status"></a>
  <img src="https://img.shields.io/badge/iOS-16%2B-22392E" alt="iOS 16 or later">
  <a href="https://discord.gg/qSRVgWz4q"><img src="https://img.shields.io/badge/Discord-join-5865F2?logo=discord&logoColor=white" alt="Join the Discord"></a>
  <a href="https://ko-fi.com/Oledz"><img src="https://img.shields.io/badge/Ko--fi-support-ff5e5b?logo=ko-fi&logoColor=white" alt="Support on Ko-fi"></a>
</p>

<p align="center">
  <a href="../../releases/latest"><b>Download</b></a> &nbsp;|&nbsp;
  <a href="https://oledz-i.github.io/Hinoki/install.html"><b>Install guide</b></a> &nbsp;|&nbsp;
  <a href="https://oledz-i.github.io/Hinoki/compat.html"><b>Compatibility</b></a> &nbsp;|&nbsp;
  <a href="https://oledz-i.github.io/Hinoki/guide.html"><b>Guide</b></a> &nbsp;|&nbsp;
  <a href="https://oledz-i.github.io/Hinoki/faq.html"><b>FAQ</b></a>
</p>

<p align="center">
  <img src="dist/readme/hero.jpg" alt="Hinoki on four iPhones: the library, a PS Vita game, a Switch game and a 3DS game, each with touch controls" width="100%">
</p>

Add a game and Hinoki starts the right emulator for it. The library, the game menu, controllers, mods, cloud saves and play time work the same way on all three systems. Hinoki (檜) is the Japanese cypress; the app used to be called Vita3KiOS.

## What it plays

| | PS Vita | Nintendo 3DS | Nintendo Switch |
|---|---|---|---|
| **Emulator** | Vita3K | Azahar | Eden |
| **State** | Stable | Stable | Experimental, new in 3.0 |
| **Files** | `.vpk` `.pkg` `.zip`, dumped folders | `.3ds` `.cci` `.cia` `.cxi` `.3dsx` | `.nsp` `.xci` `.nca` `.nro` |
| **You add** | Firmware from PlayStation's site | Keys, for encrypted games | Keys and firmware from your console |
| **Updates and DLC** | Yes | Yes | Yes |
| **Mods** | rePatch | LayeredFS, texture packs | RomFS, ExeFS, `.pchtxt`, `.ips` |
| **Cheats** | VitaCheat | Gateway | Atmosphère |
| **Save states** | Yes, with automatic checkpoints | Yes, with rewind | No |
| **Renderer** | Vulkan or native Metal | Native Metal or Vulkan | Vulkan |

<p align="center">
  <img src="dist/readme/features.jpg" alt="The PS Vita style home screen, the game menu, a game's page with updates, mods and cheats, and the mod library" width="100%">
  <br><sub>The pictures above are drawings of the app. The games and mods in them are made up.</sub>
</p>

## What you get

- **Frame generation and MetalFX.** Show 30 FPS games at 60 with in-between pictures, and use Apple's upscaler for a sharper picture at a lower cost.
- **Cloud saves that ask first.** Saves sync through a folder in iCloud Drive or another cloud. Hinoki asks before it replaces a save it isn't sure about and keeps the ones it replaces.
- **A mod library.** Hand-picked mods, fan translations and patches for all three systems, installed into the right game in one tap. A built-in patcher applies xdelta, IPS, UPS and BPS files.
- **Your controls.** Move and resize every touch button, or use any MFi, Xbox, PlayStation or Switch controller. PS Vita and 3DS games also have macros and stick dead zones.
- **Tools in every game.** Screenshots, clips of the last 30 seconds, game speed, a performance overlay, and live translation of the text on screen (iOS 18).
- **Help when something breaks.** Crash Guard offers a safe start after a crash, Session Recap shows how a game ran, and known problem games get the right settings from an [online list](dist/game-fixes.txt).
- **Made for phones.** Helper processes lend memory to big games, and Hinoki eases off before your iPhone gets hot.
- **Two home screens.** A PS Vita style home with bubbles, LiveAreas and themes, or a plain library.
- **Eight languages.** English, German, Spanish, French, Italian, Brazilian Portuguese, Japanese and Simplified Chinese.

## Games running on Hinoki

Screenshots from an iPhone.

<table>
  <tr>
    <td width="50%" align="center">
      <img src="dist/readme/games/persona-4-golden.jpg" alt="Persona 4 Golden running in Hinoki" width="100%"><br>
      <b>Persona 4 Golden</b><br>
      <sub>PS Vita · <code>PCSE00120</code></sub>
    </td>
    <td width="50%" align="center">
      <img src="dist/readme/games/madden-nfl-13.jpg" alt="Madden NFL 13 running in Hinoki" width="100%"><br>
      <b>Madden NFL 13</b><br>
      <sub>PS Vita · <code>PCSE00084</code></sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="dist/readme/games/danganronpa-v3.jpg" alt="Danganronpa V3: Killing Harmony running in Hinoki" width="100%"><br>
      <b>Danganronpa V3: Killing Harmony</b><br>
      <sub>PS Vita · <code>PCSE01100</code></sub>
    </td>
    <td width="50%" align="center">
      <img src="dist/readme/games/new-super-mario-bros-2.jpg" alt="New Super Mario Bros. 2 Gold Edition running in Hinoki" width="100%"><br>
      <b>New Super Mario Bros. 2 Gold Edition</b><br>
      <sub>Nintendo 3DS · <code>0004000000137E00</code></sub>
    </td>
  </tr>
</table>

Look up a game on the [compatibility list](https://oledz-i.github.io/Hinoki/compat.html), and [add your own report](https://oledz-i.github.io/Hinoki/report.html) when you've played one.

## Install

You need an iPhone or iPad with an **A12 chip or newer** (iPhone XS, XR and later) on **iOS 16 or later**. Support for iOS 16 is experimental, and Switch games run best on phones with 8 GB of memory.

**AltStore or SideStore.** Add this source, then install Hinoki from it:

```
https://raw.githubusercontent.com/oledz-i/Hinoki/main/dist/altstore/source.json
```

**LiveContainer, TrollStore or another signer.** Download the `.ipa` from [Releases](../../releases/latest).

New versions install over the old one and keep your games and saves.

### Turn on JIT

Games need JIT to run, and it lasts until Hinoki is closed. Tap **JIT off · Enable** in the library: Hinoki opens [StikDebug](https://github.com/StephenDev0/StikDebug) with everything filled in, or uses its built-in JIT.

| Your device | How |
|---|---|
| iOS 26 on iPhone 13 (A15) or newer | StikDebug with its `universal.js` script, or the built-in JIT. In LiveContainer, turn on **Launch with JIT** and choose `universal.js` as the script. |
| iOS 17.4 to 18, or an older chip | StikDebug, LiveContainer's **Launch with JIT**, or the built-in JIT |
| iOS 16 | SideStore, AltStore with AltServer, Jitterbug, TrollStore or LiveContainer |

### Add your games

Tap **+** and pick your files. The [install guide](https://oledz-i.github.io/Hinoki/install.html) has every step.

- **PS Vita:** add the firmware (`PSVUPDAT.PUP`) and the fonts (`PSP2UPDAT.PUP`) from PlayStation's site first. A `.pkg` also needs its zRIF.
- **3DS:** decrypted dumps play right away. For encrypted ones, add `aes_keys.txt` from your own console in **Settings › Nintendo 3DS**.
- **Switch:** add the keys and firmware from your own console in **Settings › Nintendo Switch**. Games stay where they are, so keep the original files in place. Updates and DLC go on the game's page.

## Good to know

- The first time a game shows a new effect, it can pause for a moment. Hinoki keeps the result, so the next session is smoother. Switch games can pause for several seconds.
- Low Power Mode and a hot phone slow games down a lot.
- Hinoki uses the same emulators as on a computer, so a game that doesn't work there usually won't work here either.

## Get help

Ask on the [Discord](https://discord.gg/qSRVgWz4q) or open an [issue](../../issues). **Settings › About Hinoki › Report a problem** puts the logs and your settings into one file to attach.

If you like Hinoki, you can buy me a coffee on [Ko-fi](https://ko-fi.com/Oledz). Thank you!

## Build it yourself

GitHub Actions builds every push ([`ios.yml`](.github/workflows/ios.yml)). On a Mac with Xcode 26 and [vcpkg](https://github.com/microsoft/vcpkg):

```sh
git clone --recursive https://github.com/oledz-i/Hinoki
cd Hinoki
VCPKG_ROOT=/path/to/vcpkg bash .ci/build-ios.sh artifacts
```

| Folder | What's in it |
|---|---|
| `vita3k/ios/ui` | The app itself, in SwiftUI |
| `vita3k/ios` | The bridge to the cores, JIT and the file patcher |
| `vita3k/renderer/src/metal` | The Metal renderer for PS Vita, frame generation and MetalFX |
| `vita3k/ios/n3ds` | The 3DS side, with Azahar as its own library |
| `.ci/eden` | The Switch side, with Eden as its own library |
| `site` | The [website](https://oledz-i.github.io/Hinoki/) |

[`HANDOFF.md`](HANDOFF.md) explains how the parts work and why they are the way they are.

## Credits

- **[Vita3K](https://github.com/Vita3K/Vita3K)** and its contributors: the emulator this app is built on. Please support the upstream project.
- **[Azahar](https://github.com/azahar-emu/azahar)** (from Citra) and its contributors: the Nintendo 3DS emulator behind the 3DS side, built as a separate library (`vita3k/ios/n3ds/azahar`). GPL.
- **[Eden](https://git.eden-emu.dev/eden-emu/eden)** (from yuzu) and its contributors: the Nintendo Switch emulator behind the Switch side, built from **[eden-ios](https://github.com/kiddreads/eden-ios)** by **kiddreads** as a separate library (`.ci/eden`). GPL.
- **[Tsubomi](https://github.com/125hz/Tsubomi)** by **125hz**: the iOS 26 JIT implementation and JIT region pool, guest memory pre-reservation, the iOS audio session setup and the high-density game window.
- **[MrBouza](https://github.com/MrBouza)**: fixed FSR on iOS (PR #1), the on-screen keyboard for game text input (PR #2), game audio after switching apps (PR #3), fewer JIT caches on low-memory devices (PR #4), the widescreen mode (PR #5), the in-game performance overlay switch (PR #6), the crash with a .pkg in Import (PR #22), questions before a cloud save is replaced (PR #23), the pairing file as a copy (PR #24), 120 Hz output (PR #25), automatic checkpoints (PRs #26 to #28), and the 16 MB JIT cache limit.
- **MeloNX** by **Stossy11**: the RAM helper approach (memory lent by helper processes) and the one-tap JIT enabler links.
- **[Vita3K-Plus](https://github.com/nckstwrt/Vita3K-Plus)** by **nckstwrt**: many game compatibility fixes (graphics, audio, saves, timing) ported from this Vita3K fork. Also GPL.
- **[xdelta3](https://github.com/jmacd/xdelta)** by Joshua MacDonald (the patcher), **[XZ Utils](https://github.com/tukaani-project/xz)** (liblzma), **[7-Zip / LZMA SDK](https://www.7-zip.org/sdk.html)** by Igor Pavlov (`.7z` support), and **[zstd](https://github.com/facebook/zstd)**.
- The modders and translators whose work is listed in the mod library. The library links to their work. For Switch that is mostly **[KeatonTheBot](https://github.com/Kenji-NX/switch-pchtxt-mods)** and **[StevensND](https://github.com/StevensND/switch-port-mods)**. The PS Vita frame rate patches are the values of **[VitaGrafix's list](https://github.com/Electry/VitaGrafixPatchlist)** by **Electry** and contributors, written in Vita3K's format.
- **[dynarmic](https://github.com/merryhime/dynarmic)** and **oaknut** by merryhime, **[MoltenVK](https://github.com/KhronosGroup/MoltenVK)**, **[SDL](https://github.com/libsdl-org/SDL)**, and the other libraries in `external/`.

## Legal

Hinoki doesn't include any games, firmware or keys. Only use what you dumped from hardware you own. It isn't affiliated with or endorsed by Sony Interactive Entertainment or Nintendo. "PlayStation" and "PS Vita" are trademarks of Sony Interactive Entertainment; "Nintendo 3DS" and "Nintendo Switch" are trademarks of Nintendo.

Hinoki is licensed under the GNU General Public License, version 2 or later, like Vita3K. The Switch core is under version 3 or later. See [COPYING.txt](COPYING.txt).
