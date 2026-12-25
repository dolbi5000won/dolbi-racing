# Dolbi Rally

고전 아케이드 랠리 게임. 전체 계획은 [docs/plan.md](docs/plan.md).
지금은 2단계 **견본 코스**다. 1번 코스 염전 해안길을 출발부터 결과 화면까지 한 판으로 달릴 수 있다.
1단계 관문인 5명 조작감 시험은 아직 하지 않았다.

## 조작

| 동작 | 키보드 | 게임패드 |
| --- | --- | --- |
| 조향 | ← → / A D | 왼쪽 스틱 |
| 가속 | ↑ / W | RT |
| 제동·후진 | ↓ / S / Space | LT |
| 재출발 | R | Y |
| 시점 | C | X |
| 맵 전환 (해안길 → 시험 코스 → 노면 시험장) | M | Start |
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
- `scripts/race.gd` 출발 신호, 제한 시간, 체크포인트, 완주. 제한 시간은 코스 파일의 `dev_splits` × 1.25
- `scripts/rivals.gd` 상대 차량 14대
- `scripts/world_builder.gd` 중심선에서 노면과 벽 생성
- `scripts/coast_scenery.gd` 해안길 풍경과 랜드마크 배치. 맵을 열 때마다 자리가 바뀌고 R 재도전 때는 그대로다.
- `scripts/korea_props.gd`, `scripts/korea_landmarks.gd` 기와집·정자·어선, 숭례문·첨성대·남산타워 등의 모양
- `scripts/surface_art.gd`, `scripts/car_model.gd` 코드로 그린 무늬와 차. 외부 에셋을 쓰지 않는다.
- `scripts/dev/autopilot.gd` 시험용 자동 운전
- 주행 기록은 같은 사용자 폴더의 `laps.csv`에 쌓인다. `restart` 줄로 재도전 횟수를 셀 수 있다.

## 화면 확인용 인자

`build/DolbiRally.exe -- --autopilot --seed=8 --fps=60 --shot=C:/tmp/a.png --at=6,45`
자동으로 달리며 화면과 프레임 시간을 남긴다. `--tour=폴더`는 랜드마크마다 한 장씩 찍는다.

## 판매 전에 바꾸거나 확인할 것

- `assets/voice/ko/*.wav`는 Windows 음성 합성으로 만든 임시 음성이다. 같은 이름의 녹음으로 바꾼다. 영어 음성은 없다.
- 엔진음과 효과음은 코드로 만든 임시음이고, 배경 음악은 없다.
- `dev_splits`는 자동 운전 기록이다. 개발자가 직접 달린 구간 기록으로 바꾼다.
- 남산타워, 63빌딩, 롯데월드타워는 현대 건축물이라 유료 게임에 모양과 이름을 써도 되는지 전문가 확인이 필요하다.
