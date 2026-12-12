#!/usr/bin/env bash
cd "$(dirname "$0")" || exit 1
./verify-install.sh
echo ""
read -r -p "按回车键关闭..."
