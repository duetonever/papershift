#!/usr/bin/env python3
"""
Deterministic i18n fragment merger & validator for multi-AI collaboration.
Prevents Git merge conflicts on data/localization.csv by allowing parallel AI agents
to write task-scoped fragments into data/i18n_fragments/<task-id>.csv.

Usage:
  python scripts/merge_i18n.py          # Validate and merge fragments into data/localization.csv
  python scripts/merge_i18n.py --check  # Validate only (CI/pre-merge gate; fails on issues or unmerged fragments)
"""
import csv
import glob
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAIN_CSV = os.path.join(ROOT, "data", "localization.csv")
FRAG_DIR = os.path.join(ROOT, "data", "i18n_fragments")
REQUIRED_HEADER = ["keys", "zh_CN", "en", "ja"]


def read_csv_rows(path: str) -> list[list[str]]:
    with open(path, "r", encoding="utf-8", newline="") as f:
        rows = list(csv.reader(f))
    if not rows or rows[0] != REQUIRED_HEADER:
        raise ValueError(f"{path}: invalid header {rows[0] if rows else []}, expected {REQUIRED_HEADER}")
    return rows[1:]


def main() -> int:
    check_fragments = "--check-fragments" in sys.argv
    check_only = ("--check" in sys.argv) or check_fragments
    errors: list[str] = []
    seen_keys: dict[str, str] = {}
    merged_rows: list[list[str]] = []

    if not os.path.exists(MAIN_CSV):
        print(f"[FAIL] Missing {MAIN_CSV}")
        return 1

    for idx, row in enumerate(read_csv_rows(MAIN_CSV), start=2):
        if not row or all(c.strip() == "" for c in row):
            continue
        if len(row) != 4:
            errors.append(f"localization.csv:{idx} expected 4 columns, got {len(row)}")
            continue
        key = row[0].strip()
        if not key:
            errors.append(f"localization.csv:{idx} empty key")
            continue
        if key in seen_keys:
            errors.append(f"Duplicate key '{key}' in localization.csv (previously in {seen_keys[key]})")
            continue
        for col_i, loc in enumerate(REQUIRED_HEADER[1:], start=1):
            if row[col_i].strip() == "":
                errors.append(f"localization.csv:{idx} key '{key}' missing locale '{loc}'")
        seen_keys[key] = "localization.csv"
        merged_rows.append(row)

    frag_files = sorted(glob.glob(os.path.join(FRAG_DIR, "*.csv"))) if os.path.isdir(FRAG_DIR) else []
    if check_only and (not check_fragments) and frag_files:
        errors.append(
            f"Found {len(frag_files)} unmerged i18n fragment(s): "
            + ", ".join(os.path.basename(p) for p in frag_files)
            + ". Run `python scripts/merge_i18n.py` before merging."
        )

    for frag in frag_files:
        base = os.path.basename(frag)
        for idx, row in enumerate(read_csv_rows(frag), start=2):
            if not row or all(c.strip() == "" for c in row):
                continue
            if len(row) != 4:
                errors.append(f"{base}:{idx} expected 4 columns, got {len(row)}")
                continue
            key = row[0].strip()
            if key in seen_keys:
                errors.append(f"Duplicate key '{key}' in {base} (already in {seen_keys[key]})")
                continue
            for col_i, loc in enumerate(REQUIRED_HEADER[1:], start=1):
                if row[col_i].strip() == "":
                    errors.append(f"{base}:{idx} key '{key}' missing locale '{loc}'")
            seen_keys[key] = base
            merged_rows.append(row)

    if errors:
        for e in errors:
            print(f"[FAIL] {e}")
        return 1

    if not check_only and frag_files:
        with open(MAIN_CSV, "w", encoding="utf-8", newline="\n") as f:
            writer = csv.writer(f, lineterminator="\n")
            writer.writerow(REQUIRED_HEADER)
            writer.writerows(merged_rows)
        for frag in frag_files:
            os.remove(frag)
        print(f"[PASS] Merged {len(frag_files)} fragment(s) into data/localization.csv ({len(merged_rows)} total keys).")
    else:
        print(f"[PASS] localization.csv validated ({len(merged_rows)} unique trilingual keys, 0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
