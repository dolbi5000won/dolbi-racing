#!/bin/sh
# 받은 시험 기록 zip이 든 폴더를 요약한다. 예: sh tools/playtest_report.sh C:/시험기록
dir=$(cd "$1" && pwd -W) || exit 1
cd "$(dirname "$0")/.." || exit 1
sh tools/godot.sh --headless --path . -s tools/playtest_report.gd -- "$dir" | sed '1,/^$/{/^Godot/d;}'
