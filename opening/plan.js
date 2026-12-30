// 거리의 배치도: 건물, 가게, 간판, 가로등, 나무, 사람의 자리. 그리는 일은 city.js가 맡는다.
// 씨앗이 고정돼 있어 언제 불러도 같은 거리가 나오고, 한 바퀴(LAP)마다 되풀이된다.
import { LAP } from './drive.js';
import { dice } from './kit.js';
import { SHOPS } from './signs.js';

/** 가운데 선에서 건물 앞면까지. */
export const FRONT = 16.2;
/** 보도의 높이. */
export const STEP = 0.15;
/** 1층 천장까지의 높이. */
export const BASE = 4.25;
/** 건널목 가운데 자리. */
export const CROSS = 339;
/** 버스 정류장 자리(오른쪽). */
export const STOP = 168;
/** 왼쪽 큰 가로등과 오른쪽 낮은 등의 간격. 한 바퀴에 딱 나눠떨어진다. */
export const TALL = { gap: 28, first: 13, lateral: -11.35, height: 9, reach: 2.6 };
export const LOW = { gap: 20, first: 9, lateral: 11.45, height: 4.7, reach: 0 };

const SKINS = ['brick', 'tile', 'panel', 'glass', 'plaster'];
const TONES = {
	brick: ['7a3b2a', '8c4a34', '6a3428', '9a6a4c'],
	tile: ['b9b2a2', 'a7aaa6', 'c4b69c', '8f9896'],
	panel: ['6f757a', '8a8680', '4e5458', '9b9184'],
	glass: ['3c4247', '2f3a40', '4a4a4c'],
	plaster: ['c0b8a6', 'a89c88', 'b4a9a0', '8d9a94'],
};
const STREET = SHOPS.map((s, i) => i).filter((i) => !SHOPS[i].upstairs);
const UPPER = SHOPS.map((s, i) => i).filter((i) => SHOPS[i].upstairs);

/** 최근에 고른 것은 빼고 고르는 주머니. closing이면 한 바퀴의 끝이라 맨 처음에 고른 것도 뺀다. */
function bag(list, roll, memory) {
	const recent = [];
	const opening = [];
	return (closing) => {
		const pick = roll.pick(list.filter((x) => !recent.includes(x) && !(closing && opening.includes(x))));
		recent.push(pick);
		if (recent.length > memory) recent.shift();
		if (opening.length < 6) opening.push(pick);
		return pick;
	};
}

/** 높은 간판일수록 어둡게 해서 화면 위쪽을 비운다. */
const dim = (y) => Math.min(1, Math.max(0.12, 1.42 - y * 0.115));

function lotsOn(side, roll) {
	const street = bag(STREET, roll, 12);
	const upper = bag(UPPER, roll, 9);
	const lots = [];
	let s = 0;
	while (s < LAP - 6) {
		const width = roll.between(9.5, 17);
		const alley = roll.chance(0.2) ? roll.between(3, 4.6) : 0;
		lots.push({ side, from: s, to: s + width, alley });
		s += width + alley;
	}
	const fit = LAP / s;  // 마지막 건물이 첫 건물과 맞닿게 늘이거나 줄인다
	return lots.map((lot, i) => {
		const [from, to] = [lot.from * fit, (lot.from + (lot.to - lot.from)) * fit];
		const width = to - from;
		const skin = roll.pick(SKINS);
		const floors = side > 0 ? roll.pick([3, 4, 4, 5, 5, 6]) : roll.pick([4, 5, 5, 6, 7, 8]);
		const floor = roll.between(3.3, 3.6);
		const height = BASE + (floors - 1) * floor;

		// 1층: 가게 한두 칸이나 세 칸, 그 사이에 위층으로 오르는 문
		const count = width > 14 ? 3 : 2;
		const door = 1.7;
		const bay = (width - door - 0.5) / count;
		const slot = Math.floor(roll() * (count + 1));
		const bays = [];
		let at = from + 0.25;
		for (let k = 0; k <= count; k++) {
			if (k === slot) {
				bays.push({ shop: null, from: at, to: at + door, seed: roll() });
				at += door;
			}
			if (k === count) break;
			const open = roll.chance(0.9);
			bays.push({ shop: street(to > LAP * 0.88), from: at, to: at + bay, open, awning: roll.chance(0.24), seed: roll() });
			at += bay;
		}

		const tenants = [];
		for (let f = 1; f < floors; f++) tenants.push(roll.chance(f < 4 ? 0.86 : 0.45) ? upper() : null);

		const boards = bays.filter((b) => b.shop !== null).map((b) => ({ shop: b.shop, from: b.from + 0.08, to: b.to - 0.08, y: 3.66, h: 0.94, power: b.open ? roll.between(0.85, 1.15) : 0, ground: true }));
		tenants.forEach((shop, k) => {
			const y = BASE + k * floor + 0.26;
			if (shop === null || y > 13.5 || !roll.chance(0.78)) return;
			const wide = Math.min(width - 0.8, roll.between(4.6, 7.4));
			const left = from + 0.4 + roll() * (width - 0.8 - wide);
			boards.push({ shop, from: left, to: left + wide, y, h: 0.98, power: roll.chance(0.88) ? dim(y) * roll.between(0.75, 1.1) : 0 });
		});

		// 길 쪽으로 튀어나온 세로 간판
		const blades = [];
		const names = [...tenants.filter((t) => t !== null), ...bays.filter((b) => b.open).map((b) => b.shop)];
		const columns = [from + 0.35, ...(width > 11 && roll.chance(0.6) ? [to - 0.35] : [])];
		for (const s of columns) {
			let y = roll.between(4.5, 5);
			for (let k = 0; k < 4 && names.length; k++) {
				const h = roll.between(2.5, 3.5);
				if (y + h > Math.min(height - 0.4, 14.2) || roll.chance(0.1 + 0.12 * k)) break;
				const shop = names.splice(Math.floor(roll() * names.length), 1)[0];
				const middle = y + h / 2;
				blades.push({ shop, s, y: middle, h, w: h * 0.275, power: roll.chance(0.92) ? dim(middle) * roll.between(0.85, 1.1) : 0 });
				y += h + 0.16;
			}
		}
		return { side, from, to, alley: lot.alley * fit, skin, tone: roll.pick(TONES[skin]), floors, floor, height, bays, tenants, boards, blades, seed: Math.floor(roll() * 1e6), index: i };
	});
}

const apart = (a, b) => {
	const d = Math.abs(a - b) % LAP;
	return Math.min(d, LAP - d);
};

export function town() {
	const roll = dice(20270101);
	const lots = [...lotsOn(1, roll), ...lotsOn(-1, roll)];
	const lamps = [];
	for (const [side, kind] of [[-1, TALL], [1, LOW]]) {
		for (let s = kind.first; s < LAP; s += kind.gap) lamps.push({ side, s, lateral: kind.lateral, height: kind.height, reach: kind.reach });
	}

	const taken = lamps.map((l) => [l.s, l.lateral, 0.7]);
	const free = (s, lateral, room) => taken.every(([a, b, r]) => Math.sign(b) !== Math.sign(lateral) || Math.hypot(apart(a, s), b - lateral) > r + room);
	const take = (list, item, room) => {
		if (!free(item.s, item.lateral, room)) return false;
		taken.push([item.s, item.lateral, room]);
		list.push(item);
		return true;
	};

	const things = [];
	// 건널목의 신호등과 말뚝, 버스 정류장은 자리가 정해져 있다.
	for (const side of [-1, 1]) {
		take(things, { kind: 'signal', s: CROSS + 3.1, lateral: 11.35 * side, turn: 0, seed: 0.5 }, 0.3);
		for (const k of [-3.6, -2.4, 2.1, 4.2]) take(things, { kind: 'bollard', s: CROSS + k, lateral: 11.3 * side, turn: 0, seed: 0.5 }, 0.12);
	}
	for (let k = -2; k <= 2; k++) taken.push([STOP + k * 1.3, 12.35, 0.9]);
	things.push({ kind: 'stop', s: STOP, lateral: 12.35, turn: 0, seed: 0.5 });

	const people = [];
	const COATS = ['2f3e55', '7c2f2a', 'c9c0ad', '35523d', 'a8793a', '1d2026', '5d5a66', '8b4f63', '6c8794', 'd9d4c6'];
	const walker = (s, lateral, turn, umbrella) => take(people, { s, lateral, turn, coat: roll.pick(COATS), tall: roll.between(1.56, 1.82), umbrella, stride: roll.between(-1, 1), seed: roll() }, 0.3);
	for (const side of [-1, 1]) {
		for (let i = 0; i < 6; i++) walker(CROSS + roll.between(-1.9, 1.7), side * roll.between(11.4, 13.2), (-side * Math.PI) / 2 + roll.between(-0.4, 0.4), roll.chance(0.3));
	}
	for (let i = 0; i < 4; i++) walker(STOP + roll.between(-2.6, 2.6), roll.between(13.4, 14.2), -Math.PI / 2 + roll.between(-0.5, 0.5), false);

	const trees = [];
	for (const [side, gap, first] of [[1, 10, 14], [-1, 9.32, 4]]) {
		for (let s = first; s < LAP; s += gap) {
			if (apart(s, CROSS) < 6 || (side > 0 && apart(s, STOP) < 7)) continue;
			take(trees, { s: s + roll.between(-0.5, 0.5), lateral: side * 11.8, size: roll.between(0.82, 1.12), seed: Math.floor(roll() * 1e6) }, 0.5);
		}
	}

	for (const lot of lots) {
		const { side } = lot;
		const wall = (d) => side * (FRONT - d);
		for (const bay of lot.bays) {
			const middle = (bay.from + bay.to) / 2;
			if (apart(middle, CROSS) < 4.4) continue;
			if (bay.shop !== null && bay.open && roll.chance(0.34)) take(things, { kind: 'air', s: bay.from + roll.between(0.5, 1.2), lateral: wall(roll.between(1.6, 2.4)), turn: 0, shop: bay.shop, seed: roll() }, 0.42);
			if (bay.shop !== null && bay.open && roll.chance(0.4)) take(things, { kind: 'board', s: bay.to - roll.between(0.6, 1.4), lateral: wall(roll.between(1.1, 1.8)), turn: roll.between(-0.3, 0.3), shop: bay.shop, seed: roll() }, 0.4);
			if (roll.chance(0.3)) take(things, { kind: 'pot', s: bay.to - 0.35, lateral: wall(0.5), turn: roll() * 3, seed: roll() }, 0.35);
			if (bay.shop === null && roll.chance(0.42)) take(things, { kind: 'vending', s: bay.to + 0.45, lateral: wall(0.5), turn: 0, seed: roll() }, 0.55);
			if (roll.chance(0.26)) take(things, { kind: 'scooter', s: middle + roll.between(-1, 1), lateral: side * roll.between(12.5, 12.9), turn: roll.between(0.9, 1.6) * side, seed: roll() }, 0.75);
		}
	}
	for (let s = 30; s < LAP; s += 47) for (const side of [-1, 1]) if (apart(s, CROSS) > 8) take(things, { kind: 'cabinet', s: s + 6 * side, lateral: 11.75 * side, turn: 0, seed: roll() }, 0.75);
	for (let s = 20; s < LAP; s += 33) for (const side of [-1, 1]) if (apart(s, CROSS) > 8) take(things, { kind: 'bin', s: s + 3 * side, lateral: 11.5 * side, turn: 0, seed: roll() }, 0.35);
	for (let i = 0; i < 64; i++) {
		const [side, s] = [roll.chance(0.55) ? 1 : -1, roll() * LAP];
		if (apart(s, CROSS) < 4 || (side > 0 && apart(s, STOP) < 4)) continue;
		const lateral = side * roll.between(12.7, 14.9);
		if (walker(s, lateral, roll.chance(0.5) ? 0 : Math.PI, roll.chance(0.22)) && roll.chance(0.4)) walker(s + 0.15, lateral + 0.72 * side, people.at(-1).turn, false);
	}
	return { lots, lamps, trees, things, people };
}
