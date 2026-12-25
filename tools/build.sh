#!/bin/sh
# Windows 실행 파일을 build/DolbiRally.exe로 내보낸다.
cd "$(dirname "$0")/.." || exit 1
mkdir -p build
exec sh tools/godot.sh --headless --path . --export-release Windows build/DolbiRally.exe
