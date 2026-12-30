// 게임의 차를 three.js로 옮겨 그린다. 모양은 scripts/car_model.gd와 같고 면을 더 잘게 나눴다.
// 모두 직접 디자인한 가상의 차다. 앞은 -z, 원점은 바닥에서 0.507m 위다.
import { Batch, add, apply, at, clamp, cross, dot, inside, len, lerp, mix, mul, norm, smooth, sub } from './kit.js';

export const RIDE = 0.507;
export const WHEELS = { x: 0.78, y: 0.33, z: [-1.25, 1.25] };
const WHEEL_Y = -0.177;
const AXLES = [-1.25, 1.25];
const ARCH = 0.385;
const CORNER = 0.05;
const TAU = Math.PI * 2;

// [재질, 색]
const MAIN = ['paint', 'ffffff'];
const ACCENT = ['accent', 'ffffff'];
const TRIM = ['matte', '1c1e22'];
const SEAM = ['matte', '0c0d10'];
const RUBBER = ['matte', '19191a'];
const FLAP = ['matte', '93261c'];
const PLATE = ['matte', 'f0efe8'];
const DARK = ['matte', '0a0b0e'];
const STEEL = ['metal', 'a3a7ab'];
const CHROME = ['metal', 'e2e6ea'];
const GOLD = ['metal', 'd9a441'];
const GLASS = ['glass', 'ffffff'];
const HEAD = ['head', 'ffffff'];
const TAIL = ['tail', 'ffffff'];
const LENS = ['lens', '7a0a10'];
const AMBER = ['amber', 'ffffff'];

export const STYLES = {
	hatch: {
		number: '7', doors: 2,
		body: [
			[-1.98, 0.66, 0.6, -0.16, 0.06], [-1.84, 0.78, 0.73, -0.25, 0.17], [-1.25, 0.83, 0.78, -0.25, 0.27],
			[-0.72, 0.83, 0.79, -0.25, 0.34], [0.9, 0.84, 0.79, -0.25, 0.38], [1.58, 0.84, 0.77, -0.25, 0.4],
			[1.88, 0.8, 0.72, -0.2, 0.38], [1.96, 0.74, 0.68, -0.1, 0.3]],
		base: [[0.7, 0.35, -0.8], [0.74, 0.37, 0.1], [0.74, 0.38, 0.85], [0.68, 0.4, 1.62]],
		roof: [[0.55, 0.78, -0.12], [0.58, 0.82, 0.2], [0.58, 0.82, 0.85], [0.54, 0.78, 1.18]],
		wing: [0.93, 1.34], pods: 4, scoop: true, lamp: 0.03, tail: 0.18,
	},
	sedan: {
		doors: 4,
		body: [
			[-1.98, 0.68, 0.62, -0.18, 0.02], [-1.84, 0.8, 0.75, -0.27, 0.13], [-1.25, 0.85, 0.79, -0.27, 0.23],
			[-0.72, 0.85, 0.8, -0.27, 0.3], [0.8, 0.86, 0.8, -0.27, 0.36], [1.4, 0.86, 0.79, -0.27, 0.41],
			[1.88, 0.82, 0.76, -0.22, 0.43], [1.96, 0.76, 0.71, -0.12, 0.36]],
		base: [[0.71, 0.31, -0.72], [0.75, 0.33, 0.06], [0.75, 0.36, 0.72], [0.68, 0.4, 1.36]],
		roof: [[0.53, 0.73, -0.02], [0.56, 0.77, 0.22], [0.56, 0.77, 0.62], [0.52, 0.73, 0.86]],
		lamp: 0.0, tail: 0.22,
	},
	coupe: {
		doors: 2,
		body: [
			[-1.98, 0.66, 0.6, -0.18, -0.02], [-1.84, 0.79, 0.72, -0.27, 0.1], [-1.25, 0.86, 0.77, -0.27, 0.23],
			[-0.62, 0.84, 0.77, -0.27, 0.28], [0.8, 0.85, 0.78, -0.27, 0.33], [1.4, 0.88, 0.79, -0.27, 0.38],
			[1.86, 0.84, 0.75, -0.22, 0.38], [1.96, 0.77, 0.7, -0.12, 0.3]],
		base: [[0.7, 0.27, -0.58], [0.73, 0.3, 0.2], [0.73, 0.33, 0.8], [0.62, 0.38, 1.74]],
		roof: [[0.5, 0.66, 0.1], [0.53, 0.7, 0.34], [0.53, 0.7, 0.62], [0.48, 0.66, 0.84]],
		lamp: -0.02, tail: 0.17,
	},
	compact: {
		doors: 4,
		body: [
			[-1.96, 0.7, 0.67, -0.18, 0.18], [-1.86, 0.75, 0.72, -0.25, 0.25], [-1.25, 0.78, 0.74, -0.25, 0.29],
			[-0.85, 0.78, 0.75, -0.25, 0.32], [0.9, 0.78, 0.75, -0.25, 0.34], [1.58, 0.78, 0.74, -0.25, 0.34],
			[1.86, 0.76, 0.72, -0.22, 0.32], [1.94, 0.72, 0.69, -0.14, 0.28]],
		base: [[0.69, 0.32, -0.86], [0.71, 0.33, 0.02], [0.71, 0.33, 0.86], [0.67, 0.34, 1.8]],
		roof: [[0.58, 0.87, -0.34], [0.61, 0.91, 0.04], [0.61, 0.91, 0.86], [0.57, 0.87, 1.3]],
		round: true, lamp: 0.06, tail: 0.14,
	},
	suv: {
		doors: 4,
		body: [
			[-1.97, 0.72, 0.68, -0.1, 0.22], [-1.86, 0.8, 0.76, -0.17, 0.32], [-1.25, 0.84, 0.79, -0.17, 0.38],
			[-0.8, 0.84, 0.8, -0.17, 0.42], [0.9, 0.84, 0.8, -0.17, 0.44], [1.58, 0.84, 0.79, -0.17, 0.44],
			[1.84, 0.82, 0.78, -0.14, 0.42], [1.92, 0.78, 0.74, -0.08, 0.38]],
		base: [[0.73, 0.42, -0.84], [0.76, 0.43, 0.02], [0.76, 0.43, 0.86], [0.73, 0.43, 1.84]],
		roof: [[0.62, 1.02, -0.32], [0.65, 1.06, 0.04], [0.65, 1.06, 0.86], [0.62, 1.03, 1.62]],
		round: true, lamp: 0.12, tail: 0.2,
	},
};

/** 차체 둘레의 모양. 정해 둔 단면 사이를 부드럽게 잇는다. */
class Hull {
	memo = new Map();

	constructor(body) {
		this.keys = body.map(([z, low, high, y0, y1]) => [z, low, Math.max(low, high) + 0.03, high, y0, y1]);
	}

	/** [아래 반폭, 가운데 반폭, 위 반폭, 아래 높이, 위 높이] */
	at(z) {
		const id = Math.round(z * 4000);
		if (this.memo.has(id)) return this.memo.get(id);
		const k = this.keys;
		z = clamp(z, k[0][0], k.at(-1)[0]);
		let i = 0;
		while (i < k.length - 2 && z > k[i + 1][0]) i++;
		const span = k[i + 1][0] - k[i][0];
		const t = (z - k[i][0]) / span;
		const [t2, t3] = [t * t, t * t * t];
		const result = [1, 2, 3, 4, 5].map((c) =>
			(2 * t3 - 3 * t2 + 1) * k[i][c] + (t3 - 2 * t2 + t) * this.slope(i, c) * span
			+ (3 * t2 - 2 * t3) * k[i + 1][c] + (t3 - t2) * this.slope(i + 1, c) * span);
		this.memo.set(id, result);
		return result;
	}

	slope(i, c) {
		const k = this.keys;
		if (i === 0 || i === k.length - 1) return 0;
		const before = (k[i][c] - k[i - 1][c]) / (k[i][0] - k[i - 1][0]);
		const after = (k[i + 1][c] - k[i][c]) / (k[i + 1][0] - k[i][0]);
		return before * after <= 0 ? 0 : (2 * before * after) / (before + after);
	}

	/** 옆면의 반폭. 바퀴 둘레는 살짝 부푼다. */
	width(z, y) {
		const k = this.at(z);
		const t = clamp((y - k[3]) / (k[4] - k[3]), 0, 1);
		let w = t < 0.55
			? lerp(k[0], k[1], Math.sin(((t / 0.55) * Math.PI) / 2))
			: lerp(k[1], k[2], 1 - Math.cos((((t - 0.55) / 0.45) * Math.PI) / 2));
		for (const axle of AXLES) w += 0.05 * (1 - smooth(0.42, 0.68, Math.hypot(z - axle, y - WHEEL_Y)));
		return w;
	}

	side(z, y, out = 0) {
		return [this.width(z, y) + out, y, z];
	}

	sideNormal(z, y) {
		const e = 0.01;
		return norm([1, -(this.width(z, y + e) - this.width(z, y - e)) / (2 * e), -(this.width(z + e, y) - this.width(z - e, y)) / (2 * e)]);
	}

	top(z, x) {
		const k = this.at(z);
		const u = x / Math.max(k[2], 0.1);
		const bulge = 0.022 * (1 - smooth(0.26, 0.34, Math.abs(x))) * smooth(-1.9, -1.6, z) * (1 - smooth(-0.95, -0.8, z));
		return k[4] + 0.03 * (1 - u * u) + bulge;
	}

	topNormal(z, x) {
		const e = 0.01;
		return norm([-(this.top(z, x + e) - this.top(z, x - e)) / (2 * e), 1, -(this.top(z + e, x) - this.top(z - e, x)) / (2 * e)]);
	}

	arch(z) {
		for (const axle of AXLES) {
			const d = Math.abs(z - axle);
			if (d <= ARCH) return Math.min(WHEEL_Y + 0.02 + Math.sqrt(ARCH * ARCH - d * d), this.at(z)[4] - CORNER - 0.015);
		}
		return -Infinity;
	}
}

function stations(hull, detail) {
	const zs = [...hull.keys.map((k) => k[0]), -1.965, -1.94, -1.9, 1.91, 1.94];
	const steps = Math.round(26 * detail);
	for (const axle of AXLES) {
		zs.push(axle - ARCH - 0.002, axle + ARCH + 0.002);
		for (let i = 0; i <= steps; i++) zs.push(axle - ARCH * Math.cos((Math.PI * i) / steps));
	}
	zs.sort((a, b) => a - b);
	const result = [];
	for (const z of zs) {
		if (z < hull.keys[0][0] || z > hull.keys.at(-1)[0]) continue;
		if (result.length) {
			const last = result.at(-1);
			if (z - last < 0.0015) continue;
			const fill = Math.floor((z - last) / (0.06 / detail));
			for (let i = 0; i < fill; i++) result.push(lerp(last, z, (i + 1) / (fill + 1)));
		}
		result.push(z);
	}
	return result;
}

const flip = (v, s) => [v[0] * s, v[1], v[2]];

/** 옆면, 둥근 어깨, 보닛과 트렁크로 이어지는 겉판. */
function shell(b, hull, look, rally) {
	const fine = b.detail === 1;
	const rows = fine ? [0, 0.07, 0.14, 0.21, 0.28, 0.35, 0.42, 0.485, 0.55, 0.625, 0.7, 0.775, 0.85, 0.925, 1] : [0, 0.07, 0.14, 0.28, 0.42, 0.55, 0.7, 0.85, 1];
	const bends = fine ? [15, 30, 45, 60, 75, 90] : [30, 60, 90];
	const across = fine ? [0.9, 0.8, 0.7, 0.6, 0.51, 0.42, 0.38, 0.34, 0.255, 0.17, 0.085, 0] : [0.8, 0.6, 0.42, 0.34, 0.17, 0];
	const zs = stations(hull, b.detail);
	let before = null;
	zs.forEach((z, i) => {
		const k = hull.at(z);
		const points = [];
		const normals = [];
		const shoulder = k[4] - CORNER;
		const low = hull.arch(z);
		for (const t of rows) {
			const y = Math.max(lerp(k[3], shoulder, t), low);
			points.push(hull.side(z, y));
			normals.push(hull.sideNormal(z, y));
		}
		const w = points.at(-1)[0];
		const side = normals.at(-1);
		const edge = w - CORNER;
		const up = hull.topNormal(z, edge);
		for (const a of bends) {
			const r = (a * Math.PI) / 180;
			points.push([w - CORNER * (1 - Math.cos(r)), shoulder + Math.sin(r) * (hull.top(z, edge) - shoulder), z]);
			normals.push(norm(add(mul(side, Math.cos(r)), mul(up, Math.sin(r)))));
		}
		for (const u of across) {
			points.push([edge * u, hull.top(z, edge * u), z]);
			normals.push(hull.topNormal(z, edge * u));
		}
		if (before) {
			const middle = (z + zs[i - 1]) / 2;
			for (let r = 0; r < points.length - 1; r++) {
				let ink = MAIN;
				if (r < 2) ink = TRIM;
				else if (r >= rows.length + bends.length - 1) {
					const u = r - (rows.length + bends.length - 1);
					if (middle > look.base[0][2] + 0.04 && middle < look.base[3][2] - 0.03) ink = DARK;  // 창 안쪽
					else if (rally && middle < -0.75 && u >= 6) ink = ACCENT;
				}
				b.use(...ink);
				for (const s of [-1, 1]) {
					b.smooth(flip(before.p[r], s), flip(before.p[r + 1], s), flip(points[r + 1], s), flip(points[r], s),
						flip(before.n[r], s), flip(before.n[r + 1], s), flip(normals[r + 1], s), flip(normals[r], s));
				}
			}
		}
		if (i === 0 || i === zs.length - 1) {
			const n = [0, 0, i === 0 ? -1 : 1];
			b.use(...MAIN);
			for (let r = 0; r < points.length - 1; r++) b.smooth(points[r], points[r + 1], flip(points[r + 1], -1), flip(points[r], -1), n, n, n, n);
		}
		before = { p: points, n: normals };
	});
}

function wheelWells(b, hull) {
	b.use(...DARK).box(at(0, -0.21, 0), [1.25, 0.08, 3.7]);
	const steps = Math.round(26 * b.detail);
	for (const axle of AXLES) {
		for (const s of [-1, 1]) {
			for (let i = 0; i < steps; i++) {
				const [p, rim] = [[], []];
				for (const j of [i, i + 1]) {
					const z = axle - ARCH * 0.999 * Math.cos((Math.PI * j) / steps);
					const y = hull.arch(z);
					p.push(flip(hull.side(z, y, -0.004), s));
					const d = mul(norm([z - axle, y - WHEEL_Y, 0]), 0.028);
					rim.push(flip(hull.side(z, y, 0.012), s), flip(hull.side(z + d[0], y + d[1], 0.004), s));
				}
				const [a, c] = p.map((q) => [0.52 * s, q[1], q[2]]);
				b.use(...DARK).quad(p[0], p[1], c, a);
				b.quad([0.52 * s, -0.16, axle], a, c, [0.52 * s, -0.16, axle]);
				b.use(...TRIM).quad(rim[0], rim[2], rim[3], rim[1]);
				b.quad(p[0], p[1], rim[2], rim[0]);
			}
		}
	}
}

/** 유리창 한 장: 차체 색 틀, 검은 고무, 살짝 볼록한 유리. a-b는 아래쪽, c-d는 위쪽. 틀의 윗모서리를 돌려준다(0은 d, 1은 c). */
function pane(b, a, bb, c, d, frame, bulge) {
	let out = norm(cross(sub(d, a), sub(bb, a)));
	const center = mul(add(add(a, bb), add(c, d)), 0.25);
	if (dot(out, sub(center, [0, 0.3, 0.3])) < 0) out = mul(out, -1);
	const wide = (len(sub(bb, a)) + len(sub(c, d))) / 2;
	const tall = (len(sub(d, a)) + len(sub(c, bb))) / 2;
	const spot = (s, t, push) => add(mix(mix(a, bb, s), mix(d, c, s), t),
		mul(out, push + bulge * 4 * s * (1 - s) * (0.4 + 0.6 * 4 * t * (1 - t))));
	const [steps, tiers] = [Math.round(12 * b.detail), Math.round(6 * b.detail)];
	const ring = (m0, m1, push0, push1) => {
		const [s0, s1, t0, t1] = [m0 / wide, m1 / wide, m0 / tall, m1 / tall];
		for (let i = 0; i < steps; i++) {
			const [p, q] = [i / steps, (i + 1) / steps];
			for (const e of [0, 1]) {
				const [u0, u1] = [e ? 1 - t0 : t0, e ? 1 - t1 : t1];
				b.quad(spot(lerp(s0, 1 - s0, p), u0, push0), spot(lerp(s0, 1 - s0, q), u0, push0), spot(lerp(s1, 1 - s1, q), u1, push1), spot(lerp(s1, 1 - s1, p), u1, push1));
			}
		}
		for (const e of [0, 1]) {
			const [e0, e1] = [e ? 1 - s0 : s0, e ? 1 - s1 : s1];
			b.quad(spot(e0, t0, push0), spot(e1, t1, push1), spot(e1, 1 - t1, push1), spot(e0, 1 - t0, push0));
		}
	};
	b.use(...MAIN);
	ring(0, frame, 0, 0);
	b.use(...SEAM);
	ring(frame, frame + 0.016, 0, -0.012);
	b.use(...GLASS);
	const m = frame + 0.016;
	const n = (s, t) => {
		const v = norm(cross(sub(spot(s + 0.02, t, 0), spot(s - 0.02, t, 0)), sub(spot(s, t + 0.02, 0), spot(s, t - 0.02, 0))));
		return dot(v, out) > 0 ? v : mul(v, -1);
	};
	for (let i = 0; i < steps; i++) {
		for (let j = 0; j < tiers; j++) {
			const s = [i, i + 1].map((k) => lerp(m / wide, 1 - m / wide, k / steps));
			const t = [j, j + 1].map((k) => lerp(m / tall, 1 - m / tall, k / tiers));
			b.smooth(spot(s[0], t[0], -0.012), spot(s[1], t[0], -0.012), spot(s[1], t[1], -0.012), spot(s[0], t[1], -0.012),
				n(s[0], t[0]), n(s[1], t[0]), n(s[1], t[1]), n(s[0], t[1]));
		}
	}
	return (s) => spot(s, 1, 0);
}

function cabin(b, look, rally) {
	const { base, roof } = look;
	const front = pane(b, flip(base[0], -1), base[0], roof[0], flip(roof[0], -1), 0.05, 0.05);
	const back = pane(b, flip(base[3], -1), base[3], roof[3], flip(roof[3], -1), 0.05, 0.03);
	for (let i = 0; i < 3; i++) {
		for (const s of [1, -1]) {
			pane(b, flip(base[i], s), flip(base[i + 1], s), flip(roof[i + 1], s), flip(roof[i], s), 0.036, 0.008);
			const down = [0.02 * s, -0.1, 0];
			b.use(...MAIN).quad(flip(base[i], s), flip(base[i + 1], s), add(flip(base[i + 1], s), down), add(flip(base[i], s), down));
		}
	}
	for (const i of [0, 3]) {
		const push = [0, -0.09, i === 0 ? -0.03 : 0.03];
		b.use(...(i === 0 ? TRIM : MAIN)).quad(flip(base[i], -1), base[i], add(base[i], push), add(flip(base[i], -1), push));
	}
	// 가운데가 살짝 솟은 지붕
	const [steps, cols] = [Math.round(8 * b.detail), Math.round(24 * b.detail)];
	const spot = (zt, u) => {
		const i = Math.min(Math.floor(zt), 2);
		const p = mix(roof[i], roof[i + 1], zt - i);
		return [p[0] * u, p[1] + 0.035 * (1 - u * u * u * u), p[2]];
	};
	const n = (zt, u) => norm(cross(
		sub(spot(Math.min(zt + 0.05, 3), u), spot(Math.max(zt - 0.05, 0), u)),
		sub(spot(zt, Math.min(u + 0.03, 1)), spot(zt, Math.max(u - 0.03, -1)))));
	for (let i = 0; i < 3 * steps; i++) {
		const [z0, z1] = [i / steps, (i + 1) / steps];
		b.use(...(rally && i >= steps && i < 2 * steps ? ACCENT : MAIN));
		for (let j = 0; j < cols; j++) {
			const [u0, u1] = [(j / cols) * 2 - 1, ((j + 1) / cols) * 2 - 1];
			b.smooth(spot(z0, u0), spot(z0, u1), spot(z1, u1), spot(z1, u0), n(z0, u0), n(z0, u1), n(z1, u1), n(z1, u0));
		}
	}
	// 솟은 지붕 끝과 곧은 유리 틀 사이를 막는다. 틀 뒤로 1cm 겹쳐 실금도 남기지 않는다.
	b.use(...MAIN);
	for (const [zt, edge] of [[0, front], [3, back]]) {
		for (let j = 0; j < cols; j++) {
			const [s0, s1] = [j / cols, (j + 1) / cols];
			b.quad(spot(zt, s0 * 2 - 1), spot(zt, s1 * 2 - 1), sub(edge(s1), [0, 0.01, 0]), sub(edge(s0), [0, 0.01, 0]));
		}
	}
	for (const s of [-1, 1]) {
		for (let i = 0; i < 3; i++) b.use(...TRIM).rod(flip(roof[i], s), flip(roof[i + 1], s), 0.014);
		const foot = base[0];
		const tip = mix(foot, roof[0], 0.42);
		b.rod([foot[0] * (0.75 * s) - 0.12, foot[1] + 0.02, foot[2] - 0.02], [tip[0] * 0.45 * s - 0.35, tip[1] + 0.045, tip[2] - 0.055], 0.009);
	}
	if (!rally) return;
	const top = roof[1][1] + 0.03;
	b.use(...MAIN).round(at(0, top + 0.035, 0.2), [0.4, 0.09, 0.36], 0.035);
	b.use(...SEAM).round(at(0, top + 0.04, 0.03), [0.33, 0.05, 0.04], 0.01);
	b.use(...TRIM).rod([0.3, top, roof[2][2]], [0.36, top + 0.42, roof[2][2] + 0.22], 0.0055);
	b.lathe(at(0.3, top - 0.01, roof[2][2], 2, Math.PI / 2), [[0, 0.03], [0.02, 0.026], [0.035, 0.012]], 12);
}

/** 창 너머로 보이는 안쪽: 안전 막대, 의자, 헬멧, 계기판 불빛. */
function cockpit(b, look) {
	const { roof } = look;
	const pipe = (p, q) => b.use('matte', '9aa0a6').rod(p, q, 0.02, 10);
	for (const s of [-1, 1]) {
		pipe([0.62 * s, 0.36, 0.6], [0.53 * s, 0.76, 0.6]);
		pipe([0.53 * s, 0.76, 0.6], [0.56 * s, 0.4, 1.32]);
		pipe([0.53 * s, 0.76, 0.6], [0.5 * s, roof[0][1] - 0.02, -0.06]);
		pipe([0.5 * s, 0.75, -0.06], [0.62 * s, 0.36, -0.66]);
		pipe([0.53 * s, 0.74, 0.62], [-0.55 * s, 0.4, 1.3]);
		b.use('matte', s < 0 ? '22262c' : '262a30').round(at(0.33 * s, 0.4, 0.34, 0, -0.18), [0.44, 0.62, 0.13], 0.05);
		b.round(at(0.33 * s, 0.66, 0.4, 0, -0.18), [0.27, 0.16, 0.1], 0.04);
		const helmet = [0.33 * s, 0.63, 0.2];
		const curve = Array.from({ length: 13 }, (_, i) => [-0.135 * Math.cos((Math.PI * i) / 12), 0.125 * Math.sin((Math.PI * i) / 12)]);
		b.use('matte', s < 0 ? 'e9e6dc' : '1f8f8a').lathe({ o: helmet, b: at(0, 0, 0, 2, Math.PI / 2).b }, curve, 22);
	}
	pipe([-0.53, 0.76, 0.6], [0.53, 0.76, 0.6]);
	pipe([-0.6, 0.5, 0.6], [0.6, 0.5, 0.6]);
	b.use(...DARK).round(at(0, 0.4, -0.5), [1.3, 0.12, 0.32], 0.05);
	b.use('dash', '35e0d0').box(at(-0.36, 0.47, -0.34), [0.2, 0.035, 0.005]);
	b.use('dash', 'ff9a3c').box(at(0.3, 0.465, -0.34), [0.14, 0.05, 0.005]);
}

/** 앞뒤를 감싸는 범퍼. dir이 -1이면 앞. */
function bumper(b, hull, dir, ink, band) {
	const tip = Math.abs(hull.keys.at(dir < 0 ? 0 : -1)[0]);
	const half = hull.width((tip - 0.02) * dir, -0.1);
	/** 부푼 바퀴 둘레보다 늘 바깥에 있게 한다. */
	const outside = (z) => Math.max(...[-0.26, -0.2, -0.14, -0.08].map((y) => hull.width(z * dir, y))) + 0.016;
	const corner = [
		...[1.665, 1.74, 1.81, 1.87].map((z) => [outside(z), z * dir]),
		[half + 0.018, (tip - 0.035) * dir], [half + 0.012, (tip + 0.004) * dir], [half - 0.014, (tip + 0.034) * dir], [half - 0.07, (tip + 0.05) * dir],
		[half * 0.66, (tip + 0.061) * dir], [half * 0.33, (tip + 0.067) * dir], [0, (tip + 0.07) * dir]];
	const path = [...corner, ...corner.slice(0, -1).reverse().map(([x, z]) => [-x, z])];
	const section = [[-0.05, -0.29], [-0.015, -0.284], [0.004, -0.268], [0.012, -0.24], [0.014, -0.18], [0.012, -0.12], [0.006, -0.098], [-0.012, -0.084], [-0.06, -0.075]];
	const outs = path.map((p, i) => {
		const a = path[Math.max(i - 1, 0)];
		const c = path[Math.min(i + 1, path.length - 1)];
		const along = norm([c[0] - a[0], c[1] - a[1], 0]);
		const out = [along[1], 0, -along[0]];
		return out[0] * p[0] + out[2] * p[1] < 0 ? mul(out, -1) : out;
	});
	const grid = path.map((p, i) => section.map(([x, y]) => add([p[0], y, p[1]], mul(outs[i], x))));
	const bow = section.map((_, k) => {
		const [p, q] = [section[Math.max(k - 1, 0)], section[Math.min(k + 1, section.length - 1)]];
		return norm([q[1] - p[1], -(q[0] - p[0]), 0]);
	});
	const n = (i, k) => add(mul(outs[i], bow[k][0]), [0, bow[k][1], 0]);
	b.use(...ink);
	for (let i = 0; i < path.length - 1; i++) {
		for (let k = 0; k < section.length - 1; k++) b.smooth(grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k], n(i, k), n(i, k + 1), n(i + 1, k + 1), n(i + 1, k));
	}
	if (!band) return;
	b.use(...band);
	for (let i = 0; i < path.length - 1; i++) {
		const [p, q] = [i, i + 1].map((j) => add([path[j][0], 0, path[j][1]], mul(outs[j], 0.017)));
		b.smooth(add(p, [0, -0.2, 0]), add(q, [0, -0.2, 0]), add(q, [0, -0.17, 0]), add(p, [0, -0.17, 0]), outs[i], outs[i + 1], outs[i + 1], outs[i]);
	}
}

function vents(b, hull) {
	for (const x of [-0.4, 0.4]) {
		for (let k = 0; k < 4; k++) {
			const z = -1.42 + k * 0.075;
			b.use(...SEAM).round(at(x, hull.top(z, 0.4) + 0.004, z, 0, 0.35), [0.2, 0.012, 0.05], 0.005);
		}
	}
}

function front(b, hull, look, rally, art) {
	const y = look.lamp;
	bumper(b, hull, -1, rally ? ACCENT : MAIN, SEAM);
	b.use(...SEAM).round(at(0, y - 0.02, -1.975), [0.7, 0.14, 0.05], 0.02);
	for (let k = 0; k < 4; k++) b.use(...STEEL).box(at(0, y - 0.065 + k * 0.03, -2), [0.64, 0.008, 0.012]);
	b.use(...CHROME).round(at(0, y + 0.055, -1.995), [0.72, 0.014, 0.03], 0.006);
	for (const x of [-1, 1]) {
		if (look.round) {
			const f = at(0.51 * x, y, -1.965, 1, Math.PI / 2);
			b.use(...CHROME).lathe(f, [[0, 0.135], [0.045, 0.13], [0.05, 0.112]], 28);
			b.use(...HEAD).lathe(f, [[0.03, 0.114], [0.05, 0.08], [0.06, 0.04], [0.063, 0]], 28);
		} else {
			b.use(...TRIM).round(at(0.51 * x, y, -1.965), [0.29, 0.155, 0.07], 0.025);
			b.use(...HEAD).round(at(0.485 * x, y, -1.985), [0.19, 0.115, 0.06], 0.025);
			b.use(...AMBER).round(at(0.61 * x, y, -1.98), [0.05, 0.115, 0.055], 0.015);
		}
	}
	b.use(...PLATE).round(at(0, -0.17, -2.062, 1, Math.PI), [0.42, 0.1, 0.014], 0.005);
	art(rally ? 'plateHero' : 'plate', at(0, -0.17, -2.07, 1, Math.PI), 0.4, 0.088);
	if (!rally) return;
	for (const x of [-1, 1]) {
		b.use(...FLAP).lathe(at(0.36 * x, -0.27, -2.03, 1, Math.PI / 2), [[-0.01, 0.028], [-0.01, 0.045], [0.01, 0.045], [0.01, 0.028]], 14);
		b.use(...CHROME).lathe(at(0.42 * x, hull.top(-1.68, 0.42), -1.68, 2, Math.PI / 2), [[0, 0.022], [0.008, 0.02], [0.01, 0]], 12);
	}
	vents(b, hull);
	b.use(...TRIM).rod([-0.6, y + 0.09, -2], [0.6, y + 0.09, -2], 0.014);
	for (let i = 0; i < look.pods; i++) {
		const f = at((i - (look.pods - 1) / 2) * 0.27, y + 0.165, -2.02, 1, Math.PI / 2);
		b.use(...TRIM).lathe(f, [[-0.09, 0], [-0.075, 0.055], [-0.02, 0.105], [0.03, 0.112], [0.034, 0.096]], 28);
		b.use(...HEAD).lathe(f, [[0.022, 0.098], [0.034, 0.05], [0.038, 0]], 28);
	}
	b.use(...STEEL).round(at(0, -0.3, -1.86, 0, -0.5), [0.95, 0.02, 0.34], 0.008);
}

function rear(b, hull, look, rally, art) {
	const y = look.tail;
	const back = hull.keys.at(-1)[0];
	bumper(b, hull, 1, rally ? TRIM : MAIN, STEEL);
	b.use(...TRIM).round(at(0, y, back + 0.002), [1.42, 0.165, 0.03], 0.012);
	for (const x of [-1, 1]) {
		// 붉은 렌즈 속에 가로로 긴 불이 두 줄 들어 있다.
		b.use(...LENS).round(at(0.565 * x, y, back + 0.015), [0.24, 0.13, 0.04], 0.014);
		for (const k of [-1, 1]) b.use(...TAIL).round(at(0.565 * x, y + 0.031 * k, back + 0.034), [0.2, 0.03, 0.008], 0.004);
		b.use(...SEAM).box(at(0.565 * x, y, back + 0.036), [0.22, 0.01, 0.006]);
		b.use(...AMBER).round(at(0.395 * x, y + 0.034, back + 0.015), [0.085, 0.06, 0.04], 0.012);
		b.use(...PLATE).round(at(0.395 * x, y - 0.034, back + 0.015), [0.085, 0.06, 0.04], 0.012);
	}
	b.use(...CHROME).round(at(0, y + 0.055, back + 0.02), [0.24, 0.022, 0.04], 0.008);
	b.use(...PLATE).round(at(0, y - 0.02, back + 0.028), [0.42, 0.1, 0.014], 0.005);
	art(rally ? 'plateHero' : 'plate', at(0, y - 0.02, back + 0.0362), 0.4, 0.088);
	for (const x of rally ? [0.4, 0.5] : [0.46]) {
		b.use(...STEEL).lathe(at(x, -0.29, back - 0.02, 1, -Math.PI / 2), [[-0.2, 0.034], [0.09, 0.036], [0.092, 0.032], [0.09, 0.028], [-0.02, 0.026], [-0.02, 0]], 20);
	}
	if (!rally) return;
	// 뒷문 이음선과 빗물에 젖은 날 켜는 붉은 등
	const line = (p, q) => b.use(...SEAM).quad([p[0], p[1], back + 0.003], [q[0], p[1], back + 0.003], [q[0], q[1], back + 0.003], [p[0], q[1], back + 0.003]);
	line([-0.62, -0.068], [0.62, -0.06]);
	for (const x of [-1, 1]) line([0.62 * x - 0.004, -0.06], [0.62 * x + 0.004, 0.29]);
	b.use(...DARK).round(at(0, -0.335, back - 0.02), [1.05, 0.1, 0.3], 0.03);
	for (const x of [-0.3, -0.15, 0, 0.15, 0.3]) b.use(...TRIM).box(at(x, -0.37, back + 0.02), [0.012, 0.11, 0.28]);
	b.use(...TRIM).round(at(0, -0.33, back + 0.12), [0.16, 0.07, 0.05], 0.015);
	b.use('rain', 'ffffff').round(at(0, -0.33, back + 0.14), [0.13, 0.045, 0.02], 0.008);
	// 짐칸 문 손잡이와 뒷유리 와이퍼
	b.use(...TRIM).round(at(0, 0.045, back + 0.012), [0.22, 0.03, 0.03], 0.01);
	b.rod([0.02, 0.43, 1.6], [0.36, 0.5, 1.545], 0.008);
	art('team', at(-0.42, 0.018, back + 0.004), 0.3, 0.085);
	art('seven', at(0.44, 0.018, back + 0.004), 0.11, 0.1);
}

/** 비행기 날개 단면의 뒷날개. */
function wing(b, [y, z]) {
	const half = 0.64;
	const foil = [[-0.16, 0], [-0.14, 0.016], [-0.1, 0.028], [-0.05, 0.033], [0, 0.034], [0.08, 0.033], [0.15, 0.036], [0.155, 0.055], [0.16, 0.054], [0.155, 0.02], [0.08, 0.012], [0, 0.004], [-0.1, -0.012], [-0.14, -0.01], [-0.16, 0]];
	b.use(...ACCENT);
	for (let i = 0; i < foil.length - 1; i++) {
		const [p, q] = [foil[i], foil[i + 1]];
		b.quad([-half, y + p[1], z + p[0]], [half, y + p[1], z + p[0]], [half, y + q[1], z + q[0]], [-half, y + q[1], z + q[0]]);
	}
	for (const x of [-1, 1]) {
		b.use(...MAIN).round(at(half * x, y - 0.01, z), [0.022, 0.13, 0.36], 0.009);
		b.use(...TRIM).round(at(0.44 * x, y - 0.1, z - 0.05, 0, 0.2), [0.03, 0.22, 0.13], 0.01);
	}
}

/** 옆면을 따라 그은 선. 점은 [z, y]. */
function line(b, hull, points, half, ink, sides = [-1, 1], out = 0.003) {
	b.use(...ink);
	for (let i = 0; i < points.length - 1; i++) {
		let [p, q] = [points[i], points[i + 1]];
		const d = Math.hypot(q[0] - p[0], q[1] - p[1]);
		const a = [((q[0] - p[0]) / d) * half, ((q[1] - p[1]) / d) * half];
		p = [p[0] - a[0], p[1] - a[1]];
		q = [q[0] + a[0], q[1] + a[1]];
		const parts = Math.max(Math.ceil(d / 0.05), 1);
		for (let k = 0; k < parts; k++) {
			const [f, t] = [k / parts, (k + 1) / parts].map((u) => [lerp(p[0], q[0], u), lerp(p[1], q[1], u)]);
			for (const s of sides) {
				const spot = (c, e) => flip(hull.side(c[0] - e * a[1], c[1] + e * a[0], out), s);
				b.quad(spot(f, 1), spot(f, -1), spot(t, -1), spot(t, 1));
			}
		}
	}
}

function topLine(b, hull, from, to) {
	const d = Math.hypot(to[0] - from[0], to[1] - from[1]);
	const over = [(-(to[1] - from[1]) / d) * 0.004, ((to[0] - from[0]) / d) * 0.004];
	b.use(...SEAM);
	for (let k = 0; k < 18; k++) {
		const spot = (u, e) => {
			const [x, z] = [lerp(from[0], to[0], u) + over[0] * e, lerp(from[1], to[1], u) + over[1] * e];
			return [x, hull.top(z, x) + 0.003, z];
		};
		b.quad(spot(k / 18, -1), spot(k / 18, 1), spot((k + 1) / 18, 1), spot((k + 1) / 18, -1));
	}
}

/** 문, 보닛, 트렁크의 이음선과 손잡이, 참가 번호, 옆면 무늬. */
function details(b, hull, look, rally, art) {
	const low = -0.17;
	for (const [z0, z1] of look.doors === 2 ? [[-0.66, 0.4]] : [[-0.66, 0.16], [0.18, 0.8]]) {
		const high = Math.min(hull.at(z0)[4], hull.at(z1)[4]) - 0.02;
		line(b, hull, [[z0, high], [z0, low], [z1, low], [z1, high]], 0.0045, SEAM);
		for (const s of [-1, 1]) {
			const p = flip(hull.side(z1 - 0.1, high - 0.09, 0.012), s);
			b.use(...TRIM).round(at(...p), [0.026, 0.028, 0.13], 0.01);
		}
	}
	line(b, hull, [[-0.8, hull.at(-0.8)[4] - 0.06], [-0.8, -0.17]], 0.004, SEAM);
	topLine(b, hull, [-0.62, -0.9], [0.62, -0.9]);
	for (const x of [-0.62, 0.62]) topLine(b, hull, [x, -0.9], [x, -1.86]);
	topLine(b, hull, [-0.62, 1.66], [0.62, 1.66]);
	const foot = look.base[0];
	for (const x of [-1, 1]) {
		const arm = [(foot[0] + 0.02) * x, foot[1] + 0.07, foot[2] + 0.2];
		b.use(...TRIM).rod(arm, add(arm, [0.12 * x, 0.03, 0]), 0.014);
		const shape = at(arm[0] + 0.17 * x, arm[1] + 0.05, arm[2], 1, 0.12 * x);
		b.use(...MAIN).round(shape, [0.17, 0.11, 0.09], 0.03);
		b.use(...CHROME).box(inside(shape, at(0, 0, 0.046)), [0.135, 0.08, 0.004]);
		b.use(...TRIM).round(at((hull.width(0, -0.22) - 0.01) * x, -0.235, 0), [0.06, 0.06, 1.6], 0.02);
	}
	if (!rally) return;
	for (let k = 0; k < 3; k++) line(b, hull, [[0.46 + k * 0.1, -0.12], [0.6 + k * 0.1, 0.27]], 0.026, ACCENT);
	line(b, hull, [[-0.84, 0.1], [-0.55, 0.1]], 0.02, ACCENT);
	for (const s of [-1, 1]) {
		for (const z of [-0.83, 1.68]) b.use(...FLAP).box(at(0.79 * s, -0.298, z, 0, -0.12), [0.25, 0.19, 0.012]);
		// 참가 번호판은 옆면의 굽은 모양을 따라 붙인다.
		art('door', (u, v) => flip(hull.side(s > 0 ? lerp(0.06, -0.54, u) : lerp(-0.54, 0.06, u), lerp(-0.1, 0.225, v), 0.004), s), 0, 0);
	}
}

/** 도는 바퀴. 바깥쪽이 +x다. */
function wheel(b, rally) {
	const f = at(0, 0, 0);
	const r = 0.33;
	const metal = rally ? GOLD : ['metal', 'b9bdc2'];
	const shade = rally ? ['metal', '9c752c'] : ['metal', '7c8086'];
	b.use(...RUBBER).lathe(f, [[-0.1, 0.1], [-0.112, 0.225], [-0.122, 0.27], [-0.118, 0.298], [-0.106, 0.318], [-0.088, r]], 56);
	b.lathe(f, [[0.088, r], [0.106, 0.318], [0.118, 0.298], [0.122, 0.27], [0.112, 0.225]], 56);
	b.lathe(f, [[-0.088, r], [-0.062, r], [-0.06, r - 0.012], [-0.034, r - 0.012], [-0.032, r], [0.032, r], [0.034, r - 0.012], [0.06, r - 0.012], [0.062, r], [0.088, r]], rally ? 96 : 32, '2b2b2d');
	b.use(...metal).lathe(f, [[0.112, 0.228], [0.118, 0.218], [0.105, 0.205], [0.03, 0.195]], 48);
	b.use(...DARK).lathe(f, [[0.02, 0.2], [0.02, 0]], 32);
	b.use(...STEEL).lathe(f, [[0.02, 0.15], [0.035, 0.15], [0.035, 0.07]], 40);
	for (let i = 0; i < 10; i++) {
		const spin = at(0, 0, 0, 0, (TAU * i) / 10 + (i % 2 ? 0.1 : -0.1));
		const p = [[0.095, 0.03, -0.02], [0.095, 0.03, 0.02], [0.085, 0.207, 0.013], [0.085, 0.207, -0.013]].map((v) => apply(spin, v));
		const back = [-0.035, 0, 0];
		b.use(...metal).quad(p[0], p[1], p[2], p[3]);
		b.use(...shade).quad(p[1], p[2], add(p[2], back), add(p[1], back));
		b.quad(p[0], p[3], add(p[3], back), add(p[0], back));
	}
	b.use(...metal).lathe(f, [[0.06, 0.062], [0.102, 0.056], [0.106, 0.03]], 24);
	b.use(...STEEL).lathe(f, [[0.1, 0.03], [0.118, 0.026], [0.121, 0]], 20);
	for (let i = 0; i < 5; i++) {
		const a = (TAU * i) / 5;
		b.use(...CHROME).lathe(at(0.104, Math.cos(a) * 0.043, Math.sin(a) * 0.043), [[0, 0.009], [0.012, 0.008], [0.012, 0]], 6);
	}
}

/** 그림(decals.js의 이름)을 붙이는 붓. where가 틀이면 그 xy 평면에 w×h로, 함수면 (u, v)를 자리로 바꿔 붙인다. */
function painter(b, decals) {
	return (name, where, w, h, layer = 'decal') => {
		const [u0, v0, u1, v1] = decals.rect(name);
		b.use(layer);
		if (typeof where !== 'function') {
			b.quad(...[[-w, -h], [w, -h], [w, h], [-w, h]].map(([x, y]) => apply(where, [x / 2, y / 2, 0])), [u0, v0, u1, v1]);
			return;
		}
		const [cols, rows] = [16, 8];
		for (let i = 0; i < cols; i++) {
			for (let j = 0; j < rows; j++) {
				const [a, c, d, e] = [i / cols, j / rows, (i + 1) / cols, (j + 1) / rows];
				b.quad(where(a, c), where(d, c), where(d, e), where(a, e), [lerp(u0, u1, a), lerp(v0, v1, c), lerp(u0, u1, d), lerp(v0, v1, e)]);
			}
		}
	};
}

/** 승용차의 차체와 바퀴. rally면 게임의 랠리카 그대로, 아니면 거리의 평범한 차가 된다. */
export function buildCar(style, decals, rally = false, cab = false) {
	const look = STYLES[style];
	const body = new Batch();
	body.detail = rally ? 1 : 0.42;
	const hull = new Hull(look.body);
	const art = painter(body, decals);
	shell(body, hull, look, rally);
	wheelWells(body, hull);
	cabin(body, look, rally);
	front(body, hull, look, rally, art);
	rear(body, hull, look, rally, art);
	details(body, hull, look, rally, art);
	if (rally) {
		wing(body, look.wing);
		cockpit(body, look);
	}
	if (cab) {
		const f = at(0, look.roof[1][1] + 0.1, 0.35);
		body.use(...TRIM).round(at(0, look.roof[1][1] + 0.045, 0.35), [0.52, 0.03, 0.16], 0.012);
		body.use('cab', 'ffffff').round(f, [0.46, 0.13, 0.12], 0.03);
		art('cab', at(0, f.o[1], f.o[2] + 0.0615), 0.4, 0.105, 'lit');
		art('cab', at(0, f.o[1], f.o[2] - 0.0615, 1, Math.PI), 0.4, 0.105, 'lit');
	}
	const tyre = new Batch();
	tyre.detail = body.detail;
	wheel(tyre, rally);
	return { body, wheel: tyre };
}

/** 시내버스. 창과 노선 번호는 그림으로 붙인다. */
export function buildBus(decals) {
	const b = new Batch();
	const art = painter(b, decals);
	const [w, h, l] = [2.48, 2.72, 10.9];
	const y = 1.72 - RIDE;
	b.use(...MAIN).round(at(0, y, 0), [w, h, l], 0.16, 5);
	b.use('matte', 'e8eaec').round(at(0, y + 0.86, 0), [w + 0.012, 1.02, l + 0.012], 0.17, 5);
	b.use('matte', 'd8dadd').round(at(0, y + h / 2 + 0.06, 0.8), [1.7, 0.2, 5.6], 0.08);
	b.use(...DARK).round(at(0, 0.42 - RIDE, 0), [w - 0.1, 0.3, l - 0.5], 0.05);
	const side = w / 2 + 0.012;
	for (const s of [-1, 1]) {
		const f = at(side * s, y + 0.42, 0, 1, (s * Math.PI) / 2);
		b.use('matte', '07080a').quad(...[[-5.2, -0.62], [5.2, -0.62], [5.2, 0.62], [-5.2, 0.62]].map(([x, v]) => apply(f, [x, v, -0.004])));
		art('busSide', f, 10.3, 1.16, 'lit');
		art('busName', at((w / 2 + 0.004) * s, y - 0.55, 0.6, 1, (s * Math.PI) / 2), 3.6, 0.5);
		for (const z of [-3.1, 2.9]) {
			const [out, low] = [(w / 2 + 0.006) * s, 0.36];
			const rim = Array.from({ length: 25 }, (_, i) => {
				const a = -0.2 + ((Math.PI + 0.4) * i) / 24;
				return [Math.max(0.48 + 0.62 * Math.sin(a), low) - RIDE, z - 0.62 * Math.cos(a)];
			});
			b.use(...DARK);
			for (let i = 0; i < 24; i++) b.quad([out, low - RIDE, z], [out, ...rim[i]], [out, ...rim[i + 1]], [out, low - RIDE, z]);
			b.use(...TRIM);
			for (let i = 0; i < 24; i++) b.rod([out, ...rim[i]], [out, ...rim[i + 1]], 0.022, 5);
		}
	}
	const tail = l / 2 + 0.012;
	b.use('matte', '07080a').quad([-1, y + 0.05, tail], [1, y + 0.05, tail], [1, y + 1, tail], [-1, y + 1, tail]);
	art('busRear', at(0, y + 0.52, tail + 0.004), 1.9, 0.9, 'lit');
	art('busRoute', at(0, y + 1.17, tail + 0.004), 1.5, 0.26, 'lit');
	b.use(...DARK).round(at(0, y - 0.62, l / 2), [1.5, 0.5, 0.03], 0.01);
	for (let k = 0; k < 6; k++) b.use(...TRIM).box(at(0, y - 0.8 + k * 0.075, l / 2 + 0.02), [1.4, 0.02, 0.02]);
	b.use(...TRIM).round(at(0, 0.62 - RIDE, l / 2), [2.4, 0.26, 0.14], 0.04);
	b.use(...PLATE).round(at(0, 0.64 - RIDE, l / 2 + 0.075), [0.52, 0.12, 0.012], 0.004);
	art('plate', at(0, 0.64 - RIDE, l / 2 + 0.083), 0.5, 0.11);
	for (const x of [-1, 1]) {
		b.use(...LENS).round(at(1.06 * x, y - 0.42, l / 2), [0.17, 0.62, 0.05], 0.02);
		b.use(...TAIL).round(at(1.06 * x, y - 0.26, l / 2 + 0.022), [0.12, 0.2, 0.014], 0.006);
		b.use(...AMBER).round(at(1.06 * x, y - 0.55, l / 2 + 0.022), [0.12, 0.13, 0.014], 0.006);
		b.use(...HEAD).round(at(0.98 * x, 0.86 - RIDE, -l / 2 - 0.01), [0.3, 0.16, 0.05], 0.03);
	}
	const nose = -l / 2 - 0.012;
	b.use(...GLASS).quad([-1.12, y - 0.2, nose], [1.12, y - 0.2, nose], [1.08, y + 0.92, nose], [-1.08, y + 0.92, nose]);
	art('busFront', at(0, y + 0.36, nose - 0.004, 1, Math.PI), 2.2, 1.1, 'lit');
	art('busRoute', at(0, y + 1.13, nose - 0.004, 1, Math.PI), 1.5, 0.26, 'lit');
	const tyre = new Batch();
	const f = at(0, 0, 0);
	tyre.use(...RUBBER).lathe(f, [[-0.14, 0.2], [-0.15, 0.4], [-0.12, 0.48], [0.12, 0.48], [0.15, 0.42], [0.14, 0.31]], 48);
	tyre.use('metal', '9a9ea4').lathe(f, [[0.14, 0.31], [0.06, 0.29], [0.04, 0.14], [0.12, 0.12], [0.13, 0]], 32);
	return { body: b, wheel: tyre, wheels: { x: 1.115, y: 0.48, z: [-3.1, 2.9] } };
}

/** 짐칸을 얹은 작은 트럭. */
export function buildTruck(decals) {
	const b = new Batch();
	const art = painter(b, decals);
	const g = -RIDE;
	b.use(...MAIN).round(at(0, 0.94 + g, -1.86), [1.68, 0.96, 1.3], 0.13, 4);
	b.round(at(0, 1.52 + g, -1.72, 0, 0.04), [1.56, 0.72, 1.06], 0.16, 4);
	b.use(...GLASS).quad([-0.7, 1.28 + g, -2.31], [0.7, 1.28 + g, -2.31], [0.64, 1.78 + g, -2.24], [-0.64, 1.78 + g, -2.24]);
	for (const s of [-1, 1]) {
		b.use(...GLASS).quad([0.79 * s, 1.26 + g, -2.1], [0.79 * s, 1.26 + g, -1.36], [0.785 * s, 1.74 + g, -1.4], [0.785 * s, 1.74 + g, -2.0]);
		b.use(...HEAD).round(at(0.6 * s, 0.86 + g, -2.5), [0.28, 0.17, 0.05], 0.03);
		b.use(...AMBER).round(at(0.78 * s, 0.86 + g, -2.47), [0.09, 0.16, 0.06], 0.02);
		b.use(...TRIM).round(at(0.98 * s, 1.42 + g, -2.2), [0.14, 0.26, 0.05], 0.02);
		b.rod([0.8 * s, 1.36 + g, -2.16], [0.96 * s, 1.42 + g, -2.2], 0.014);
	}
	b.use(...TRIM).round(at(0, 0.56 + g, -2.47), [1.62, 0.2, 0.12], 0.04);
	b.use(...DARK).box(at(0, 0.52 + g, 0.3), [0.9, 0.16, 4.2]);
	b.use('matte', 'e6e7e6').round(at(0, 1.46 + g, 0.72), [1.8, 1.5, 3.62], 0.03, 2);
	const [low, high, tail] = [0.71 + g, 2.21 + g, 2.53];
	for (const x of [-0.89, 0.89]) for (const z of [-1.08, 2.52]) b.use(...STEEL).box(at(x, (low + high) / 2, z), [0.05, 1.5, 0.05]);
	for (const s of [-1, 1]) art('truckSide', at(0.903 * s, 1.48 + g, 0.72, 1, (s * Math.PI) / 2), 3.2, 1.2);
	b.use(...SEAM).box(at(0, (low + high) / 2, tail), [0.014, 1.44, 0.012]);
	for (const x of [-0.42, -0.14, 0.14, 0.42]) b.use(...STEEL).rod([x, low + 0.06, tail + 0.03], [x, high - 0.06, tail + 0.03], 0.014);
	art('truckRear', at(0, 1.62 + g, tail + 0.008), 1.5, 0.6);
	b.use(...TRIM).round(at(0, 0.56 + g, tail - 0.06), [1.74, 0.14, 0.1], 0.03);
	for (const x of [-1, 1]) {
		b.use(...LENS).round(at(0.68 * x, 0.56 + g, tail), [0.32, 0.11, 0.04], 0.012);
		b.use(...TAIL).round(at(0.75 * x, 0.56 + g, tail + 0.02), [0.13, 0.07, 0.01], 0.004);
		b.use(...AMBER).round(at(0.6 * x, 0.56 + g, tail + 0.02), [0.09, 0.07, 0.01], 0.004);
	}
	b.use(...PLATE).round(at(0, 0.56 + g, tail), [0.42, 0.1, 0.014], 0.005);
	art('plate', at(0, 0.56 + g, tail + 0.0085), 0.4, 0.088);
	const tyre = new Batch();
	tyre.detail = 0.42;
	wheel(tyre, false);
	return { body: b, wheel: tyre, wheels: { x: 0.74, y: 0.33, z: [-1.72, 1.45] } };
}
