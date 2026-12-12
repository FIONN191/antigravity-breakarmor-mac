#!/usr/bin/env bash
cd "$(dirname "$0")" || exit 1
./Install-Mac.sh --force --auto-restart
echo ""
read -r -p "按回车键关闭..."
