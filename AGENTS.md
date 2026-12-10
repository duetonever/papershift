# AGENTS.md — Multi-AI Collaboration Protocol (Godot 4.x)

> **MANDATORY COLD-START RULE**: Every AI coding agent (Claude Code, Cursor, Antigravity, Codex, Aider, etc.) MUST read files in this exact order before editing a single byte:
> 1. `AGENTS.md` (this file — hard guardrails & workflow)
> 2. `SPEC.md` (architecture, schemas, state machine, invariants)
> 3. `docs/TASK_BOARD.md` (your assigned Task Packet, write allowlist & acceptance gate)

---

## 1. Non-Negotiable Architecture Redlines

1. **Strict Static Typing**: Every `.gd` script MUST explicitly type all variables, parameters, and return values. No untyped `var x = ...` or untyped functions.
2. **Pure-Logic Headless Core (`/src/core/`)**:
   - Every script in `/src/core/` MUST extend `RefCounted`.
   - **FORBIDDEN** in `/src/core/`: `Node`, `Control`, `SceneTree`, `get_tree()`, `Texture`, `AudioStream`, `AssetRegistry`, or any `/src/ui/` reference.
3. **Dual-Fuse Circuit Breaker (`BattleSimulator.gd`)**:
   - `MAX_STEPS = 120` and `MAX_CHAIN_DEPTH = 3` are hard invariants. Never remove or weaken them.
   - `BattleSimulator.simulate()` MUST remain deterministic (driven by explicit `rng_seed`) and NEVER mutate caller slot dictionaries directly.
4. **Honest Forgery Validator (`ForgeryValidator.gd`)**:
   - `validate_dossier()` and `get_clue_field()` MUST remain 100% pure functions.
   - **FORBIDDEN**: reading or peeking at the hidden `"is_impostor"` field inside `ForgeryValidator.gd`.
5. **Zero Hardcoded Display Text**:
   - Never hardcode Chinese/English/Japanese user-facing strings inside `.gd` scripts.
   - Store only localization keys in `/src/core/` and resolve via `tr("KEY")` in `/src/ui/`.
   - Every new key MUST provide all 3 locales (`zh_CN`, `en`, `ja`).
6. **Save Schema Compatibility**:
   - All saved JSON files MUST include `"schema_version": 1`. Never silently break existing save fields without an explicit migration path.
7. **Commercial License & AssetVault Compliance**:
   - Allowed licenses ONLY: `CC0`, `MIT`, `Apache-2.0`, `BSD`, `OFL` (fonts).
   - **FORBIDDEN**: `GPL`, `AGPL`, `Warning-SA-NC`, unverified web scrapes, or `ai_status: yes` assets without explicit human approval.
   - All third-party assets MUST live under `assets/third_party/<slug>/`, accessed via `src/ui/AssetRegistry.gd`, and tracked in `.assetvault-used.json` + `CREDITS.md` via AssetVault CLI (`use-asset.mjs`).
   - **NEVER** commit `.assetvault.env`, tokens, API keys, `.godot/`, or `builds/`.

---

## 2. Multi-AI Isolation & File Ownership Rules

### 2.1 One Task, One Branch / Git Worktree, One Agent
- Never run two concurrent agents in the same working tree or on the same Git branch.
- Branch naming convention: `ai/<task-id>-<short-slug>` (e.g., `ai/m3-02-paper-theme`).
- Only the **Integrator Agent / Human Lead** merges branches into `main`.

### 2.2 Write Allowlist & Exclusive Lock Files
Each task in `docs/TASK_BOARD.md` defines an explicit `Owned Paths` allowlist. **An agent MUST NOT modify files outside its `Owned Paths`.**

The following **High-Contention Lock Files** may ONLY be edited by ONE task at a time (explicitly declared in `docs/TASK_BOARD.md`) or during the Integrator merge pass:
- `project.godot`
- `export_presets.cfg`
- `src/ui/MainDesk.tscn`
- `src/ui/MainDesk.gd` (until decomposed in Task `M3-01`)
- `data/localization.csv` (parallel agents MUST use `data/i18n_fragments/<task-id>.csv` + `scripts/merge_i18n.py` — see Section 2.4)

### 2.3 Godot 4 `.tscn` / `.uid` Conflict Prevention
- **Code-First UI**: Keep `.tscn` files as minimal root shells (`< 20 lines`). Author UI layout and components in modular `.gd` scripts under `src/ui/components/` so Git merges cleanly line-by-line.
- **Never hand-edit `.uid` files** or manually resolve `.tscn` node-path conflicts blindly as text. After merging any branch that adds `.gd` or asset files, always run:
  ```powershell
  godot_console --headless --path . --import --quit
  ```
- **Never commit `.godot/`** (including `uid_cache.bin`).

### 2.4 Zero-Conflict Trilingual Localization Workflow
To prevent guaranteed Git conflicts on `data/localization.csv` when multiple agents work in parallel:
1. Worker agents create `data/i18n_fragments/<task-id>.csv` with header `keys,zh_CN,en,ja` using their task's reserved key prefix (e.g., `ACH_*`, `FX_*`, `META_*`).
2. Before PR/merge, run:
   ```powershell
   python scripts/merge_i18n.py
   ```
   which deterministically validates (no duplicate keys, no empty `zh_CN`/`en`/`ja` cells) and merges all fragments into `data/localization.csv`.

---

## 3. Mandatory Pre-Merge Verification Gate

No agent may mark a task `READY_FOR_REVIEW` or open a merge into `main` until **ALL** checks in `scripts/ai_gate.ps1` pass with exit code `0`:

```powershell
# Standard gate (runs static redline checks + 56+ Layer-1 headless unit tests + scene smoke test)
.\scripts\ai_gate.ps1

# Full gate (REQUIRED whenever /src/core/ or /data/*.json changes — also runs 1,000-run balance band check & PCK boot test)
.\scripts\ai_gate.ps1 -Full
```

### What `ai_gate.ps1` Mechanically Enforces:
1. **Core Purity**: Zero `Node`/`Control`/`SceneTree`/`AssetRegistry`/`AudioStream`/`Texture` references in `src/core/*.gd`.
2. **Validator Honesty**: Zero `"is_impostor"` references in `src/core/ForgeryValidator.gd`.
3. **Dual Fuse Integrity**: `MAX_STEPS` (`<= 120`) and `MAX_CHAIN_DEPTH` (`<= 3`) present in `src/core/BattleSimulator.gd`.
4. **License & Secret Safety**: Zero `GPL`/`AGPL`/`Warning-SA-NC` in `CREDITS.md` / `.assetvault-used.json`; zero `.assetvault.env` tracked in Git.
5. **Localization Sync**: `scripts/merge_i18n.py --check` confirms zero unmerged/duplicate/incomplete keys.
6. **Godot Layer-1 Tests**: `tests/run_tests.gd` passes with **0 failures** and **0 script errors**.
7. **Balance Band (`-Full`)**: `tests/balance_sim.gd --assert-balance` confirms all 5 archetypes stay within **35%–70%** 8-day clear rate.
8. **Exported PCK Boot (`-Full`)**: `--export-pack` + booting the standalone `.pck` headless exits with code `0`.

---

## 4. Standard Task Handoff Format

When finishing a task, update your row in `docs/TASK_BOARD.md` and report using this exact template:
```markdown
- Task ID: M3-XX
- Branch: ai/m3-xx-...
- Modified Files: [list]
- Gate Result: `.\scripts\ai_gate.ps1` -> PASS (XX passed, 0 failed)
- Balance Impact: None / [5-archetype summary if -Full ran]
- Known Follow-ups / Risks: [explicit list or None]
```
