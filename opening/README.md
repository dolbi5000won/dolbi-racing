# 오프닝 주행 장면

비 갠 밤거리를 랠리카 차돌이 달리는 20초짜리 장면. 끝과 처음이 이어져 되풀이해 틀 수 있다.
위쪽은 제목을 얹도록 어둡게 비워 두었다. 게임은 여기서 뽑은 영상을 시작 화면에 튼다.

모양, 무늬, 간판은 전부 코드로 그린다. 받아 쓰는 것은 three.js 0.188.0뿐이다. 지킬 규칙은 [../claude.md](../claude.md)에 있다.

## 준비

Node 22 이상, ffmpeg, Chrome이나 Edge가 있어야 한다. 처음 한 번만 이 폴더에서 `npm install`을 한다.

## 명령 (이 폴더에서)

| 명령 | 하는 일 |
| --- | --- |
| `node render.mjs --watch` | 브라우저로 미리 보기. 화질을 낮춰 바로 보여 준다 |
| `node render.mjs --still=3.2,8.5` | 3.2초와 8.5초의 그림을 `out/`에 뽑는다 |
| `node render.mjs` | 영상 `out/opening.mp4` (1920x1080, 초당 30장) |
| `node render.mjs --size=3840x2160 --samples=48 --out=out/opening_4k.mp4` | 4K 영상 |
| `node --test` | 시험 전체 |

`--samples`는 한 장을 몇 번 나눠 그려 섞을지다. 늘리면 움직임 번짐과 젖은 길의 반사가 고와지고 그만큼 느려진다.
`--from`과 `--to`(초), `--fps`, `--crf`(작을수록 화질이 좋고 파일이 크다)도 바꿀 수 있다.

장면을 고쳤으면 다시 뽑아 게임에 넣는다. Godot은 `.ogv` 영상만 바로 틀고, 색 기준(bt601)을 정밀하게 바꾸지 않으면 빨강과 초록이 틀어진다.

```sh
ffmpeg -i out/opening.mp4 -vf scale=in_color_matrix=bt709:out_color_matrix=bt601:flags=accurate_rnd+full_chroma_int+full_chroma_inp -q:v 7 -g:v 30 ../assets/video/opening.ogv
```

게임의 네온 밤거리 코스도 여기 `signs.js`로 간판과 가게 안 그림을 만든다. 간판을 고쳤으면 저장소 맨 위 폴더에서 `node tools/bake_signs.mjs`도 다시 돌린다.

## 파일

| 파일 | 맡은 일 |
| --- | --- |
| `drive.js` | 길, 속도, 차선 바꾸기, 다른 차, 카메라. 시간만 넣으면 언제나 같은 자리가 나온다 |
| `main.js` | 장면을 모아 한 장씩 그린다 |
| `car.js`, `decals.js`, `ink.js` | 차의 모양, 차에 붙는 글씨와 무늬, 칠과 유리 |
| `plan.js`, `city.js`, `signs.js`, `draw.js` | 거리의 배치, 건물과 가게와 사람, 간판, 글씨 그리기 |
| `ground.js`, `spray.js`, `sky.js` | 젖은 길과 물에 비친 거리, 물보라, 밤하늘과 언덕 위의 탑 |
| `light.js` | 거리의 빛과 안개 |
| `film.js` | 밝기 상한, 빛 번짐, 색, 글자 자리 어둡게 하기, 노이즈 |
| `render.mjs` | 숨은 브라우저로 그림과 영상을 뽑는다 |
