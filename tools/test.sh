#!/bin/sh
# 시험 묶음을 동시에 돌린다. 하나라도 실패하면 1로 끝난다.
cd "$(dirname "$0")/.." || exit 1
suites=${*:-basic drift laps input flow scenery cars gearbox race_coast race_autumn race_coal robust chaos_coast chaos_autumn chaos_coal novice_coast novice_autumn novice_coal drive drive_coast drive_autumn drive_coal}
out=$(mktemp -d)
pids=""
for s in $suites; do
	sh tools/godot.sh --headless --fixed-fps 120 --path . res://tests/test_runner.tscn -- "$s" >"$out/$s.txt" 2>&1 &
	pids="$pids $!"
done
code=0
for p in $pids; do wait "$p" || code=1; done
for s in $suites; do
	echo "== $s"
	grep -E "^(PASS|FAIL|INFO|갇힘|ALL|[0-9]+ FAILED)|ERROR|WARNING|   at:" "$out/$s.txt"
	grep -q "ALL PASSED" "$out/$s.txt" || code=1
	# 스크립트 오류로 시험이 건너뛰어진 경우도 실패로 본다.
	if grep -q "SCRIPT ERROR" "$out/$s.txt"; then echo "FAIL  스크립트 오류"; code=1; fi
done
rm -r "$out"
exit $code
