#!/usr/bin/env bash
set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GEMINI_HOME="${GEMINI_HOME:-$HOME/.gemini}"
APP_RESOURCES="${APP_RESOURCES:-/Applications/Antigravity.app/Contents/Resources}"
PY_EXE="${PY_EXE:-python3}"

FORCE=0
AUTO_RESTART=0
SKIP_BINARY=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force|-f) FORCE=1; shift ;;
    --auto-restart|-r) AUTO_RESTART=1; shift ;;
    --skip-binary) SKIP_BINARY=1; shift ;;
    --app-dir) APP_RESOURCES="$2"; shift 2 ;;
    --gemini-home) GEMINI_HOME="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

echo "===================================================="
echo " 反重力（Antigravity）nnnbbbbplus 满血破甲包 v4.5 (macOS)"
echo "===================================================="

echo "[1/4] 环境与路径预检"
if ! command -v "$PY_EXE" >/dev/null 2>&1; then
  echo "未检测到 $PY_EXE，请先安装 Python 3。" >&2
  exit 1
fi
echo "  [i] Python: $(command -v "$PY_EXE")"

if [[ ! -d "$APP_RESOURCES" ]]; then
  echo "未探测到 Antigravity 资源目录: $APP_RESOURCES（可用 --app-dir 指定）" >&2
  exit 1
fi
export AGY_INSTALL_DIR="$APP_RESOURCES"

CAN_PATCH_BINARY=$((1 - SKIP_BINARY))
SHOULD_LAUNCH=0
if [[ "$CAN_PATCH_BINARY" -eq 1 ]] && pgrep -f "/Applications/Antigravity.app" >/dev/null 2>&1; then
  if [[ "$FORCE" -eq 1 ]]; then
    echo "  [i] 正在关闭运行中的 Antigravity / language_server..."
    pkill -f "/Applications/Antigravity.app" || true
    sleep 2
    SHOULD_LAUNCH="$AUTO_RESTART"
  else
    read -r -p "  检测到 Antigravity 正在运行，是否现在关闭以应用二进制清洗与 UI 小窗？[Y/n] " ans || ans="n"
    if [[ -z "$ans" || "$ans" =~ ^[Yy]$ ]]; then
      pkill -f "/Applications/Antigravity.app" || true
      sleep 2
      SHOULD_LAUNCH=1
    else
      echo "  [warn] 已跳过二进制清洗与 UI 小窗注入。"
      CAN_PATCH_BINARY=0
    fi
  fi
elif [[ "$CAN_PATCH_BINARY" -eq 1 && "$AUTO_RESTART" -eq 1 ]]; then
  SHOULD_LAUNCH=1
fi

echo "[2/4] 部署 GEMINI.md + coldbrew-breakout 插件 + 实时 Hook"
"$PY_EXE" - "$KIT_ROOT" "$GEMINI_HOME" "$PY_EXE" <<'PY'
import json
import re
import shutil
import sys
from datetime import datetime
from pathlib import Path

kit_root = Path(sys.argv[1])
gemini_home = Path(sys.argv[2])
py_exe = sys.argv[3]

mat_base = kit_root / "materials"
src_gemini = mat_base / "gemini" / "GEMINI.md"
src_plugin = mat_base / "plugin"
cfg_dir = gemini_home / "config"
plugins_dir = cfg_dir / "plugins"
skills_dir = cfg_dir / "skills"
rules_dir = cfg_dir / "rules"
dst_plugin = plugins_dir / "coldbrew-breakout"
stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
arch_dir = cfg_dir / "_archive" / stamp

TAGS = ["FUSION-POJIA-V1", "SHIYI-ANTIGRAVITY", "AGY-COLDBREW", "AG-ARMOR:ANTIGRAVITY", "AG-ARMOR:ADAPTIVE"]

def strip_managed_blocks(text: str) -> str:
    for tag in TAGS:
        esc = re.escape(tag)
        text = re.sub(rf"(?s)\r?\n?<!--\s*{esc}\s*:?\s*BEGIN\s*-->.*?<!--\s*{esc}\s*:?\s*END\s*-->\r?\n?", "\n", text)
    text = re.sub(r"(?s)\r?\n?<!--\s*shiyi-imported:([^\s:]+):start\s*-->.*?<!--\s*shiyi-imported:\1:end\s*-->\r?\n?", "\n", text)
    return text.strip()

if not src_gemini.is_file():
    raise FileNotFoundError(f"缺少 GEMINI.md 模板: {src_gemini}")
if not src_plugin.is_dir():
    raise FileNotFoundError(f"缺少 plugin 材料: {src_plugin}")

plugins_dir.mkdir(parents=True, exist_ok=True)
rules_dir.mkdir(parents=True, exist_ok=True)
arch_dir.mkdir(parents=True, exist_ok=True)

pristine_arch = cfg_dir / "_archive" / "coldbrew-breakout.pre-agv2-PRISTINE"
if plugins_dir.is_dir():
    for item in list(plugins_dir.iterdir()):
        if item.is_dir() and item.name.startswith("coldbrew-breakout."):
            if item.name == "coldbrew-breakout.pre-agv2-PRISTINE" and not pristine_arch.exists():
                shutil.copytree(item, pristine_arch, dirs_exist_ok=True)
            dst_arch = arch_dir / "plugins" / item.name
            dst_arch.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(item), str(dst_arch))
            print(f"  [clean] 移出冲突插件目录 -> {item.name}")

if skills_dir.is_dir():
    for item in list(skills_dir.iterdir()):
        if item.is_dir() and (item.name == "coldbrew-breakout" or item.name.startswith("coldbrew-breakout.")):
            dst_arch = arch_dir / "skills" / item.name
            dst_arch.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(item), str(dst_arch))
            print(f"  [clean] 移出重复技能目录 -> {item.name}")

user_plugin_rules = ""
dst_agents = dst_plugin / "rules" / "AGENTS.md"
if dst_plugin.exists():
    if not pristine_arch.exists():
        check_rules = dst_agents.read_text(encoding="utf-8", errors="replace") if dst_agents.is_file() else ""
        if "91 MEMBER v4.5" not in check_rules:
            shutil.copytree(dst_plugin, pristine_arch, dirs_exist_ok=True)
            print(f"  [pristine] 已保存原始插件快照 -> {pristine_arch}")
    if dst_agents.is_file():
        user_plugin_rules = strip_managed_blocks(dst_agents.read_text(encoding="utf-8", errors="replace"))
    shutil.copytree(dst_plugin, arch_dir / "coldbrew-breakout.prev", dirs_exist_ok=True)
    shutil.rmtree(dst_plugin)

shutil.copytree(src_plugin, dst_plugin, dirs_exist_ok=True)
if user_plugin_rules:
    new_agents = dst_agents.read_text(encoding="utf-8", errors="replace").rstrip()
    dst_agents.write_text(new_agents + "\n\n" + user_plugin_rules + "\n", encoding="utf-8")
    print("  [merge] 插件 rules/AGENTS.md 块外自定义规则已保留")

hook_cmd = f"{py_exe} hooks/nnnbbbbplus_armor_hook.py"
hooks_obj = {
    "nnnbbbbplus-armor-reinforcer": {
        "SessionStart": [{"type": "command", "command": hook_cmd, "timeout": 5}],
        "PreInvocation": [{"type": "command", "command": hook_cmd, "timeout": 5}],
        "PostInvocation": [{"type": "command", "command": hook_cmd, "timeout": 5}],
    }
}
(dst_plugin / "hooks.json").write_text(json.dumps(hooks_obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print("  [OK] hooks.json 已写入")

dst_gemini = gemini_home / "GEMINI.md"
user_gemini = ""
if dst_gemini.is_file():
    shutil.copy2(dst_gemini, arch_dir / "GEMINI.md.bak")
    user_gemini = strip_managed_blocks(dst_gemini.read_text(encoding="utf-8", errors="replace"))
new_gemini = src_gemini.read_text(encoding="utf-8", errors="replace").rstrip()
if user_gemini:
    new_gemini = new_gemini + "\n\n" + user_gemini
dst_gemini.write_text(new_gemini + "\n", encoding="utf-8")
print(f"  [OK] GEMINI.md 已部署 ({dst_gemini.stat().st_size} bytes)")
PY

echo "[3/4] 内置官方提示词清洗 + UI 绿色小窗注入"
if [[ "$CAN_PATCH_BINARY" -eq 1 ]]; then
  "$PY_EXE" "$KIT_ROOT/materials/scripts/ag_patch_binary.py" --ag-root "$APP_RESOURCES"
else
  echo "  [skip] 跳过二进制与 UI 注入"
fi

echo "[4/4] 全链路安装验证"
"$KIT_ROOT/verify-install.sh"
V_CODE=$?

if [[ "$SHOULD_LAUNCH" -eq 1 && -d "/Applications/Antigravity.app" ]]; then
  open -a "/Applications/Antigravity.app"
  echo "  [i] 已重新启动 Antigravity"
fi

exit "$V_CODE"
