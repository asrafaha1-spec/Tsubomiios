# Contributing to Hinoki

Thanks for helping. Every kind of help counts, and most of it needs no code.

## Tell us how games run

Fill in the [compatibility report](https://oledz-i.github.io/Hinoki/report.html), or open it from a game's page in Hinoki: your device and settings are filled in there.

## Report a problem

Use **Settings › About Hinoki › Report a problem** in the app and attach the file to an [issue](https://github.com/oledz-i/Hinoki/issues/new/choose). Look through the open issues first. Questions are best asked on the [Discord](https://discord.gg/qSRVgWz4q).

## Change the code

1. Read [HANDOFF.md](../HANDOFF.md). It explains how the parts work, and what was tried before and didn't work.
2. Branch from `main` and keep a pull request to one thing. Say what you tested it on, and what you couldn't test.
3. C++ follows the repository's `.clang-format`. New texts in the app go through `L("…")`.
4. GitHub Actions builds every pull request and attaches an `.ipa` you can try.

Some parts come from other projects. Fixes that aren't about iOS are best sent to [Vita3K](https://github.com/Vita3K/Vita3K), [Azahar](https://github.com/azahar-emu/azahar) or [Eden](https://git.eden-emu.dev/eden-emu/eden), so that everyone gets them.

Never add games, firmware, keys or links to them.
