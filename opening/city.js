// plan.js의 배치도를 받아 건물, 간판, 가로등, 나무, 사람을 그리고, 빛나는 것들의 목록을 만든다.
import * as THREE from 'three';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { LAP, LAP_SHIFT, place } from './drive.js';
import { Batch, add, apply, at, dice, inside, lerp, mix, mul, norm, sub } from './kit.js';
import { shared, TOWN, VIEW } from './light.js';
import { BASE, CROSS, FRONT, STEP, STOP, town } from './plan.js';
import { FRONT_KINDS, FRONT_OF, makeRooms, makeSigns, POSTER_COUNT, ROOM_KINDS, SHOPS } from './signs.js';

/** 한 바퀴를 이만큼으로 나눠 묶는다. 보이지 않는 토막은 그리지 않는다. */
const CHUNKS = 10;
const SIGN_POWER = { board: 2.1, box: 1.5, glow: 4.6, neon: 6.5 };

// solid 재질의 무늬
const PLAIN = 0;
const BRICK = 1;
const TILE = 2;
const PANEL = 3;
const GLASS = 4;
const SHUTTER = 5;
const TOWER = 6;
const GRATE = 7;
const PATTERN = { brick: BRICK, tile: TILE, panel: PANEL, glass: GLASS, plaster: PLAIN };

const color = (hex) => new THREE.Color(`#${hex}`).toArray();
const solid = (b, hex, pattern = PLAIN, seed = 0, gloss = 0) => b.use('solid', typeof hex === 'string' ? color(hex) : hex, [pattern, seed, gloss, 0]);

/** 건물 앞면의 틀. x는 길에서 볼 때 오른쪽, y는 위, z는 길 쪽. 원점은 왼쪽 아래다. */
function facade(side, from, to) {
	const p = place((from + to) / 2, side * FRONT);
	const n = [-side * Math.cos(p.heading), 0, -side * Math.sin(p.heading)];
	const t = [n[2], 0, -n[0]];
	return { o: add([p.x, 0, p.z], mul(t, -(to - from) / 2)), b: [t, [0, 1, 0], n] };
}
/** 보도 위 물건의 틀. -z가 길 앞쪽, x가 오른쪽. */
function spot(s, lateral, turn = 0) {
	const p = place(s, lateral);
	return at(p.x, STEP, p.z, 1, -(p.heading + turn));
}

// ---- 건물 ----

function wall(b, f, u0, v0, u1, v1, d = 0) {
	if (u1 - u0 < 0.005 || v1 - v0 < 0.005) return;
	b.quad(...[[u0, v0], [u1, v0], [u1, v1], [u0, v1]].map(([u, v]) => apply(f, [u, v, d])), [u0, v0, u1, v1]);
}

/** 같은 높이의 구멍들이 뚫린 벽. holes는 [왼쪽, 아래, 오른쪽, 위]의 목록. */
function pierced(b, f, [u0, v0, u1, v1], holes, depth, ink) {
	ink();
	if (!holes.length) {
		wall(b, f, u0, v0, u1, v1);
		return;
	}
	const [, low, , high] = holes[0];
	wall(b, f, u0, v0, u1, low);
	wall(b, f, u0, high, u1, v1);
	let from = u0;
	for (const [a, , c] of holes) {
		wall(b, f, from, low, a, high);
		from = c;
		const p = (u, v, d) => apply(f, [u, v, d]);
		for (const u of [a, c]) b.quad(p(u, low, 0), p(u, low, -depth), p(u, high, -depth), p(u, high, 0), [0, low, depth, high]);
		for (const v of [low, high]) b.quad(p(a, v, 0), p(c, v, 0), p(c, v, -depth), p(a, v, -depth), [a, 0, c, depth]);
	}
	wall(b, f, from, low, u1, high);
}

/** 창틀. 살의 간격이 step에 가깝게 나눈다. */
function frame(b, f, [u0, v0, u1, v1], d, step, hex, thick = 0.05, transom = null) {
	solid(b, hex, PLAIN, 0, 0.3);
	const bar = (a, c, e, g) => {
		wall(b, f, a, c, e, g, d);
		b.quad(...[[a, c, d], [a, g, d], [a, g, d - 0.05], [a, c, d - 0.05]].map((p) => apply(f, p)));
		b.quad(...[[e, c, d], [e, g, d], [e, g, d - 0.05], [e, c, d - 0.05]].map((p) => apply(f, p)));
	};
	bar(u0, v0, u0 + thick, v1);
	bar(u1 - thick, v0, u1, v1);
	wall(b, f, u0, v0, u1, v0 + thick, d);
	wall(b, f, u0, v1 - thick, u1, v1, d);
	const parts = Math.max(1, Math.round((u1 - u0) / step));
	for (let i = 1; i < parts; i++) {
		const u = lerp(u0, u1, i / parts);
		bar(u - thick / 2, v0, u + thick / 2, v1);
	}
	if (transom) wall(b, f, u0, transom - thick / 2, u1, transom + thick / 2, d);
	return parts;
}

/** 방 하나가 보이는 유리. light는 방의 불빛(선형 색). */
function glass(b, f, [u0, v0, u1, v1], depth, light, seed, kind = 0) {
	b.use('window', light, [u1 - u0, v1 - v0, seed, kind]);
	b.quad(...[[u0, v0], [u1, v0], [u1, v1], [u0, v1]].map(([u, v]) => apply(f, [u, v, -depth])), [0, 0, u1 - u0, v1 - v0]);
}

const picture = (b, points, [u0, v0, u1, v1]) => b.quad(...points, [u0, v0, u1, v1]);

class Builder {
	constructor(signs, rooms) {
		this.signs = signs;
		this.rooms = rooms;
		this.chunks = Array.from({ length: CHUNKS }, () => new Batch());
		this.lights = [];
	}

	chunk(s) {
		return this.chunks[Math.floor((((s % LAP) + LAP) % LAP) / (LAP / CHUNKS)) % CHUNKS];
	}

	light(s, lateral, y, tint, power, facing = null, more = {}) {
		if (power > 0) this.lights.push({ s, lateral, y, color: mul(tint, power), facing, ...more });
	}

	/** 앞면에 납작하게 붙는 간판. 가운데에 그림을 두고 남는 양옆은 바탕색으로 채운다. */
	board(b, f, lot, sign) {
		const { side } = lot;
		const [a, c] = side > 0 ? [lot.to - sign.to, lot.to - sign.from] : [sign.from - lot.from, sign.to - lot.from];
		const [low, high] = [sign.y - sign.h / 2, sign.y + sign.h / 2];
		const shop = SHOPS[sign.shop];
		const depth = 0.24;
		const rect = this.signs.rect(`fascia${sign.shop}`);
		const wide = Math.min(c - a, sign.h * (1000 / 176));
		const high2 = wide / (1000 / 176);
		const [l, r] = [(a + c - wide) / 2, (a + c + wide) / 2];
		const [y0, y1] = [sign.y - high2 / 2, sign.y + high2 / 2];
		const power = sign.power * SIGN_POWER[shop.style];
		b.use('sign', [power, power, power]);
		const face = (u0, u1, v0, v1, uv) => picture(b, [[u0, v0], [u1, v0], [u1, v1], [u0, v1]].map(([u, v]) => apply(f, [u, v, depth])), uv);
		face(l, r, y0, y1, rect);
		const edge = 0.004 * (rect[2] - rect[0]);
		if (l - a > 0.01) face(a, l, low, high, [rect[0], rect[1], rect[0] + edge, rect[3]]);
		if (c - r > 0.01) face(r, c, low, high, [rect[2] - edge, rect[1], rect[2], rect[3]]);
		if (y0 - low > 0.01) {
			solid(b, shop.colors[0].slice(1));
			wall(b, f, l, low, r, y0, depth);
			wall(b, f, l, y1, r, high, depth);
		}
		solid(b, '1b1d20');
		const p = (u, v, d) => apply(f, [u, v, d]);
		for (const v of [low, high]) b.quad(p(a, v, 0), p(c, v, 0), p(c, v, depth), p(a, v, depth));
		for (const u of [a, c]) b.quad(p(u, low, 0), p(u, high, 0), p(u, high, depth), p(u, low, depth));
		const mean = this.signs.mean(`fascia${sign.shop}`);
		const middle = (sign.from + sign.to) / 2;
		for (const k of [-0.25, 0.25]) this.light(middle + k * (c - a), side * (FRONT - 0.5), sign.y, mean, (power * (c - a) * sign.h) / 2, [0, -0.25, -side * 0.97]);
	}

	/** 길 쪽으로 튀어나온 세로 간판. 앞뒤 두 면이 다 빛난다. */
	blade(b, f, lot, sign) {
		const { side } = lot;
		const u = side > 0 ? lot.to - sign.s : sign.s - lot.from;
		const shop = SHOPS[sign.shop];
		const rect = this.signs.rect(`blade${sign.shop}`);
		const power = sign.power * SIGN_POWER[shop.style];
		const [d0, d1] = [0.2, 0.2 + sign.w];
		const [low, high] = [sign.y - sign.h / 2, sign.y + sign.h / 2];
		const thick = 0.12;
		b.use('sign', [power, power, power]);
		for (const k of [-1, 1]) {
			// k쪽 면을 마주 볼 때 왼쪽에 오는 끝
			const [left, right] = k > 0 ? [d0, d1] : [d1, d0];
			picture(b, [[left, low], [right, low], [right, high], [left, high]].map(([d, v]) => apply(f, [u + k * thick, v, d])), rect);
		}
		solid(b, '24272b');
		const p = (x, v, d) => apply(f, [u + x, v, d]);
		for (const d of [d0, d1]) b.quad(p(-thick, low, d), p(thick, low, d), p(thick, high, d), p(-thick, high, d));
		for (const v of [low, high]) b.quad(p(-thick, v, d0), p(thick, v, d0), p(thick, v, d1), p(-thick, v, d1));
		for (const v of [low + 0.3, high - 0.3]) b.rod(p(0, v, 0), p(0, v, d0 + 0.1), 0.03, 6);
		const mean = this.signs.mean(`blade${sign.shop}`);
		for (const k of [-1, 1]) for (const v of [-0.25, 0.25]) this.light(sign.s + k * 0.3, side * (FRONT - (d0 + d1) / 2), sign.y + v * sign.h, mean, (power * sign.w * sign.h) / 2, [k, 0, 0]);
	}

	/** 창에 붙인 글이나 종이. */
	film(b, f, name, u, v, w, h, d, tint, inner) {
		b.use('film', tint, [inner, 0, 0, 0]);
		picture(b, [[-w, -h], [w, -h], [w, h], [-w, h]].map(([x, y]) => apply(f, [u + x / 2, v + y / 2, d])), this.signs.rect(name));
	}

	shopfront(b, f, lot, bay, roll) {
		const { side } = lot;
		const [a, c] = side > 0 ? [lot.to - bay.to, lot.to - bay.from] : [bay.from - lot.from, bay.to - lot.from];
		const hole = [a + 0.12, STEP + 0.02, c - 0.12, 3.1];
		const s = (bay.from + bay.to) / 2;
		if (bay.shop === null) {
			// 위층으로 오르는 어두운 문
			const warm = mul(color('ffc98a'), 0.5);
			glass(b, f, [hole[0], hole[1], hole[2], 2.7], 0.4, warm, bay.seed, 2);
			frame(b, f, [hole[0], hole[1], hole[2], 2.7], -0.36, 0.9, '3a3d40', 0.07, 2.2);
			solid(b, '35383c');
			wall(b, f, hole[0], 2.7, hole[2], 3.1, -0.1);
			b.use('bulb', mul(color('ffd9a0'), 5)).box(inside(f, at((a + c) / 2, 2.9, 0.02)), [0.5, 0.07, 0.08]);
			this.light(s, side * (FRONT - 0.4), 2.7, color('ffd9a0'), 1.6, [0, -0.7, -side * 0.7]);
			return hole;
		}
		const shop = SHOPS[bay.shop];
		if (!bay.open) {
			solid(b, roll.pick(['5f6468', '6e6a5e', '4a5a62']), SHUTTER, bay.seed);
			wall(b, f, hole[0], hole[1], hole[2], hole[3], -0.1);
			return hole;
		}
		const kind = ROOM_KINDS.indexOf(shop.room);
		const power = roll.between(1.15, 1.7);
		b.use('room', [power, power, power], [hole[2] - hole[0], hole[3] - hole[1], bay.seed, kind]);
		b.quad(...[[hole[0], hole[1]], [hole[2], hole[1]], [hole[2], hole[3]], [hole[0], hole[3]]].map(([u, v]) => apply(f, [u, v, -0.2])), [0, 0, hole[2] - hole[0], hole[3] - hole[1]]);
		const metal = roll.pick(['2a2c2f', '8f9498', '3b2a1e', 'c9c5ba', '1d3a34']);
		const parts = frame(b, f, hole, -0.14, 1.35, metal, 0.06, 2.42);
		solid(b, metal);
		wall(b, f, hole[0], hole[1], hole[2], hole[1] + 0.22, -0.13);
		const pane = (hole[2] - hole[0]) / parts;
		for (let i = 0; i < parts; i++) {
			if (roll.chance(0.42)) this.film(b, f, `poster${Math.floor(roll() * POSTER_COUNT)}`, hole[0] + pane * (i + roll.between(0.35, 0.65)), roll.between(1.2, 1.9), 0.5, 0.67, -0.125, [1, 1, 1], 0.75);
			else if (roll.chance(0.3)) {
				solid(b, 'c9ccce', PLAIN, 0, 0.6);  // 문손잡이
				b.rod(apply(f, [hole[0] + pane * (i + 0.86), 0.9, -0.06]), apply(f, [hole[0] + pane * (i + 0.86), 1.5, -0.06]), 0.02, 6);
			}
		}
		const mean = this.rooms.mean(shop.room);
		for (const k of [-0.25, 0.25]) this.light(s + k * (c - a), side * (FRONT - 0.3), 1.9, mean, (power * (c - a) * 2.9) / 2.2, [0, -0.2, -side * 0.98]);
		if (bay.awning) {
			const stripes = Math.round((c - a) / 0.32);
			const [bg, ink] = [shop.colors[0].slice(1), shop.colors[1].slice(1)];
			for (let i = 0; i < stripes; i++) {
				const [u0, u1] = [lerp(a, c, i / stripes), lerp(a, c, (i + 1) / stripes)];
				solid(b, i % 2 ? bg : ink);
				b.quad(...[[u0, 3.12, 0.02], [u1, 3.12, 0.02], [u1, 2.72, 1.15], [u0, 2.72, 1.15]].map((p) => apply(f, p)));
				b.quad(...[[u0, 2.72, 1.15], [u1, 2.72, 1.15], [u1, 2.5, 1.17], [u0, 2.5, 1.17]].map((p) => apply(f, p)));
			}
		}
		return hole;
	}

	building(lot) {
		const { side, from, to, height, floor, floors, skin } = lot;
		const roll = dice(lot.seed);
		const b = this.chunk((from + to) / 2);
		const f = facade(side, from, to);
		const width = to - from;
		const pattern = PATTERN[skin];
		const tone = color(lot.tone);
		const paint = () => solid(b, tone, pattern, roll.seed ?? lot.seed % 97, skin === 'glass' ? 0.8 : 0);
		const dark = roll.pick(['2b2e31', '4a4d50', '1f2224', '5a5147']);

		// 1층
		const holes = lot.bays.map((bay) => this.shopfront(b, f, lot, bay, roll)).sort((p, q) => p[0] - q[0]);
		pierced(b, f, [0, 0, width, BASE], holes, 0.3, () => solid(b, roll.chance(0.5) ? tone : color(dark), roll.chance(0.5) ? TILE : PANEL, lot.seed % 53));

		// 위층
		for (let k = 0; k < floors - 1; k++) {
			const y = BASE + k * floor;
			const tenant = lot.tenants[k] === null || lot.tenants[k] === undefined ? null : SHOPS[lot.tenants[k]];
			const fade = Math.min(1, Math.max(0.16, 1.5 - y * 0.12));
			const party = tenant?.room === 'arcade' ? roll.pick(['ff8ac4', '8fa4ff', 'c896ff', 'ffbe86', '86dcd6']) : null;
			const warm = roll.pick(['ffd2a0', 'ffe6c8', 'eaf4ff', 'fff2dc', 'dfeeff']);
			const lampFor = () => {
				const lit = roll.chance(tenant ? 0.86 : 0.13);
				if (!lit) return [0, 0, 0];
				return mul(color(party && roll.chance(0.6) ? party : warm), fade * roll.between(0.5, 1.05) * (party ? 0.7 : 1));
			};
			const [v0, v1] = skin === 'glass' ? [y + 0.82, y + floor - 0.06] : [y + 1.02, y + floor - 0.46];
			const list = [];
			if (skin === 'panel' || skin === 'glass') {
				const count = Math.max(2, Math.round((width - 0.7) / 3.9));
				const each = (width - 0.7) / count;
				for (let i = 0; i < count; i++) list.push([0.35 + i * each + 0.06, v0, 0.35 + (i + 1) * each - 0.06, v1]);
			} else {
				const count = Math.max(2, Math.floor((width - 0.7) / 2.75));
				const each = (width - 0.7) / count;
				const half = Math.min(each * 0.36, 0.95);
				for (let i = 0; i < count; i++) list.push([0.35 + (i + 0.5) * each - half, v0, 0.35 + (i + 0.5) * each + half, v1]);
			}
			const depth = skin === 'glass' ? 0.06 : 0.17;
			pierced(b, f, [0, y, width, y + floor], list, depth, paint);
			const panes = [];
			let shine = [0, 0, 0];
			for (const hole of list) {
				const light = lampFor();
				shine = add(shine, mul(light, (hole[2] - hole[0]) * (hole[3] - hole[1])));
				glass(b, f, hole, depth, light, roll(), party ? 1 : 0);
				const parts = frame(b, f, hole, -depth + 0.045, skin === 'glass' ? 1.3 : 1, dark, 0.055);
				for (let i = 0; i < parts; i++) panes.push([lerp(hole[0], hole[2], (i + 0.5) / parts), (hole[2] - hole[0]) / parts, light]);
				if (skin === 'brick' || skin === 'plaster') solid(b, 'a39d90').box(inside(f, at((hole[0] + hole[2]) / 2, v0 - 0.05, 0.05)), [hole[2] - hole[0] + 0.16, 0.09, 0.16]);
				if ((skin === 'tile' || skin === 'plaster') && roll.chance(0.3)) this.cooler(b, inside(f, at(hole[2] + 0.42, v0 - 0.1, 0.2)));
			}
			this.light((from + to) / 2, side * (FRONT - 0.4), (v0 + v1) / 2, shine, 0.4, [0, 0, -side]);
			if (tenant && k < 3) {
				const word = [...tenant.film];
				const start = Math.floor(roll() * Math.max(1, panes.length - word.length + 1));
				const tint = color(roll.pick(['ffffff', 'ffe04a', 'ff6a4a', '9adfff', 'ffffff']));
				word.forEach((c, i) => {
					const p = panes[start + i];
					if (p) this.film(b, f, `letter${c}`, p[0], lerp(v0, v1, 0.52), Math.min(p[1] * 0.86, 0.98), Math.min(p[1] * 0.86, 0.98), -depth + 0.06, tint, 0.28 * Math.max(...p[2]));
				});
			}
			if (skin !== 'glass' && roll.chance(0.7)) solid(b, mul(tone, 0.8), PLAIN, 0).box(inside(f, at(width / 2, y + floor - 0.02, 0.06)), [width, 0.14, 0.12]);
		}
		for (const sign of lot.boards) this.board(b, f, lot, sign);
		for (const sign of lot.blades) this.blade(b, f, lot, sign);

		// 옆벽과 지붕
		const deep = 13;
		const p = (u, v, d) => apply(f, [u, v, d]);
		solid(b, mul(tone, 0.72), pattern === GLASS ? PANEL : pattern, lot.seed % 31);
		for (const u of [0, width]) b.quad(p(u, 0, 0), p(u, 0, -deep), p(u, height, -deep), p(u, height, 0), [0, 0, deep, height]);
		solid(b, '3a3c3e');
		b.quad(p(0, height, 0), p(width, height, 0), p(width, height, -deep), p(0, height, -deep));
		solid(b, mul(tone, 0.9), PLAIN).box(inside(f, at(width / 2, height + 0.4, -0.12)), [width, 0.85, 0.24]);
		for (const u of [0.12, width - 0.12]) b.box(inside(f, at(u, height + 0.4, -deep / 2)), [0.24, 0.85, deep]);
		solid(b, '77746c').box(inside(f, at(width / 2, height + 0.86, -0.1)), [width + 0.1, 0.09, 0.4]);
		if (roll.chance(0.7)) {
			const u = roll.between(2, width - 3);
			solid(b, mul(tone, 0.8)).box(inside(f, at(u, height + 1.4, -5)), [3.2, 2.8, 3]);
			if (roll.chance(0.7)) {
				const tank = inside(f, at(u, height + 2.8, -5, 2, Math.PI / 2));
				solid(b, roll.pick(['c9a227', '2f6f9c', 'c9a227'])).lathe(tank, [[0.2, 0], [0.2, 0.85], [1.5, 0.95], [1.8, 0.6], [1.9, 0]], 16);
			}
		}
		// 벽을 타고 내리는 홈통
		solid(b, '4d4f50');
		for (const u of [0.08, width - 0.08]) if (roll.chance(0.6)) b.rod(p(u, 0.1, 0.07), p(u, height, 0.07), 0.045, 6);
		if (skin !== 'glass' && roll.chance(0.35)) {
			// 건물 모서리의 네온 줄
			const hue = mul(color(roll.pick(['ff3f8e', '3fd8ff', 'ffb23f', '7f6bff'])), 2.4);
			const u = roll.chance(0.5) ? 0.2 : width - 0.2;
			b.use('bulb', hue).rod(p(u, BASE + 0.8, 0.13), p(u, Math.min(height - 0.3, 10.5), 0.13), 0.022, 6);
		}
	}

	/** 바깥벽에 매단 냉방기. */
	cooler(b, f) {
		solid(b, 'c6c4bb').box(f, [0.78, 0.58, 0.3]);
		solid(b, '3c3f40').lathe(inside(f, at(-0.12, 0, 0.152, 1, -Math.PI / 2)), [[0, 0.22], [0.004, 0]], 18);
		solid(b, '55585a').box(inside(f, at(0, -0.33, 0)), [0.86, 0.05, 0.36]);
	}

	/** 앞줄 뒤로 솟은 높은 건물과 골목 끝. */
	backdrop(roll) {
		for (const side of [-1, 1]) {
			for (let s = 6; s < LAP; s += roll.between(24, 40)) {
				const [w, d, h] = [roll.between(16, 26), 18, roll.chance(0.3) ? roll.between(32, 58) : roll.between(17, 28)];
				const q = place(s, side * (FRONT + roll.between(24, 34)));
				const f = at(q.x, 0, q.z, 1, -q.heading);
				const b = this.chunk(s);
				solid(b, roll.pick(['5a5a60', '4a4e55', '63605c', '6b6660']), TOWER, Math.floor(roll() * 90));
				const c = (x, y, z) => apply(f, [x, y, z]);
				b.quad(c((-side * d) / 2, 0, -w / 2), c((-side * d) / 2, 0, w / 2), c((-side * d) / 2, h, w / 2), c((-side * d) / 2, h, -w / 2), [0, 0, w, h]);
				b.quad(c(-d / 2, 0, w / 2), c(d / 2, 0, w / 2), c(d / 2, h, w / 2), c(-d / 2, h, w / 2), [0, 0, d, h]);
				b.quad(c(-d / 2, 0, -w / 2), c(d / 2, 0, -w / 2), c(d / 2, h, -w / 2), c(-d / 2, h, -w / 2), [0, 0, d, h]);
			}
		}
	}

	// ---- 거리의 물건 ----

	tallLamp({ s, lateral, height, reach, side }) {
		const b = this.chunk(s);
		const f = spot(s, lateral);
		const up = inside(f, at(0, 0, 0, 2, Math.PI / 2));
		solid(b, '3d4246', PLAIN, 0, 0.4).lathe(up, [[0, 0.17], [0.35, 0.16], [0.4, 0.1], [height - 0.4, 0.06], [height, 0.05]], 12);
		const tip = apply(f, [-side * reach, height + 0.32, 0]);
		b.rod(apply(f, [0, height - 0.15, 0]), tip, 0.04, 8);
		const head = inside(f, at(-side * (reach + 0.25), height + 0.34, 0, 2, side * 0.06));
		b.round(head, [0.95, 0.11, 0.34], 0.04, 2);
		b.use('bulb', mul(color('ffdcae'), 34)).box(inside(head, at(-0.05 * side, -0.058, 0)), [0.62, 0.012, 0.24]);
		this.light(s, lateral - side * (reach + 0.25), height + 0.25, color('ffd9a6'), 235, null, { lamp: true });
		if (Math.round(s / 28) % 2 === 0) {
			const u = inside(f, at(0, 4.3, 0));
			solid(b, '3d4246').rod(apply(u, [0, 0.95, 0]), apply(u, [-side * 0.72, 0.95, 0]), 0.018, 6);
			b.rod(apply(u, [0, -0.95, 0]), apply(u, [-side * 0.72, -0.95, 0]), 0.018, 6);
			this.flag(b, inside(u, at(-side * 0.42, 0, 0)));
		}
	}

	/** 앞뒤에서 바로 읽히는 깃발. */
	flag(b, f) {
		b.use('sign', [0.1, 0.1, 0.1]);
		for (const k of [-1, 1]) picture(b, [[-0.34, -0.93], [0.34, -0.93], [0.34, 0.93], [-0.34, 0.93]].map(([x, y]) => apply(f, [x * k, y, 0.008 * k])), this.signs.rect('flag'));
	}

	lowLamp({ s, lateral, height }) {
		const b = this.chunk(s);
		const f = spot(s, lateral);
		const up = inside(f, at(0, 0, 0, 2, Math.PI / 2));
		solid(b, '2c3033', PLAIN, 0, 0.4).lathe(up, [[0, 0.14], [0.3, 0.13], [0.36, 0.06], [height - 0.35, 0.045], [height - 0.3, 0.13], [height - 0.26, 0.13]], 12);
		b.lathe(up, [[height + 0.16, 0.2], [height + 0.2, 0.19], [height + 0.3, 0.04], [height + 0.34, 0]], 14);
		b.use('bulb', mul(color('ffc888'), 13)).lathe(up, [[height - 0.26, 0.1], [height - 0.1, 0.14], [height + 0.1, 0.15], [height + 0.16, 0.13]], 16);
		this.light(s, lateral, height - 0.1, color('ffc282'), 30);
		if (Math.round(s / 20) % 3 === 1) {
			const u = inside(f, at(0, 2.95, 0));
			solid(b, '2c3033').rod(apply(u, [0, 0.72, 0]), apply(u, [0.6, 0.72, 0]), 0.015, 6);
			b.use('sign', [0.1, 0.1, 0.1]);
			for (const k of [-1, 1]) picture(b, [[-0.27, -0.74], [0.27, -0.74], [0.27, 0.74], [-0.27, 0.74]].map(([x, y]) => apply(u, [0.34 + x * k, y - 0.04, 0.008 * k])), this.signs.rect('flag'));
		}
	}

	/** 잎이 노랗게 물든 은행나무. */
	tree({ s, lateral, size, seed }) {
		const roll = dice(seed);
		const b = this.chunk(s);
		const f = spot(s, lateral, roll() * 6);
		solid(b, '5d4c3c');
		const top = 5.6 * size;
		let [p, r] = [[0, 0, 0], 0.13 * size];
		const trunk = [p];
		for (let i = 1; i <= 5; i++) {
			const q = [roll.between(-0.07, 0.07) * i, (top * i) / 5, roll.between(-0.07, 0.07) * i];
			b.rod(apply(f, p), apply(f, q), r, 8);
			[p, r] = [q, r * 0.76];
			trunk.push(q);
		}
		solid(b, '7b7f82', GRATE, 0, 0.4).box(inside(f, at(0, 0.02, 0)), [1.3, 0.04, 1.3]);  // 나무 둘레의 쇠틀
		const tufts = [];
		for (let i = 0; i < 15; i++) {
			const h = roll.between(0.46, 0.98);
			const base = mix(trunk[Math.floor(h * 5)], trunk[Math.min(Math.floor(h * 5) + 1, 5)], (h * 5) % 1);
			const a = i * 2.4 + roll.between(-0.5, 0.5);
			const long = (1.85 - h * 1.35) * size * roll.between(0.8, 1.15);
			const tip = add(base, [Math.cos(a) * long, long * roll.between(0.35, 0.7), Math.sin(a) * long]);
			b.rod(apply(f, base), apply(f, tip), 0.028 * size, 5);
			tufts.push([mix(base, tip, 0.55), long * 0.5], [tip, long * 0.62]);
		}
		for (const [middle, spread] of tufts) {
			for (let k = 0; k < 13; k++) {
				const n = norm([roll.between(-1, 1), roll.between(-1, 1), roll.between(-1, 1)]);
				const c = add(middle, mul(norm([roll.between(-1, 1), roll.between(-0.8, 0.8), roll.between(-1, 1)]), spread * Math.cbrt(roll())));
				const x = norm([n[1], -n[0], n[2] * 0.1 + 0.01]);
				const y = norm([n[1] * x[2] - n[2] * x[1], n[2] * x[0] - n[0] * x[2], n[0] * x[1] - n[1] * x[0]]);
				const half = roll.between(0.2, 0.36) * size;
				b.use('leaf', mul(color(roll.pick(['d9a520', 'c98f1a', 'e0b63a', 'b5941f', 'cfa92c'])), roll.between(0.7, 1.05)));
				const cell = Math.floor(roll() * 4) / 4;
				b.quad(...[[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([u, v]) => apply(f, add(c, add(mul(x, u * half), mul(y, v * half))))), [cell, 0, cell + 0.25, 1]);
			}
		}
	}

	person({ s, lateral, turn, coat, tall, umbrella, stride, seed }) {
		const roll = dice(Math.floor(seed * 1e6));
		const b = this.chunk(s);
		const f = spot(s, lateral, turn);
		const k = tall / 1.75;
		const p = (x, y, z) => apply(f, [x * k, y * k, z * k]);
		const up = (x, y, z) => inside(f, at(x * k, y * k, z * k, 2, Math.PI / 2));
		const pants = roll.pick(['1b1e25', '2a2c33', '39342e', '232a38']);
		for (const x of [-1, 1]) {
			const reach = 0.2 * stride * x;
			solid(b, pants).rod(p(0.085 * x, 0.9, 0), p(0.09 * x, 0.48, reach * 0.6 - 0.03), 0.075 * k, 8);
			b.rod(p(0.09 * x, 0.5, reach * 0.6 - 0.03), p(0.09 * x, 0.08, reach), 0.056 * k, 8);
			solid(b, 'dedad0').round(inside(f, at(0.09 * x * k, 0.05 * k, (reach - 0.05) * k)), [0.1 * k, 0.1 * k, 0.26 * k], 0.04, 1);
			solid(b, coat).rod(p(0.2 * x, 1.4, 0), p(0.26 * x, 1.12, -reach * 0.5), 0.056 * k, 8);
			b.rod(p(0.26 * x, 1.13, -reach * 0.5), p(0.22 * x, 0.88, -reach * 0.8 - 0.06), 0.047 * k, 8);
		}
		const long = roll.chance(0.55) ? 0.62 : 0.84;
		solid(b, coat).lathe(up(0, 0, 0), [[long * k, 0], [long * k, 0.21 * k], [1.05 * k, 0.185 * k], [1.32 * k, 0.215 * k], [1.44 * k, 0.17 * k], [1.5 * k, 0.07 * k]], 12);
		solid(b, 'c08d6c').lathe(up(0, 0, 0), [[1.46 * k, 0.05 * k], [1.53 * k, 0.05 * k], [1.56 * k, 0.085 * k], [1.64 * k, 0.1 * k], [1.72 * k, 0.085 * k], [1.76 * k, 0]], 12);
		solid(b, '14110f').lathe(up(0, 0, 0.014), roll.chance(0.45) ? [[1.42 * k, 0.09 * k], [1.6 * k, 0.118 * k], [1.7 * k, 0.108 * k], [1.78 * k, 0.05 * k], [1.79 * k, 0]] : [[1.6 * k, 0.108 * k], [1.7 * k, 0.108 * k], [1.78 * k, 0.05 * k], [1.79 * k, 0]], 12);
		if (roll.chance(0.4)) solid(b, roll.pick(['5a3a22', '20242a', 'b54a3a', 'c9b48a'])).round(inside(f, at(0.27 * k, 0.86 * k, 0.05)), [0.12, 0.3, 0.34], 0.04, 1);
		if (umbrella) {
			solid(b, '8b8f92').rod(p(0.2, 1.1, -0.1), p(0.12, 2.1, -0.05), 0.01, 5);
			solid(b, roll.pick(['c33a36', '2b5f8f', 'e0dccf', 'd9a52a', '2a2d33'])).lathe(up(0.12, 0, -0.05), [[1.86 * k, 0.54 * k], [2 * k, 0.42 * k], [2.09 * k, 0.2 * k], [2.12 * k, 0]], 8);
		}
	}

	thing(t) {
		const b = this.chunk(t.s);
		const roll = dice(Math.floor(t.seed * 1e6) + 17);
		const f = spot(t.s, t.lateral, t.turn);
		const side = Math.sign(t.lateral);
		const upright = inside(f, at(0, 0, 0, 2, Math.PI / 2));
		const put = (x, y, z, axis, angle) => inside(f, at(x, y, z, axis, angle));
		const makers = {
			signal: () => {
				solid(b, '33373a', PLAIN, 0, 0.3).lathe(upright, [[0, 0.13], [0.2, 0.12], [0.24, 0.07], [4.3, 0.06], [4.32, 0]], 12);
				const car = put(0, 3.8, 0.16);
				solid(b, '16181a').round(car, [0.34, 1.02, 0.2], 0.05, 2);
				['ff3b28', 'ffb52a', '30f0a0'].forEach((hue, i) => {
					const on = i === 2;
					b.use('bulb', mul(color(hue), on ? 7 : 0.015)).lathe(inside(car, at(0, 0.31 - i * 0.31, 0.105, 1, -Math.PI / 2)), [[0, 0.12], [0.02, 0.09], [0.03, 0]], 20);
				});
				this.light(t.s - 0.4, t.lateral, 3.5, color('30f0a0'), 1.2, [-1, 0, 0]);
				const walk = put(-side * 0.2, 2.6, -0.05);
				solid(b, '16181a').round(walk, [0.18, 0.62, 0.32], 0.04, 2);
				b.use('bulb', mul(color('ff3420'), 6)).box(inside(walk, at(-side * 0.095, 0.14, 0)), [0.01, 0.2, 0.18]);
				b.use('bulb', mul(color('30f0a0'), 0.02)).box(inside(walk, at(-side * 0.095, -0.14, 0)), [0.01, 0.2, 0.18]);
			},
			bollard: () => {
				solid(b, '4a4f53', PLAIN, 0, 0.3).lathe(upright, [[0, 0.07], [0.78, 0.065], [0.84, 0.04], [0.86, 0]], 12);
				b.use('bulb', mul(color('ffd24a'), 0.3)).lathe(upright, [[0.6, 0.071], [0.7, 0.07]], 12);
			},
			air: () => {
				// 바람을 넣어 세운 둥근 간판
				const [r, h] = [0.3, roll.between(1.9, 2.4)];
				const [u0, v0, u1, v1] = this.signs.rect(`blade${t.shop}`);
				b.use('sign', [1.7, 1.7, 1.7]);
				const steps = 20;
				for (const turn of [0, Math.PI]) {
					for (let i = 0; i < steps / 2; i++) {
						const [a0, a1] = [i, i + 1].map((k) => turn + (Math.PI * k) / (steps / 2));
						const c = (a, y) => apply(f, [-Math.cos(a) * r, y, Math.sin(a) * r]);
						const n = (a) => norm(sub(apply(f, [-Math.cos(a), 0, Math.sin(a)]), f.o));
						const [ua, ub] = [i, i + 1].map((k) => lerp(u0, u1, k / (steps / 2)));
						b.smooth(c(a0, 0.24), c(a1, 0.24), c(a1, h), c(a0, h), n(a0), n(a1), n(a1), n(a0), [ua, v0, ub, v1]);
					}
				}
				solid(b, SHOPS[t.shop].colors[0].slice(1)).lathe(upright, [[h, r], [h + 0.1, r * 0.8], [h + 0.15, r * 0.3], [h + 0.16, 0]], 20);
				solid(b, '1e2022').lathe(upright, [[0, 0.36], [0.2, 0.34], [0.24, 0.3]], 20);
				this.light(t.s, t.lateral, 1.3, this.signs.mean(`blade${t.shop}`), 3.4);
			},
			board: () => {
				// 두 다리로 선 입간판
				const [w, h] = [0.56, 1];
				for (const k of [-1, 1]) {
					const g = put(0, 0.56, k * 0.17, 0, -k * 0.16);
					solid(b, '2c2a28').box(g, [w + 0.06, h + 0.06, 0.03]);
					b.use('sign', [0.55, 0.55, 0.55]);
					picture(b, [[-w, -h], [w, -h], [w, h], [-w, h]].map(([x, y]) => apply(g, [(x / 2) * k, y / 2, 0.018 * k])), this.signs.rect(`poster${Math.floor(roll() * POSTER_COUNT)}`));
				}
				this.light(t.s, t.lateral, 0.7, [1, 0.85, 0.6], 0.25);
			},
			pot: () => {
				solid(b, roll.pick(['6d3b24', '8f8a7e', '3d4a4c'])).lathe(upright, [[0, 0.17], [0.42, 0.24], [0.44, 0.24], [0.42, 0.2], [0.4, 0]], 12);
				for (let i = 0; i < 26; i++) {
					const a = roll() * 6.28;
					const tip = [Math.cos(a) * roll.between(0.05, 0.34), roll.between(0.7, 1.3), Math.sin(a) * roll.between(0.05, 0.34)];
					solid(b, roll.pick(['2f5a2c', '46743a', '234a26']));
					b.quad(...[[0.03, 0.42, 0], [-0.03, 0.42, 0], add(tip, [-0.04, 0, 0.02]), add(tip, [0.04, 0, -0.02])].map((q) => apply(f, q)));
				}
			},
			vending: () => {
				const g = put(0, 0.95, 0, 1, (-side * Math.PI) / 2);
				solid(b, roll.pick(['b8261d', '1a4f9c', 'e8e6de'])).round(g, [0.98, 1.86, 0.74], 0.04, 2);
				b.use('sign', [2, 2, 2]);
				picture(b, [[-0.42, -0.52], [0.42, -0.52], [0.42, 0.84], [-0.42, 0.84]].map(([x, y]) => apply(g, [x, y, 0.376])), this.signs.rect('cans'));
				this.light(t.s, t.lateral - side * 0.5, 1.1, [0.9, 0.95, 1], 2.4, [0, 0, -side]);
			},
			scooter: () => {
				const hue = roll.pick(['b3261e', '23507f', 'd8d4c8', '1d2023', 'd99a1c', '3f7a5a']);
				for (const z of [-0.62, 0.62]) {
					solid(b, '141414').lathe(put(-0.055, 0.25, z), [[0, 0.14], [0, 0.24], [0.02, 0.25], [0.09, 0.25], [0.11, 0.24], [0.11, 0.14]], 20);
					solid(b, '8c9094', PLAIN, 0, 0.5).lathe(put(-0.04, 0.25, z), [[0, 0], [0, 0.14], [0.08, 0.14], [0.08, 0]], 14);
				}
				solid(b, hue, PLAIN, 0, 0.6).round(put(0, 0.52, 0.42, 0, -0.1), [0.34, 0.34, 0.86], 0.1, 1);
				b.round(put(0, 0.62, -0.5, 0, 0.36), [0.38, 0.7, 0.1], 0.05, 1);
				b.round(put(0, 0.3, -0.12), [0.32, 0.08, 0.6], 0.03, 1);
				b.round(put(0, 0.98, -0.52), [0.3, 0.16, 0.2], 0.07, 1);
				solid(b, '17181a').round(put(0, 0.76, 0.36), [0.3, 0.12, 0.72], 0.05, 1);
				b.rod(apply(f, [-0.33, 1.02, -0.42]), apply(f, [0.33, 1.02, -0.42]), 0.017, 6);
				b.rod(apply(f, [0, 0.25, -0.62]), apply(f, [0, 0.95, -0.48]), 0.03, 6);
				if (roll.chance(0.5)) solid(b, roll.pick(['e8e4d8', 'c9402c', '2f6f5a'])).round(put(0, 1.02, 0.74), [0.42, 0.4, 0.42], 0.04, 1);
				b.use('bulb', mul(color('ff2a18'), 0.05)).box(put(0, 0.6, 0.86), [0.16, 0.06, 0.02]);
			},
			cabinet: () => {
				solid(b, '7d8c84', PLAIN, 0, 0.3).box(put(0, 0.68, 0), [0.62, 1.28, 1.05]);
				solid(b, '5f6d66').box(put(0, 1.36, 0), [0.7, 0.08, 1.13]);
				solid(b, '3a4540').box(put(-side * 0.315, 0.68, 0), [0.01, 1.1, 0.012]);
				for (const z of [-0.53, 0.53]) for (let k = 0; k < 5; k++) b.box(put(0, 0.95 + k * 0.05, z), [0.36, 0.014, 0.012]);
				solid(b, '6b6b64').box(put(0, 0.04, 0), [0.7, 0.08, 1.15]);
			},
			bin: () => {
				solid(b, '9aa2a6', PLAIN, 0, 0.5).lathe(upright, [[0, 0.19], [0.52, 0.205]], 20);
				solid(b, '2f7d5b').lathe(upright, [[0.52, 0.208], [0.62, 0.21]], 20);
				solid(b, '9aa2a6', PLAIN, 0, 0.5).lathe(upright, [[0.62, 0.207], [0.74, 0.21], [0.78, 0.19], [0.78, 0.13]], 20);
				solid(b, '15171a').lathe(upright, [[0.78, 0.13], [0.6, 0.12], [0.6, 0]], 20);
			},
			stop: () => this.busStop(b, f),
		};
		makers[t.kind]();
	}

	busStop(b, f) {
		const put = (x, y, z, axis, angle) => inside(f, at(x, y, z, axis, angle));
		solid(b, '3a4045', PLAIN, 0, 0.4);
		for (const z of [-2.6, 0, 2.6]) b.box(put(0.72, 1.25, z), [0.08, 2.5, 0.08]);
		b.round(put(0.05, 2.55, 0), [1.75, 0.1, 5.7], 0.04, 2);
		b.use('bulb', mul(color('f4f8ff'), 3)).box(put(0.1, 2.49, 0), [0.1, 0.02, 4.9]);
		b.use('pane');
		b.quad(...[[0.72, 0.35, 2.55], [0.72, 0.35, -2.55], [0.72, 2.25, -2.55], [0.72, 2.25, 2.55]].map((p) => apply(f, p)), [0, 0, 5.1, 1.9]);
		solid(b, '8a6a44').box(put(0.42, 0.46, 0.4), [0.36, 0.05, 2.7]);
		solid(b, '3a4045');
		for (const z of [-0.7, 1.5]) b.box(put(0.42, 0.22, z), [0.3, 0.44, 0.06]);
		// 불이 켜진 광고판
		solid(b, '2b2f33').round(put(0.05, 1.22, -2.6), [1.3, 2, 0.16], 0.03, 2);
		b.use('sign', [2.3, 2.3, 2.3]);
		for (const k of [-1, 1]) picture(b, [[-0.58, -0.87], [0.58, -0.87], [0.58, 0.87], [-0.58, 0.87]].map(([x, y]) => apply(f, [0.05 + x * k, 1.26 + y, -2.6 + 0.084 * k])), this.signs.rect('ad'));
		b.use('sign', [2.6, 2.6, 2.6]);
		picture(b, [[-0.5, 2.05], [0.4, 2.05], [0.4, 2.42], [-0.5, 2.42]].map(([x, y]) => apply(f, [x, y, 1.75])), this.signs.rect('route'));
		solid(b, '14171a').box(put(-0.05, 2.23, 1.71), [0.96, 0.42, 0.06]);
		solid(b, '3a4045').rod(apply(f, [-0.55, 0, 3.3]), apply(f, [-0.55, 2.9, 3.3]), 0.035, 8);
		b.use('sign', [0.35, 0.35, 0.35]);
		for (const k of [-1, 1]) picture(b, [[-0.5, 2.55], [0.5, 2.55], [0.5, 2.78], [-0.5, 2.78]].map(([x, y]) => apply(f, [-0.05 + x * k, y, 3.3 + 0.01 * k])), this.signs.rect('stop'));
		const mean = this.signs.mean('ad');
		for (const k of [-1, 1]) this.light(STOP + 2.6 + 0.3 * k, 12.4, 1.3, mean, 4.8, [k, 0, 0]);
		for (const k of [-1.6, 0, 1.6]) this.light(STOP + k, 12.45, 2.4, [0.95, 0.98, 1], 1.8, [0, -1, 0]);
	}
}

// ---- 재질 ----

const VERTEX = /* glsl */`
	attribute vec4 extra;
	attribute vec3 color;
	varying vec3 vWorld;
	varying vec3 vFace;
	varying vec3 vColor;
	varying vec2 vUv;
	flat varying vec4 vExtra;
	void main() {
		vec4 p = modelMatrix * vec4(position, 1.0);
		vWorld = p.xyz;
		vFace = normal;
		vColor = color;
		vUv = uv;
		vExtra = extra;
		gl_Position = projectionMatrix * viewMatrix * p;
	}
`;
const HEAD = /* glsl */`
	${TOWN}
	varying vec3 vFace;
	varying vec3 vColor;
	varying vec2 vUv;
	flat varying vec4 vExtra;
	float rnd(vec2 p) {
		vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
		q += dot(q, q.yzx + 33.33);
		return fract((q.x + q.y) * q.z);
	}
	/** x에서 a부터 b까지의 띠를 픽셀 크기 w로 뭉갠 값. 멀어져도 자글거리지 않는다. */
	float band(float x, float a, float b, float w) {
		return clamp((min(x + w * 0.5, b) - max(x - w * 0.5, a)) / w, 0.0, 1.0);
	}
	/** 되풀이되는 띠. period마다 on만큼 켜진다. */
	float bands(float x, float period, float on, float w) {
		float a = x - w * 0.5, b = x + w * 0.5;
		return ((floor(b / period) * on + min(mod(b, period), on)) - (floor(a / period) * on + min(mod(a, period), on))) / w;
	}
`;

const SOLID = /* glsl */`
	${HEAD}
	void main() {
		vec3 n = normalize(vFace) * (gl_FrontFacing ? 1.0 : -1.0);
		vec3 albedo = vColor;
		vec3 glow = vec3(0.0);
		float kind = vExtra.x;
		vec2 w = max(fwidth(vUv), vec2(1e-4));
		vec4 stain = texture(noiseSheet, vUv * vec2(0.13, 0.021) + vExtra.y * 0.137);
		vec4 grain = texture(noiseSheet, vUv * 0.45 + vExtra.y * 0.31);
		if (kind > 0.5) albedo *= 0.62 + 0.5 * stain.g + 0.12 * (grain.a - 0.5);
		if (kind > 0.5 && kind < 1.5) {
			float row = floor(vUv.y / 0.085);
			float joint = max(bands(vUv.y, 0.085, 0.012, w.y), bands(vUv.x + mod(row, 2.0) * 0.115, 0.23, 0.012, w.x) * (1.0 - smoothstep(0.02, 0.1, w.y)));
			float each = rnd(vec2(floor((vUv.x + mod(row, 2.0) * 0.115) / 0.23), row) + vExtra.y);
			albedo *= mix(0.74 + 0.5 * each, 1.0, smoothstep(0.04, 0.2, max(w.x, w.y)));
			albedo = mix(albedo, vec3(0.20, 0.18, 0.16), joint * 0.7);
		} else if (kind > 1.5 && kind < 2.5) {
			float joint = max(bands(vUv.x, 0.3, 0.012, w.x), bands(vUv.y, 0.15, 0.012, w.y));
			albedo *= 1.0 - 0.45 * joint;
		} else if (kind > 2.5 && kind < 3.5) {
			float joint = max(bands(vUv.x, 1.2, 0.02, w.x), bands(vUv.y, 0.7, 0.02, w.y));
			albedo *= 1.0 - 0.6 * joint;
		} else if (kind > 4.5 && kind < 5.5) {
			float rib = fract(vUv.y / 0.09);
			float fade = smoothstep(0.02, 0.09, w.y);
			n = normalize(n + vec3(0.0, mix((rib - 0.5) * 1.3, 0.0, fade), 0.0));
			albedo *= mix(0.6 + 0.4 * smoothstep(0.0, 0.2, rib), 0.9, fade) * (0.8 + 0.4 * stain.a);
		} else if (kind > 6.5) {
			// 물이 빠지게 틈을 낸 쇠틀
			vec2 q = abs(vUv - 0.5) * 1.3;
			float ring = max(q.x, q.y), soft = max(w.x, w.y) * 1.3;
			float bar = max(bands(ring, 0.062, 0.036, soft), band(min(min(q.x, q.y), abs(q.x - q.y) * 0.7), -0.02, 0.02, soft));
			albedo *= mix(0.12, 1.0, bar) * (0.6 + 0.5 * stain.g);
		} else if (kind > 5.5) {
			// 멀리 선 건물: 드문드문 불 켜진 창
			vec2 cell = vec2(3.1, 3.3);
			vec2 id = floor(vUv / cell);
			vec2 q = vUv - id * cell;
			float pane = band(q.x, 0.45, 2.65, w.x) * band(q.y, 1.0, 2.5, w.y);
			float r = rnd(id + vExtra.y * 7.3);
			vec3 hue = mix(vec3(1.0, 0.72, 0.42), vec3(0.78, 0.9, 1.0), step(0.6, fract(r * 57.0)));
			vec3 far = vec3(0.012, 0.010, 0.009);
			vec3 near = hue * step(0.86, r) * (0.10 + 0.35 * fract(r * 91.0)) * pane;
			glow = mix(near, far, smoothstep(0.8, 2.6, max(w.x, w.y)));
			albedo = mix(albedo, vec3(0.03), pane);
		}
		vec3 light = townLight(vWorld, n) + beam(vWorld, n);
		vec3 c = albedo * light + glow;
		float gloss = vExtra.z;
		if (gloss > 0.0) {
			vec3 ray = normalize(vWorld - cameraPosition);
			float f = 0.04 + 0.96 * pow(1.0 - abs(dot(ray, n)), 5.0);
			vec3 r = reflect(ray, n);
			c += gloss * f * (townGlow(vWorld + r * 3.0) * 1.6 + airLight(r));
		}
		gl_FragColor = vec4(haze(c, vWorld), 1.0);
	}
`;

const WINDOW = /* glsl */`
	${HEAD}
	void main() {
		vec3 n = normalize(vFace) * (gl_FrontFacing ? 1.0 : -1.0);
		vec3 ray = normalize(vWorld - cameraPosition);
		float size = vExtra.x, tall = vExtra.y, seed = vExtra.z, kind = vExtra.w;
		vec3 t = vec3(n.z, 0.0, -n.x);
		vec3 d = vec3(dot(ray, t), ray.y, max(-dot(ray, n), 0.02));
		float w = max(fwidth(vUv.x), fwidth(vUv.y));
		float r1 = rnd(vec2(seed * 91.7, 3.1)), r2 = rnd(vec2(seed * 47.3, 9.2)), r3 = rnd(vec2(seed * 13.9, 5.7));

		// 창 너머 방의 벽, 천장, 바닥 가운데 먼저 닿는 곳을 찾는다.
		float deep = kind > 1.5 ? 5.0 : mix(2.6, 4.6, r1);
		vec3 low = vec3(-0.5 - r2, -1.0, 0.0), high = vec3(size + 0.5 + r3, tall + 0.42, deep);
		if (kind > 1.5) { low = vec3(0.0, 0.0, 0.0); high = vec3(size, tall, deep); }
		vec3 at = vec3(vUv, 0.0);
		vec3 reach = (mix(low, high, step(0.0, d)) - at) / d;
		float hit = min(min(reach.x > 0.0 ? reach.x : 1e3, reach.y > 0.0 ? reach.y : 1e3), reach.z);
		vec3 q = at + d * hit;
		vec3 room;
		vec3 paint = mix(vec3(0.62, 0.55, 0.46), vec3(0.50, 0.56, 0.60), r2);
		if (hit == reach.z) {
			vec2 cell = floor(vec2(q.x * 1.1 + seed * 20.0, q.y * 1.3));
			float thing = rnd(cell + seed * 30.0);
			room = paint * (0.42 + 0.35 * smoothstep(-1.0, 2.0, q.y));
			room *= mix(1.0, 0.25 + 0.6 * fract(thing * 17.0), step(0.52, thing) * step(q.y, 1.3));  // 가구와 액자
		} else if (hit == reach.y && d.y > 0.0) {
			float tube = band(mod(q.x + 0.4, 1.6), 0.5, 0.78, 0.06) * band(mod(q.z, 1.8), 0.35, 1.45, 0.06);
			room = vec3(0.24) + vec3(3.4) * tube;
		} else if (hit == reach.y) {
			room = paint * 0.32;
		} else {
			room = paint * mix(0.75, 0.45, q.z / deep);
		}
		room *= mix(1.0, 0.72, clamp(q.z / deep, 0.0, 1.0));
		// 블라인드나 커튼
		float drop = tall * (1.0 - smoothstep(0.35, 0.9, r3) * 0.9);
		float slat = 0.74 + 0.26 * mix(sin(vUv.y * 70.0) * 0.5 + 0.5, 0.5, smoothstep(0.02, 0.08, w));
		if (kind < 1.5 && vUv.y > drop) room = mix(room, vec3(0.42, 0.40, 0.36) * slat, 0.86);
		if (kind < 0.5 && r1 > 0.72) room = mix(room, vec3(0.46, 0.40, 0.33) * (0.8 + 0.2 * sin(vUv.x * 26.0)), 0.8 * step(abs(vUv.x - size * 0.5), size * 0.5 * r2 + 0.2));
		room = mix(room, vec3(0.36, 0.34, 0.31), smoothstep(0.12, 0.6, w));  // 멀면 고른 빛으로
		vec3 c = room * vColor * 1.25;

		// 유리에 비친 길 건너편
		float f = 0.045 + 0.955 * pow(1.0 - clamp(d.z, 0.0, 1.0), 5.0);
		vec3 back = reflect(ray, n);
		vec3 seen = townGlow(vWorld + back * 7.0) * (0.5 + 1.1 * texture(noiseSheet, vWorld.zy * vec2(0.021, 0.05) + back.zy * 0.3).g) + airLight(back);
		c = c * (1.0 - f) + seen * f * 1.5 + vec3(0.0015, 0.0018, 0.0026);
		gl_FragColor = vec4(haze(c, vWorld), 1.0);
	}
`;

const ROOM = /* glsl */`
	${HEAD}
	uniform sampler2D rooms;
	uniform vec4 roomAt[${ROOM_KINDS.length}];
	uniform vec4 frontAt[${ROOM_KINDS.length}];
	vec3 look(vec4 r, vec2 p, float blur) {
		p.x = 1.0 - abs(1.0 - mod(p.x, 2.0));
		return textureGrad(rooms, mix(r.xy, r.zw, clamp(p, 0.004, 0.996)), vec2(blur, 0.0), vec2(0.0, blur)).rgb;
	}
	void main() {
		vec3 n = normalize(vFace) * (gl_FrontFacing ? 1.0 : -1.0);
		vec3 ray = normalize(vWorld - cameraPosition);
		float size = vExtra.x, tall = vExtra.y, seed = vExtra.z;
		int kind = int(vExtra.w + 0.5);
		vec3 t = vec3(n.z, 0.0, -n.x);
		vec3 d = vec3(dot(ray, t), ray.y, max(-dot(ray, n), 0.02));
		float w = max(fwidth(vUv.x), fwidth(vUv.y));
		float deep = 2.7 + 1.8 * fract(seed * 7.0);
		vec3 low = vec3(-0.1, 0.0, 0.0), high = vec3(size + 0.1, tall + 0.05, deep);
		vec3 at = vec3(vUv, 0.0);
		vec3 reach = (mix(low, high, step(0.0, d)) - at) / d;
		float hit = min(min(reach.x > 0.0 ? reach.x : 1e3, reach.y > 0.0 ? reach.y : 1e3), reach.z);
		vec3 q = at + d * hit;
		float wide = tall * 2.0;
		float shift = seed * 0.6;
		float blur = w / wide / ${(2064 / 680).toFixed(4)};
		vec4 r = roomAt[kind];
		vec3 c;
		float lamp = 0.75 + 0.45 * smoothstep(0.0, tall, q.y);
		if (hit == reach.z) c = look(r, vec2(q.x / wide + shift, q.y / tall), blur) * lamp;
		else if (hit == reach.y && d.y > 0.0) {
			float tube = band(mod(q.x + seed, 1.7), 0.6, 0.9, 0.05) * band(mod(q.z, 1.5), 0.2, 1.3, 0.05);
			c = look(r, vec2(0.5, 0.97), 0.02) * 0.9 + vec3(1.0, 0.94, 0.84) * 2.6 * tube;
		} else if (hit == reach.y) c = look(r, vec2(q.x / wide + shift, 0.04 + 0.1 * (1.0 - q.z / deep)), 0.01) * vec3(0.55, 0.50, 0.46);
		else c = look(r, vec2((q.x > 1.0 ? size : 0.0) / wide + shift + q.z * 0.16, q.y / tall), blur * 1.5) * lamp * 0.72;
		// 유리 가까이에 선 손님과 탁자
		float near = 0.9 + 0.7 * fract(seed * 13.0);
		vec3 card = at + d * (near / d.z);
		if (near / d.z < hit && card.y < tall * 0.8) {
			vec2 p = vec2(card.x / (tall * 2.0) + seed, card.y / (tall * 0.8));
			p.x = 1.0 - abs(1.0 - mod(p.x, 2.0));
			vec4 s = textureGrad(rooms, mix(frontAt[kind].xy, frontAt[kind].zw, clamp(p, 0.004, 0.996)), vec2(blur, 0.0), vec2(0.0, blur));
			if (p.y > 0.0) c = mix(c, s.rgb * 0.62, s.a);
		}
		c *= vColor * mix(1.12, 0.9, clamp(q.z / deep, 0.0, 1.0));
		float f = 0.04 + 0.96 * pow(1.0 - clamp(d.z, 0.0, 1.0), 5.0);
		vec3 back = reflect(ray, n);
		c = c * (1.0 - f) + (townGlow(vWorld + back * 7.0) * 1.2 + airLight(back)) * f;
		gl_FragColor = vec4(haze(c, vWorld), 1.0);
	}
`;

const SIGN = /* glsl */`
	${HEAD}
	uniform sampler2D signs;
	void main() {
		vec3 n = normalize(vFace) * (gl_FrontFacing ? 1.0 : -1.0);
		vec3 ink = texture(signs, vUv).rgb;
		vec3 c = ink * (vColor + 0.55 * townLight(vWorld, n));
		gl_FragColor = vec4(haze(c, vWorld), 1.0);
	}
`;
const FILM = /* glsl */`
	${HEAD}
	uniform sampler2D signs;
	void main() {
		vec3 n = normalize(vFace) * (gl_FrontFacing ? 1.0 : -1.0);
		vec4 ink = texture(signs, vUv);
		if (ink.a < 0.02) discard;
		vec3 c = ink.rgb * vColor * (vExtra.x + 0.7 * townLight(vWorld, n));
		gl_FragColor = vec4(haze(c, vWorld), ink.a);
	}
`;
const LEAF = /* glsl */`
	${HEAD}
	uniform sampler2D leaves;
	void main() {
		vec4 ink = texture(leaves, vUv);
		if (ink.a < 0.5) discard;
		vec3 n = normalize(vFace) * (gl_FrontFacing ? 1.0 : -1.0);
		vec3 light = 0.55 * townLight(vWorld, n) + 0.30 * townLight(vWorld, -n) + 0.22 * townGlow(vWorld) + 0.5 * beam(vWorld, n);
		gl_FragColor = vec4(haze(vColor * ink.rgb * light, vWorld), 1.0);
	}
`;
/** 뒤가 비치는 맑은 유리. 비친 빛만 더하고 뒤는 조금 어둡게 한다. */
const PANE = /* glsl */`
	${HEAD}
	void main() {
		vec3 n = normalize(vFace);
		vec3 ray = vWorld - cameraPosition;
		float far = length(ray);
		ray /= far;
		if (dot(ray, n) > 0.0) n = -n;
		vec3 back = reflect(ray, n);
		float f = 0.06 + 0.94 * pow(1.0 - abs(dot(ray, n)), 5.0);
		vec3 seen = townGlow(vWorld + back * 7.0) * 1.4 + airLight(back);
		gl_FragColor = vec4(seen * f * exp(-far * 0.0044), min(f + 0.10, 1.0));
	}
`;
const BULB = /* glsl */`
	${HEAD}
	void main() { gl_FragColor = vec4(haze(vColor, vWorld), 1.0); }
`;

/** 부채꼴 은행잎이 모인 다발 네 가지. */
function leafSheet() {
	const roll = dice(4242);
	const [W, H] = [1024, 256];
	const canvas = document.createElement('canvas');
	canvas.width = W;
	canvas.height = H;
	const g = canvas.getContext('2d');
	for (let c = 0; c < 4; c++) {
		for (let i = 0; i < 34; i++) {
			const [a, far] = [roll() * 6.283, 92 * Math.sqrt(roll())];
			g.save();
			g.translate(c * 256 + 128 + Math.cos(a) * far, 128 + Math.sin(a) * far);
			g.rotate(roll() * 6.283);
			const r = roll.between(20, 31);
			const v = Math.floor(roll.between(150, 255));
			g.fillStyle = `rgb(${v},${v},${v})`;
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
	const sheet = new THREE.CanvasTexture(canvas);
	sheet.anisotropy = 8;
	return sheet;
}

/** 도시를 짓는다. group은 화면에 놓을 것, lights는 빛의 목록, follow(s)는 달린 만큼 도시를 옮긴다. */
export function buildCity() {
	const plan = town();
	const [signs, rooms] = [makeSigns(), makeRooms()];
	const maker = new Builder(signs, rooms);
	for (const lot of plan.lots) maker.building(lot);
	maker.backdrop(dice(88));
	for (const lamp of plan.lamps) (lamp.side < 0 ? maker.tallLamp(lamp) : maker.lowLamp(lamp));
	for (const tree of plan.trees) maker.tree(tree);
	for (const thing of plan.things) maker.thing(thing);
	for (const person of plan.people) maker.person(person);

	const ink = (fragmentShader, uniforms = {}, more = {}) => new THREE.ShaderMaterial({ vertexShader: VERTEX, fragmentShader, uniforms: { ...shared, ...uniforms }, side: THREE.DoubleSide, ...more });
	const rects = (names) => names.map((name) => new THREE.Vector4(...rooms.rect(name)));
	const inks = {
		solid: ink(SOLID),
		window: ink(WINDOW),
		room: ink(ROOM, { rooms: { value: rooms.texture }, roomAt: { value: rects(ROOM_KINDS) }, frontAt: { value: rects(ROOM_KINDS.map((k) => `front-${FRONT_OF[k] ?? FRONT_KINDS[0]}`)) } }),
		sign: ink(SIGN, { signs: { value: signs.texture } }),
		film: ink(FILM, { signs: { value: signs.texture } }, { transparent: true, depthWrite: false }),
		leaf: ink(LEAF, { leaves: { value: leafSheet() } }),
		pane: ink(PANE, {}, { transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor }),
		bulb: ink(BULB),
	};
	const group = new THREE.Group();
	const laps = [-1, 0, 1].map(() => new THREE.Group());
	let triangles = 0;
	maker.chunks.forEach((chunk, i) => {
		triangles += chunk.triangles;
		const parts = Object.entries(chunk.build()).map(([name, geometry]) => [name, mergeVertices(geometry, 1e-4)]);  // 겹친 꼭짓점을 합쳐 빨리 그린다
		for (const lap of laps) {
			const block = new THREE.Group();
			block.userData.from = (i * LAP) / CHUNKS;
			block.add(...parts.map(([name, geometry]) => new THREE.Mesh(geometry, inks[name])));
			lap.add(block);
		}
	});
	for (const lap of laps) group.add(lap);
	return {
		group, lights: maker.lights, triangles, signs, rooms,
		follow(s) {
			const at = Math.floor(s / LAP);
			laps.forEach((lap, i) => {
				const n = at + i - 1;
				lap.position.set(n * LAP_SHIFT.x, 0, n * LAP_SHIFT.z);
				for (const block of lap.children) {
					const from = n * LAP + block.userData.from - s;
					block.visible = from + LAP / CHUNKS > -75 && from < VIEW + 15;
				}
			});
		},
	};
}
export { CROSS };
