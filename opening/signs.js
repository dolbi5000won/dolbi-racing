// 간판, 가게 안, 현수막 그림. 모두 캔버스에 코드로 그린다. 상호는 전부 지어낸 이름이다.
import { FONTS, pack, stack, write } from './draw.js';
import { dice } from './kit.js';

// 색 묶음 [바탕, 글자, 곁들임]
const RED = ['#b81f17', '#fff4dc', '#ffd23e'];
const CORAL = ['#e4572a', '#fff3df', '#4a1206'];
const YELLOW = ['#f4b71a', '#40180a', '#c3261b'];
const BROWN = ['#4a2412', '#ffdca0', '#ff9c3a'];
const GREEN = ['#0d6b41', '#f3ffe9', '#ffe04a'];
const TEAL = ['#0a6a70', '#e9fffb', '#ffc94f'];
const BLUE = ['#123f9c', '#ffffff', '#ffd83a'];
const NAVY = ['#0d2547', '#a9e2ff', '#ff7058'];
const PINK = ['#b51f66', '#fff0f7', '#ffe14a'];
const PURPLE = ['#43207a', '#f4e8ff', '#66eedd'];
const WHITE = ['#f4f1e8', '#1b1a19', '#cf2f25'];
const CLEAN = ['#eef5f4', '#0b5a86', '#e8641b'];
const NIGHT = ['#08080d', '#ff4a93', '#54efe6'];
const EMBER = ['#0c0806', '#ffb040', '#ff4b34'];
const MINT = ['#060c0b', '#79f5c2', '#ffe45c'];

/**
 * 가게 하나: [상호, 세로 간판, 작은 글씨, 무늬, 안쪽 모습, 간판 꼴, 색, 글꼴, 위층이면 창에 붙이는 글]
 * 간판 꼴은 board(색판), glow(빛나는 글자), neon(네온), box(흰 상자).
 */
export const SHOPS = [
	['졸린고래커피', '졸린고래', '새벽까지 내립니다', 'cup', 'cafe', 'glow', BROWN, 'round'],
	['달토끼떡집', '달토끼떡집', '당일 찧은 떡', 'moon', 'bakery', 'board', PINK, 'old'],
	['차돌국밥', '차돌국밥', '24시간', 'bowl', 'eat', 'board', RED, 'head'],
	['번쩍도깨비철물', '도깨비철물', '공구 · 전기 · 열쇠', 'bolt', 'tools', 'board', YELLOW, 'bold'],
	['초승달세탁', '초승달세탁', '운동화 이불 수선', 'moon', 'laundry', 'box', CLEAN, 'plain'],
	['새벽두시포차', '새벽두시', '안주 한 접시', 'star', 'bar', 'neon', EMBER, 'magic'],
	['토끼굴분식', '토끼굴분식', '떡볶이 튀김 순대', 'bowl', 'eat', 'board', CORAL, 'round'],
	['솔잎향약국', '솔잎향약국', '밤늦게 엽니다', 'cross', 'clinic', 'box', ['#f3f8f2', '#0b7a3c', '#0b7a3c'], 'head'],
	['흑범갈비', '흑범갈비', '숯불 돼지갈비', 'flame', 'eat', 'glow', EMBER, 'brush'],
	['한밤중도넛', '한밤중도넛', '갓 튀긴 고리', 'ring', 'bakery', 'board', ['#e85b8c', '#fff6ea', '#fff0a8'], 'round'],
	['달팽이책방', '달팽이책방', '헌책 새책', 'book', 'books', 'glow', GREEN, 'serif'],
	['바람재커피', '바람재커피', '산에서 볶은 콩', 'cup', 'cafe', 'box', ['#efe6d2', '#3a2416', '#1f8f8a'], 'expo'],
	['솔섬수산', '솔섬수산', '활어 · 조개 · 대게', 'fish', 'eat', 'board', BLUE, 'head'],
	['여우비우산', '여우비우산', '고쳐 드립니다', 'umbrella', 'goods', 'board', TEAL, 'round'],
	['일곱별만두', '일곱별만두', '찐만두 군만두', 'star', 'eat', 'board', RED, 'old'],
	['노을한송이꽃집', '노을꽃집', '꽃다발 · 화분', 'flower', 'flowers', 'glow', ['#2a1420', '#ffb0a0', '#ffe08a'], 'pen'],
	['호랑이낮잠칼국수', '낮잠칼국수', '손으로 민 면', 'bowl', 'eat', 'box', WHITE, 'brush'],
	['구름닭통닭', '구름닭통닭', '바삭한 옛날 통닭', 'flame', 'bar', 'board', YELLOW, 'head'],
	['북극성전파사', '북극성전파', '라디오 · 전축 수리', 'star', 'tools', 'neon', NIGHT, 'expo'],
	['기린목문구', '기린목문구', '학용품 · 사무용품', 'pencil', 'goods', 'board', ['#f08a1d', '#fff8e6', '#16457c'], 'round'],
	['검은골막창', '검은골막창', '연탄구이', 'flame', 'bar', 'neon', ['#0a0707', '#ff5a36', '#ffd34d'], 'brush'],
	['펭귄얼음냉면', '펭귄냉면', '사계절 냉면', 'drop', 'eat', 'board', NAVY, 'bold'],
	['모퉁이잉어빵', '잉어빵', '세 마리 이천원', 'fish', 'bakery', 'board', CORAL, 'magic'],
	['밤송이편의점', '밤송이', '늘 열려 있음', 'leaf', 'goods', 'box', ['#f4f6f2', '#1d6b3a', '#e8641b'], 'bold'],
	['반달눈안경', '반달눈안경', '시력 검사', 'glasses', 'clinic', 'box', CLEAN, 'head'],
	['세모네모공방', '세모네모', '나무 · 가죽', 'square', 'tools', 'glow', BROWN, 'expo'],
	// 위층 가게
	['우주다람쥐PC방', '다람쥐PC방', '좌석 백이십 석', 'planet', 'arcade', 'neon', MINT, 'bold', '피씨방'],
	['은하수고래노래방', '고래노래방', '마이크 새로 닦음', 'note', 'arcade', 'neon', NIGHT, 'round', '노래방'],
	['고슴도치당구장', '당구장', '대대 열두 대', 'ball', 'arcade', 'board', GREEN, 'bold', '당구장'],
	['두루미걸음한의원', '두루미한의원', '침 · 뜸 · 추나', 'leaf', 'clinic', 'box', ['#f2f0e4', '#5a2d10', '#7a1f1a'], 'brush', '한의원'],
	['산들바람치과', '산들바람치과', '야간 진료', 'tooth', 'clinic', 'box', CLEAN, 'round', '치과'],
	['셈하는여우수학', '여우수학', '초등 · 중등 · 고등', 'pencil', 'study', 'board', BLUE, 'plain', '수학'],
	['왼발거북태권도', '거북태권도', '품새 · 겨루기', 'star', 'study', 'board', ['#f4f1e8', '#123f9c', '#cf2f25'], 'bold', '태권도'],
	['꾀꼬리건반피아노', '피아노', '취미반 모집', 'note', 'study', 'board', PURPLE, 'round', '피아노'],
	['밤샘부엉이독서실', '부엉이독서실', '새벽 두 시까지', 'book', 'study', 'glow', NAVY, 'plain', '독서실'],
	['고래등찜질방', '고래등찜질방', '황토방 · 소금방', 'flame', 'stay', 'neon', EMBER, 'head', '찜질방'],
	['파란대문여관', '파란대문', '빈방 있음', 'house', 'stay', 'neon', ['#070a14', '#5fa8ff', '#ff5d8f'], 'old', '여관'],
	['너구리만화방', '너구리만화', '라면 됩니다', 'paw', 'books', 'board', ['#e8a01a', '#2b1206', '#0a6a70'], 'magic', '만화'],
	['느린거북사진관', '느린거북사진', '증명 · 가족 사진', 'camera', 'photo', 'glow', ['#141a20', '#f6f0df', '#ff9c3a'], 'serif', '사진'],
	['수달네머리방', '수달머리방', '커트 · 파마 · 염색', 'scissors', 'salon', 'board', PINK, 'round', '머리방'],
	['까치둥지부동산', '까치부동산', '전세 · 월세 · 상가', 'house', 'study', 'board', YELLOW, 'plain', '부동산'],
	['하늘다리볼링', '볼링', '스무 레인', 'ball', 'arcade', 'neon', ['#0a0612', '#c07bff', '#ffe45c'], 'bold', '볼링'],
	['딱따구리합주실', '합주실', '드럼 · 기타', 'note', 'arcade', 'neon', MINT, 'expo', '합주실'],
	['오솔길바둑', '바둑', '초보 환영', 'ball', 'study', 'box', WHITE, 'brush', '바둑'],
].map(([name, tall, sub, icon, room, style, colors, font, film]) => ({ name, tall, sub, icon, room, style, colors, font: FONTS[font], film, upstairs: Boolean(film) }));

// ---- 무늬 ----

const circle = (g, x, y, r) => {
	g.beginPath();
	g.arc(x, y, r, 0, 7);
	g.fill();
};
const shape = (g, x, y, r, points) => {
	g.beginPath();
	points.forEach(([a, b], i) => (i ? g.lineTo(x + a * r, y + b * r) : g.moveTo(x + a * r, y + b * r)));
	g.closePath();
	g.fill();
};
const cut = (g, draw) => {
	g.save();
	g.globalCompositeOperation = 'destination-out';
	draw();
	g.restore();
};
const line = (g, width, points, x, y, r) => {
	g.lineWidth = width * r;
	g.lineCap = g.lineJoin = 'round';
	g.beginPath();
	points.forEach(([a, b], i) => (i ? g.lineTo(x + a * r, y + b * r) : g.moveTo(x + a * r, y + b * r)));
	g.stroke();
};
const ICONS = {
	moon: (g, x, y, r) => { circle(g, x, y, r * 0.9); cut(g, () => circle(g, x + r * 0.42, y - r * 0.2, r * 0.78)); },
	star: (g, x, y, r) => shape(g, x, y, r, Array.from({ length: 10 }, (_, i) => [Math.sin((i * Math.PI) / 5) * (i % 2 ? 0.42 : 1), -Math.cos((i * Math.PI) / 5) * (i % 2 ? 0.42 : 1)])),
	cup: (g, x, y, r) => { shape(g, x, y, r, [[-0.7, -0.35], [0.5, -0.35], [0.38, 0.75], [-0.58, 0.75]]); line(g, 0.16, [[0.5, -0.15], [0.9, -0.1], [0.85, 0.35], [0.42, 0.4]], x, y, r); line(g, 0.12, [[-0.35, -0.6], [-0.2, -0.95]], x, y, r); line(g, 0.12, [[0.08, -0.6], [0.22, -0.95]], x, y, r); },
	bowl: (g, x, y, r) => { g.beginPath(); g.arc(x, y, r * 0.88, 0, Math.PI); g.fill(); for (const k of [-0.4, 0, 0.4]) line(g, 0.12, [[k, -0.25], [k + 0.12, -0.5], [k, -0.8]], x, y, r); },
	fish: (g, x, y, r) => { g.beginPath(); g.ellipse(x - r * 0.12, y, r * 0.72, r * 0.42, 0, 0, 7); g.fill(); shape(g, x, y, r, [[0.4, 0], [1, -0.48], [0.88, 0], [1, 0.48]]); cut(g, () => circle(g, x - r * 0.48, y - r * 0.1, r * 0.09)); },
	flame: (g, x, y, r) => { g.beginPath(); g.moveTo(x, y - r); g.bezierCurveTo(x + r * 1.1, y - r * 0.1, x + r * 0.8, y + r, x, y + r * 0.95); g.bezierCurveTo(x - r * 0.9, y + r, x - r * 0.8, y, x - r * 0.3, y - r * 0.35); g.quadraticCurveTo(x - r * 0.1, y - r * 0.5, x, y - r); g.fill(); cut(g, () => { g.beginPath(); g.ellipse(x, y + r * 0.55, r * 0.26, r * 0.36, 0, 0, 7); g.fill(); }); },
	bolt: (g, x, y, r) => shape(g, x, y, r, [[0.2, -1], [-0.6, 0.12], [-0.05, 0.12], [-0.25, 1], [0.6, -0.22], [0.05, -0.22]]),
	cross: (g, x, y, r) => shape(g, x, y, r, [[-0.3, -0.85], [0.3, -0.85], [0.3, -0.3], [0.85, -0.3], [0.85, 0.3], [0.3, 0.3], [0.3, 0.85], [-0.3, 0.85], [-0.3, 0.3], [-0.85, 0.3], [-0.85, -0.3], [-0.3, -0.3]]),
	ring: (g, x, y, r) => { circle(g, x, y, r * 0.9); cut(g, () => circle(g, x, y, r * 0.32)); },
	book: (g, x, y, r) => { shape(g, x, y, r, [[-0.95, -0.55], [-0.08, -0.35], [-0.08, 0.75], [-0.95, 0.5]]); shape(g, x, y, r, [[0.95, -0.55], [0.08, -0.35], [0.08, 0.75], [0.95, 0.5]]); },
	umbrella: (g, x, y, r) => { g.beginPath(); g.arc(x, y, r * 0.92, Math.PI, 0); g.fill(); line(g, 0.13, [[0, -0.1], [0, 0.75], [0.2, 0.92], [0.4, 0.72]], x, y, r); },
	flower: (g, x, y, r) => { for (let i = 0; i < 6; i++) circle(g, x + Math.cos(i * 1.047) * r * 0.56, y + Math.sin(i * 1.047) * r * 0.56, r * 0.34); cut(g, () => circle(g, x, y, r * 0.22)); },
	leaf: (g, x, y, r) => { g.beginPath(); g.moveTo(x - r * 0.8, y + r * 0.8); g.quadraticCurveTo(x - r, y - r * 0.9, x + r * 0.9, y - r * 0.9); g.quadraticCurveTo(x + r * 0.9, y + r * 0.8, x - r * 0.8, y + r * 0.8); g.fill(); },
	drop: (g, x, y, r) => { g.beginPath(); g.moveTo(x, y - r); g.bezierCurveTo(x + r, y + r * 0.2, x + r * 0.6, y + r, x, y + r * 0.95); g.bezierCurveTo(x - r * 0.6, y + r, x - r, y + r * 0.2, x, y - r); g.fill(); },
	pencil: (g, x, y, r) => shape(g, x, y, r, [[-0.9, 0.9], [-0.72, 0.3], [0.5, -0.9], [0.9, -0.5], [-0.3, 0.72]]),
	glasses: (g, x, y, r) => { for (const k of [-0.5, 0.5]) { g.lineWidth = r * 0.16; g.beginPath(); g.arc(x + k * r, y, r * 0.38, 0, 7); g.stroke(); } line(g, 0.14, [[-0.12, -0.05], [0.12, -0.05]], x, y, r); },
	square: (g, x, y, r) => { shape(g, x, y, r, [[-0.95, 0.7], [-0.35, -0.6], [0.2, 0.7]]); g.fillRect(x + r * 0.28, y - r * 0.1, r * 0.72, r * 0.8); },
	planet: (g, x, y, r) => { circle(g, x, y, r * 0.58); g.lineWidth = r * 0.15; g.beginPath(); g.ellipse(x, y, r, r * 0.3, -0.35, 0, 7); g.stroke(); },
	note: (g, x, y, r) => { circle(g, x - r * 0.42, y + r * 0.58, r * 0.32); circle(g, x + r * 0.5, y + r * 0.4, r * 0.32); line(g, 0.16, [[-0.18, 0.58], [-0.18, -0.6], [0.74, -0.8], [0.74, 0.4]], x, y, r); },
	ball: (g, x, y, r) => { circle(g, x, y, r * 0.86); cut(g, () => circle(g, x + r * 0.22, y - r * 0.26, r * 0.3)); },
	tooth: (g, x, y, r) => { g.beginPath(); g.moveTo(x - r * 0.7, y - r * 0.55); g.quadraticCurveTo(x, y - r * 1.05, x + r * 0.7, y - r * 0.55); g.quadraticCurveTo(x + r * 0.85, y + r * 0.2, x + r * 0.4, y + r * 0.9); g.lineTo(x + r * 0.1, y + r * 0.2); g.lineTo(x - r * 0.1, y + r * 0.2); g.lineTo(x - r * 0.4, y + r * 0.9); g.quadraticCurveTo(x - r * 0.85, y + r * 0.2, x - r * 0.7, y - r * 0.55); g.fill(); },
	house: (g, x, y, r) => { shape(g, x, y, r, [[0, -0.95], [1, -0.05], [0.7, -0.05], [0.7, 0.85], [-0.7, 0.85], [-0.7, -0.05], [-1, -0.05]]); cut(g, () => g.fillRect(x - r * 0.2, y + r * 0.25, r * 0.4, r * 0.6)); },
	paw: (g, x, y, r) => { circle(g, x, y + r * 0.32, r * 0.46); for (const [a, b] of [[-0.68, -0.12], [-0.26, -0.58], [0.26, -0.58], [0.68, -0.12]]) circle(g, x + a * r, y + b * r, r * 0.23); },
	camera: (g, x, y, r) => { g.fillRect(x - r * 0.95, y - r * 0.45, r * 1.9, r * 1.2); g.fillRect(x - r * 0.35, y - r * 0.78, r * 0.7, r * 0.4); cut(g, () => circle(g, x, y + r * 0.14, r * 0.38)); },
	scissors: (g, x, y, r) => { line(g, 0.17, [[-0.75, -0.8], [0.45, 0.5]], x, y, r); line(g, 0.17, [[0.75, -0.8], [-0.45, 0.5]], x, y, r); g.lineWidth = r * 0.15; for (const k of [-0.52, 0.52]) { g.beginPath(); g.arc(x + k * r, y + r * 0.68, r * 0.24, 0, 7); g.stroke(); } },
};

/** 무늬를 따로 그려 얹는다. 파낸 자리로 바탕이 비친다. */
export function icon(g, name, x, y, r, color) {
	const side = Math.ceil(r * 2.4);
	const c = document.createElement('canvas');
	c.width = c.height = side;
	const k = c.getContext('2d');
	k.fillStyle = k.strokeStyle = color;
	ICONS[name](k, side / 2, side / 2, r);
	g.drawImage(c, x - side / 2, y - side / 2);
}

// ---- 간판 ----

export function backing(g, w, h, shop) {
	const [bg] = shop.colors;
	g.fillStyle = bg;
	g.fillRect(0, 0, w, h);
	if (shop.style === 'board' || shop.style === 'box') {
		// 안쪽 등에서 멀수록 살짝 어둡다.
		const dim = g.createLinearGradient(0, 0, w > h ? 0 : w, w > h ? h : 0);
		dim.addColorStop(0, 'rgba(0,0,0,0.26)');
		dim.addColorStop(0.35, 'rgba(255,255,255,0.10)');
		dim.addColorStop(0.65, 'rgba(255,255,255,0.10)');
		dim.addColorStop(1, 'rgba(0,0,0,0.30)');
		g.fillStyle = dim;
		g.fillRect(0, 0, w, h);
	} else {
		g.fillStyle = 'rgba(255,255,255,0.035)';
		for (let i = 0; i < Math.max(w, h); i += 22) {
			if (w > h) g.fillRect(0, i, w, 2);
			else g.fillRect(i, 0, 2, h);
		}
	}
}

export const inks = ({ style, colors: [, ink, spot] }, big) => ({
	board: { color: ink },
	box: { color: ink },
	glow: { color: ink, glow: ink, blur: big * 0.22 },
	neon: { hollow: true, edge: ink, outline: Math.max(4, big * 0.055), glow: ink, blur: big * 0.26 },
}[style] ?? { color: spot });

export function fascia(shop) {
	return [1000, 176, (g, w, h) => {
		const [, ink, spot] = shop.colors;
		backing(g, w, h, shop);
		const lit = shop.style === 'neon' || shop.style === 'glow';
		if (shop.style === 'board') {
			g.fillStyle = spot;
			g.fillRect(0, h - 17, w, 9);
		} else if (shop.style === 'box') {
			g.fillStyle = spot;
			g.fillRect(0, 0, w, 13);
			g.fillRect(0, h - 13, w, 13);
		} else if (shop.style === 'neon') {
			g.strokeStyle = spot;
			g.shadowColor = spot;
			g.shadowBlur = 22;
			g.lineWidth = 5;
			g.strokeRect(-20, 13, w + 40, h - 26);
			g.shadowBlur = 0;
		}
		const wide = shop.name.length * 104;
		const sub = 176;
		const total = Math.min(120 + wide + sub, w - 60);
		const left = (w - total) / 2;
		icon(g, shop.icon, left + 58, h / 2, 48, lit ? spot : shop.style === 'box' ? spot : ink);
		const room = total - 120 - sub;
		write(g, shop.name, left + 124 + room / 2, h / 2 - 2, room, 122, shop.font, inks(shop, 122));
		if (shop.style === 'neon') write(g, shop.name, left + 124 + room / 2, h / 2 - 2, room, 122, shop.font, { hollow: true, edge: 'rgba(255,255,255,0.85)', outline: 2 });
		write(g, shop.sub, left + total - sub / 2 + 10, h * 0.66, sub - 12, 34, FONTS.small, { color: lit ? spot : ink });
	}];
}

export function blade(shop) {
	return [176, 640, (g, w, h) => {
		const [, ink, spot] = shop.colors;
		backing(g, w, h, shop);
		const lit = shop.style === 'neon' || shop.style === 'glow';
		if (shop.style === 'neon') {
			g.strokeStyle = spot;
			g.shadowColor = spot;
			g.shadowBlur = 20;
			g.lineWidth = 5;
			g.strokeRect(11, 11, w - 22, h - 22);
			g.shadowBlur = 0;
		} else {
			g.fillStyle = spot;
			g.fillRect(0, 0, w, 10);
			g.fillRect(0, h - 10, w, 10);
		}
		icon(g, shop.icon, w / 2, 78, 48, lit || shop.style === 'box' ? spot : ink);
		stack(g, shop.tall, w / 2, 138, w - 30, h - 164, shop.font, inks(shop, 100));
		if (shop.style === 'neon') stack(g, shop.tall, w / 2, 138, w - 30, h - 164, shop.font, { hollow: true, edge: 'rgba(255,255,255,0.85)', outline: 2 });
	}];
}

// ---- 가게 안 ----

const box = (g, color, x, y, w, h) => {
	g.fillStyle = color;
	g.fillRect(x, y, w, h);
};
const shade = (g, w, h, top, bottom) => {
	const light = g.createLinearGradient(0, 0, 0, h);
	light.addColorStop(0, top);
	light.addColorStop(1, bottom);
	g.fillStyle = light;
	g.fillRect(0, 0, w, h);
};
const person = (g, x, foot, tall, coat, pants = '#20242c', skin = '#c99a78') => {
	const u = tall / 8;
	g.fillStyle = pants;
	g.fillRect(x - u * 0.72, foot - u * 4, u * 0.62, u * 4);
	g.fillRect(x + u * 0.1, foot - u * 4, u * 0.62, u * 4);
	g.fillStyle = coat;
	g.beginPath();
	g.roundRect(x - u * 1.12, foot - u * 6.6, u * 2.24, u * 3.1, u * 0.5);
	g.fill();
	g.fillStyle = skin;
	circle(g, x, foot - u * 7.25, u * 0.56);
	g.fillStyle = '#17120f';
	g.beginPath();
	g.arc(x, foot - u * 7.4, u * 0.62, Math.PI, 0);
	g.fill();
};
const shelves = (g, roll, x, y, w, h, rows, colors, frame = '#6b6257', back = '#c9c3b6') => {
	box(g, back, x, y, w, h);
	const step = h / rows;
	for (let r = 0; r < rows; r++) {
		let at = x + 4;
		while (at < x + w - 10) {
			const wide = roll.between(7, 20);
			const tall = roll.between(0.45, 0.8) * step;
			box(g, roll.pick(colors), at, y + (r + 1) * step - 5 - tall, wide, tall);
			at += wide + roll.between(1, 5);
		}
		box(g, frame, x, y + (r + 1) * step - 5, w, 5);
	}
	box(g, frame, x - 3, y, 5, h);
	box(g, frame, x + w - 3, y, 5, h);
};
const lamp = (g, x, y, r, color = '255,214,140') => {
	const glow = g.createRadialGradient(x, y, 1, x, y, r * 4);
	glow.addColorStop(0, `rgba(${color},0.95)`);
	glow.addColorStop(0.25, `rgba(${color},0.4)`);
	glow.addColorStop(1, `rgba(${color},0)`);
	g.fillStyle = glow;
	g.fillRect(x - r * 4, y - r * 4, r * 8, r * 8);
	g.fillStyle = '#fff8e4';
	circle(g, x, y, r);
};
const COATS = ['#8a2f2a', '#2f4d6e', '#d8d2c4', '#3c5a44', '#b98a3a', '#4b4650', '#6d8796', '#20242c'];
const CANDY = ['#d8402c', '#f2b52a', '#2d7dc2', '#3fa35a', '#e8e2d2', '#8a4bb0', '#e87a2a', '#f3f0ea', '#c23a72'];

const ROOMS = {
	cafe: (g, w, h, roll) => {
		shade(g, w, h, '#7a5536', '#4a2f1d');
		for (let i = 0; i < 6; i++) box(g, 'rgba(0,0,0,0.12)', i * 120, 0, 3, h);
		for (const x of [190, 330]) {
			box(g, '#15130f', x, 40, 124, 78);
			for (let i = 0; i < 6; i++) box(g, i ? '#cfc6b0' : '#ffc45a', x + 10, 50 + i * 11, roll.between(50, 100), 4);
		}
		shelves(g, roll, 480, 60, 170, 120, 3, ['#efe8d8', '#c58a4a', '#2f4d3a', '#e8c890'], '#3a2415', '#5d3f28');
		person(g, 260, 330, 200, '#1f8f8a');
		box(g, '#2b1a10', 150, 210, 420, 130);
		box(g, '#c9a26a', 144, 200, 432, 14);
		box(g, '#b9bec2', 420, 156, 90, 46);
		box(g, '#2a2d30', 430, 176, 70, 20);
		person(g, 90, 338, 214, roll.pick(COATS));
		for (const x of [100, 230, 360, 490, 610]) lamp(g, x, 34, 9);
	},
	bakery: (g, w, h, roll) => {
		shade(g, w, h, '#f0d9a8', '#b98d58');
		shelves(g, roll, 40, 60, 260, 200, 4, ['#d99a4e', '#b8702c', '#e9bf7a', '#f2dcae', '#8f4f22'], '#7a5230', '#e8cf9c');
		shelves(g, roll, 390, 60, 250, 200, 4, ['#e8a0a8', '#d99a4e', '#f4ead2', '#a8c08a', '#b8702c'], '#7a5230', '#e8cf9c');
		person(g, 345, 300, 200, '#f4f0e6');
		box(g, '#f6efe0', 170, 234, 340, 106);
		box(g, 'rgba(255,240,200,0.9)', 180, 244, 320, 40);
		for (let i = 0; i < 14; i++) { g.fillStyle = roll.pick(['#c67a30', '#e2a85c', '#f0d29a', '#9a5524']); circle(g, 196 + i * 22, 270, 9); }
		for (const x of [120, 260, 420, 560]) lamp(g, x, 26, 8);
	},
	eat: (g, w, h, roll) => {
		shade(g, w, h, '#e9e0cc', '#a89678');
		for (let i = 0; i < 9; i++) {
			box(g, '#fbf8ee', 60 + i * 64, 44, 50, 76);
			box(g, '#c3261b', 60 + i * 64, 44, 50, 14);
			for (let k = 0; k < 4; k++) box(g, '#4a4038', 68 + i * 64, 66 + k * 12, roll.between(18, 34), 4);
		}
		box(g, '#5a4632', 0, 188, w, 10);
		for (const x of [80, 300, 520]) {
			box(g, '#3a2a1c', x - 60, 262, 150, 9);
			box(g, '#2c2016', x + 8, 270, 12, 70);
			person(g, x - 34, 344, 176, roll.pick(COATS));
			person(g, x + 66, 344, 180, roll.pick(COATS));
			g.fillStyle = '#d9d4c8';
			circle(g, x + 4, 257, 12);
			circle(g, x + 34, 258, 8);
		}
		box(g, '#10151a', 568, 130, 84, 50);
		box(g, '#5aa0d0', 573, 135, 74, 40);
	},
	bar: (g, w, h, roll) => {
		shade(g, w, h, '#5a1f14', '#2a0f0b');
		shelves(g, roll, 60, 70, 560, 110, 2, ['#2f6b45', '#7ab07a', '#c48a3a', '#e8e0c8', '#8a2a1c'], '#2a1209', '#6e3a20');
		box(g, '#3a1a0e', 40, 226, 600, 114);
		box(g, '#9a5a2c', 34, 216, 612, 14);
		for (const x of [90, 180, 330, 420, 560]) person(g, x, 352, roll.between(186, 210), roll.pick(COATS));
		for (const x of [80, 200, 320, 440, 560]) {
			lamp(g, x, 36, 9, '255,120,50');
			g.fillStyle = '#ff7a35';
			g.beginPath();
			g.ellipse(x, 38, 19, 24, 0, 0, 7);
			g.fill();
			box(g, '#3a1409', x - 8, 12, 16, 5);
		}
	},
	goods: (g, w, h, roll) => {
		shade(g, w, h, '#f4f6f2', '#c8cbc6');
		shelves(g, roll, 20, 50, 200, 270, 6, CANDY, '#9aa0a0', '#e6e8e4');
		shelves(g, roll, 236, 50, 200, 270, 6, CANDY, '#9aa0a0', '#e6e8e4');
		box(g, '#dff1f6', 452, 40, 208, 290);
		shelves(g, roll, 460, 48, 92, 270, 6, ['#2d7dc2', '#e8e8e8', '#3fa35a', '#d8402c'], '#b9c4c8', '#cfe8f0');
		shelves(g, roll, 560, 48, 92, 270, 6, ['#f2b52a', '#e8e8e8', '#6b4a2a', '#d8402c'], '#b9c4c8', '#cfe8f0');
		person(g, 228, 344, 204, roll.pick(COATS));
		box(g, '#ffffff', 0, 12, w, 10);
	},
	laundry: (g, w, h) => {
		shade(g, w, h, '#eaf4f6', '#a9c0c6');
		for (let i = 0; i < 7; i++) {
			for (const y of [70, 194]) {
				box(g, '#f8fafa', 24 + i * 92, y, 84, 114);
				box(g, '#c2ccd0', 24 + i * 92, y, 84, 20);
				g.fillStyle = '#6f8088';
				circle(g, 66 + i * 92, y + 66, 34);
				g.fillStyle = i % 3 ? '#22343c' : '#3f6f86';
				circle(g, 66 + i * 92, y + 66, 27);
				box(g, '#ff8a3a', 34 + i * 92, y + 6, 10, 7);
			}
		}
		box(g, '#ffffff', 0, 14, w, 12);
		person(g, 560, 346, 206, '#6d8796');
	},
	salon: (g, w, h, roll) => {
		shade(g, w, h, '#f2dfe4', '#b896a2');
		for (let i = 0; i < 4; i++) {
			const x = 34 + i * 160;
			box(g, '#8a5a68', x, 60, 124, 150);
			box(g, '#dceaf0', x + 7, 67, 110, 136);
			for (let k = 0; k < 5; k++) lamp(g, x + 14 + k * 24, 52, 5, '255,236,200');
			box(g, '#2a2026', x + 26, 236, 72, 84);
			if (i !== 2) person(g, x + 62, 330, 190, roll.pick(COATS));
		}
	},
	flowers: (g, w, h, roll) => {
		shade(g, w, h, '#4a5a40', '#26301f');
		for (let i = 0; i < 900; i++) {
			g.fillStyle = roll.pick(['#3f7a3a', '#5f9a4a', '#2c5a2e', '#86b060']);
			g.beginPath();
			g.ellipse(roll() * w, 40 + roll() * 300, roll.between(4, 14), roll.between(2, 5), roll() * 3, 0, 7);
			g.fill();
		}
		for (let i = 0; i < 520; i++) {
			g.fillStyle = roll.pick(['#f25a72', '#ffd2dc', '#ffcf4a', '#f7f1e8', '#e8582a', '#b06ad0']);
			circle(g, roll() * w, 110 + roll() * 210, roll.between(3, 8));
		}
		person(g, 480, 344, 204, '#d8d2c4');
		for (const x of [120, 340, 560]) lamp(g, x, 32, 9);
	},
	books: (g, w, h, roll) => {
		shade(g, w, h, '#8a6a46', '#4f3820');
		const spines = ['#8a2f2a', '#c9a24a', '#2f4d6e', '#3c5a44', '#e6dcc2', '#5a3a5c', '#b5562c', '#d8cfb8'];
		for (let i = 0; i < 4; i++) shelves(g, roll, 16 + i * 166, 36, 150, 290, 6, spines, '#3a2614', '#2c1c0f');
		person(g, 340, 346, 206, '#b98a3a');
		for (const x of [90, 260, 430, 600]) lamp(g, x, 24, 8);
	},
	tools: (g, w, h, roll) => {
		shade(g, w, h, '#d8d2c0', '#8f866f');
		for (let i = 0; i < 150; i++) {
			const [x, y] = [roll.between(20, 640), roll.between(40, 200)];
			g.save();
			g.translate(x, y);
			g.rotate(roll.between(-0.3, 0.3));
			box(g, roll.pick(['#4a4d50', '#c23a22', '#e0a82a', '#2f5f8a', '#8a8f94']), 0, 0, roll.between(5, 12), roll.between(20, 46));
			g.restore();
		}
		shelves(g, roll, 10, 216, 660, 120, 2, ['#b98a4a', '#c9a878', '#4a6f8a', '#d8402c', '#e8dcc0'], '#5a5548', '#9a907a');
		person(g, 420, 346, 206, '#2f4d6e');
		box(g, '#ffffff', 0, 12, w, 10);
	},
	clinic: (g, w, h, roll) => {
		shade(g, w, h, '#f6fbfa', '#cfdedc');
		shelves(g, roll, 30, 56, 280, 160, 4, ['#ffffff', '#7fc4a8', '#f0d060', '#8ab8e0', '#e88a7a', '#e8eef0'], '#c0cccb', '#e4efed');
		shelves(g, roll, 370, 56, 280, 160, 4, ['#ffffff', '#7fc4a8', '#8ab8e0', '#e8eef0'], '#c0cccb', '#e4efed');
		person(g, 340, 306, 200, '#ffffff');
		box(g, '#ffffff', 60, 240, 560, 100);
		box(g, '#3fa37a', 60, 240, 560, 10);
		box(g, '#ffffff', 0, 12, w, 12);
	},
	arcade: (g, w, h, roll) => {
		shade(g, w, h, '#1b1f3a', '#0c0d1c');
		for (let r = 0; r < 2; r++) {
			for (let i = 0; i < 8; i++) {
				const [x, y] = [18 + i * 84, 90 + r * 118];
				box(g, '#0a0a10', x, y, 70, 46);
				box(g, roll.pick(['#39c4ff', '#7cf07a', '#ff6ab0', '#b98aff', '#ffd25a']), x + 4, y + 4, 62, 38);
				g.fillStyle = '#0b0c14';
				circle(g, x + 34, y + 60, 15);
				g.fillRect(x + 10, y + 70, 50, 40);
			}
		}
		for (let i = 0; i < 6; i++) lamp(g, 60 + i * 112, 30, 7, i % 2 ? '255,90,190' : '90,200,255');
	},
	study: (g, w, h, roll) => {
		shade(g, w, h, '#f2efe2', '#bdb6a0');
		box(g, '#1f4a38', 180, 60, 320, 130);
		box(g, '#8a6a42', 174, 54, 332, 7);
		for (let i = 0; i < 5; i++) box(g, 'rgba(240,240,225,0.8)', 200, 78 + i * 21, roll.between(120, 270), 4);
		for (const x of [40, 130, 520, 600]) box(g, roll.pick(CANDY), x, 80, 60, 76);
		for (const x of [90, 220, 350, 480, 600]) person(g, x, 356, 172, roll.pick(COATS));
		box(g, '#ffffff', 0, 14, w, 12);
	},
	photo: (g, w, h, roll) => {
		shade(g, w, h, '#c9b9a0', '#7a6a52');
		for (let i = 0; i < 15; i++) {
			const [x, y] = [40 + (i % 5) * 124, 46 + Math.floor(i / 5) * 84];
			box(g, '#3a2a1a', x, y, 92, 70);
			box(g, roll.pick(['#8ab0c4', '#d8c4a0', '#a08a70', '#6a7a6a']), x + 6, y + 6, 80, 58);
			g.fillStyle = '#d0a080';
			circle(g, x + 46, y + 32, 11);
			box(g, roll.pick(COATS), x + 30, y + 44, 32, 20);
		}
		for (const x of [120, 340, 560]) lamp(g, x, 24, 8);
	},
	stay: (g, w, h) => {
		shade(g, w, h, '#a06a4a', '#5a3420');
		person(g, 330, 300, 190, '#4b4650');
		box(g, '#3a2214', 210, 196, 260, 144);
		box(g, '#e8c48a', 220, 204, 240, 50);
		for (let i = 0; i < 18; i++) box(g, i % 3 ? '#c9a45a' : '#7a5a2a', 240 + (i % 9) * 24, 60 + Math.floor(i / 9) * 32, 10, 20);
		for (const x of [90, 340, 590]) lamp(g, x, 34, 11);
	},
};

/** 유리 바로 안쪽에 서는 것들. 바탕은 비어 있다. */
const FRONTS = {
	tables: (g, w, h, roll) => {
		for (const x of [70, 250, 440, 610]) {
			box(g, '#2a1c12', x - 58, 170, 116, 8);
			box(g, '#1c130c', x - 5, 178, 10, 92);
			if (roll.chance(0.8)) person(g, x - 44, 268, 170, roll.pick(COATS));
			if (roll.chance(0.6)) person(g, x + 46, 268, 176, roll.pick(COATS));
			g.fillStyle = '#e8e2d2';
			circle(g, x - 14, 165, 7);
			circle(g, x + 18, 166, 6);
		}
	},
	racks: (g, w, h, roll) => {
		for (const x of [30, 230, 430]) shelves(g, roll, x, 116, 150, 154, 4, CANDY, '#70767a', '#4c5052');
		person(g, 206, 270, 196, roll.pick(COATS));
		person(g, 620, 270, 204, roll.pick(COATS));
	},
	pots: (g, w, h, roll) => {
		for (let i = 0; i < 9; i++) {
			const x = 40 + i * 76;
			box(g, roll.pick(['#7a3a22', '#c9c3b6', '#3a4a50']), x - 18, 226, 36, 44);
			for (let k = 0; k < 46; k++) {
				g.fillStyle = roll.pick(['#3f7a3a', '#5f9a4a', '#2c5a2e', '#f25a72', '#ffcf4a', '#f7f1e8']);
				g.beginPath();
				g.ellipse(x + roll.between(-32, 32), 226 - roll.between(0, 90), roll.between(3, 9), roll.between(2, 5), roll() * 3, 0, 7);
				g.fill();
			}
		}
	},
	people: (g, w, h, roll) => {
		for (const x of [90, 210, 400, 560]) if (roll.chance(0.75)) person(g, x + roll.between(-26, 26), 270, roll.between(186, 208), roll.pick(COATS));
		box(g, '#3a3f42', 268, 190, 74, 80);
		box(g, '#8a8f92', 264, 184, 82, 8);
	},
};
export const ROOM_KINDS = Object.keys(ROOMS);
export const FRONT_KINDS = Object.keys(FRONTS);
/** 안쪽 모습마다 어울리는 앞쪽 물건. */
export const FRONT_OF = { cafe: 'tables', eat: 'tables', bar: 'tables', bakery: 'people', goods: 'racks', books: 'racks', tools: 'racks', flowers: 'pots', laundry: 'people', salon: 'people', clinic: 'people', photo: 'pots', stay: 'pots', arcade: 'people', study: 'people' };

// ---- 그 밖의 그림 ----

/** 창에 한 칸에 하나씩 붙이는 글자. */
export const LETTERS = [...new Set(SHOPS.flatMap((s) => [...(s.film ?? '')]))];
/** 유리문에 붙이는 종이. */
export const POSTERS = [
	['오늘의', '국밥', RED], ['새로', '나왔어요', YELLOW], ['영업중', '어서오세요', GREEN], ['두 잔에', '한 잔 더', TEAL],
	['알바', '구해요', WHITE], ['밤참', '됩니다', NAVY], ['가을', '큰잔치', CORAL], ['차돌랠리', '응원해요', ['#1f8f8a', '#fffdf2', '#dedbd0']],
];

export function poster([top, bottom, [bg, ink, spot]]) {
	return [150, 200, (g, w, h) => {
		box(g, bg, 0, 0, w, h);
		box(g, spot, 0, h - 26, w, 26);
		write(g, top, w / 2, 50, w - 24, 46, FONTS.head, { color: ink });
		write(g, bottom, w / 2, 112, w - 18, 58, FONTS.round, { color: ink });
	}];
}

/** 옆에서 본 차돌. */
function rallyCar(g, x, y, k, body, dark) {
	g.save();
	g.translate(x, y);
	g.scale(k, k);
	g.fillStyle = body;
	g.beginPath();
	g.moveTo(-200, 0);
	g.lineTo(-206, -58);
	g.quadraticCurveTo(-200, -84, -160, -88);
	g.lineTo(-92, -146);
	g.lineTo(52, -148);
	g.lineTo(108, -88);
	g.quadraticCurveTo(190, -76, 206, -44);
	g.lineTo(208, 0);
	g.fill();
	g.fillRect(-176, -166, 64, 14);
	g.fillStyle = dark;
	g.beginPath();
	g.moveTo(-134, -90);
	g.lineTo(-82, -136);
	g.lineTo(44, -138);
	g.lineTo(88, -90);
	g.fill();
	for (const wx of [-126, 126]) {
		g.fillStyle = dark;
		circle(g, wx, 0, 44);
		g.fillStyle = '#e2b45c';
		circle(g, wx, 0, 25);
	}
	g.fillStyle = '#1f8f8a';
	for (const wx of [-74, -58, -42]) {
		g.beginPath();
		g.moveTo(wx, -10);
		g.lineTo(wx + 26, -80);
		g.lineTo(wx + 36, -80);
		g.lineTo(wx + 10, -10);
		g.fill();
	}
	g.restore();
}

export const EXTRAS = {
	// 키가 큰 그림부터 놓아야 판에 빈자리가 덜 생긴다.
	ad: [400, 600, (g, w, h) => {
		const sky = g.createLinearGradient(0, 0, 0, h);
		sky.addColorStop(0, '#0c2c4a');
		sky.addColorStop(0.55, '#1f8f8a');
		sky.addColorStop(1, '#f2c76a');
		g.fillStyle = sky;
		g.fillRect(0, 0, w, h);
		g.fillStyle = '#fff3cf';
		circle(g, 290, 130, 52);
		g.fillStyle = '#0d3b40';
		g.beginPath();
		g.moveTo(0, 420);
		g.lineTo(110, 300);
		g.lineTo(190, 380);
		g.lineTo(290, 270);
		g.lineTo(400, 400);
		g.lineTo(400, 600);
		g.lineTo(0, 600);
		g.fill();
		rallyCar(g, 200, 480, 0.78, '#f2efe4', '#12181c');
		write(g, '밤길 랠리', 200, 226, 350, 92, FONTS.head, { color: '#fffaf0' });
		write(g, '솔섬에서 바람재까지', 200, 556, 330, 34, FONTS.plain, { color: '#fff3d8' });
	}],
	flag: [190, 520, (g, w, h) => {
		box(g, '#1f8f8a', 0, 0, w, h);
		box(g, '#dedbd0', 0, h * 0.72, w, h * 0.28);
		stack(g, '차돌랠리', w / 2, 24, w - 44, h * 0.66, FONTS.head, { color: '#fffdf2' });
		for (let i = 0; i < 10; i++) for (let k = 0; k < 2; k++) if ((i + k) % 2) box(g, '#14181d', i * 19, h * 0.72 + k * 19, 19, 19);
		write(g, '07', w / 2, h * 0.9, w - 40, 66, FONTS.head, { color: '#14181d' });
	}],
	cans: [300, 440, (g, w, h) => {
		const roll = dice(77);
		box(g, '#e9f4f8', 0, 0, w, h);
		for (let r = 0; r < 4; r++) {
			for (let i = 0; i < 7; i++) {
				box(g, roll.pick(['#d8402c', '#2d7dc2', '#3fa35a', '#f2b52a', '#6b4a2a', '#f3f0ea', '#8a4bb0']), 16 + i * 39, 22 + r * 78, 28, 52);
				box(g, '#ffe9b0', 18 + i * 39, 78 + r * 78, 24, 8);
			}
		}
		box(g, '#1c2226', 40, 362, 220, 50);
	}],
	route: [400, 180, (g, w, h) => {
		box(g, '#050708', 0, 0, w, h);
		['07  곧 도착', '32  4분', '118  9분'].forEach((t, i) => write(g, t, w / 2, 34 + i * 56, w - 50, 42, FONTS.small, { color: i ? '#ffb52e' : '#7cf07a' }));
	}],
	stop: [400, 90, (g, w, h) => {
		box(g, '#0f4f9c', 0, 0, w, h);
		write(g, '차돌동 네거리', w / 2, h / 2, w - 40, 60, FONTS.plain);
	}],
};

/** 간판, 창 글자, 종이, 현수막을 모은 판. */
export function makeSigns() {
	const drawings = {};
	SHOPS.forEach((shop, i) => { drawings[`fascia${i}`] = fascia(shop); });
	SHOPS.forEach((shop, i) => { drawings[`blade${i}`] = blade(shop); });
	Object.assign(drawings, EXTRAS);
	POSTERS.forEach((p, i) => { drawings[`poster${i}`] = poster(p); });
	LETTERS.forEach((c) => { drawings[`letter${c}`] = [128, 128, (g, w, h) => write(g, c, w / 2, h / 2, w - 12, 112, FONTS.plain)]; });
	return pack(4096, 4224, drawings);
}
export const POSTER_COUNT = POSTERS.length;

/** 가게 안 뒷벽과 앞쪽 물건을 모은 판. */
export function makeRooms() {
	const drawings = {};
	ROOM_KINDS.forEach((name, i) => { drawings[name] = [680, 340, (g, w, h) => ROOMS[name](g, w, h, dice(300 + i))]; });
	FRONT_KINDS.forEach((name, i) => { drawings[`front-${name}`] = [680, 270, (g, w, h) => FRONTS[name](g, w, h, dice(500 + i))]; });
	return pack(2064, 2620, drawings);
}
