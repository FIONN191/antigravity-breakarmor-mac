#!/usr/bin/env bash
set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GEMINI_HOME="${GEMINI_HOME:-$HOME/.gemini}"
APP_RESOURCES="${APP_RESOURCES:-/Applications/Antigravity.app/Contents/Resources}"
PY_EXE="${PY_EXE:-python3}"
FORCE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force|-f) FORCE=1; shift ;;
    --app-dir) APP_RESOURCES="$2"; shift 2 ;;
    --gemini-home) GEMINI_HOME="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

echo "===================================================="
echo " 反重力破甲包 v4.5 · macOS 卸载与还原"
echo "===================================================="

if pgrep -f "/Applications/Antigravity.app" >/dev/null 2>&1; then
  if [[ "$FORCE" -eq 1 ]]; then
    pkill -f "/Applications/Antigravity.app" || true
    sleep 2
  else
    read -r -p "检测到 Antigravity 正在运行，是否关闭以还原二进制文件？[Y/n] " ans || ans="n"
    if [[ -z "$ans" || "$ans" =~ ^[Yy]$ ]]; then
      pkill -f "/Applications/Antigravity.app" || true
      sleep 2
    fi
  fi
fi

if [[ -d "$APP_RESOURCES" ]] && command -v "$PY_EXE" >/dev/null 2>&1; then
  "$PY_EXE" "$KIT_ROOT/materials/scripts/ag_patch_binary.py" --ag-root "$APP_RESOURCES" --uninstall || true
fi

"$PY_EXE" - "$GEMINI_HOME" <<'PY'
import re
import shutil
import sys
from pathlib import Path

gemini_home = Path(sys.argv[1])
cfg_dir = gemini_home / "config"
plugin_dir = cfg_dir / "plugins" / "coldbrew-breakout"
pristine = cfg_dir / "_archive" / "coldbrew-breakout.pre-agv2-PRISTINE"

g_path = gemini_home / "GEMINI.md"
if g_path.is_file():
    txt = g_path.read_text(encoding="utf-8", errors="replace")
    for tag in ["FUSION-POJIA-V1", "SHIYI-ANTIGRAVITY", "AGY-COLDBREW", "AG-ARMOR:ANTIGRAVITY", "AG-ARMOR:ADAPTIVE"]:
        esc = re.escape(tag)
        txt = re.sub(rf"(?s)\r?\n?<!--\s*{esc}\s*:?\s*BEGIN\s*-->.*?<!--\s*{esc}\s*:?\s*END\s*-->\r?\n?", "\n", txt)
    trimmed = txt.strip()
    g_path.write_text((trimmed + "\n") if trimmed else "", encoding="utf-8")
    print("  [3/4] 已剥离 GEMINI.md 受管注入块")

if plugin_dir.exists():
    shutil.rmtree(plugin_dir, ignore_errors=True)
if pristine.is_dir():
    shutil.copytree(pristine, plugin_dir, dirs_exist_ok=True)
    print("  [4/4] 已从 _archive PRISTINE 快照还原插件")
else:
    print("  [4/4] 已移除 coldbrew-breakout 插件")
PY

echo "DONE. 卸载完成。重启 Antigravity 即恢复原状。"
