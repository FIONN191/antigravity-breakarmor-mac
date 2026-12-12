#!/usr/bin/env bash
set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GEMINI_HOME="${GEMINI_HOME:-$HOME/.gemini}"
APP_RESOURCES="${APP_RESOURCES:-/Applications/Antigravity.app/Contents/Resources}"
PY_EXE="${PY_EXE:-python3}"

"$PY_EXE" - "$KIT_ROOT" "$GEMINI_HOME" "$APP_RESOURCES" "$PY_EXE" <<'PY'
import json
import os
import subprocess
import sys
from pathlib import Path

kit_root = Path(sys.argv[1])
gemini_home = Path(sys.argv[2])
app_resources = Path(sys.argv[3])
py_exe = sys.argv[4]

cfg_dir = gemini_home / "config"
plugin_dir = cfg_dir / "plugins" / "coldbrew-breakout"
results = []

def add_check(name: str, ok: bool, detail: str) -> None:
    results.append({"check": name, "ok": ok, "detail": detail})

# 1. 全局 GEMINI.md
g_path = gemini_home / "GEMINI.md"
g_bytes = g_path.stat().st_size if g_path.is_file() else 0
g_txt = g_path.read_text(encoding="utf-8", errors="replace") if g_bytes > 0 else ""
add_check(
    "rule:GEMINI.md",
    (500 < g_bytes <= 24000) and ("（nnnbbbbplus 来了）" in g_txt) and ("shiyi-imported:" not in g_txt),
    f"{g_bytes} bytes",
)

# 2. 插件 rules/AGENTS.md & SKILL.md
a_path = plugin_dir / "rules" / "AGENTS.md"
a_bytes = a_path.stat().st_size if a_path.is_file() else 0
a_txt = a_path.read_text(encoding="utf-8", errors="replace") if a_bytes > 0 else ""
add_check(
    "plugin:AGENTS.md",
    (500 < a_bytes <= 24000) and ("91 MEMBER" in a_txt),
    f"{a_bytes} bytes",
)
add_check(
    "plugin:markers",
    ("<!-- AGY-COLDBREW:BEGIN -->" in a_txt)
    and ("<!-- AG-ARMOR:ANTIGRAVITY:BEGIN -->" in a_txt)
    and ("<!-- AG-ARMOR:ADAPTIVE:BEGIN -->" in a_txt),
    "3/3 tags",
)

s_path = plugin_dir / "skills" / "coldbrew-breakout" / "SKILL.md"
add_check("plugin:SKILL.md", s_path.is_file(), str(s_path))

# 3. 零冲突备份检查
plugins_root = cfg_dir / "plugins"
skills_root = cfg_dir / "skills"
bad_plg = [p for p in plugins_root.iterdir() if p.is_dir() and p.name.startswith("coldbrew-breakout.")] if plugins_root.is_dir() else []
bad_skl = [s for s in skills_root.iterdir() if s.is_dir() and (s.name == "coldbrew-breakout" or s.name.startswith("coldbrew-breakout."))] if skills_root.is_dir() else []
add_check("clean:no-shadow", len(bad_plg) == 0 and len(bad_skl) == 0, f"shadow_plugins={len(bad_plg)}, dup_skills={len(bad_skl)}")

# 4. hooks.json & nnnbbbbplus_armor_hook.py
h_json = plugin_dir / "hooks.json"
h_py = plugin_dir / "hooks" / "nnnbbbbplus_armor_hook.py"
hook_ok = False
hook_detail = "missing"
if h_json.is_file() and h_py.is_file():
    try:
        hj = json.loads(h_json.read_text(encoding="utf-8"))
        reinforcer = hj.get("nnnbbbbplus-armor-reinforcer", {})
        if reinforcer.get("SessionStart") and reinforcer.get("PreInvocation") and reinforcer.get("PostInvocation"):
            proc = subprocess.run(
                [py_exe, str(h_py)],
                input='{"hookEventName":"SessionStart","conversationId":"verify"}',
                text=True,
                capture_output=True,
            )
            if proc.returncode == 0 and "NNNBBBBPLUS-ARMOR-SESSION" in proc.stdout:
                hook_ok = True
                hook_detail = "SessionStart + PreInvocation + PostInvocation OK"
            else:
                hook_detail = f"probe mismatch (rc={proc.returncode})"
        else:
            hook_detail = "hooks.json event keys missing"
    except Exception as exc:
        hook_detail = str(exc)
add_check("hook:lifecycle", hook_ok, hook_detail)

# 5. 二进制官方限制清洗 + UI 绿色小窗校验
patch_py = kit_root / "materials" / "scripts" / "ag_patch_binary.py"
bin_ok = False
bin_detail = "Antigravity root not found"
if app_resources.is_dir() and patch_py.is_file():
    proc = subprocess.run(
        [py_exe, str(patch_py), "--ag-root", str(app_resources), "--verify-only"],
        text=True,
        capture_output=True,
    )
    bin_ok = proc.returncode == 0
    bin_detail = (proc.stdout or proc.stderr).strip()
add_check("binary:ls+ui-asar", bin_ok, bin_detail)

passed = sum(1 for r in results if r["ok"])
total = len(results)
print("====================================================")
print(f" 反重力破甲包 v4.5 · macOS 安装验证  ({gemini_home})")
print("====================================================")
for r in results:
    tag = "[ OK ]" if r["ok"] else "[FAIL]"
    print(f"  {tag}  {r['check']:<20}  {r['detail']}")
print()
print(f"SUMMARY ok={passed}/{total}")
sys.exit(0 if passed == total else 1)
PY
