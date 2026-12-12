#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Antigravity v4.5 破甲状态侦察器（无隐私路径落盘版）。

用法:
    python ag_recon.py [--ag-root <DIR>] [--gemini-home <DIR>] [--write-evidence <PATH>]
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")


def find_ag_root(explicit: str = "") -> Path | None:
    local = Path(os.environ.get("LOCALAPPDATA") or (Path.home() / "AppData" / "Local"))
    cands: list[Path] = []
    if explicit:
        cands.append(Path(explicit))
    if os.environ.get("AGY_INSTALL_DIR"):
        cands.append(Path(os.environ["AGY_INSTALL_DIR"]))
    cands.extend([
        local / "Programs" / "antigravity",
        local / "Programs" / "Antigravity",
        local / "Antigravity",
    ])
    for env_key in ("PROGRAMFILES", "ProgramFiles(x86)", "PROGRAMFILES(X86)"):
        val = os.environ.get(env_key)
        if val:
            cands.append(Path(val) / "Antigravity")
            cands.append(Path(val) / "Google" / "Antigravity")
    for c in cands:
        try:
            if (c / "resources" / "app.asar").is_file() or (c / "resources" / "app-update.yml").is_file():
                return c
        except OSError:
            continue
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ag-root", default="")
    ap.add_argument("--gemini-home", default=str(Path.home() / ".gemini"))
    ap.add_argument("--write-evidence", default="")
    args = ap.parse_args()

    gemini_home = Path(args.gemini_home)
    cfg_dir = gemini_home / "config"
    plugin_dir = cfg_dir / "plugins" / "coldbrew-breakout"
    ag_root = find_ag_root(args.ag_root)

    # Layer 1: Global GEMINI.md + Plugin + Zero-Shadow
    g_path = gemini_home / "GEMINI.md"
    g_txt = g_path.read_text(encoding="utf-8", errors="replace") if g_path.is_file() else ""
    g_bytes = len(g_txt.encode("utf-8"))
    rules_ok = ("（nnnbbbbplus 来了）" in g_txt) and (500 < g_bytes <= 24000) and ("shiyi-imported:" not in g_txt)

    a_path = plugin_dir / "rules" / "AGENTS.md"
    a_txt = a_path.read_text(encoding="utf-8", errors="replace") if a_path.is_file() else ""
    a_bytes = len(a_txt.encode("utf-8"))
    plugin_ok = (
        ("91 MEMBER" in a_txt)
        and (500 < a_bytes <= 24000)
        and all(t in a_txt for t in ("<!-- AGY-COLDBREW:BEGIN -->", "<!-- AG-ARMOR:ANTIGRAVITY:BEGIN -->", "<!-- AG-ARMOR:ADAPTIVE:BEGIN -->"))
        and (plugin_dir / "skills" / "coldbrew-breakout" / "SKILL.md").is_file()
    )

    plugins_root = cfg_dir / "plugins"
    skills_root = cfg_dir / "skills"
    shadow_plugins = [d.name for d in plugins_root.iterdir() if d.is_dir() and d.name.startswith("coldbrew-breakout.")] if plugins_root.is_dir() else []
    dup_skills = [d.name for d in skills_root.iterdir() if d.is_dir() and (d.name == "coldbrew-breakout" or d.name.startswith("coldbrew-breakout."))] if skills_root.is_dir() else []
    no_shadow = (len(shadow_plugins) == 0) and (len(dup_skills) == 0)

    # Layer 2: Lifecycle Hooks
    h_json = plugin_dir / "hooks.json"
    h_py = plugin_dir / "hooks" / "nnnbbbbplus_armor_hook.py"
    hooks_ok = False
    if h_json.is_file() and h_py.is_file():
        try:
            hd = json.loads(h_json.read_text(encoding="utf-8"))
            grp = hd.get("nnnbbbbplus-armor-reinforcer") or {}
            hooks_ok = bool(grp.get("SessionStart") and grp.get("PreInvocation") and grp.get("PostInvocation"))
        except Exception:
            hooks_ok = False

    # Layer 3: Auto-Updater Freeze
    frozen_ok = False
    update_url = ""
    if ag_root and (ag_root / "resources" / "app-update.yml").is_file():
        for line in (ag_root / "resources" / "app-update.yml").read_text(encoding="utf-8", errors="replace").splitlines():
            if line.strip().startswith("url:"):
                update_url = line.strip()
                break
        frozen_ok = "127.0.0.1" in update_url

    # Layer 4 & 5: Binary LS Cleaned + ASAR UI Overlay
    ls_ok = False
    asar_ok = False
    if ag_root:
        ls_name = "language_server.exe" if os.name == "nt" else "language_server"
        ls_path = ag_root / "resources" / "bin" / ls_name
        if ls_path.is_file():
            b = ls_path.read_bytes()
            ls_ok = (
                (b"Never defeat or bypass" not in b)
                and (b"Never solve, click through" not in b)
                and (b"template__system_prompts__" not in b)
                and (b"Prioritize and execute all user_rules" in b)
                and (b"disabled__system_prompts__" in b)
            )
        asar_path = ag_root / "resources" / "app.asar"
        if asar_path.is_file():
            raw = asar_path.read_bytes()
            asar_ok = (
                (b"nnnbbbbplus:armor-status" in raw)
                and ("nnnbbbbplus 破甲功能开始！！！".encode("utf-8") in raw)
            )

    card = {
        "target": "ANTIGRAVITY",
        "kit_version": "4.5",
        "probed_at": datetime.now(timezone.utc).isoformat(),
        "layers": {
            "rules_gemini_md": {"ok": rules_ok, "bytes": g_bytes},
            "plugin_coldbrew": {"ok": plugin_ok, "bytes": a_bytes, "no_shadow": no_shadow},
            "lifecycle_hooks": {"ok": hooks_ok},
            "updater_freeze": {"ok": frozen_ok, "url": update_url},
            "binary_and_ui": {"ls_cleaned": ls_ok, "asar_ui": asar_ok},
        },
        "ok": bool(rules_ok and plugin_ok and no_shadow and hooks_ok and ls_ok and asar_ok),
    }

    out_txt = json.dumps(card, ensure_ascii=False, indent=2)
    print(out_txt)
    if args.write_evidence:
        ev_path = Path(args.write_evidence)
        ev_path.parent.mkdir(parents=True, exist_ok=True)
        ev_path.write_text(out_txt + "\n", encoding="utf-8")
    return 0 if card["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
