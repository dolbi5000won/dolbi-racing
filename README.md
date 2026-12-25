# Dolbi Rally

고전 아케이드 랠리 게임. 전체 계획은 [docs/plan.md](docs/plan.md).
지금은 3단계 **콘텐츠 제작**까지 왔다. 메뉴에서 시작해 코스 3개를 잇는 챔피언십을 끝까지 달릴 수 있고,
타임어택(고스트)과 연습이 있다. 차는 5대이며 자동·수동 변속을 고른다.
1단계 관문인 5명 조작감 시험은 아직 하지 않았다.

## 조작

| 동작 | 키보드 | 게임패드 |
| --- | --- | --- |
| 조향 | ← → / A D | 왼쪽 스틱 |
| 가속 | ↑ / W | RT |
| 제동·후진 | ↓ / S / Space | LT |
| 재출발 | R | Y |
| 시점 | C | X |
| 수동 변속 올림 / 내림 | E / Q | RB / LB |
| 일시 정지, 메뉴 | Esc / P | Start |
| 조정 창 | Tab | Back |

드리프트: 시속 40km 이상에서 핸들을 꺾은 채 브레이크를 톡 밟거나 가속을 뗐다가 다시 밟는다.
가속을 밟을수록 각도가 커지고, 핸들을 놓으면 바로 선다.

## 명령 (Git Bash)

- `sh tools/godot.sh --path .` 실행, `sh tools/godot.sh --path . -e` 에디터
- `sh tools/test.sh` 시험 전체, `sh tools/test.sh drift`처럼 묶음 하나만
- `sh tools/build.sh` Windows 실행 파일. `tools/templates/`에 Godot 4.8 내보내기 템플릿의
  `windows_release_x86_64.exe`와 `windows_debug_x86_64.exe`가 있어야 한다(Git에는 넣지 않음).

## 구조

- `config/tuning.json` 차량·드리프트·노면 수치. `cars`에 차마다 이름, 모양, 색과 공통 값에서 달라지는 수치만 적는다.
   조정 창의 "저장"은 에디터 빌드로 실행하면 이 파일에,
  배포판에서는 `%APPDATA%/Godot/app_userdata/Dolbi Rally/tuning.json`에 쓴다.
  사용자 폴더에 저장본이 있으면 그 값이 우선한다.
- `config/courses/` 중심선 데이터(직선과 원호)
- `scripts/main.gd` 메뉴와 경기를 오가며 장면을 조립한다. `session.gd`가 한 번의 도전(방식, 코스, 차, 결과)을 담는다.
- `scripts/menu.gd`, `scripts/garage.gd` 모든 메뉴 화면과 그 배경
- `scripts/ghost.gd`, `scripts/save_data.gd` 고스트(0.1초 간격)와 저장. 사용자 폴더의 `save.json`, `ghost_코스.json`
- `scripts/vehicle.gd` 주행 모델. 입력값만 받고 화면과 소리를 모른다.
- `scripts/race.gd` 출발 신호, 제한 시간, 체크포인트, 완주. 제한 시간은 코스 파일의 `dev_splits` × 1.25
- `scripts/rivals.gd` 상대 차량 14대
- `scripts/world_builder.gd` 중심선에서 노면과 벽 생성
- `scripts/course_scenery.gd` 갓길·가드레일·표지판 등 공통 풍경. `coast_scenery.gd`가 해안길, `mountain_scenery.gd`가
  단풍 고갯길과 탄광 산길을 맡는다. 랜드마크 자리는 맵을 열 때마다 바뀌고 R 재도전 때는 그대로다.
- `scripts/daylight.gd` 코스별 하늘과 햇빛
- `scripts/korea_props.gd`, `scripts/korea_landmarks.gd` 기와집·정자·어선, 숭례문·첨성대·남산타워 등의 모양
- `scripts/surface_art.gd`, `scripts/car_model.gd` 코드로 그린 무늬와 차. 외부 에셋을 쓰지 않는다.
- `scripts/dev/autopilot.gd` 시험용 자동 운전
- 주행 기록은 같은 사용자 폴더의 `laps.csv`에 쌓인다. `restart` 줄로 재도전 횟수를 셀 수 있다.

## 화면 확인용 인자

`build/DolbiRally.exe -- --autopilot --map=coal --seed=8 --fps=60 --fullscreen --shot=C:/tmp/a.png --at=6,45`
메뉴를 건너뛰고 자동으로 달리며 화면과 프레임 시간을 남긴다. 자동 운전 중에는 기록을 저장하지 않는다.

- `--map=coast|autumn|coal|loop|ground`, `--car=chadol|heukbeom|nalchi|sodam|maru`, `--manual`
- `--solo` 타임어택, `--place=숫자` 출발 순위, `--seed=숫자` 랜드마크 배치 고정
- `--tour=폴더` 랜드마크마다 한 장씩 찍기

4K 창 모드는 화면 합성 때문에 가끔 끊긴다. 성능은 `--fullscreen`으로 잰다.

## 판매 전에 바꾸거나 확인할 것

- `assets/voice/`의 한국어·영어 음성은 Windows 음성 합성으로 만든 임시 음성이다. 같은 이름의 녹음으로 바꾼다.
- 엔진음과 효과음은 코드로 만든 임시음이고, 배경 음악은 없다.
- `dev_splits`는 자동 운전 기록이다. 개발자가 직접 달린 구간 기록으로 바꾼다. `laps.csv`의 `splits` 열에 쌓인다.
- 남산타워, 63빌딩, 롯데월드타워는 현대 건축물이라 유료 게임에 모양과 이름을 써도 되는지 전문가 확인이 필요하다.
- 실제 자동차 회사의 이름, 엠블럼, 고유한 외형은 허락 없이 넣지 않는다. 차 5대는 모두 가상의 차다.
- 게임 이름 "돌비"가 다른 회사의 상표(Dolby)와 겹치지 않는지 확인한다.
