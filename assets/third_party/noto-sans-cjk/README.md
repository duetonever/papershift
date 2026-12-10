# Drop-In OFL Noto Sans CJK Font Directory

`src/ui/ThemeFactory.gd` automatically checks this directory at startup for drop-in SIL Open Font License (OFL 1.1) font files before falling back to its unified cross-platform CJK `SystemFont` chain.

## Expected Drop-In Filenames (OFL 1.1 only)

- `NotoSansSC-Regular.ttf` (or `.otf`) — Simplified Chinese + Latin
- `NotoSansJP-Regular.ttf` (or `.otf`) — Japanese fallback
- `NotoSansSC-Bold.ttf` (or `.otf`, optional) — Bold headings / RichTextLabel `[b]`
- `NotoSansJP-Bold.ttf` (or `.otf`, optional) — Bold Japanese fallback

## License & Budget Policy

- Allowed license: **SIL Open Font License 1.1 (OFL)** only.
- Keep total third-party assets under the project `25 MB` budget (`scripts/ai_gate.ps1`).
- After dropping in OFL binaries, register the source entry in `CREDITS.md` and `.assetvault-used.json`, then run `godot --headless --import --quit`.
