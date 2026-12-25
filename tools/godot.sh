#!/bin/sh
# winget으로 설치한 Godot 콘솔판을 찾아 실행한다.
exe=$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4.8*_console.exe | head -1)
exec "$exe" "$@"
