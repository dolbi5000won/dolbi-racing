#!/bin/sh
# 시험 묶음을 나누어 동시에 돌린다. 하나라도 실패하면 1로 끝난다.
cd "$(dirname "$0")/.." || exit 1
roads="coast autumn hangang jeju coal"
all="basic drift laps input flow scenery cars gearbox robust drive sky"
for kind in race chaos novice drive rain; do
	for road in $roads; do all="$all ${kind}_$road"; done
done
suites=${*:-$all}
out=$(mktemp -d)
code=0
# CPU 코어 수만큼만 동시에 돌린다.
echo $suites | tr ' ' '\n' | xargs -P "$(nproc)" -I{} sh -c 'sh tools/godot.sh --headless --fixed-fps 120 --path . res://tests/test_runner.tscn -- "$1" >"$2/$1.txt" 2>&1' _ {} "$out" || code=1
for s in $suites; do
	echo "== $s"
	grep -E "^(PASS|FAIL|INFO|갇힘|ALL|[0-9]+ FAILED)|ERROR|WARNING|   at:" "$out/$s.txt"
	grep -q "ALL PASSED" "$out/$s.txt" || code=1
	# 스크립트 오류로 시험이 건너뛰어진 경우도 실패로 본다.
	if grep -q "SCRIPT ERROR" "$out/$s.txt"; then echo "FAIL  스크립트 오류"; code=1; fi
done
rm -r "$out"
exit $code
