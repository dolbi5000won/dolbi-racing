import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { CURB, LAP } from './drive.js';
import { CROSS, FRONT, town } from './plan.js';
import { SHOPS } from './signs.js';

const plan = town();
const sides = [-1, 1];
const lotsOn = (side) => plan.lots.filter((l) => l.side === side);
/** 한 바퀴를 넘어가는 자리까지 헤아린 두 자리 사이의 거리. */
const apart = (a, b) => {
	const d = Math.abs(a - b) % LAP;
	return Math.min(d, LAP - d);
};

test('몇 번을 불러도 똑같은 거리가 나온다', () => {
	assert.deepEqual(town(), plan);
	for (const file of ['plan.js', 'kit.js', 'signs.js', 'city.js', 'light.js', 'main.js', 'car.js', 'decals.js', 'ground.js', 'sky.js', 'film.js']) {
		assert.doesNotMatch(readFileSync(new URL(file, import.meta.url), 'utf8'), /Math\.random|Date\.now|new Date/, file);
	}
});

test('건물은 길 양쪽을 한 바퀴 빈틈없이 채우고 서로 겹치지 않는다', () => {
	for (const side of sides) {
		const lots = lotsOn(side);
		assert.ok(lots.length > 25, `${lots.length}채뿐이다`);
		lots.forEach((lot, i) => {
			const next = i + 1 < lots.length ? lots[i + 1].from : lots[0].from + LAP;
			const gap = next - lot.to;
			assert.ok(gap > -0.01 && gap < 6, `${lot.to.toFixed(1)}m에서 틈이 ${gap.toFixed(2)}m`);
			assert.ok(lot.to - lot.from > 7);
		});
	}
});

test('골목이 군데군데 있다', () => {
	for (const side of sides) {
		const lots = lotsOn(side);
		const alleys = lots.filter((lot, i) => (lots[i + 1]?.from ?? lots[0].from + LAP) - lot.to > 2.5);
		assert.ok(alleys.length >= 4 && alleys.length <= 14, `골목 ${alleys.length}개`);
	}
});

test('차도 위로는 왼쪽 가로등의 팔 말고 아무것도 나오지 않는다', () => {
	const blades = plan.lots.flatMap((l) => l.blades);
	assert.ok(blades.length > 60);
	for (const b of blades) assert.ok(FRONT - 0.2 - b.w > CURB + 1.5);
	for (const t of [...plan.trees, ...plan.things, ...plan.people]) assert.ok(Math.abs(t.lateral) > CURB + 0.5, `${t.kind ?? '나무나 사람'} ${t.lateral}`);
	for (const lamp of plan.lamps) {
		assert.ok(Math.abs(lamp.lateral) > CURB);
		if (lamp.side > 0) assert.equal(lamp.reach, 0);
		else assert.ok(lamp.height > 7);
	}
});

test('간판은 위로 갈수록 어둡고 15m를 넘지 않는다', () => {
	const mean = (list) => list.reduce((sum, x) => sum + x, 0) / list.length;
	const signs = plan.lots.flatMap((l) => [...l.blades, ...l.boards]);
	for (const s of signs) assert.ok(s.y + s.h / 2 < 15, `${(s.y + s.h / 2).toFixed(1)}m`);
	const [low, high] = [signs.filter((s) => s.y < 6), signs.filter((s) => s.y > 9)];
	assert.ok(low.length > 100 && high.length > 10);
	assert.ok(mean(high.map((s) => s.power)) < 0.5 * mean(low.map((s) => s.power)));
});

test('이웃한 가게는 서로 다른 집이다', () => {
	for (const side of sides) {
		const names = lotsOn(side).flatMap((l) => l.bays.filter((b) => b.shop !== null).map((b) => b.shop));
		names.forEach((shop, i) => {
			for (let k = 1; k <= 5; k++) assert.notEqual(shop, names[(i + k) % names.length], `${SHOPS[shop].name}이 가까이 두 번`);
		});
	}
});

test('건널목 둘레는 비어 있다', () => {
	for (const t of [...plan.trees, ...plan.lamps]) assert.ok(apart(t.s, CROSS) > 3.5, `${t.s}`);
	for (const t of plan.things.filter((x) => x.kind !== 'signal' && x.kind !== 'bollard')) assert.ok(apart(t.s, CROSS) > 3, `${t.kind} ${t.s}`);
});

test('물건과 사람은 서로 겹치지 않는다', () => {
	const all = [...plan.trees, ...plan.things, ...plan.people, ...plan.lamps];
	all.forEach((a, i) => {
		for (const b of all.slice(i + 1)) {
			if (Math.sign(a.lateral) !== Math.sign(b.lateral)) continue;
			const d = Math.hypot(apart(a.s, b.s), a.lateral - b.lateral);
			assert.ok(d > 0.4, `${a.kind ?? '나무'}와 ${b.kind ?? '나무'}가 ${a.s.toFixed(1)}m에서 ${d.toFixed(2)}m`);
		}
	});
});

test('간판에는 지어낸 이름만 쓴다', () => {
	const real = ['현대', '기아', '제네시스', '쌍용', '르노', '쉐보레', '삼성', '엘지', 'LG', '스타벅스', '이디야', '투썸', '메가커피', '빽다방', '씨유', 'CU', 'GS', '지에스', '세븐일레븐', '이마트', '파리바게', '뚜레쥬르', '올리브영', '다이소', '맥도날드', '롯데', '교촌', '비비큐', 'BBQ', 'BHC', '굽네', '본죽', '김밥천국', '던킨', '돌비', '쏘나타', '아반떼', '그랜저', '카카오', '네이버', '배스킨', '노랑통닭', '신한', '국민은행', '우리은행'];
	assert.equal(new Set(SHOPS.map((s) => s.name)).size, SHOPS.length);
	for (const shop of SHOPS) for (const name of real) assert.ok(!`${shop.name} ${shop.tall} ${shop.sub}`.includes(name), `${shop.name}: ${name}`);
	for (const file of ['signs.js', 'decals.js', 'ground.js', 'city.js']) {
		const text = readFileSync(new URL(file, import.meta.url), 'utf8');
		for (const name of real.filter((n) => n.length > 2)) assert.ok(!text.includes(name), `${file}: ${name}`);
	}
});
