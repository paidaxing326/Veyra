# Reverse-engineering evidence

This folder contains the REA-based analysis of the locally installed TickTick macOS app.

- `schema.md` — key SQLite table and column names extracted from `TTGRDBPod`.
- `symbols.md` — curated demangled Swift API surface.
- `raw/` — raw REA JSON evidence. This directory is git-ignored because some reports are 10 MB+.

Regenerate the static evidence with:

```bash
tools/rea-analysis.sh
```

Provider note: the public Ghidra 12.2 zip used here does not include `support/analyzeHeadless` or a `darwin/arm64` native decompiler, and REA requires JDK 25+ for that release. Static inspection works; decompilation requires Hopper, IDA, or a complete Ghidra build. See `docs/design/REVERSE_ENGINEERING.md`.
