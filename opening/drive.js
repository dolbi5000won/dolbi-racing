// 달리는 장면의 모든 움직임: 길, 속도, 차선 바꾸기, 다른 차, 카메라.
// 시간(초)만 넣으면 언제나 같은 자리가 나온다. 시계도 난수도 쓰지 않는다.
//
// 자리는 길을 따라 잰 거리 s(m)와 가운데 선에서 오른쪽으로 잰 거리 lateral(m)로 정한다.
// 방향(heading)은 -z 쪽이 0이고 오른쪽으로 돌면 커진다. 앞은 (sin, 0, -cos), 오른쪽은 (cos, 0, sin)이다.

/** 한 바퀴의 길이(초). 끝과 처음이 이어지므로 되풀이해 틀 수 있다. */
export const DURATION = 20;
/** 한 바퀴 동안 랠리카가 달리는 거리(m). 거리의 모습도 이만큼마다 되풀이된다. */
export const LAP = 560;
/** 오른쪽 길의 차선 가운데. 마주 오는 쪽은 부호만 반대다. */
export const LANES = [1.95, 5.25, 8.55];
/** 가운데 선에서 보도까지의 거리. */
export const CURB = 10.7;
/** 차의 길이, 폭, 높이(m). */
export const SIZES = {
	hero: [4.14, 1.92, 1.4], sedan: [4.14, 1.9, 1.32], coupe: [4.14, 1.9, 1.24], compact: [4.1, 1.76, 1.46],
	suv: [4.1, 1.88, 1.62], bus: [10.9, 2.5, 3.15], truck: [5.1, 1.84, 2.2],
};

const TAU = Math.PI * 2;
/** 한 바퀴에 n번 오르내리는 물결. */
const wave = (t, n, phase = 0) => Math.sin(TAU * ((n * t) / DURATION + phase));
/** 처음과 끝에서 속도와 가속도가 0인 0~1 이음. */
const ease = (x) => {
	const u = Math.min(Math.max(x, 0), 1);
	return u * u * u * (u * (u * 6 - 15) + 10);
};
const wrap = (t, span) => t - Math.floor(t / span) * span;

// ---- 길 ----

const bend = (s) => 0.115 * Math.sin((TAU * s) / LAP) + 0.05 * Math.sin((2 * TAU * s) / LAP + 1.1);
const STEPS = 4096;
const track = [[0, 0]];
for (let i = 0; i < STEPS; i++) {
	const h = LAP / STEPS;
	const [a, b, c] = [bend(i * h), bend((i + 0.5) * h), bend((i + 1) * h)];
	const [x, z] = track[i];
	track.push([
		x + (h / 6) * (Math.sin(a) + 4 * Math.sin(b) + Math.sin(c)),
		z - (h / 6) * (Math.cos(a) + 4 * Math.cos(b) + Math.cos(c)),
	]);
}
/** 한 바퀴를 달리면 세상이 이만큼 옮겨진다. */
export const LAP_SHIFT = { x: track[STEPS][0], z: track[STEPS][1] };

/** 길 가운데 선의 자리와 방향. */
export function road(s) {
	const lap = Math.floor(s / LAP);
	const at = ((s - lap * LAP) / LAP) * STEPS;
	const i = Math.min(Math.floor(at), STEPS - 1);
	const [p, q] = [track[i], track[i + 1]];
	return {
		x: lap * LAP_SHIFT.x + p[0] + (q[0] - p[0]) * (at - i),
		z: lap * LAP_SHIFT.z + p[1] + (q[1] - p[1]) * (at - i),
		heading: bend(s),
	};
}

/** 가운데 선에서 lateral만큼 오른쪽으로 떨어진 자리. */
export function place(s, lateral) {
	const p = road(s);
	return { x: p.x + Math.cos(p.heading) * lateral, z: p.z + Math.sin(p.heading) * lateral, heading: p.heading };
}

// ---- 랠리카 ----

const distance = (t) => (LAP * t) / DURATION + 6.4 * wave(t, 1, 0.42) + 1.7 * wave(t, 2, 0.1);
/** 차선 바꾸기: [시작 시각, 걸리는 시간, 옮기는 차선 수]. 다 더하면 0이다. */
const MOVES = [[1.1, 1.9, -1], [4.4, 1.9, 1], [12.3, 1.9, 1], [16.2, 1.9, -1]];
const lane = (t) => {
	const u = wrap(t, DURATION);
	return MOVES.reduce((x, [from, long, step]) => x + step * (LANES[1] - LANES[0]) * ease((u - from) / long), LANES[1]);
};
const slope = (f, t, e = 0.02) => (f(t + e) - f(t - e)) / (2 * e);
const curve = (f, t, e = 0.05) => (f(t + e) - 2 * f(t) + f(t - e)) / (e * e);
/** 코가 먼저 돌고 차가 따라간다. */
const nose = (t) => 1.35 * Math.atan(slope(lane, t + 0.09) / slope(distance, t));

/** 랠리카. roll은 오른쪽으로, pitch는 앞이 들리는 쪽으로 기울 때 커진다. blink는 켜진 깜빡이로 오른쪽이 1, 왼쪽이 -1이다. */
export function hero(t) {
	const s = distance(t);
	const speed = slope(distance, t);
	const lateral = lane(t);
	const turn = (speed * (bend(s + 0.5) - bend(s - 0.5))) / 1;
	const aside = curve(lane, t) + speed * turn;
	const signal = MOVES.find(([from, long]) => wrap(t, DURATION) > from - 0.7 && wrap(t, DURATION) < from + long * 0.75);
	return {
		...place(s, lateral),
		heading: bend(s) + nose(t),
		s, lateral, speed,
		steer: 3 * Math.atan((2.5 * (slope(nose, t) + turn)) / speed),
		roll: -0.0058 * aside + 0.0035 * wave(t, 31, 0.3) + 0.002 * wave(t, 47),
		pitch: 0.007 * curve(distance, t) + 0.003 * wave(t, 37, 0.6) + 0.0016 * wave(t, 59, 0.2),
		bounce: 0.005 * wave(t, 41, 0.15) + 0.003 * wave(t, 67, 0.7),
		wheel: (s / LAP) * 270 * TAU,
		blink: signal && wrap(t * 1.6, 1) < 0.55 ? signal[2] : 0,
	};
}

// ---- 다른 차 ----

// 다른 차는 랠리카의 절반 속도로 달린다. 그래서 같은 차를 반 바퀴 간격으로 두 대씩 두면
// 한 바퀴 뒤에 서로의 자리로 옮겨 가 끝과 처음이 이어진다.
// [차, 색, 방향, 차선, 0초의 자리, 물결의 위상]
const CARS = [
	['coupe', 'teal', 1, 2, 6, 0.1], ['sedan', 'silver', 1, 1, 52, 0.35], ['compact', 'cream', 1, 2, 84, 0.6],
	['compact', 'red', 1, 0, 108, 0.8], ['bus', 'blue', 1, 2, 146, 0.25], ['sedan', 'black', 1, 0, 183, 0.5],
	['suv', 'graphite', 1, 1, 212, 0.05], ['truck', 'white', 1, 0, 266, 0.7],
	['coupe', 'white', -1, 2, 18, 0.45], ['sedan', 'cab', -1, 0, 44, 0.9], ['suv', 'white', -1, 1, 78, 0.2],
	['bus', 'green', -1, 2, 122, 0.55], ['compact', 'silver', -1, 0, 160, 0.3], ['sedan', 'navy', -1, 1, 204, 0.75],
	['truck', 'blue', -1, 0, 243, 0.15],
];
const HALF = 2 * DURATION;
const cruise = (car, u) => car[4] + (car[2] * LAP * u) / HALF + 2.2 * Math.sin(TAU * (u / HALF + car[5]));
const drift = (car, u) => {
	const hop = car[1] === 'navy' ? ease((u - 9) / 2.6) - ease((u - 29) / 2.6) : 0;  // 바깥 차선으로 갔다가 돌아온다
	return car[2] * (LANES[car[3]] + hop * (LANES[2] - LANES[1]) + 0.07 * Math.sin(TAU * ((3 * u) / HALF + car[5])));
};

/** 랠리카의 70m 뒤부터 한 바퀴 앞까지에 있는 다른 차들. */
export function traffic(t) {
	const from = distance(t) - 70;
	return CARS.flatMap((car, i) => [0, 1].map((copy) => {
		const u = wrap(t + copy * DURATION, HALF);
		const raw = cruise(car, u);
		const s = raw + LAP * Math.ceil((from - raw) / LAP);
		const lateral = drift(car, u);
		const speed = Math.abs(slope((v) => cruise(car, v), u));
		const aside = slope((v) => drift(car, wrap(v, HALF)), u) / speed;
		const turns = car[0] === 'bus' || car[0] === 'truck' ? 180 : 270;
		return {
			...place(s, lateral),
			heading: bend(s) + (car[2] < 0 ? Math.PI - aside : aside),
			id: `${i}-${copy}`, look: car[0], paint: car[1], dir: car[2],
			s, lateral, speed,
			wheel: (cruise(car, u) / LAP) * turns * TAU * car[2],
			blink: Math.abs(aside) > 0.012 && wrap(t * 1.5, 1) < 0.55 ? Math.sign(aside) * car[2] : 0,
		};
	}));
}

// ---- 카메라 ----

/** 랠리카를 뒤따르는 카메라. 차가 늘 화면 가운데 조금 아래에 오도록 바라보는 방향을 거꾸로 셈한다. */
export function camera(t, aspect = 16 / 9) {
	const me = hero(t);
	const far = 7.0 + 0.45 * wave(t, 1, 0.2) + 0.2 * wave(t, 2, 0.55);
	const orbit = -0.25 * wave(t, 1);
	const lag = (lane(t - 0.1) + lane(t - 0.25) + lane(t - 0.4)) / 3;
	const at = place(me.s - far * Math.cos(orbit), lag + far * Math.sin(orbit));
	const y = 1.56 + 0.16 * wave(t, 2, 0.8) + 0.004 * wave(t, 43, 0.4);
	const fov = 42 + 0.55 * (me.speed - LAP / DURATION);
	const tall = Math.tan((fov * Math.PI) / 360);
	const [dx, dz] = [me.x - at.x, me.z - at.z];
	const [aside, below] = [0.05 * wave(t, 1, 0.5), 0.27];
	return {
		x: at.x, y, z: at.z, fov,
		yaw: Math.atan2(dx, -dz) - Math.atan(aside * tall * aspect) + 0.0012 * wave(t, 23) + 0.0007 * wave(t, 53, 0.3),
		pitch: Math.atan2(0.65 - y, Math.hypot(dx, dz)) + Math.atan(below * tall) + 0.0009 * wave(t, 29, 0.7),
		roll: 0.12 * me.roll + 0.004 * wave(t, 1, 0.35),
	};
}
