import assert from 'node:assert/strict';
import { test } from 'node:test';
import { camera, DURATION, hero, LAP_SHIFT } from './drive.js';
import { puffs } from './spray.js';

const times = Array.from({ length: 80 }, (_, i) => (i * DURATION) / 80 + 0.013);

test('같은 시간이면 같은 물보라가 인다', () => {
	for (const t of times) assert.deepEqual(puffs(t), puffs(t));
	assert.ok(puffs(3).length > 20);
});

test('끝의 물보라가 처음의 물보라로 이어진다', () => {
	const [a, b] = [puffs(0.2), puffs(DURATION + 0.2)];
	assert.equal(a.length, b.length);
	a.forEach((p, i) => {
		assert.ok(Math.abs(p.x + LAP_SHIFT.x - b[i].x) < 1e-3 && Math.abs(p.z + LAP_SHIFT.z - b[i].z) < 1e-3, `${i}번`);
		assert.ok(Math.abs(p.size - b[i].size) < 1e-6 && Math.abs(p.alpha - b[i].alpha) < 1e-6, `${i}번`);
	});
});

test('물보라는 뒷바퀴에서 나와 차 뒤에 머물고 카메라에 닿지 않는다', () => {
	for (const t of times) {
		const [me, cam] = [hero(t), camera(t)];
		for (const p of puffs(t)) {
			const back = -((p.x - me.x) * Math.sin(me.heading) - (p.z - me.z) * Math.cos(me.heading));
			assert.ok(back > 1.1 && back < 5, `${t}초 차 뒤로 ${back}m`);
			assert.ok(p.y > 0 && p.y < 0.9, `${t}초 높이 ${p.y}m`);
			assert.ok(Math.hypot(p.x - cam.x, p.y - cam.y, p.z - cam.z) - p.size > 0.8, `${t}초 카메라 앞`);
		}
	}
});

test('물보라는 갑자기 나타나거나 사라지지 않는다', () => {
	const step = 1 / 480;
	for (const t of times) {
		const [now, next] = [t, t + step].map((u) => new Map(puffs(u).map((p) => [p.id, p])));
		for (const [id, p] of now) if (!next.has(id)) assert.ok(p.alpha < 0.03, `${t}초에 ${p.alpha}로 사라짐`);
		for (const [id, p] of next) if (!now.has(id)) assert.ok(p.alpha < 0.12, `${t}초에 ${p.alpha}로 나타남`);
	}
});
