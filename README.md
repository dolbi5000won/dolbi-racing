# Dolbi Rally

고전 아케이드 랠리 게임. 전체 계획은 [docs/plan.md](docs/plan.md).
지금은 1단계 **조작감 프로토타입**이다. 합격 기준을 넘기 전에는 코스와 그래픽을 만들지 않는다.

## 조작

| 동작 | 키보드 | 게임패드 |
| --- | --- | --- |
| 조향 | ← → / A D | 왼쪽 스틱 |
| 가속 | ↑ / W | RT |
| 제동·후진 | ↓ / S / Space | LT |
| 재출발 | R | Y |
| 시점 | C | X |
| 시험 코스 ↔ 노면 시험장 | M | Start |
| 조정 창 | Tab | Back |

드리프트: 시속 40km 이상에서 핸들을 꺾은 채 브레이크를 톡 밟거나 가속을 뗐다가 다시 밟는다.
가속을 밟을수록 각도가 커지고, 핸들을 놓으면 바로 선다.

## 명령 (Git Bash)

- `sh tools/godot.sh --path .` 실행, `sh tools/godot.sh --path . -e` 에디터
- `sh tools/test.sh` 시험 전체, `sh tools/test.sh drift`처럼 묶음 하나만
- `sh tools/build.sh` Windows 실행 파일. `tools/templates/`에 Godot 4.8 내보내기 템플릿의
  `windows_release_x86_64.exe`와 `windows_debug_x86_64.exe`가 있어야 한다(Git에는 넣지 않음).

## 구조

- `config/tuning.json` 차량·드리프트·노면 수치. 조정 창의 "저장"은 에디터 빌드로 실행하면 이 파일에,
  배포판에서는 `%APPDATA%/Godot/app_userdata/Dolbi Rally/tuning.json`에 쓴다.
  사용자 폴더에 저장본이 있으면 그 값이 우선한다.
- `config/courses/` 중심선 데이터(직선과 원호)
- `scripts/vehicle.gd` 주행 모델. 입력값만 받고 화면과 소리를 모른다.
- `scripts/world_builder.gd` 중심선에서 노면과 벽 생성
- `scripts/dev/autopilot.gd` 시험용 자동 운전
- 주행 기록은 같은 사용자 폴더의 `laps.csv`에 쌓인다. `restart` 줄로 재도전 횟수를 셀 수 있다.
