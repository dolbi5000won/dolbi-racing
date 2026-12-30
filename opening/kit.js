// 모양을 만드는 연장: 씨앗이 고정된 난수, 벡터 셈, 면을 모으는 Batch.
import * as THREE from 'three';

/** 같은 씨앗이면 언제나 같은 순서로 나오는 난수. */
export function dice(seed) {
	let a = seed >>> 0;
	const roll = () => {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
	roll.between = (low, high) => low + (high - low) * roll();
	roll.pick = (list) => list[Math.floor(roll() * list.length)];
	roll.chance = (p) => roll() < p;
	return roll;
}

export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const mul = (a, b) => (typeof b === 'number' ? [a[0] * b, a[1] * b, a[2] * b] : [a[0] * b[0], a[1] * b[1], a[2] * b[2]]);
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
export const len = (a) => Math.hypot(a[0], a[1], a[2]);
export const norm = (a) => mul(a, 1 / (len(a) || 1));
export const lerp = (a, b, t) => a + (b - a) * t;
export const mix = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
export const clamp = (x, low, high) => Math.min(Math.max(x, low), high);
export const smooth = (a, b, x) => {
	const t = clamp((x - a) / (b - a), 0, 1);
	return t * t * (3 - 2 * t);
};

/** 자리와 축 세 개로 된 틀. axis(0 x, 1 y, 2 z) 둘레로 angle만큼 돌린다. */
export function at(x, y, z, axis = 1, angle = 0) {
	const [c, s] = [Math.cos(angle), Math.sin(angle)];
	const turns = [
		[[1, 0, 0], [0, c, s], [0, -s, c]],
		[[c, 0, -s], [0, 1, 0], [s, 0, c]],
		[[c, s, 0], [-s, c, 0], [0, 0, 1]],
	];
	return { o: [x, y, z], b: turns[axis] };
}
export const turn = (f, v) => add(add(mul(f.b[0], v[0]), mul(f.b[1], v[1])), mul(f.b[2], v[2]));
export const apply = (f, v) => add(f.o, turn(f, v));
/** 틀 f 안에서 다시 틀 g만큼 옮기고 돌린다. */
export const inside = (f, g) => ({ o: apply(f, g.o), b: g.b.map((v) => turn(f, v)) });

const colors = new Map();
const linear = (c) => {
	if (typeof c !== 'string') return c;
	if (!colors.has(c)) colors.set(c, new THREE.Color(`#${c}`).toArray());
	return colors.get(c);
};

/** 재질(layer)마다 면을 따로 모아 한꺼번에 그릴 수 있는 덩어리로 만든다. */
export class Batch {
	layers = new Map();
	ink = null;
	color = [1, 1, 1];
	extra = null;
	detail = 1;  // 둥근 것을 얼마나 잘게 나누는지. 멀리서만 보이는 것은 줄인다.

	/** 뒤이어 넣는 면의 재질과 색. 색은 'rrggbb'나 [r, g, b](선형). extra는 셰이더에 넘길 값 네 개. */
	use(layer, color = 'ffffff', extra = null) {
		if (!this.layers.has(layer)) this.layers.set(layer, { p: [], n: [], c: [], u: [], e: [] });
		this.ink = this.layers.get(layer);
		this.color = linear(color);
		this.extra = extra;
		return this;
	}

	corner(p, n, u, v) {
		this.ink.p.push(p[0], p[1], p[2]);
		this.ink.n.push(n[0], n[1], n[2]);
		this.ink.c.push(this.color[0], this.color[1], this.color[2]);
		this.ink.u.push(u, v);
		if (this.extra) this.ink.e.push(...this.extra);
	}

	/** 법선을 따로 준 세모. 감는 방향은 법선에 맞춘다. */
	tri(a, b, c, na, nb, nc, ua = [0, 0], ub = [0, 0], uc = [0, 0]) {
		const face = cross(sub(b, a), sub(c, a));
		if (dot(face, face) < 1e-14) return;
		const flip = dot(face, add(add(na, nb), nc)) < 0;
		this.corner(a, na, ...ua);
		this.corner(flip ? c : b, flip ? nc : nb, ...(flip ? uc : ub));
		this.corner(flip ? b : c, flip ? nb : nc, ...(flip ? ub : uc));
	}

	/** 평평한 네모. a-b-c-d는 둘레 순서, uv는 [왼쪽, 아래, 오른쪽, 위]. */
	quad(a, b, c, d, uv) {
		const n = norm(cross(sub(c, a), sub(d, b)));
		this.smooth(a, b, c, d, n, n, n, n, uv);
	}

	smooth(a, b, c, d, na, nb, nc, nd, uv = [0, 0, 1, 1]) {
		const [u, v, w, h] = [[uv[0], uv[1]], [uv[2], uv[1]], [uv[2], uv[3]], [uv[0], uv[3]]];
		this.tri(a, b, c, na, nb, nc, u, v, w);
		this.tri(a, c, d, na, nc, nd, u, w, h);
	}

	box(f, size) {
		for (let a = 0; a < 3; a++) {
			const [u, v] = [(a + 1) % 3, (a + 2) % 3];
			for (const side of [-1, 1]) {
				const p = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => {
					const q = [0, 0, 0];
					q[a] = (side * size[a]) / 2;
					q[u] = (x * size[u]) / 2;
					q[v] = (y * size[v]) / 2;
					return apply(f, q);
				});
				const n = mul(f.b[a], side);
				this.smooth(...p, n, n, n, n);
			}
		}
	}

	/** 모서리를 r만큼 둥글린 상자. */
	round(f, size, r, steps = 3) {
		steps = Math.max(1, Math.round(steps * this.detail));
		r = Math.min(r, Math.min(...size) * 0.49);
		const h = size.map((s) => s / 2);
		const cuts = h.map((k) => {
			const edge = Array.from({ length: steps + 1 }, (_, i) => k - r + r * Math.tan((Math.PI / 4) * (i / steps)));
			return [...edge.map((e) => -e).reverse(), ...edge];
		});
		const point = (q) => {
			const core = q.map((x, i) => clamp(x, -(h[i] - r), h[i] - r));
			const n = norm(sub(q, core));
			return [apply(f, add(core, mul(n, r))), turn(f, n)];
		};
		for (let a = 0; a < 3; a++) {
			const [u, v] = [(a + 1) % 3, (a + 2) % 3];
			for (const side of [-1, 1]) {
				for (let i = 0; i < cuts[u].length - 1; i++) {
					for (let j = 0; j < cuts[v].length - 1; j++) {
						const p = [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]].map(([x, y]) => {
							const q = [0, 0, 0];
							q[a] = side * h[a];
							q[u] = cuts[u][x];
							q[v] = cuts[v][y];
							return point(q);
						});
						this.smooth(p[0][0], p[1][0], p[2][0], p[3][0], p[0][1], p[1][1], p[2][1], p[3][1]);
					}
				}
			}
		}
	}

	/** 단면 [축 방향 위치, 반지름]을 틀의 x축 둘레로 돌린다. other를 주면 두 색이 번갈아 나온다. */
	lathe(f, profile, sides, other = null) {
		sides = other ? sides : Math.max(Math.min(sides, 6), Math.round(sides * this.detail));
		const color = this.color;
		for (let k = 0; k < profile.length - 1; k++) {
			const [p, q] = [profile[k], profile[k + 1]];
			const d = Math.hypot(q[0] - p[0], q[1] - p[1]) || 1;
			const n = [-(q[1] - p[1]) / d, (q[0] - p[0]) / d];
			for (let i = 0; i < sides; i++) {
				const spin = (j) => [Math.cos((2 * Math.PI * j) / sides), Math.sin((2 * Math.PI * j) / sides)];
				const [u, v] = [spin(i), spin(i + 1)];
				const ring = (w, e) => apply(f, [e[0], w[0] * e[1], w[1] * e[1]]);
				const out = (w) => turn(f, [n[0], w[0] * n[1], w[1] * n[1]]);
				if (other) this.color = i % 2 ? color : linear(other);
				this.smooth(ring(u, p), ring(v, p), ring(v, q), ring(u, q), out(u), out(v), out(v), out(u));
			}
		}
		this.color = color;
	}

	/** 두 점을 잇는 둥근 막대. */
	rod(from, to, r, sides = 8) {
		const x = norm(sub(to, from));
		const y = norm(cross(x, Math.abs(x[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0]));
		const long = len(sub(to, from));
		this.lathe({ o: from, b: [x, y, cross(x, y)] }, [[0, 0], [0, r], [long, r], [long, 0]], sides);
	}

	/** 다른 묶음을 f 자리에 옮겨 찍는다. */
	stamp(other, f) {
		for (const [name, from] of other.layers) {
			this.use(name);
			for (let i = 0; i < from.p.length; i += 3) {
				this.ink.p.push(...apply(f, [from.p[i], from.p[i + 1], from.p[i + 2]]));
				this.ink.n.push(...turn(f, [from.n[i], from.n[i + 1], from.n[i + 2]]));
			}
			for (const key of ['c', 'u', 'e']) for (const v of from[key]) this.ink[key].push(v);
		}
	}

	/** 재질 이름 → BufferGeometry. */
	build() {
		const result = {};
		for (const [name, { p, n, c, u, e }] of this.layers) {
			if (!p.length) continue;
			const g = new THREE.BufferGeometry();
			g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3));
			g.setAttribute('normal', new THREE.Float32BufferAttribute(n, 3));
			g.setAttribute('color', new THREE.Float32BufferAttribute(c, 3));
			g.setAttribute('uv', new THREE.Float32BufferAttribute(u, 2));
			if (e.length) g.setAttribute('extra', new THREE.Float32BufferAttribute(e, 4));
			result[name] = g;
		}
		return result;
	}

	get triangles() {
		return [...this.layers.values()].reduce((sum, l) => sum + l.p.length / 9, 0);
	}
}
