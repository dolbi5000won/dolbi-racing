// 움직임 시험: node --test
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import * as drive from './drive.js';

const { DURATION, LAP, LANES, CURB, SIZES } = drive;
const times = Array.from({ length: DURATION * 30 }, (_, i) => i / 30);
const near = (a, b, gap, what) => assert.ok(Math.abs(a - b) <= gap, `${what}: ${a} 와 ${b}`);

/** 세상의 한 점이 화면의 어디에 보이는지. 왼쪽 위가 (0, 0), 오른쪽 아래가 (1, 1). */
function onScreen(cam, [x, y, z], aspect = 16 / 9) {
	const [sy, cy, sp, cp] = [Math.sin(cam.yaw), Math.cos(cam.yaw), Math.sin(cam.pitch), Math.cos(cam.pitch)];
	const forward = [sy * cp, sp, -cy * cp];
	const right = [cy, 0, sy];
	const up = [-sy * sp, cp, cy * sp];
	const d = [x - cam.x, y - cam.y, z - cam.z];
	const dot = (v) => v[0] * d[0] + v[1] * d[1] + v[2] * d[2];
	const tall = Math.tan((cam.fov * Math.PI) / 360) * dot(forward);
	return [0.5 + dot(right) / tall / aspect / 2, 0.5 - dot(up) / tall / 2];
}

/** 길을 따라 잰 상자끼리의 틈. 겹치면 음수다. */
function gap(a, b) {
	const [la, wa] = SIZES[a.look];
	const [lb, wb] = SIZES[b.look];
	return Math.max(Math.abs(a.s - b.s) - (la + lb) / 2, Math.abs(a.lateral - b.lateral) - (wa + wb) / 2);
}

test('같은 시간을 넣으면 언제나 같은 자리가 나온다', () => {
	const look = (t) => JSON.stringify([drive.hero(t), drive.traffic(t), drive.camera(t)]);
	const first = look(7.3);
	look(2.1);
	look(19.9);
	assert.equal(look(7.3), first);
});

test('drive.js는 시계도 난수도 다른 파일도 쓰지 않는다', () => {
	const code = readFileSync(new URL('./drive.js', import.meta.url), 'utf8');
	assert.doesNotMatch(code, /Math\.random|Date|performance|^\s*import|require\(/m);
});

test('길은 방향대로 이어지고 한 바퀴마다 같은 모양이 되풀이된다', () => {
	for (let s = -100; s < LAP + 100; s += 7) {
		const a = drive.road(s - 0.05);
		const b = drive.road(s + 0.05);
		const here = drive.road(s);
		near((b.x - a.x) / 0.1, Math.sin(here.heading), 2e-3, `${s}m 가로 방향`);
		near((b.z - a.z) / 0.1, -Math.cos(here.heading), 2e-3, `${s}m 세로 방향`);
		const next = drive.road(s + LAP);
		near(next.x - here.x, drive.LAP_SHIFT.x, 1e-6, `${s}m 되풀이 x`);
		near(next.z - here.z, drive.LAP_SHIFT.z, 1e-6, `${s}m 되풀이 z`);
		near(next.heading, here.heading, 1e-9, `${s}m 되풀이 방향`);
	}
});

test('끝과 처음이 이어진다', () => {
	const a = drive.hero(0);
	const b = drive.hero(DURATION);
	near(b.s - a.s, LAP, 1e-6, '달린 거리');
	for (const key of ['lateral', 'heading', 'speed', 'steer', 'roll', 'pitch', 'bounce']) near(a[key], b[key], 1e-6, key);
	const c = drive.camera(0);
	const d = drive.camera(DURATION);
	near(d.x - c.x, drive.LAP_SHIFT.x, 1e-6, '카메라 x');
	near(d.z - c.z, drive.LAP_SHIFT.z, 1e-6, '카메라 z');
	for (const key of ['y', 'yaw', 'pitch', 'fov']) near(c[key], d[key], 1e-6, `카메라 ${key}`);
	const list = (cars, from) => cars.map((c) => [c.look, c.paint, (c.s - from).toFixed(4), c.lateral.toFixed(4)].join(' ')).sort();
	assert.deepEqual(list(drive.traffic(DURATION), b.s), list(drive.traffic(0), a.s));
});

test('속도는 급하게 바뀌지 않고 시속 80~125km 사이다', () => {
	for (const t of times) {
		const speed = drive.hero(t).speed;
		assert.ok(speed > 80 / 3.6 && speed < 125 / 3.6, `${t}초 ${speed * 3.6}km/h`);
		near((drive.hero(t + 0.01).s - drive.hero(t - 0.01).s) / 0.02, speed, 0.05, `${t}초의 속도와 거리`);
	}
});

test('랠리카는 차선을 네 번 넘게 바꾸고 나머지 시간에는 차선 가운데를 달린다', () => {
	let changes = 0;
	let lane = -1;
	let centred = 0;
	for (const t of times) {
		const { lateral } = drive.hero(t);
		const now = LANES.findIndex((l) => Math.abs(l - lateral) < 0.25);
		if (now >= 0) {
			centred += 1;
			if (lane >= 0 && now !== lane) changes += 1;
			lane = now;
		}
		assert.ok(lateral > LANES[0] - 0.4 && lateral < LANES[2] + 0.4, `${t}초 ${lateral}m`);
	}
	assert.ok(changes >= 4, `차선 바꾸기 ${changes}번`);
	assert.ok(centred > times.length * 0.6, `차선 가운데 ${centred}/${times.length}`);
});

test('랠리카는 다른 차와 부딪히지 않는다', () => {
	for (const t of times) {
		const me = { ...drive.hero(t), look: 'hero' };
		for (const car of drive.traffic(t)) assert.ok(gap(me, car) > 0.7, `${t}초에 ${car.id}와 ${gap(me, car)}m`);
	}
});

test('다른 차끼리도 부딪히지 않고 자기 쪽 길로만 다닌다', () => {
	for (const t of times.filter((_, i) => i % 5 === 0)) {
		const cars = drive.traffic(t);
		cars.forEach((a, i) => {
			assert.ok(a.lateral * a.dir > 0.9 && Math.abs(a.lateral) < CURB - 0.9, `${t}초 ${a.id} ${a.lateral}m`);
			for (const b of cars.slice(i + 1)) assert.ok(gap(a, b) > 0.7, `${t}초에 ${a.id}와 ${b.id}`);
		});
	}
});

test('달리는 동안 추월하는 차와 마주 오는 차가 있다', () => {
	const passed = new Set();
	const met = new Set();
	for (const t of times) {
		const me = drive.hero(t);
		for (const car of drive.traffic(t)) if (Math.abs(car.s - me.s) < 3) (car.dir > 0 ? passed : met).add(car.id);
	}
	assert.ok(passed.size >= 5, `추월 ${passed.size}대`);
	assert.ok(met.size >= 8, `마주 온 차 ${met.size}대`);
});

test('카메라는 차 속으로 들어가지 않고 길 위에 있다', () => {
	for (const t of times) {
		const cam = drive.camera(t);
		assert.ok(cam.y > 0.9 && cam.y < 3.5, `${t}초 높이 ${cam.y}`);
		for (const car of [{ ...drive.hero(t), look: 'hero' }, ...drive.traffic(t)]) {
			const [long, wide] = SIZES[car.look];
			const [dx, dz] = [cam.x - car.x, cam.z - car.z];
			const ahead = Math.abs(dx * Math.sin(car.heading) - dz * Math.cos(car.heading)) - long / 2;
			const aside = Math.abs(dx * Math.cos(car.heading) + dz * Math.sin(car.heading)) - wide / 2;
			assert.ok(Math.max(ahead, aside) > 0.45, `${t}초에 ${car.id ?? '랠리카'}와 ${Math.max(ahead, aside)}m`);
		}
	}
});

test('랠리카는 화면 가운데 조금 아래에 있다', () => {
	for (const t of times) {
		const me = drive.hero(t);
		const [x, y] = onScreen(drive.camera(t), [me.x, 0.65, me.z]);
		assert.ok(x > 0.43 && x < 0.57, `${t}초 가로 ${x}`);
		assert.ok(y > 0.56 && y < 0.7, `${t}초 세로 ${y}`);
	}
});

test('지평선이 가운데 가까이에 있어 위쪽에 글자 자리가 남는다', () => {
	for (const t of times) {
		const cam = drive.camera(t);
		const far = 1e6;
		const [, y] = onScreen(cam, [cam.x + Math.sin(cam.yaw) * far, cam.y, cam.z - Math.cos(cam.yaw) * far]);
		assert.ok(y > 0.4 && y < 0.53, `${t}초 지평선 ${y}`);
	}
});

test('한 장면에서 다음 장면으로 튀지 않는다', () => {
	const step = 1 / 240;
	for (let t = 0; t < DURATION; t += 1 / 24) {
		const [a, b, c] = [t - step, t, t + step].map((u) => drive.camera(u));
		const [p, q, r] = [t - step, t, t + step].map((u) => drive.hero(u));
		for (const key of ['yaw', 'pitch', 'x', 'y', 'z']) near(a[key] + c[key], 2 * b[key], 6e-3, `${t}초 카메라 ${key}`);
		for (const key of ['heading', 'lateral', 'roll', 'pitch', 'steer']) near(p[key] + r[key], 2 * q[key], 6e-3, `${t}초 랠리카 ${key}`);
	}
});

test('깜빡이는 옮겨 가는 쪽에 켜진다', () => {
	const sides = { hero: new Set(), other: new Set() };
	for (const t of times) {
		const me = drive.hero(t);
		if (me.blink) {
			sides.hero.add(me.blink);
			assert.equal(Math.sign(drive.hero(t + 1).lateral - me.lateral), me.blink, `${t}초 랠리카`);
		}
		const later = new Map(drive.traffic(t + 0.05).map((c) => [c.id, c]));
		for (const car of drive.traffic(t)) {
			if (!car.blink) continue;
			sides.other.add(car.blink);
			// 마주 오는 차의 오른쪽은 lateral이 작아지는 쪽이다
			assert.equal(Math.sign((later.get(car.id).lateral - car.lateral) * car.dir), car.blink, `${t}초 ${car.id}`);
		}
	}
	assert.deepEqual([...sides.hero].sort(), [-1, 1]);
	assert.deepEqual([...sides.other].sort(), [-1, 1]);
});
