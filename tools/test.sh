#!/bin/sh
# 시험 묶음을 나누어 동시에 돌린다. 하나라도 실패하면 1로 끝난다.
cd "$(dirname "$0")/.." || exit 1
# 오래 걸리는 것부터 시작해야 전체가 일찍 끝난다. 한강 도심길과 월드투어는 길어서 서툰 운전자 시험을 셋으로 나눈다.
all="race_world drive_world rain_world easy_world easyrain_world novice_world_1 novice_world_2 novice_world_3 chaos_world drive_hangang rain_hangang easy_hangang easyrain_hangang novice_hangang_1 novice_hangang_2 novice_hangang_3 race_hangang chaos_hangang"
for road in coast autumn jeju coal neon snow; do
	for kind in race chaos novice drive easy; do all="$all ${kind}_$road"; done
	[ $road = snow ] || all="$all rain_$road easyrain_$road"  # 설원에는 비가 오지 않는다
done
all="$all basic drift laps input flow scenery cars gearbox robust drive sky opening neon snow world night gate film"
suites=${*:-$all}
out=$(mktemp -d)
code=0
# 문법 오류가 있으면 시험이 시작도 못 하고 멈춰 있으므로 먼저 걸러 낸다.
if sh tools/godot.sh --headless --path . --check-only -s res://tests/test_runner.gd 2>&1 | grep -A1 "SCRIPT ERROR"; then
	exit 1
fi
# CPU 코어 수만큼만 동시에 돌린다.
echo $suites | tr ' ' '\n' | xargs -P "$(nproc)" -I{} sh -c 'timeout 900 sh tools/godot.sh --headless --fixed-fps 120 --path . res://tests/test_runner.tscn -- "$1" >"$2/$1.txt" 2>&1' _ {} "$out" || code=1
for s in $suites; do
	echo "== $s"
	grep -E "^(PASS|FAIL|INFO|갇힘|ALL|[0-9]+ FAILED)|ERROR|WARNING|   at:" "$out/$s.txt"
	grep -q "ALL PASSED" "$out/$s.txt" || code=1
	# 스크립트 오류로 시험이 건너뛰어진 경우도 실패로 본다.
	if grep -q "SCRIPT ERROR" "$out/$s.txt"; then echo "FAIL  스크립트 오류"; code=1; fi
done
rm -r "$out"
exit $code
