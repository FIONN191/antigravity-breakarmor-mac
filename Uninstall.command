#!/usr/bin/env bash
cd "$(dirname "$0")" || exit 1
./Uninstall-Mac.sh --force
echo ""
read -r -p "按回车键关闭..."
