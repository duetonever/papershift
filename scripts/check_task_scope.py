#!/usr/bin/env python3
"""
Mechanical Git-diff write-boundary verifier (OWASP Least Agency / OpenAI Harness).
Parses `Owned Paths` for a given Task ID directly from `docs/TASK_BOARD.md`
and fails if any modified/untracked file falls outside the task's allowlist.

Usage:
  python scripts/check_task_scope.py --task M3-01
  python scripts/check_task_scope.py --task M3-01 --base main
"""
import argparse
import fnmatch
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BOARD_PATH = os.path.join(ROOT, "docs", "TASK_BOARD.md")

# Files that are always safe auto-generated metadata or board handoff updates
GLOBAL_SAFE_SUFFIXES = (".uid",)


def parse_owned_paths(task_id: str) -> list[str]:
    if not os.path.exists(BOARD_PATH):
        raise FileNotFoundError(f"Missing {BOARD_PATH}")
    with open(BOARD_PATH, "r", encoding="utf-8") as f:
        for line in f:
            if not line.strip().startswith("|"):
                continue
            cols = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cols) < 7:
                continue
            tid = cols[0].strip("`").strip()
            if tid.upper() == task_id.upper():
                raw_paths = cols[6].strip("`").strip()
                patterns = [p.strip().strip("`") for p in raw_paths.split(",") if p.strip()]
                return patterns
    raise ValueError(f"Task ID '{task_id}' not found in docs/TASK_BOARD.md")


def get_changed_files(base_ref: str) -> list[str]:
    changed: set[str] = set()
    # 1. Committed diff against base_ref (if base_ref exists)
    proc_base = subprocess.run(
        ["git", "-C", ROOT, "rev-parse", "--verify", base_ref],
        capture_output=True, text=True
    )
    if proc_base.returncode == 0:
        p1 = subprocess.run(
            ["git", "-C", ROOT, "diff", "--name-only", f"{base_ref}...HEAD"],
            capture_output=True, text=True, check=True
        )
        for ln in p1.stdout.splitlines():
            if ln.strip():
                changed.add(ln.strip().replace("\\", "/"))

    # 2. Uncommitted staged, unstaged, and untracked files (-uall prevents directory collapse)
    p2 = subprocess.run(
        ["git", "-C", ROOT, "status", "--porcelain", "-uall"],
        capture_output=True, text=True, check=True
    )
    for ln in p2.stdout.splitlines():
        if len(ln) >= 4:
            rel = ln[3:].strip().strip('"').replace("\\", "/")
            if " -> " in rel:
                rel = rel.split(" -> ")[-1].strip()
            if rel:
                changed.add(rel)
    return sorted(changed)


def matches_pattern(file_path: str, pattern: str) -> bool:
    pat = pattern.replace("\\", "/")
    if pat.endswith("/**"):
        prefix = pat[:-3]
        return file_path == prefix or file_path.startswith(prefix + "/")
    if "**" in pat:
        regex = "^" + re.escape(pat).replace(r"\*\*", ".*").replace(r"\*", "[^/]*") + "$"
        return bool(re.match(regex, file_path))
    return fnmatch.fnmatch(file_path, pat)


def is_allowed(file_path: str, patterns: list[str]) -> bool:
    if file_path == "docs/TASK_BOARD.md":
        return True
    # Allow .uid sidecar if its base asset/script is allowed
    candidate_paths = [file_path]
    for suf in GLOBAL_SAFE_SUFFIXES:
        if file_path.endswith(suf):
            candidate_paths.append(file_path[: -len(suf)])
    for cand in candidate_paths:
        for pat in patterns:
            if matches_pattern(cand, pat):
                return True
    return False


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--task", required=True, help="Task ID from docs/TASK_BOARD.md (e.g. M3-01)")
    parser.add_argument("--base", default="main", help="Base git ref to diff against (default: main)")
    args = parser.parse_args()

    try:
        patterns = parse_owned_paths(args.task)
    except Exception as exc:
        print(f"[FAIL] {exc}")
        return 1

    changed = get_changed_files(args.base)
    if not changed:
        print(f"[PASS] Task Scope ({args.task}): working tree clean against {args.base}.")
        return 0

    violations = [f for f in changed if not is_allowed(f, patterns)]
    if violations:
        print(f"[FAIL] Task Scope ({args.task}) write-boundary violation! Allowed: {patterns}")
        for v in violations:
            print(f"  - FORBIDDEN EDIT: {v}")
        return 1

    print(f"[PASS] Task Scope ({args.task}): all {len(changed)} changed file(s) within Owned Paths.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
