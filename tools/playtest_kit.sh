#!/bin/sh
# 시험 참가자에게 보낼 압축 파일을 build/에 만든다. 실행 파일은 먼저 tools/build.sh로 만든다.
cd "$(dirname "$0")/.." || exit 1
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
kit=build/kit/DolbiRally_시험판_$version
rm -rf build/kit && mkdir -p "$kit" || exit 1
cp build/DolbiRally.exe "$kit/" || exit 1
# 메모장에서 줄이 붙지 않도록 Windows 줄 끝으로 바꾼다.
sed 's/\r*$/\r/' docs/playtest_guide.txt > "$kit/먼저 읽어 주세요.txt"
rm -f "$kit.zip"
(cd build/kit && powershell -NoProfile -Command "Compress-Archive -Path 'DolbiRally_시험판_$version' -DestinationPath '../DolbiRally_시험판_$version.zip' -Force") || exit 1
rm -rf build/kit
ls -la "build/DolbiRally_시험판_$version.zip"
