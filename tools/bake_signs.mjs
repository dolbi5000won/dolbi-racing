// 네온 밤거리의 간판, 가게 안, 전광판, 가로수 잎 그림을 만든다. 오프닝 영상의 간판 코드(opening/signs.js)를 숨은 브라우저에서 그대로 그린다.
//
//   node tools/bake_signs.mjs
//
// 세계 월드투어의 도시별 간판(tools/world_shops.js)도 함께 굽는다: world_signs.png, world_screens.png, config/world_signs.json
// 만드는 것: assets/textures/neon_signs.png, neon_rooms.png, neon_screens.png, neon_leaves.png과 그림마다 자리와 빛깔을 적은 config/neon_signs.json
// 글씨는 이 컴퓨터에 깔린 글꼴로 쓴다. 먼저 opening 폴더에서 npm install을 한 번 해야 한다.
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const OPENING = join(ROOT, 'opening');
const PLACES = { json: join(ROOT, 'config'), png: join(ROOT, 'assets/textures') };

// ---- 브라우저 안에서 도는 부분 ----

const PAGE = /* html */`<!doctype html>
<meta charset="utf-8">
<script type="importmap">{ "imports": { "three": "/node_modules/three/build/three.module.js" } }</script>
<script type="module">
import { FONTS, pack, stack, write } from '/draw.js';
import { dice } from '/kit.js';
import { EXTRAS, FRONT_KINDS, FRONT_OF, LETTERS, POSTERS, POSTER_COUNT, ROOM_KINDS, SHOPS, backing, blade, fascia, icon, inks, makeRooms, makeSigns, poster } from '/signs.js';
import { CITIES, WORLD_SHOPS } from '/world_shops.js';

const circle = (g, x, y, r) => { g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
const fade = (g, w, h, top, bottom) => {
	const wash = g.createLinearGradient(0, 0, 0, h);
	wash.addColorStop(0, top);
	wash.addColorStop(1, bottom);
	g.fillStyle = wash;
	g.fillRect(0, 0, w, h);
};
const blob = (g, x, y, rx, ry, turn = 0) => { g.beginPath(); g.ellipse(x, y, rx, ry, turn, 0, 7); g.fill(); };
/** 건물에 단 큰 전광판 그림. [위 색, 아래 색, 큰 글, 작은 글, 글자 색, 글자 테두리, 가운데 그림]. 가운데 그림은 (256, 176) 둘레에 그린다. */
const ADS = [
	['#0d1a44', '#b23a80', '밤길 랠리', '오늘 밤, 불빛 사이로', '#fff6d8', '#1a0f38', (g) => {
		g.strokeStyle = '#ffb7d8';
		g.lineWidth = 4;
		for (let i = 0; i < 4; i++) { g.beginPath(); g.moveTo(20 + i * 26, 160 + i * 14); g.lineTo(136 - i * 8, 160 + i * 14); g.stroke(); }
		g.fillStyle = '#f2efe4';
		g.beginPath();
		[[160, 206], [156, 180], [176, 168], [214, 140], [284, 139], [314, 168], [354, 174], [362, 190], [362, 206]].forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
		g.fill();
		g.fillRect(170, 130, 30, 7);
		g.fillStyle = '#14202c';
		g.beginPath();
		[[194, 167], [220, 146], [280, 145], [302, 167]].forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
		g.fill();
		for (const x of [196, 324]) { g.fillStyle = '#14181d'; circle(g, x, 206, 21); g.fillStyle = '#e2b45c'; circle(g, x, 206, 11); }
		g.fillStyle = 'rgba(255,240,180,0.55)';
		g.beginPath();
		g.moveTo(362, 182);
		g.lineTo(512, 158);
		g.lineTo(512, 222);
		g.fill();
	}],
	['#2a0d4a', '#0c0820', '달토끼떡집', '보름달만 한 시루떡', '#ffffff', '#1c0833', (g) => {
		g.fillStyle = '#ffe08a';
		circle(g, 256, 178, 62);
		g.fillStyle = '#3a1660';
		for (const x of [-11, 11]) blob(g, 256 + x, 152, 7, 23, x * 0.012);
		circle(g, 256, 190, 25);
		for (let i = 0; i < 26; i++) { g.fillStyle = '#ffe9b0'; const x = (i * 157) % 512; if (Math.abs(x - 256) > 84) circle(g, x, 120 + ((i * 71) % 110), 1.5 + (i % 3)); }
	}],
	['#8a1a0c', '#2a0603', '차돌국밥', '스물네 시간 펄펄', '#fff1c9', '#3a0602', (g) => {
		g.strokeStyle = '#ffd9b0';
		g.lineWidth = 8;
		g.lineCap = 'round';
		for (let i = -1; i < 2; i++) { g.beginPath(); g.moveTo(256 + i * 44, 168); g.bezierCurveTo(236 + i * 44, 152, 276 + i * 44, 138, 256 + i * 44, 120); g.stroke(); }
		g.fillStyle = '#f4b71a';
		g.beginPath();
		g.moveTo(152, 184);
		g.quadraticCurveTo(176, 236, 216, 236);
		g.lineTo(296, 236);
		g.quadraticCurveTo(336, 236, 360, 184);
		g.fill();
		blob(g, 256, 184, 104, 17);
		g.fillStyle = '#fff3d8';
		blob(g, 256, 184, 88, 11);
	}],
	['#04333c', '#0a6a70', '졸린고래커피', '새벽까지 내립니다', '#eafffb', '#02262c', (g) => {
		g.fillStyle = '#2f7fd0';
		blob(g, 246, 190, 112, 40);
		g.beginPath();
		g.moveTo(340, 184);
		g.quadraticCurveTo(384, 176, 392, 138);
		g.quadraticCurveTo(408, 160, 432, 150);
		g.quadraticCurveTo(420, 204, 346, 212);
		g.fill();
		g.fillStyle = '#d8f2ff';
		blob(g, 232, 208, 84, 17);
		g.strokeStyle = '#04263a';
		g.lineWidth = 4;
		g.beginPath();
		g.arc(178, 184, 9, 0.2, 2.9);
		g.stroke();
		g.fillStyle = '#9fe6ff';
		for (const [x, y] of [[214, 138], [202, 126], [226, 126], [190, 120], [238, 120]]) circle(g, x, y, 6);
	}],
	['#080a24', '#2a1260', '우주다람쥐PC방', '좌석 백이십 석', '#79f5c2', '#05061a', (g) => {
		g.fillStyle = '#ffffff';
		for (let i = 0; i < 60; i++) circle(g, (i * 197 + i * i * 13) % 512, 116 + ((i * 89 + i * i * 7) % 126), 1 + (i % 3) * 0.7);
		g.fillStyle = '#ff7ab8';
		circle(g, 256, 180, 46);
		g.strokeStyle = '#ffe45c';
		g.lineWidth = 9;
		g.beginPath();
		g.ellipse(256, 180, 88, 20, -0.35, 0, 7);
		g.stroke();
	}],
	['#0b3b2a', '#06130f', '하늘다리볼링', '스트라이크마다 식혜 한 잔', '#fff6d8', '#04150e', (g) => {
		g.fillStyle = '#c07bff';
		circle(g, 170, 194, 36);
		g.fillStyle = '#1c0a30';
		for (const [x, y] of [[158, 182], [172, 178], [166, 194]]) circle(g, x, y, 5);
		for (let i = 0; i < 4; i++) {
			g.fillStyle = '#fffaf0';
			blob(g, 262 + i * 34, 200, 12, 34);
			circle(g, 262 + i * 34, 156, 9);
			g.fillStyle = '#d8402c';
			g.fillRect(255 + i * 34, 167, 14, 5);
		}
	}],
];
const makeScreens = () => pack(1032, 912, Object.fromEntries(ADS.map(([top, bottom, title, line, ink, edge, draw], i) => ['screen' + i, [512, 296, (g, w, h) => {
	fade(g, w, h, top, bottom);
	g.save();
	draw(g);
	g.restore();
	write(g, title, w / 2, 64, w - 44, 96, FONTS.head, { color: ink, outline: 12, edge });
	write(g, line, w / 2, 266, w - 90, 34, FONTS.plain, { color: '#ffffff', outline: 6, edge });
}]])));

/** 부채꼴 은행잎이 모인 다발 네 가지. 밝기만 그리고 빛깔은 게임에서 입힌다. */
function makeLeaves() {
	const roll = dice(4242);
	const sheet = document.createElement('canvas');
	[sheet.width, sheet.height] = [1024, 256];
	const g = sheet.getContext('2d');
	for (let c = 0; c < 4; c++) {
		for (let i = 0; i < 34; i++) {
			const [a, far] = [roll() * 6.283, 92 * Math.sqrt(roll())];
			g.save();
			g.translate(c * 256 + 128 + Math.cos(a) * far, 128 + Math.sin(a) * far);
			g.rotate(roll() * 6.283);
			const r = roll.between(20, 31);
			const v = Math.floor(roll.between(150, 255));
			g.fillStyle = 'rgb(' + v + ',' + v + ',' + v + ')';
			g.beginPath();
			g.moveTo(0, r * 0.7);
			g.quadraticCurveTo(-r * 0.4, 0, -r, -r * 0.25);
			g.quadraticCurveTo(-r * 0.6, -r * 0.85, -r * 0.08, -r * 0.72);
			g.lineTo(0, -r * 0.4);
			g.lineTo(r * 0.08, -r * 0.72);
			g.quadraticCurveTo(r * 0.6, -r * 0.85, r, -r * 0.25);
			g.quadraticCurveTo(r * 0.4, 0, 0, r * 0.7);
			g.fill();
			g.restore();
		}
	}
	return sheet;
}

// ---- 세계 월드투어 ----

/** 로마자와 키릴 글자의 세로 간판은 글자를 눕혀 쓰고, 한자와 가나는 한 글자씩 쌓아 쓴다. */
function worldBlade(shop) {
	if (shop.city === undefined || ['shanghai', 'tokyo'].includes(shop.city)) return blade(shop);
	return [176, 640, (g, w, h) => {
		const [, ink, spot] = shop.colors;
		backing(g, w, h, shop);
		const lit = shop.style === 'neon' || shop.style === 'glow';
		g.strokeStyle = g.fillStyle = spot;
		if (shop.style === 'neon') {
			[g.shadowColor, g.shadowBlur, g.lineWidth] = [spot, 20, 5];
			g.strokeRect(11, 11, w - 22, h - 22);
			g.shadowBlur = 0;
		} else for (const y of [0, h - 10]) g.fillRect(0, y, w, 10);
		icon(g, shop.icon, w / 2, 78, 48, lit || shop.style === 'box' ? spot : ink);
		g.translate(w / 2, 142 + (h - 168) / 2);
		g.rotate(Math.PI / 2);
		write(g, shop.tall, 0, 0, h - 172, 128, shop.font, inks(shop, 110));
		if (shop.style === 'neon') write(g, shop.tall, 0, 0, h - 172, 128, shop.font, { hollow: true, edge: 'rgba(255,255,255,0.85)', outline: 2 });
	}];
}
const ALL = [...SHOPS, ...WORLD_SHOPS];
function makeWorldSigns() {
	const drawings = {};
	ALL.forEach((shop, i) => { drawings['fascia' + i] = fascia(shop); });
	ALL.forEach((shop, i) => { drawings['blade' + i] = worldBlade(shop); });
	for (const [id, city] of Object.entries(CITIES)) {
		drawings['ad-' + id] = [400, 600, (g, w, h) => {
			const [title, line, top, bottom, ink, mark] = city.ads[0];
			fade(g, w, h, top, bottom);
			icon(g, mark, w / 2, 190, 110, ink);
			write(g, title, w / 2, 390, w - 40, 110, city.font, { color: ink });
			write(g, line, w / 2, 500, w - 50, 44, city.font, { color: '#ffffff' });
		}];
	}
	drawings.cans = EXTRAS.cans;
	for (const [id, city] of Object.entries(CITIES)) {
		drawings['flag-' + id] = [190, 520, (g, w, h) => {
			g.fillStyle = city.flag;
			g.fillRect(0, 0, w, h);
			g.fillStyle = '#dedbd0';
			g.fillRect(0, h * 0.72, w, h * 0.28);
			icon(g, 'star', w / 2, 84, 56, '#fffdf2');
			g.fillStyle = '#14181d';
			for (let i = 0; i < 10; i++) for (let k = 0; k < 2; k++) if ((i + k) % 2) g.fillRect(i * 19, h * 0.72 + k * 19, 19, 19);
			write(g, '07', w / 2, h * 0.9, w - 40, 66, FONTS.head, { color: '#14181d' });
			g.translate(w / 2, 256);
			if (['seoul', 'shanghai', 'tokyo'].includes(id)) stack(g, { seoul: '서울', shanghai: '上海', tokyo: '東京' }[id], 0, -98, w - 50, 200, city.font, { color: '#fffdf2' });
			else {
				g.rotate(Math.PI / 2);
				write(g, city.ads[0][0], 0, 0, 220, 110, city.font, { color: '#fffdf2' });
			}
		}];
	}
	for (const [id, city] of Object.entries(CITIES)) drawings['route-' + id] = [400, 180, (g, w, h) => {
		g.fillStyle = '#050708';
		g.fillRect(0, 0, w, h);
		city.route.forEach((t, i) => write(g, t, w / 2, 34 + i * 56, w - 50, 42, city.font, { color: i ? '#ffb52e' : '#7cf07a' }));
	}];
	for (const [id, city] of Object.entries(CITIES)) drawings['stop-' + id] = [400, 90, (g, w, h) => {
		g.fillStyle = city.flag;
		g.fillRect(0, 0, w, h);
		write(g, city.stop, w / 2, h / 2, w - 40, 60, city.font);
	}];
	POSTERS.forEach((p, i) => { drawings['poster' + i] = poster(p); });
	return [pack(8192, 8192, drawings), Object.keys(drawings)];
}
const makeWorldScreens = () => pack(2080, 2128, Object.fromEntries(Object.values(CITIES).flatMap((city) => city.ads.map((ad) => [ad, city.font])).map(([[title, line, top, bottom, ink, mark], font], i) => ['screen' + i, [512, 296, (g, w, h) => {
	fade(g, w, h, top, bottom);
	g.globalAlpha = 0.22;
	for (let k = 0; k < 9; k++) { g.fillStyle = k % 2 ? '#ffffff' : ink; circle(g, (k * 137 + i * 61) % w, 110 + (k * 83) % 120, 8 + (k * 29) % 42); }
	g.globalAlpha = 1;
	icon(g, mark, w / 2, 178, 54, ink);
	write(g, title, w / 2, 64, w - 44, 104, font, { color: ink, outline: 12, edge: 'rgba(8,4,16,0.85)' });
	write(g, line, w / 2, 262, w - 70, 40, font, { color: '#ffffff', outline: 7, edge: 'rgba(8,4,16,0.85)' });
}]])));

const save = async (name, canvas, scale) => {
	const small = document.createElement('canvas');
	[small.width, small.height] = [canvas.width * scale, canvas.height * scale];
	const g = small.getContext('2d');
	g.imageSmoothingQuality = 'high';
	g.drawImage(canvas, 0, 0, small.width, small.height);
	await post(name, await new Promise((done) => small.toBlob(done, 'image/png')));
};
const post = async (name, body) => {
	const answer = await fetch('/save/' + name, { method: 'POST', body });
	if (!answer.ok) throw new Error(name + ' 저장 실패');
};
const round = (list, digits) => list.map((v) => Number(v.toFixed(digits)));
const fail = (e) => fetch('/fail', { method: 'POST', body: String(e?.stack ?? e) });
addEventListener('error', (e) => fail(e.error ?? e.message));
addEventListener('unhandledrejection', (e) => fail(e.reason));

const count = SHOPS.map((_, i) => i);
const sheets = {
	signs: [makeSigns(), 0.5, [...count.map((i) => 'fascia' + i), ...count.map((i) => 'blade' + i), 'ad', 'flag', 'cans', 'route', 'stop',
		...Array.from({ length: POSTER_COUNT }, (_, i) => 'poster' + i), ...LETTERS.map((c) => 'letter' + c)]],
	rooms: [makeRooms(), 0.75, [...ROOM_KINDS, ...FRONT_KINDS.map((k) => 'front-' + k)]],
	screens: [makeScreens(), 1, ADS.map((_, i) => 'screen' + i)],
};
const shelf = (shops) => shops.map(({ city, name, room, film, style, colors, upstairs }) => ({ ...(city && { city }), name, room, front: 'front-' + FRONT_OF[room], style, colors, film: film ?? '', upstairs }));
const entry = (sheet, name) => {
	// rect는 그림에서의 자리 [왼쪽, 위, 오른쪽, 아래] (0~1), light는 그림이 내는 빛의 평균 색(선형)이다.
	const [left, bottom, right, top] = sheet.rect(name);
	return [name, { rect: round([left, 1 - top, right, 1 - bottom], 5), light: round(sheet.mean(name), 3) }];
};
const book = { shops: shelf(SHOPS) };
for (const [id, [sheet, scale, names]] of Object.entries(sheets)) {
	await save('neon_' + id + '.png', sheet.canvas, scale);
	book[id] = Object.fromEntries(names.map((name) => entry(sheet, name)));
}
await save('neon_leaves.png', makeLeaves(), 0.5);
const lines = (table) => '{\\n' + Object.entries(table).map(([k, v]) => '\\t\\t' + JSON.stringify(k) + ': ' + JSON.stringify(v)).join(',\\n') + '\\n\\t}';
const bind = (name, book, ids) => post(name, '{\\n\\t"shops": [\\n' + book.shops.map((s) => '\\t\\t' + JSON.stringify(s)).join(',\\n') + '\\n\\t],\\n'
	+ ids.map((id) => '\\t"' + id + '": ' + lines(book[id])).join(',\\n') + '\\n}\\n');
await bind('neon_signs.json', book, Object.keys(sheets));

const [worldSigns, worldNames] = makeWorldSigns();
const worldScreens = makeWorldScreens();
await save('world_signs.png', worldSigns.canvas, 0.5);
await save('world_screens.png', worldScreens.canvas, 1);
await bind('world_signs.json', { shops: shelf(ALL), signs: Object.fromEntries(worldNames.map((name) => entry(worldSigns, name))), rooms: book.rooms,
	screens: Object.fromEntries(Array.from({ length: 27 }, (_, i) => entry(worldScreens, 'screen' + i))) }, ['signs', 'rooms', 'screens']);
await fetch('/done', { method: 'POST' });
</script>`;

// ---- 파일을 내주고 그림을 받는 서버 ----

let finish;
const finished = new Promise((done, fail) => {
	finish = { done, fail };
});
const server = createServer(async (request, response) => {
	const path = decodeURIComponent(new URL(request.url, 'http://x').pathname);
	if (request.method === 'POST') {
		const parts = [];
		for await (const part of request) parts.push(part);
		const body = Buffer.concat(parts);
		if (path === '/done') finish.done();
		else if (path === '/fail') finish.fail(new Error(body.toString()));
		else if (/^\/save\/(neon|world)_[a-z]+\.(png|json)$/.test(path)) {
			const name = path.slice(6);
			writeFileSync(join(PLACES[extname(name).slice(1)], name), body);
			console.log(`${name} (${(body.length / 1024).toFixed(0)} KB)`);
		}
		response.end('ok');
		return;
	}
	if (path === '/') {
		response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }).end(PAGE);
		return;
	}
	const file = path === '/world_shops.js' ? join(ROOT, 'tools/world_shops.js') : normalize(join(OPENING, path));
	if (!(file.startsWith(OPENING) || path === '/world_shops.js') || !existsSync(file) || extname(file) !== '.js') {
		response.writeHead(404).end();
		return;
	}
	response.writeHead(200, { 'content-type': 'text/javascript' }).end(readFileSync(file));
});
await new Promise((done) => server.listen(0, '127.0.0.1', done));

const exe = [
	process.env.CHROME_PATH,
	...['ProgramFiles', 'ProgramFiles(x86)', 'LOCALAPPDATA'].flatMap((root) => [
		join(process.env[root] ?? '', 'Google/Chrome/Application/chrome.exe'), join(process.env[root] ?? '', 'Microsoft/Edge/Application/msedge.exe')]),
	'/usr/bin/google-chrome', '/usr/bin/chromium', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
].find((path) => path && existsSync(path));
if (!exe) throw new Error('Chrome이나 Edge를 찾지 못했습니다. CHROME_PATH에 실행 파일의 자리를 넣어 주세요.');
const profile = mkdtempSync(join(tmpdir(), 'dolbi-signs-'));  // 쓰던 브라우저의 설정과 섞이지 않게 한다
const browser = spawn(exe, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run', '--no-default-browser-check',
	'--disable-extensions', '--disable-background-networking', '--disable-component-update', `http://127.0.0.1:${server.address().port}/`], { stdio: 'ignore' });
const patience = setTimeout(() => finish.fail(new Error('1분 안에 끝나지 않았습니다.')), 60000);
try {
	await finished;
} finally {
	clearTimeout(patience);
	const gone = new Promise((done) => browser.once('exit', done));
	browser.kill();
	await Promise.race([gone, new Promise((done) => setTimeout(done, 3000))]);
	server.close();
	server.closeAllConnections();
	rmSync(profile, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 });
}
