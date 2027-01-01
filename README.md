# Dolbi Rally

직접 즐기려고 만드는 고전 아케이드 랠리 게임. 판매하지 않는 개인 오락용이다. 전체 계획은 [docs/plan.md](docs/plan.md).
지금은 4단계 **다듬기** 중이다. 메뉴에서 시작해 코스 7개를 잇는 챔피언십을 끝까지 달릴 수 있고,
타임어택(고스트), 연습, 드라이브가 있다. 차는 5대이며 자동·수동 변속을 고른다. 출발 전에 시간과 날씨도 고른다.

## 조작

| 동작 | 키보드 | 게임패드 |
| --- | --- | --- |
| 조향 | ← → / A D | 왼쪽 스틱 |
| 가속 | ↑ / W | RT |
| 제동·후진 | ↓ / S / Space | LT |
| 재출발 | R | Y |
| 시점 (차 뒤 → 범퍼 → 운전석) | C | X |
| 운전석에서 둘러보기 | Z / X | 오른쪽 스틱 |
| 수동 변속 올림 / 내림 | E / Q | RB / LB |
| 음악 바꾸기 (마지막은 끄기) | M | 십자 키 위 |
| 일시 정지, 메뉴 | Esc / P | Start |
| 조정 창 (에디터 빌드나 `--tuning`에서만) | Tab | Back |

드리프트: 시속 40km 이상에서 핸들을 꺾은 채 브레이크를 톡 밟거나 가속을 뗐다가 다시 밟는다.
가속을 밟을수록 각도가 커지고, 핸들을 놓으면 바로 선다.

## 길

| 코스 | 노면 | 풍경 |
| --- | --- | --- |
| 염전 해안길 | 흙 · 소금 · 아스팔트 | 염전, 어촌, 바다 |
| 단풍 고갯길 | 자갈 · 진흙 · 아스팔트 | 단풍 산, 절, 다랑논 |
| 한강 도심길 (약 13km) | 아스팔트 | 여의도 국회의사당과 63빌딩, 강변북로, 남산터널, 광화문과 이순신 동상, 동대문과 DDP, 한강 다리, 강남역, 테헤란로, 잠실 |
| 제주 숲길 | 흙 · 아스팔트 · 자갈 | 벚나무, 유채꽃밭, 돌하르방, 한라산 |
| 탄광 산길 | 자갈 · 아스팔트 | 탄광 마을, 터널 |
| 네온 밤거리 | 젖은 아스팔트 | 가게와 네온 간판, 전광판, 포장마차 거리와 야시장, 광화문·독립문·숭례문·첨성대, 남산서울타워 |
| 설원 호숫길 (약 2.6km) | 눈 · 빙판 | 눈꽃마을, 전나무 숲, 황태 덕장, 얼음낚시 텐트가 놓인 언 호수, 눈 덮인 산줄기 |
| 세계 월드투어 (약 18km) | 젖은 아스팔트 | 서울 → 상하이 → 모스크바 → 로마 → 파리 → 런던 → 뉴욕 → LA → 도쿄 → 다시 서울. 도시마다 2km이고 명소가 넷에서 여섯 곳 선다 |

## 시간과 날씨

맑은 낮, 밤, 비 오는 날, 비 오는 밤, 길마다 다르게. 고른 것은 저장된다.

- 밤에는 전조등과 가로등, 건물 창문이 켜진다.
- 한강 도심길의 밤은 네온 밤거리처럼 가게와 네온 간판이 켜지고 젖은 길에 불빛이 비친다. 비가 오지 않으면 젖어 보여도 미끄럽지 않다.
- 비가 오면 접지력이 떨어지고 제한 시간이 10% 늘어난다. 운전석에서는 와이퍼가 움직이고, 터널 안에서는 비가 그친다.
- 네온 밤거리와 세계 월드투어는 언제나 밤이다. 비 갠 밤과 비 오는 밤 가운데 고르고, 다른 길에서 고른 것은 그대로 남는다.
- 설원 호숫길은 언제나 맑다. 해 질 녘과 달밤 가운데 고른다. 빙판은 눈길보다 더 미끄럽다.
- 타임어택의 빗길 기록과 고스트는 맑은 날과 따로 남는다.

## 드라이브 모드

상대 차, 제한 시간, 출발 신호, 체크포인트 문 없이 운전석에서 달린다. 시속 80km까지만 나고, 굽은 길 앞에서 스스로 속도를 줄이며,
길 밖으로 나가려 하면 핸들을 살짝 되돌린다. 드리프트는 하지 않는다. 지나는 명소의 이름이 뜨고, 길이 끝나면
다음 길로 이어진다. 주행 기록(`laps.csv`)에는 남기지 않는다.

- `scripts/easy_drive.gd` 편한 운전의 한계값과 도움
- `scripts/car_interior.gd` 차종별 실내, 핸들, 계기판. `tools/cockpit.gd`로 다섯 차의 실내를 찍는다.
- `scripts/drive_hud.gd` 길 이름, 명소 이름, 화면 전환

## 명령 (Git Bash)

- `sh tools/godot.sh --path .` 실행, `sh tools/godot.sh --path . -e` 에디터
- `sh tools/test.sh` 시험 전체, `sh tools/test.sh drift`처럼 묶음 하나만
- `sh tools/build.sh` Windows 실행 파일. `tools/templates/`에 Godot 4.8 내보내기 템플릿의
  `windows_release_x86_64.exe`와 `windows_debug_x86_64.exe`가 있어야 한다(Git에는 넣지 않음).

## 다른 사람에게 해 보게 하기 (선택)

꼭 할 필요는 없다. 친구에게 보내 의견을 받고 싶을 때 쓴다.

1. `sh tools/build.sh` 다음 `sh tools/playtest_kit.sh` → `build/DolbiRally_시험판_버전.zip`을 참가자에게 보낸다.
   안내문은 `docs/playtest_guide.txt`.
2. 참가자는 메뉴의 "시험 의견 남기기"에서 질문 8개에 답한다. 답, 주행 기록, 오류 기록, PC 사양이
   바탕 화면의 zip 하나로 묶인다. 게임은 인터넷으로 아무것도 보내지 않는다.
3. 받은 zip을 한 폴더에 모아 `sh tools/playtest_report.sh 폴더` → 진행 불가 오류, 코스별 완주율, 많이 멈춘 곳.
4. 제한 시간은 `config/tuning.json`의 `time_margin`(개발자 구간 기록의 배수, 지금 1.25)으로 조정한다.

시험 묶음 `chaos_*`는 마구잡이 조작 뒤에도 다시 달릴 수 있는지, `novice_*`는 서툰 운전자의 완주 여부,
`robust`는 깨진 저장 파일과 창 전환, `sky`는 밤과 비, `neon`과 `night`는 네온 밤거리와 한강 도심길의 밤, `snow`는 설원 호숫길의 호수·숲 그림자·전조등·바퀴 자국, `world`는 월드투어의 도시·간판·명소, `film`은 색보정과 번짐과 반사, `gate`는 숭례문의 크기와 자리, `drive_*`와 `rain_*`는 맑은 날과 빗길의 드라이브,
`easy_*`와 `easyrain_*`는 서툰 사람의 드라이브를 본다.

## 구조

- `config/tuning.json` 차량·드리프트·노면 수치. `cars`에 차마다 이름, 모양, 색과 공통 값에서 달라지는 수치만 적는다.
   조정 창의 "저장"은 에디터 빌드로 실행하면 이 파일에,
  배포판에서는 `%APPDATA%/Godot/app_userdata/Dolbi Rally/tuning.json`에 쓴다.
  사용자 폴더에 저장본이 있으면 그 값이 우선한다.
- `config/courses/` 중심선 데이터(직선과 원호). 새 길은 여기에 파일을 넣고 `session.gd`의 `COURSES`에 적는다.
- `scripts/main.gd` 메뉴와 경기를 오가며 장면을 조립한다. `session.gd`가 한 번의 도전(방식, 코스, 차, 결과)을 담는다.
- `scripts/opening.gd` 켤 때 한 번 뜨는 시작 화면. 아무 키나 누르면 메뉴로 넘어간다. 영상 `assets/video/opening.ogv`는 `opening/`에서 뽑았다.
- `scripts/menu.gd`, `scripts/garage.gd` 모든 메뉴 화면과 그 배경
- `scripts/ghost.gd`, `scripts/save_data.gd` 고스트(0.1초 간격)와 저장. 사용자 폴더의 `save.json`, `ghost_코스.json`
- `scripts/vehicle.gd` 주행 모델. 입력값만 받고 화면과 소리를 모른다.
- `scripts/race.gd` 출발 신호, 제한 시간, 체크포인트, 완주. 제한 시간은 코스 파일의 `dev_splits` × `time_margin`.
  4초 동안 나아가지 못하면 길 가운데로 되돌린다.
- `scripts/rivals.gd` 상대 차량 14대
- `scripts/world_builder.gd` 중심선에서 노면과 벽 생성
- `scripts/course_scenery.gd` 갓길·가드레일·표지판 등 공통 풍경. `coast_scenery.gd`가 해안길, `city_scenery.gd`가
  한강 도심길(밤에는 `city_night.gd`), `mountain_scenery.gd`가 단풍 고갯길·제주 숲길·탄광 산길을, `neon_scenery.gd`가 네온 밤거리를, `snow_scenery.gd`가 설원 호숫길을, `world_scenery.gd`가 세계 월드투어를 맡는다. 랜드마크 자리는 맵을 열 때마다 바뀌고 R 재도전 때는 그대로다.
- `scripts/daylight.gd` 코스별 하늘과 햇빛, 밤과 비. 세상을 만들기 전에 `Daylight.choose`로 고른다.
- 네온 밤거리와 한강 도심길의 밤은 등불을 따로 세우지 않고, 벽과 바닥이 받는 빛을 세상을 만들 때 미리 셈해 정점에 적는다.
  `scripts/street_kit.gd`가 건물과 가게, 가로등을 짓고, `scripts/street_batch.gd`가 그 덩어리를, `scripts/street_art.gd`가 재질과 색 처리를 맡는다. 젖은 길에 비친 모습은 `scripts/street_mirror.gd`가 거리를 거꾸로 한 번 더 그려 만든다.
  간판과 가게 안 그림은 `node tools/bake_signs.mjs`가 `opening/`의 코드로 그려 `assets/textures/neon_*.png`와 `config/neon_signs.json`에 담는다.
  월드투어의 간판은 `tools/world_shops.js`에 도시마다 적은 가게로 같은 도구가 `world_*.png`와 `config/world_signs.json`을 만든다.
- `scripts/world_scenery.gd` 도시마다 다른 외벽·지붕·가로등·가로수·길 위의 불빛(`CITIES`)과 명소 자리. `scripts/world_landmarks.gd`가 세계 명소의 모양을 맡는다.
- `scripts/film_look.gd` 하늘마다 다른 색보정(LUT)과 빛 번짐. `scripts/motion_blur.gd` 깊이를 보고 길가를 번지게 하는 움직임 번짐. 내 차와 가까운 상대 차는 또렷하게 둔다.
- `scripts/surround.gd` 차 둘레 네 쪽을 한 장면에 하나씩 작게 찍어 차체와 빗길에 비춘다. 움직임 번짐과 이것은 그래픽 "보통"과 4K 60Hz 화면에서 꺼진다.
- `scripts/weather.gd` 빗줄기, 빗소리, 전조등. `scripts/windshield.gd` 와이퍼와 앞유리의 빗방울
- `scripts/music.gd` 배경 음악. 곡은 `tools/make_music.js`가 가락부터 소리까지 만든다(Node와 ffmpeg 필요).
- `scripts/korea_props.gd`, `scripts/korea_landmarks.gd` 기와집·정자·어선, 숭례문·첨성대·남산타워 등의 모양
- `scripts/seoul_landmarks.gd` 국회의사당·이순신 동상·동대문·DDP·강남역 등 한강 도심길에만 서는 것의 모양
- `scripts/car_model.gd` 차 다섯 대의 모양과 도장. 38m보다 멀면 간단한 모양으로 바뀐다.
- `scripts/flora.gd` 나무·풀·관중 모양. 가까우면 입체, 멀면 간단한 입체, 산비탈은 그림 한 장이다.
- `scripts/snow_art.gd` 설원의 재질: 눈밭과 눈더미(투과광), 눌린 바퀴 자국, 빙판과 고무 자국, 차 밑 그늘, 전조등 빛줄기, 노을 하늘.
  `scripts/forest_shade.gd`가 숲 그림자를, `scripts/lake_mirror.gd`가 호수에 비친 풍경을 찍는다. 무늬와 하늘은 `tools/bake_snow.gd`가 만든다.
- `scripts/surface_art.gd` 노면·땅·물 재질. 무늬는 `assets/textures/`에 있고 `tools/bake_textures.gd`가 만든다. 외부 에셋을 쓰지 않는다.
- `tools/showroom.gd` 다섯 차를 앞·뒤·옆에서 찍는다. `tools/profile.gd`는 요소를 하나씩 끄며 프레임 시간을 잰다.
- `scripts/dev/autopilot.gd` 시험용 자동 운전
- `opening/` 랠리카가 밤거리를 달리는 20초짜리 오프닝 영상. 게임과 따로 three.js로 그린다. 쓰는 법은 [opening/README.md](opening/README.md)
- 주행 기록은 같은 사용자 폴더의 `laps.csv`에 쌓인다. 칸 뜻은 `scripts/run_log.gd`, 묶는 일은 `scripts/playtest.gd`

## 화면 확인용 인자

`build/DolbiRally.exe -- --autopilot --map=coal --seed=8 --fps=60 --fullscreen --shot=C:/tmp/a.png --at=6,45`
메뉴를 건너뛰고 자동으로 달리며 화면과 프레임 시간을 남긴다. 자동 운전 중에는 기록을 저장하지 않는다.

- `--map=coast|autumn|hangang|jeju|coal|neon|snow|world|loop|ground`, `--car=chadol|heukbeom|nalchi|sodam|maru`, `--manual`
- `--sky=day|night|rain|rain_night` 시간과 날씨
- `--drive` 드라이브 모드, `--view=chase|bumper|cockpit` 시점
- `--solo` 타임어택, `--place=숫자` 출발 순위, `--seed=숫자` 랜드마크 배치 고정
- `--tour=폴더` 랜드마크마다 한 장씩 찍기

4K 창 모드는 화면 합성 때문에 가끔 끊긴다. 성능은 `--fullscreen`으로 잰다.

## 더 다듬을 것

- `assets/voice/`의 한국어·영어 음성은 Windows 음성 합성으로 만들었다. 같은 이름의 녹음으로 바꿀 수 있다.
- 엔진음, 효과음, 배경 음악은 모두 코드로 만들었다. 음악은 귀로 다듬지 않았으므로 어색한 곡은 `tools/make_music.js`에서 고친다.
- `dev_splits`는 자동 운전 기록이다. 직접 달린 구간 기록으로 바꾸면 제한 시간이 더 잘 맞는다. `laps.csv`의 `splits` 열에 쌓인다.
- 저장소가 공개되어 있으므로 실제 자동차 회사의 이름, 엠블럼, 고유한 외형은 넣지 않는다. 차 5대는 모두 가상의 차다.
