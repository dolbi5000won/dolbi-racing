// 비에 젖은 차도와 보도. 아래에서 올려다본 거리(거울 그림)를 알갱이마다 조금씩 다른 쪽에서 가져와 길게 번진 반사를 만든다.
import * as THREE from 'three';
import { CURB, LAP, LAP_SHIFT, place } from './drive.js';
import { FONTS, pack, write } from './draw.js';
import { CARS, shared, TOWN } from './light.js';
import { CROSS, FRONT, STEP, STOP } from './plan.js';

const OUT = 34;  // 골목 바닥까지
/** 한 번 그릴 때 화소마다 반사를 뽑는 수. */
export const TAPS = 4;

function groundGeometry() {
	const [position, normal, way, index] = [[], [], [], []];
	const steps = 280;
	/** 길을 따라 늘인 띠. a에서 b까지 [lateral, 높이]. */
	const strip = (a, b, up) => {
		const first = position.length / 3;
		for (let i = 0; i <= steps; i++) {
			const s = (LAP * i) / steps;
			for (const [lateral, y] of [a, b]) {
				const p = place(s, lateral);
				position.push(p.x, y, p.z);
				way.push(s, lateral);
				normal.push(...(up ? [0, 1, 0] : [-Math.sign(lateral) * Math.cos(p.heading), 0, -Math.sign(lateral) * Math.sin(p.heading)]));
			}
			if (i < steps) {
				const k = first + i * 2;
				index.push(k, k + 1, k + 2, k + 1, k + 3, k + 2);
			}
		}
	};
	strip([-CURB, 0], [0, 0], true);
	strip([0, 0], [CURB, 0], true);
	for (const side of [-1, 1]) {
		strip([CURB * side, 0], [CURB * side, STEP], false);
		strip([CURB * side, STEP], [(FRONT + 1) * side, STEP], true);
		strip([(FRONT + 1) * side, STEP], [OUT * side, STEP], true);
	}
	const g = new THREE.BufferGeometry();
	g.setAttribute('position', new THREE.Float32BufferAttribute(position, 3));
	g.setAttribute('normal', new THREE.Float32BufferAttribute(normal, 3));
	g.setAttribute('way', new THREE.Float32BufferAttribute(way, 2));
	g.setIndex(index);
	return g;
}

/** 차도에 흰 칠로 쓴 글씨. 달리며 읽히게 길쭉하다. */
const roadWords = () => pack(256, 768, {
	slow: [256, 768, (g, w, h) => ['히', '천', '천'].forEach((c, i) => {
		g.save();
		g.translate(w / 2, h * (1 / 6 + i / 3));
		g.scale(1.1, 1.18);
		write(g, c, 0, 0, w, 200, FONTS.plain);
		g.restore();
	})],
}, 0).texture;

const f = (x) => x.toFixed(3);

export function buildGround() {
	const uniforms = {
		...shared,
		words: { value: roadWords() },
		mirror: { value: null },
		mirrorDepth: { value: null },
		mirrorSee: { value: new THREE.Matrix4() },
		mirrorBack: { value: new THREE.Matrix4() },
		mirrorOn: { value: 1 },
		spread: { value: 1 },                    // 한 번에 맡는 넓이. 여러 번 나눠 그릴수록 좁다
	};
	const material = new THREE.ShaderMaterial({
		uniforms, side: THREE.DoubleSide,
		vertexShader: /* glsl */`
			attribute vec2 way;
			varying vec3 vWorld;
			varying vec2 vWay;
			varying vec3 vFace;
			void main() {
				vec4 p = modelMatrix * vec4(position, 1.0);
				vWorld = p.xyz;
				vWay = way;
				vFace = normal;
				gl_Position = projectionMatrix * viewMatrix * p;
			}`,
		fragmentShader: /* glsl */`
			${TOWN}
			varying vec2 vWay;
			varying vec3 vFace;
			uniform sampler2D words;
			uniform sampler2D mirror;
			uniform highp sampler2D mirrorDepth;
			uniform mat4 mirrorSee;
			uniform mat4 mirrorBack;
			uniform float mirrorOn;
			uniform float spread;
			uniform vec4 carAt[${CARS}];
			uniform vec4 carSize[${CARS}];

			float rnd(vec2 p) {
				vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
				q += dot(q, q.yzx + 33.33);
				return fract((q.x + q.y) * q.z);
			}
			float band(float x, float a, float b, float w) {
				return clamp((min(x + w * 0.5, b) - max(x - w * 0.5, a)) / w, 0.0, 1.0);
			}
			float bands(float x, float period, float on, float w) {
				float a = x - w * 0.5, b = x + w * 0.5;
				return ((floor(b / period) * on + min(mod(b, period), on)) - (floor(a / period) * on + min(mod(a, period), on))) / w;
			}

			/** x가 edge보다 작으면 1, 크면 0. 경계는 soft만큼 부드럽다. */
			float below(float x, float edge, float soft) { return 1.0 - smoothstep(edge - soft, edge + soft, x); }

			/** 거울 그림에서 그 화소에 보이는 것까지의 거리. */
			float seenFar(vec2 uv, vec3 p) {
				vec4 q = mirrorBack * vec4(vec3(uv, textureLod(mirrorDepth, uv, 0.0).r) * 2.0 - 1.0, 1.0);
				return clamp(distance(q.xyz / q.w, p), 0.05, 260.0);
			}
			vec2 seenAt(vec3 p) {
				vec4 q = mirrorSee * vec4(p, 1.0);
				return clamp(q.xy / q.w * 0.5 + 0.5, 0.002, 0.998);
			}
			/** rough만큼 흩어지는 빛 한 줄기. 스쳐 볼수록(facing이 작을수록) 옆으로는 덜 번진다. */
			vec3 reflection(vec3 p, vec3 ray, float rough, float facing) {
				float far = seenFar(seenAt(p + vec3(0.0, 0.001, 0.0)), p);
				for (int i = 0; i < 2; i++) far = seenFar(seenAt(p + ray * far), p);
				vec2 wide = max(rough * spread * vec2(0.58 * facing, 1.0), 1.2 / vec2(textureSize(mirror, 0)));
				vec3 c = textureGrad(mirror, seenAt(p + ray * far), vec2(wide.x, 0.0), vec2(0.0, wide.y)).rgb;
				return min(c, vec3(9.0));
			}

			/** 흰 칠과 노란 칠. x는 흰색, y는 노란색이 덮은 만큼. */
			vec2 paint(vec2 at, vec2 w) {
				float s = at.x, lat = at.y, off = abs(lat);
				float cross_ = s - ${f(CROSS)};
				float ahead = cross_ * sign(lat);         // 가는 방향에서 건널목까지
				float clear = 1.0 - step(abs(cross_), 5.2);
				float white = (band(off, 3.525, 3.675, w.y) + band(off, 6.825, 6.975, w.y)) * mix(bands(s, 8.0, 3.0, w.x), 1.0, step(-34.0, ahead) * step(ahead, -5.0)) * clear;
				white = max(white, bands(lat + 10.35, 0.9, 0.45, w.y) * band(s, ${f(CROSS - 2.1)}, ${f(CROSS + 2.1)}, w.x) * step(off, 10.3));
				white = max(white, band(ahead, -4.9, -4.45, w.x) * step(0.3, off) * step(off, 10.1));
				float lane = mod(off - 0.3, 3.3) - 1.65;
				if (off < 10.2 && off > 0.3) {
					for (int i = 0; i < 2; i++) {          // 건널목을 알리는 마름모
						vec2 q = vec2(abs(ahead + 52.0 + float(i) * 12.0) / 2.5, abs(lane) / 0.75);
						float edge = q.x + q.y, soft = max(w.x / 2.5 + w.y / 0.75, 0.02);
						white = max(white, below(edge, 1.0, soft * 0.5) * (1.0 - below(edge, 0.76, soft * 0.5)));
					}
					float u = ahead + 24.0;                // 곧장 가라는 화살표
					white = max(white, band(u, 0.0, 3.0, w.x) * band(abs(lane), -0.08, 0.08, w.y));
					float head = 0.42 * (1.0 - (u - 2.9) / 2.0);
					white = max(white, step(2.9, u) * step(u, 4.9) * below(abs(lane), head, w.y));
					float word = ahead + 96.0;
					if (word > 0.0 && word < 9.0 && lat > 0.0) white = max(white, texture(words, vec2(lane / 2.1 + 0.5, word / 9.0)).a);
				}
				float yellow = band(off, 0.10, 0.24, w.y) * step(5.0, abs(cross_));
				yellow = max(yellow, band(off, 10.30, 10.42, w.y) * step(6.0, abs(cross_)));
				return vec2(white, yellow);
			}

			/** 젖어 붙은 은행잎 한 겹. 격자 한 칸에 많아야 한 장. x는 덮은 만큼, y는 잎마다 다른 값. */
			vec2 leaves(vec2 at, float size, float turn, float many) {
				vec2 grid = mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * at / size;
				vec2 cell = floor(grid);
				float r = rnd(cell + turn * 91.0);
				vec2 q = grid - cell - 0.5 + 0.26 * (vec2(rnd(cell + 3.0), rnd(cell + 9.0)) - 0.5);
				float a = r * 40.0;
				q = mat2(cos(a), sin(a), -sin(a), cos(a)) * q / (0.55 + 0.4 * fract(r * 53.0));
				return vec2(step(length(q), 0.40) * step(abs(q.x), 0.10 + 0.75 * (q.y + 0.40)) * step(1.0 - many, fract(r * 71.0)), fract(r * 13.0));
			}

			void main() {
				vec3 p = vWorld;
				vec2 at = vWay;
				float s = at.x, lat = at.y, off = abs(lat);
				vec3 eye = p - cameraPosition;
				float far = length(eye);
				vec3 ray = eye / far;
				vec2 w = max(fwidth(at), vec2(1e-4));
				bool upright = vFace.y < 0.5;
				bool street = off < ${f(CURB)} && !upright;

				vec4 grain = texture(noiseSheet, at * 0.9);
				vec4 mid = texture(noiseSheet, at * vec2(${(62 / LAP).toFixed(8)}, 0.11) + 0.3);
				vec4 wide = texture(noiseSheet, at * vec2(${(10 / LAP).toFixed(8)}, 0.019) + 0.7);
				vec4 bumps = texture(noiseSheet, at * 2.1);

				vec3 albedo;
				float wet, pool, shine = 1.0;
				float lane = mod(off - 0.3, 3.3) - 1.65;
				if (street) {
					albedo = vec3(0.050, 0.049, 0.052) * (0.55 + 0.75 * mid.g) * (0.66 + 0.68 * grain.r);
					// 덧씌운 자리와 이음새
					vec2 cell = floor(vec2(s / 20.0, (off - 0.3) / 3.3));
					float r = rnd(cell + sign(lat) * 31.0);
					vec2 q = vec2(mod(s, 20.0), lane);
					float patchy = band(q.x, 3.0 + 6.0 * r, 8.0 + 11.0 * fract(r * 7.0), w.x) * band(q.y, -1.5, 0.2 + 1.2 * fract(r * 13.0), w.y) * step(0.68, r);
					albedo *= 1.0 - 0.38 * patchy;
					float crack = (1.0 - smoothstep(0.0, 0.022 + w.y, abs(mid.a - 0.5 + 0.10 * (wide.g - 0.5)) * 0.8)) * step(0.55, wide.a);
					albedo *= 1.0 - 0.55 * crack;
					float rut = exp(-pow((abs(lane) - 0.80) / 0.30, 2.0));
					pool = wide.g * 0.58 + mid.a * 0.42 + rut * 0.045 + smoothstep(9.7, 10.6, off) * 0.13 - 0.05 * patchy;
					albedo *= 1.0 - 0.25 * exp(-pow(lane / 0.35, 2.0)) * mid.g;      // 차에서 떨어진 기름
				} else if (upright || off < ${f(CURB + 0.22)}) {
					albedo = vec3(0.21, 0.205, 0.195) * (0.62 + 0.5 * mid.g) * (0.8 + 0.4 * grain.r) * (1.0 - 0.6 * bands(s, 1.0, 0.014, w.x));
					pool = 0.36;
				} else {
					// 보도블록
					float row = floor(off / 0.1);
					float shift = mod(row, 2.0) * 0.1;
					float joint = max(bands(off, 0.1, 0.006, w.y), bands(s + shift, 0.2, 0.006, w.x));
					float one = rnd(vec2(floor((s + shift) / 0.2), row));
					float stripe = step(0.5, fract(off / 1.6 + 0.1));
					vec3 tone = mix(vec3(0.150, 0.142, 0.132), vec3(0.150, 0.082, 0.060), stripe * 0.85);
					albedo = tone * mix(0.74 + 0.5 * one, 1.0, smoothstep(0.05, 0.25, max(w.x, w.y))) * (0.66 + 0.55 * mid.g) * (1.0 - 0.6 * joint);
					float guide = band(off, 13.0, 13.3, w.y);
					albedo = mix(albedo, vec3(0.40, 0.26, 0.05) * (0.7 + 0.3 * mid.g) * (1.0 - 0.25 * bands(off, 0.06, 0.02, w.y)), guide * 0.9);
					if (off > ${f(FRONT)}) albedo = vec3(0.07, 0.068, 0.064) * (0.6 + 0.7 * mid.g);
					pool = wide.a * 0.55 + mid.g * 0.45 - 0.035;
					shine = 0.75;
				}
				float puddle = smoothstep(0.545, 0.60, pool);
				wet = smoothstep(0.20, 0.50, pool);

				if (street) {
					vec2 mark = paint(at, w);
					float worn = smoothstep(0.24, 0.50, grain.a * 0.55 + mid.b * 0.25 + wide.a * 0.35);
					mark *= mix(0.30, 0.92, worn);
					albedo = mix(albedo, vec3(0.50, 0.50, 0.48), mark.x);
					albedo = mix(albedo, vec3(0.52, 0.31, 0.03), mark.y);
					// 맨홀 뚜껑과 빗물받이
					vec2 cell = floor(vec2(s / 28.0, (off - 0.3) / 3.3));
					float r = rnd(cell * 1.7 + sign(lat) * 11.0);
					vec2 q = vec2(mod(s, 28.0) - 4.0 - 20.0 * r, lane - 0.9 * (fract(r * 9.0) - 0.5));
					float d = length(q), soft = max(w.x, w.y);
					if (r > 0.5 && d < 0.5) {
						float lid = below(d, 0.34, soft);
						float mold = bands(q.x, 0.075, 0.03, w.x) * bands(q.y, 0.075, 0.03, w.y);
						albedo = mix(albedo, vec3(0.055, 0.052, 0.050) * (0.6 + 0.8 * mold), lid);
						albedo *= 1.0 - 0.7 * (1.0 - smoothstep(0.0, 0.03 + soft, abs(d - 0.355)));
						puddle *= 1.0 - lid * 0.7;
					}
					float drain = band(off, 10.36, 10.68, w.y) * band(mod(s, 14.0), 5.0, 5.6, w.x);
					albedo = mix(albedo, vec3(0.05) * (1.0 - 0.8 * bands(s, 0.06, 0.03, w.x)), drain);
				}
				// 젖어 붙은 은행잎
				float litter = street ? smoothstep(9.3, 10.65, off) * 0.24 + 0.003 : exp(-pow((off - 11.9) / 1.3, 2.0)) * 0.30;
				if (!upright && off < ${f(FRONT)}) {
					litter *= smoothstep(0.30, 0.68, wide.g * 0.5 + mid.a * 0.5) * 1.6;
					// 크기와 방향이 다른 세 겹을 겹쳐 줄지어 보이지 않게 한다.
					vec2 leaf = leaves(at, 0.090, 0.54, litter * 0.55);
					for (int i = 0; i < 2; i++) {
						vec2 more = leaves(at, 0.113 - 0.041 * float(i), 1.19 + 0.93 * float(i), litter * 0.55);
						leaf = mix(leaf, more, more.x);
					}
					float cover = mix(leaf.x, litter * 0.36, smoothstep(0.025, 0.10, max(w.x, w.y)));
					albedo = mix(albedo, vec3(0.34, 0.21, 0.035) * (0.4 + 0.7 * mix(0.5, leaf.y, leaf.x)), cover);
					puddle *= 1.0 - 0.7 * cover;
				}

				// ---- 빛 ----
				vec3 light = texture(lightFloor, vec2(at.x / ${f(LAP)}, lat / 44.0 + 0.5)).rgb;
				if (upright) light = townLight(p, vFace) * 1.2;
				light += vec3(0.0035, 0.0034, 0.0058);
				float shade = 1.0;
				vec3 lamps = vec3(0.0);
				for (int i = 0; i < ${CARS}; i++) {
					vec4 a = carAt[i], z = carSize[i];
					vec2 d = p.xz - a.xy;
					vec2 q = vec2(dot(d, a.zw), dot(d, vec2(-a.w, a.z)));
					if (abs(q.y) > 15.0 || abs(q.x) > 62.0) continue;
					vec2 e = abs(q) - z.xy + 0.3;
					float edge = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.3;
					shade *= 1.0 - 0.90 * exp(-max(edge + 0.12, 0.0) * 2.4);
					float front = q.x - z.x, back = -q.x - z.x;
					if (front > 0.0 && z.z > 0.0) {
						float open = 0.55 + 0.20 * front;
						float two = exp(-pow((q.y - 0.62) / open, 2.0)) + exp(-pow((q.y + 0.62) / open, 2.0));
						lamps += vec3(1.0, 0.92, 0.78) * z.z * two * smoothstep(0.5, 5.0, front) * exp(-front * 0.075) * (0.85 + 0.3 * (1.0 - smoothstep(0.0, 0.35, abs(abs(q.y) - 0.62) / open)));
					}
					if (back > 0.0 && z.w > 0.0) {         // 0.7m 높이의 미등 둘이 뒤쪽 바닥을 비춘다
						vec2 two = vec2(q.y - 0.56, q.y + 0.56);
						two = back * back + two * two + 0.49;
						lamps += vec3(1.0, 0.045, 0.02) * z.w * 0.7 * back * (1.0 / (two.x * two.x) + 1.0 / (two.y * two.y));
					}
				}
				light = light * shade + lamps;
				vec3 c = albedo * light * mix(1.0, 0.52, wet);

				// ---- 물에 비친 거리 ----
				if (!upright) {
					float rough = mix(mix(0.115, 0.046, wet), 0.0060, puddle) * (street ? 1.0 : 1.15);
					rough *= 0.8 + 0.4 * mid.g;
					vec2 slope = (bumps.bg - 0.5) * mix(0.060, 0.010, puddle);
					vec2 mine = texelFetch(even, (ivec2(gl_FragCoord.xy) + ivec2(jitter.yz)) & 63, 0).rg;
					vec3 sum = vec3(0.0);
					float through = 0.0;
					for (int k = 0; k < ${TAPS}; k++) {
						// 물결의 기울기를 하나씩 골라 그 쪽에서 오는 빛을 가져온다.
						vec2 dice = fract(mine + (jitter.x * ${f(TAPS)} + float(k)) * vec2(0.7548776662, 0.5698402910));
						vec2 tilt = slope + rough * sqrt(-2.0 * log(1.0 - 0.96 * dice.x)) * vec2(cos(6.2832 * dice.y), sin(6.2832 * dice.y));
						vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
						vec3 r = reflect(ray, n);
						r.y = abs(r.y) + 0.002;
						r = normalize(r);
						float facing = max(dot(-ray, n), 0.0);
						float share = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
						share *= mix(mix(0.52, 0.94, wet), 1.0, puddle) * shine;
						vec3 seen = mirrorOn > 0.5 ? reflection(p, r, rough, facing) : airLight(r) + townGlow(p + r * 6.0) * 0.8;
						sum += seen * share;
						through += 1.0 - share;
					}
					c = (c * through + sum) / ${f(TAPS)};
				}
				gl_FragColor = vec4(haze(c, p), 1.0);
			}`,
	});
	const geometry = groundGeometry();
	const group = new THREE.Group();
	const laps = [-1, 0, 1].map(() => new THREE.Mesh(geometry, material));
	group.add(...laps);
	return {
		group, uniforms,
		follow(s) {
			const k = Math.floor(s / LAP);
			laps.forEach((lap, i) => lap.position.set((k + i - 1) * LAP_SHIFT.x, 0, (k + i - 1) * LAP_SHIFT.z));
		},
	};
}
export { STOP };
