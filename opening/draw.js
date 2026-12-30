// 캔버스에 글씨와 그림을 그려 한 장의 판으로 모으는 연장.
import * as THREE from 'three';

/** @ 자리에 글자 크기가 들어간다. 없는 글꼴은 다음 글꼴로 넘어간다. */
export const FONTS = {
	bold: '400 @ "HYGothic-Extra", "HY견고딕", "Malgun Gothic", sans-serif',
	head: '400 @ "HYHeadLine", "HY헤드라인M", "Malgun Gothic", sans-serif',
	round: '400 @ "Headline R", "휴먼둥근헤드라인", "Malgun Gothic", sans-serif',
	plain: '900 @ "Noto Sans KR", "Malgun Gothic", sans-serif',
	small: '700 @ "Noto Sans KR", "Malgun Gothic", sans-serif',
	brush: '400 @ "HYGungSo", "Gungsuh", "Batang", serif',
	magic: '400 @ "Magic R", "휴먼매직체", "Malgun Gothic", sans-serif',
	old: '400 @ "Yet R", "휴먼옛체", "Batang", serif',
	expo: '400 @ "Expo M", "휴먼엑스포", "Malgun Gothic", sans-serif',
	ami: '400 @ "Ami R", "휴먼아미체", "Malgun Gothic", sans-serif',
	pen: '400 @ "Pyunji R", "휴먼편지체", "Malgun Gothic", sans-serif',
	serif: '400 @ "HYMyeongJo-Extra", "HY견명조", "Batang", serif',
};
const sized = (font, size) => font.replace('@', `${size}px`);

/**
 * 칸(가로 w, 세로 h) 안에 들어가는 크기로 글자를 쓴다. (x, y)는 칸의 가운데.
 * edge는 테두리 색, glow는 번지는 빛의 색, hollow면 테두리만 그린다.
 */
export function write(g, text, x, y, w, h, font, { color = '#fff', outline = 0, edge = '#000', squeeze = 0.62, glow = null, blur = 0, hollow = false } = {}) {
	g.font = sized(font, h);
	const scale = Math.max(Math.min(1, w / g.measureText(text).width), 0.01);
	const narrow = Math.max(scale, squeeze);
	const size = (h * scale) / narrow;
	g.save();
	g.font = sized(font, size);
	g.translate(x, y);
	g.scale(narrow, 1);
	g.textAlign = 'center';
	g.textBaseline = 'middle';
	g.lineJoin = 'round';
	if (glow) {
		g.shadowColor = glow;
		g.shadowBlur = blur;
	}
	const drop = size * 0.04;
	if (outline) {
		g.strokeStyle = edge;
		g.lineWidth = outline;
		g.strokeText(text, 0, drop);
	}
	if (!hollow) {
		g.fillStyle = color;
		g.fillText(text, 0, drop);
	}
	g.restore();
}

/** 세로로 한 글자씩 쌓아 쓴다. */
export function stack(g, text, x, top, w, h, font, options = {}) {
	const letters = [...text];
	const cell = h / letters.length;
	const size = Math.min(w, cell * 0.98);
	letters.forEach((c, i) => write(g, c, x, top + cell * (i + 0.5), w, size, font, options));
}

/** 이름 → [가로, 세로, 그리는 함수]를 판 한 장에 채운다. */
export function pack(W, H, drawings, gap = 8) {
	const canvas = document.createElement('canvas');
	canvas.width = W;
	canvas.height = H;
	const g = canvas.getContext('2d', { willReadFrequently: true });
	const spots = {};
	let [x, y, row] = [0, 0, 0];
	for (const [name, [w, h, draw]] of Object.entries(drawings)) {
		if (x + w > W) [x, y, row] = [0, y + row + gap, 0];
		if (y + h > H) throw new Error(`판이 좁아 '${name}'이 들어가지 않는다`);
		g.save();
		g.translate(x, y);
		g.beginPath();
		g.rect(0, 0, w, h);
		g.clip();
		draw(g, w, h);
		g.restore();
		spots[name] = [x, y, w, h];
		x += w + gap;
		row = Math.max(row, h);
	}
	const texture = new THREE.CanvasTexture(canvas);
	texture.colorSpace = THREE.SRGBColorSpace;
	texture.anisotropy = 16;
	const pixels = g.getImageData(0, 0, W, H).data;
	const linear = Float32Array.from({ length: 256 }, (_, i) => new THREE.Color().setRGB(i / 255, 0, 0, THREE.SRGBColorSpace).r);
	return {
		canvas, texture,
		/** 판에서의 자리 [왼쪽, 아래, 오른쪽, 위] (0~1). */
		rect(name) {
			if (!spots[name]) throw new Error(`판에 '${name}'이 없다`);
			const [px, py, w, h] = spots[name];
			return [(px + 1) / W, 1 - (py + h - 1) / H, (px + w - 1) / W, 1 - (py + 1) / H];
		},
		size: (name) => spots[name].slice(2),
		/** 그림이 내는 빛의 평균 색(선형). */
		mean(name) {
			const [px, py, w, h] = spots[name];
			const sum = [0, 0, 0];
			let count = 0;
			for (let j = 2; j < h; j += 7) {
				for (let i = 2; i < w; i += 7) {
					const k = ((py + j) * W + px + i) * 4;
					for (let c = 0; c < 3; c++) sum[c] += (linear[pixels[k + c]] * pixels[k + 3]) / 255;
					count++;
				}
			}
			return sum.map((v) => v / count);
		},
	};
}
