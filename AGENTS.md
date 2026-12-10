# AGENTS.md — Multi-AI Collaboration Protocol (v2 · Godot 4.x 2.5D Hybrid)

> **MANDATORY COLD-START READ ORDER**: Every AI coding agent MUST read these files in order before modifying a single byte:
> 1. `AGENTS.md` (this file — hard invariants & CLI gate)
> 2. `SPEC.md` (core gameplay rules, schemas, state machine)
> 3. `docs/TASK_BOARD.md` (your assigned Task Packet, `Owned Paths` allowlist & dependencies)
> 4. If touching UI / 3D / FX / Assets: `docs/ART_BIBLE.md` (Kenney 2D + KayKit 3D unified palette & animation spec)
> 5. For full governance, 3-Ring Maker-Checker review rubric & OWASP Agentic controls: `docs/MULTI_AI_GOVERNANCE.md`

---

## 1. Non-Negotiable Engineering Redlines (Mechanically Enforced)

1. **Strict Static Typing**: Every `.gd` script MUST explicitly type all variables, parameters, and return values.
2. **Three-Layer Isolation (`Core` → Read-Only `UI` & Read-Only `3D Stage`)**:
   - `/src/core/`: MUST extend `RefCounted`. **FORBIDDEN**: `Node`, `Control`, `Node3D`, `SceneTree`, `get_tree()`, `AssetRegistry`, `Texture2D`, `AudioStream`.
   - `/src/scene3d/`: 100% **read-only presentation layer** driven by `GameState` snapshots & `BattleEvent` arrays. **FORBIDDEN**: mutating `GameState` fields (`budget`, `reputation`, `slots`), owning gameplay math, or competing with 2D `RosterSlotCard` for mouse input (`input_ray_pickable = false`).
3. **Dual-Fuse Circuit Breaker (`BattleSimulator.gd`)**: `MAX_STEPS = 120` and `MAX_CHAIN_DEPTH = 3` are immutable invariants; `simulate()` MUST remain deterministic (`rng_seed`) and side-effect free.
4. **Honest Forgery Validator (`ForgeryValidator.gd`)**: Pure function only; **FORBIDDEN** from reading `"is_impostor"`.
5. **3D WebGL2 & Art Cohesion Budget (`docs/ART_BIBLE.md`)**:
   - Renderer stays `GL Compatibility`. **FORBIDDEN** in `src/scene3d/`: `ssao_enabled`, `ssil_enabled`, `glow_enabled`, `sdfgi_enabled`, `volumetric_fog_enabled`.
   - Total 3D desk scene `< 15,000` triangles, `< 40` draw calls; 2D dossier cards NEVER rendered on tilted 3D perspective planes; `3D Desk: ON/OFF` fallback required.
6. **Zero Hardcoded Display Text**: All UI text via `tr("KEY")`. Parallel tasks MUST write new keys into `data/i18n_fragments/<task-id>.csv` (`keys,zh_CN,en,ja`) and never edit `data/localization.csv` concurrently.
7. **Commercial License & AssetVault Copy-on-Use**:
   - Allowed ONLY: `CC0`, `MIT`, `Apache-2.0`, `BSD`, `OFL` (fonts). **FORBIDDEN**: `GPL`, `AGPL`, `Warning-SA-NC`, unverified web downloads, or `ai_status: yes`.
   - All third-party assets live in `assets/third_party/<slug>/` (`<= 25 MB` total budget), registered in `.assetvault-used.json` + `CREDITS.md`, accessed via `src/ui/AssetRegistry.gd`. Never commit `.assetvault.env`, `.godot/`, or `builds/`.

---

## 2. Four-Role Topology & 3-Ring Maker-Checker Review

- **Roles (OWASP Least Agency)**:
  - `Coordinator`: Schedules DAG waves (`MAX_PARALLEL_WORKERS = 4`), assigns `Owned Paths` & locks.
  - `Maker (Worker)`: Works in isolated Git worktree branch `ai/<task-id>-<slug>`, strictly inside its `Owned Paths`.
  - `Checker (Critic)`: Separate read-only context window; audits diff against the 6-point Rubric in `docs/MULTI_AI_GOVERNANCE.md`. **A Maker MUST NEVER self-approve.**
  - `Integrator + HITL`: Merges approved branches sequentially into `main`, runs `godot --headless --import --quit` + `.\scripts\ai_gate.ps1 -Full`. Human sign-off required for High-Water Marks (`SPEC.md`, `ART_BIBLE.md`, `project.godot`, new asset packs, Wave releases, stop-loss gates).
- **Retry Circuit Breaker (OWASP ASI08/ASI10)**: `MAX_REVIEW_ROUNDS = 3`. On a 3rd Ring-1/Ring-2 failure, freeze branch and escalate to Coordinator/Human with a `< 25 line` digest.
- **OpenAI Harness Feedback Rule**: Every bug discovered during Ring-2/Ring-3 review MUST be turned into a permanent automated check in `tests/run_tests.gd` or `scripts/ai_gate.ps1`.

---

## 3. Mandatory Pre-Merge Mechanical Gate (`scripts/ai_gate.ps1`)

No task may enter Ring-2 Checker review or merge to `main` until the gate exits `0`:

```powershell
# Standard Maker gate (includes Owned Paths write-boundary check for your Task ID!)
.\scripts\ai_gate.ps1 -TaskId M3-01

# Full Integrator / Core / Data / 3D gate (adds 1,000-run [35%,70%] balance check + standalone PCK boot)
.\scripts\ai_gate.ps1 -TaskId M3-05 -Full
```

---

## 4. Compact Handoff Contract (`< 25 Lines` — Context Compression)

Workers MUST compress raw logs locally and return ONLY this structured handoff block:
```markdown
- Task ID: M3-XX | Branch: ai/m3-xx-... | Review Round: 1/3
- Modified Files: [list matching Owned Paths]
- Ring-1 Gate: `.\scripts\ai_gate.ps1 -TaskId M3-XX` -> PASS (XX tests, 0 failed)
- Ring-2 Checker Verdict: PENDING / APPROVE / REQUEST_CHANGES
- Harness Added: [new test or lint rule added, or N/A]
- Risks / Escalations: None / [concise bullet]
```
