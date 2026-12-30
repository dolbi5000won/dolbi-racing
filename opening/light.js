// 거리의 빛과 공기. 간판, 가게, 가로등의 빛을 미리 셈해 입체 그림에 담아 두고 모든 재질이 나눠 쓴다.
import * as THREE from 'three';
import { LAP, LAP_SHIFT, road } from './drive.js';
import { dice } from './kit.js';

/** 빛을 담는 칸: 길 방향 1m, 옆으로 1m, 위로 1.5m. */
const GRID = [560, 44, 16];
const REACH = [LAP, 44, 24];
/** 바닥만 따로 더 곱게 담는다. */
const FLOOR = [2800, 176];
/** 바닥에 그림자와 불빛을 드리우는 차의 수. */
export const CARS = 16;
/** 이보다 멀면(m) 그리지 않는다. */
export const VIEW = 490;

const half = THREE.DataUtils.toHalfFloat;
const f = (x) => x.toFixed(1);

/** z 자리마다 길의 s, x, 방향. 세상의 점을 길 위의 자리로 바꿀 때 쓴다. */
function roadTable(size = 2048) {
	const data = new Float32Array(size * 4);
	let s = 0;
	for (let i = 0; i < size; i++) {
		const u = (i + 0.5) / size;
		for (let k = 0; k < 5; k++) {
			const p = road(s);
			s += (p.z - u * LAP_SHIFT.z) / Math.cos(p.heading);
		}
		const p = road(s);
		data.set([s - u * LAP, p.x - u * LAP_SHIFT.x, p.heading, 0], i * 4);
	}
	const table = new THREE.DataTexture(data, size, 1, THREE.RGBAFormat, THREE.FloatType);
	table.wrapS = THREE.RepeatWrapping;
	table.minFilter = table.magFilter = THREE.LinearFilter;
	table.needsUpdate = true;
	return table;
}

/** 이음매 없이 되풀이되는 얼룩. r은 잔 알갱이, g와 a는 부드러운 구름, b는 굵은 알갱이. */
function noiseSheet(size = 512) {
	const roll = dice(9071);
	const cloud = (cells, octaves) => {
		const sum = new Float32Array(size * size);
		let [weight, total] = [1, 0];
		for (let o = 0; o < octaves; o++, cells *= 2, weight *= 0.55) {
			const grid = Float32Array.from({ length: cells * cells }, () => roll());
			total += weight;
			for (let y = 0; y < size; y++) {
				const v = (y / size) * cells;
				const [y0, fy] = [Math.floor(v), v % 1];
				const ty = fy * fy * (3 - 2 * fy);
				const [r0, r1] = [y0 * cells, ((y0 + 1) % cells) * cells];
				for (let x = 0; x < size; x++) {
					const u = (x / size) * cells;
					const [x0, fx] = [Math.floor(u), u % 1];
					const tx = fx * fx * (3 - 2 * fx);
					const x1 = (x0 + 1) % cells;
					const a = grid[r0 + x0] + (grid[r0 + x1] - grid[r0 + x0]) * tx;
					const b = grid[r1 + x0] + (grid[r1 + x1] - grid[r1 + x0]) * tx;
					sum[y * size + x] += (a + (b - a) * ty) * weight;
				}
			}
		}
		return sum.map((v) => v / total);
	};
	const layers = [Float32Array.from({ length: size * size }, () => roll()), cloud(4, 6), cloud(96, 2), cloud(6, 5)];
	const data = new Uint8Array(size * size * 4);
	for (let i = 0; i < size * size; i++) {
		data[i * 4] = layers[0][i] * 255;
		for (const [c, gain] of [[1, 1.9], [2, 1.5], [3, 1.9]]) data[i * 4 + c] = Math.min(Math.max((layers[c][i] - 0.5) * gain + 0.5, 0), 1) * 255;
	}
	const sheet = new THREE.DataTexture(data, size, size, THREE.RGBAFormat);
	sheet.wrapS = sheet.wrapT = THREE.RepeatWrapping;
	sheet.minFilter = THREE.LinearMipmapLinearFilter;
	sheet.magFilter = THREE.LinearFilter;
	sheet.generateMipmaps = true;
	sheet.anisotropy = 16;
	sheet.needsUpdate = true;
	return sheet;
}

/**
 * 이웃한 점끼리 값이 고르게 흩어진 노이즈(블루 노이즈). 반사를 뽑는 자리를 화소마다 다르게 해도
 * 알갱이가 뭉쳐 보이지 않는다. 빈 곳이 가장 넓은 자리를 차례로 채워 순서를 매긴다.
 */
function evenNoise(size = 64) {
	const n = size * size;
	const data = new Float32Array(n * 2);
	const near = Float32Array.from({ length: n }, (_, i) => {
		const [x, y] = [i % size, Math.floor(i / size)].map((v) => Math.min(v, size - v));
		return Math.exp(-(x * x + y * y) / 4.5);
	});
	for (const channel of [0, 1]) {
		const roll = dice(611 + channel);
		const crowd = Float32Array.from({ length: n }, () => roll() * 1e-3);
		for (let rank = 0; rank < n; rank++) {
			let best = 0;
			for (let i = 1; i < n; i++) if (crowd[i] < crowd[best]) best = i;
			data[best * 2 + channel] = (rank + 0.5) / n;
			const [bx, by] = [best % size, Math.floor(best / size)];
			for (let y = 0; y < size; y++) {
				const row = ((y - by + size) % size) * size;
				for (let x = 0; x < size; x++) crowd[y * size + x] += near[row + ((x - bx + size) % size)];
			}
			crowd[best] = Infinity;
		}
	}
	const sheet = new THREE.DataTexture(data, size, size, THREE.RGFormat, THREE.FloatType);
	sheet.needsUpdate = true;
	return sheet;
}

/** 모든 재질이 함께 쓰는 값. */
export const shared = {
	roadTable: { value: null },
	noiseSheet: { value: null },
	even: { value: evenNoise() },
	jitter: { value: new THREE.Vector3() },  // 한 장 안에서 몇 번째로 그리는지, 이번 장의 노이즈 자리
	lightR: { value: null },
	lightG: { value: null },
	lightB: { value: null },
	lightFloor: { value: null },
	carAt: { value: Array.from({ length: CARS }, () => new THREE.Vector4()) },    // x, z, 앞쪽 x, 앞쪽 z
	carSize: { value: Array.from({ length: CARS }, () => new THREE.Vector4()) },  // 반 길이, 반 폭, 전조등, 미등
	beamAt: { value: new THREE.Vector3() },
	beamTo: { value: new THREE.Vector2(0, -1) },
	envAt: { value: new THREE.Vector4() },   // 주변 풍경을 찍은 자리와 길에서의 lateral
	envWay: { value: 0 },                    // 그 자리의 길 방향
};

/** GLSL: 길 위의 자리, 거리의 빛, 랠리카의 전조등, 안개. */
export const TOWN = /* glsl */`
	varying vec3 vWorld;
	uniform sampler2D roadTable;
	uniform sampler2D noiseSheet;
	uniform sampler2D even;
	uniform vec3 jitter;
	uniform sampler2D lightFloor;
	uniform highp sampler3D lightR;
	uniform highp sampler3D lightG;
	uniform highp sampler3D lightB;
	uniform vec3 beamAt;
	uniform vec2 beamTo;

	/** 뒤따르는 차의 불빛. 랠리카의 뒷모습만 은은하게 밝힌다. */
	vec3 follower(vec3 p, vec3 n) {
		float low = 0.45 + 0.55 * exp(-max(p.y - 0.55, 0.0) * 1.7);
		return vec3(1.0, 0.90, 0.76) * 0.20 * low * max(dot(n, normalize(vec3(-beamTo.x, 0.16, -beamTo.y))), 0.0);
	}
	/** 세상의 점 → (s, lateral, 길 방향) */
	vec3 roadOf(vec3 p) {
		float lap = p.z / ${LAP_SHIFT.z.toFixed(6)};
		vec3 r = texture(roadTable, vec2(lap, 0.5)).xyz;
		float dx = p.x - r.y - lap * ${LAP_SHIFT.x.toFixed(6)};
		return vec3(lap * ${LAP.toFixed(1)} + r.x + dx * sin(r.z), dx * cos(r.z), r.z);
	}
	vec3 fieldAt(vec3 way, float y) {
		return vec3(way.x / ${REACH[0].toFixed(1)}, way.y / ${REACH[1].toFixed(1)} + 0.5, y / ${REACH[2].toFixed(1)});
	}
	/** 법선 n인 면이 받는 거리의 빛. 하얀 면이라면 이만큼 밝게 보인다. */
	vec3 townLight(vec3 p, vec3 n) {
		vec3 way = roadOf(p);
		vec3 q = fieldAt(way, p.y);
		float c = cos(way.z), s = sin(way.z);
		vec4 b = vec4(0.30, 0.56 * vec3(n.x * s - n.z * c, n.y, n.x * c + n.z * s));
		vec3 e = vec3(dot(texture(lightR, q), b), dot(texture(lightG, q), b), dot(texture(lightB, q), b));
		return max(e, vec3(0.0)) + vec3(0.0085, 0.0076, 0.0110);
	}
	/** 방향을 가리지 않고 모은 빛. 나뭇잎처럼 빛이 배어드는 것에 쓴다. */
	vec3 townGlow(vec3 p) {
		vec3 q = fieldAt(roadOf(p), p.y);
		return vec3(texture(lightR, q).x, texture(lightG, q).x, texture(lightB, q).x) * 0.3;
	}
	/** 랠리카의 전조등이 비추는 빛. 위로는 끊긴다. */
	vec3 beam(vec3 p, vec3 n) {
		vec3 d = p - beamAt;
		float x = d.x * beamTo.x + d.z * beamTo.y;
		if (x < 0.4) return vec3(0.0);
		float side = (d.z * beamTo.x - d.x * beamTo.y) / x;
		float up = d.y / x + 0.012;
		float cutoff = up < 0.0 ? 1.0 : exp(-up * up * 900.0) * 0.96 + 0.04 * exp(-up * up * 14.0);
		float power = 30.0 * exp(-side * side * 7.0) * cutoff / (dot(d, d) + 6.0) * exp(-x * 0.012);
		return vec3(1.0, 0.93, 0.80) * power * max(dot(n, -normalize(d)), 0.0);
	}
	/** 하늘과 먼 공기의 빛. 지평선 쪽이 도시 불빛으로 불그스름하다. */
	vec3 airLight(vec3 dir) {
		float up = max(dir.y, 0.0);
		vec3 low = mix(vec3(0.034, 0.026, 0.040), vec3(0.060, 0.040, 0.044), exp(-pow(dir.x * 2.6 + 0.1, 2.0)));
		return mix(vec3(0.0030, 0.0036, 0.0085), low, exp(-up * 7.5));
	}
	vec3 haze(vec3 color, vec3 p) {
		vec3 ray = p - cameraPosition;
		float far = length(ray);
		// 먼 거리는 여러 번 나눠 그리는 동안 점점 덜 그려서 하늘 그림(sky.js)으로 녹아든다.
		float gone = smoothstep(${f(VIEW - 130)}, ${f(VIEW - 10)}, far);
		if (gone > 0.0 && fract(texelFetch(even, (ivec2(gl_FragCoord.xy) + ivec2(jitter.yz)) & 63, 0).r + jitter.x * 0.61803399) < gone) discard;
		return mix(airLight(ray / far), color, exp(-far * 0.0044));
	}
`;

const NEAR_REFLECTION = /* glsl */`
	uniform vec4 envAt;
	uniform float envWay;
	/** 거리의 벽까지 거리를 셈해, 찍어 둔 풍경에서 어느 쪽을 볼지 바로잡는다. */
	vec3 streetRay(vec3 p, vec3 dir) {
		vec3 o = p - envAt.xyz;
		vec2 right = vec2(cos(envWay), sin(envWay));
		vec2 ahead = vec2(right.y, -right.x);
		float side = dot(dir.xz, right), along = dot(dir.xz, ahead);
		float a = ((side > 0.0 ? 15.8 : -15.8) - envAt.w - dot(o.xz, right)) / (abs(side) < 1e-4 ? 1e-4 : side);
		float b = ((along > 0.0 ? 46.0 : -46.0) - dot(o.xz, ahead)) / (abs(along) < 1e-4 ? 1e-4 : along);
		float c = ((dir.y > 0.0 ? 13.0 : 0.0) - p.y) / (abs(dir.y) < 1e-4 ? 1e-4 : dir.y);
		return o + dir * max(min(min(a, b), c), 0.05);
	}
`;

/** three.js의 기본 재질이 거리의 빛을 받고, 찍어 둔 주변 풍경을 비추게 한다. */
export function lit(material, { headlight = true, hero = false } = {}) {
	material.fog = true;
	material.onBeforeCompile = (shader) => {
		Object.assign(shader.uniforms, shared);
		const reflection = THREE.ShaderChunk.envmap_physical_pars_fragment.replaceAll(
			'reflectVec = transformDirectionByInverseViewMatrix( reflectVec, viewMatrix );',
			'reflectVec = streetRay( vWorld, transformDirectionByInverseViewMatrix( reflectVec, viewMatrix ) );');
		shader.fragmentShader = shader.fragmentShader
			.replace('#include <common>', `#include <common>\n${TOWN}\n${NEAR_REFLECTION}`)
			.replace('#include <envmap_physical_pars_fragment>', reflection)
			.replace('#include <lights_fragment_maps>', /* glsl */`
				vec3 outward = transformNormalByInverseViewMatrix( geometryNormal, viewMatrix );
				irradiance += PI * ( townLight( vWorld, outward )${headlight ? ' + beam( vWorld, outward )' : ''}${hero ? ' + follower( vWorld, outward )' : ''} );
				#ifdef USE_ENVMAP
					radiance += getIBLRadiance( geometryViewDir, geometryNormal, material.roughness );
					#ifdef USE_CLEARCOAT
						clearcoatRadiance += getIBLRadiance( geometryViewDir, geometryClearcoatNormal, material.clearcoatRoughness );
					#endif
				#endif`);
	};
	material.customProgramCacheKey = () => `lit${headlight}${hero}`;
	return material;
}

// 안개는 기본 재질과 직접 쓴 재질이 똑같이 쓴다. vWorld는 셰이더마다 한 번만 만든다.
Object.assign(THREE.ShaderChunk, {
	fog_pars_vertex: /* glsl */`
		#ifdef USE_FOG
			varying vec3 vWorld;
		#endif`,
	fog_vertex: /* glsl */`
		#ifdef USE_FOG
			vec4 worldSpot = vec4( transformed, 1.0 );
			#ifdef USE_INSTANCING
				worldSpot = instanceMatrix * worldSpot;
			#endif
			vWorld = ( modelMatrix * worldSpot ).xyz;
		#endif`,
	fog_pars_fragment: '',
	fog_fragment: /* glsl */`
		#ifdef USE_FOG
			gl_FragColor.rgb = haze( gl_FragColor.rgb, vWorld );
		#endif`,
});

/** 스스로 빛나기만 하는 기본 재질. */
export function glowing(material) {
	material.fog = true;
	material.onBeforeCompile = (shader) => {
		Object.assign(shader.uniforms, shared);
		shader.fragmentShader = shader.fragmentShader.replace('#include <common>', `#include <common>\n${TOWN}`);
	};
	material.customProgramCacheKey = () => 'glowing';
	return material;
}

/**
 * 빛나는 것들의 목록을 받아 빛을 미리 셈한다. 빛 하나는
 * { s, lateral, y, color: 밝기×넓이, facing: [길 쪽, 위쪽, 옆쪽] 바라보는 방향이나 null, lamp: 가로등이면 true }
 */
export function bake(lights) {
	const [nx, ny, nz] = GRID;
	const [cx, cy, cz] = REACH.map((r, i) => r / GRID[i]);
	const cells = [0, 1, 2].map(() => new Float32Array(nx * ny * nz * 4));
	const [fx, fy] = FLOOR;
	const floor = new Float32Array(fx * fy * 3);
	for (const { s, lateral, y, color, facing, lamp } of lights) {
		const strong = Math.max(...color);
		if (strong <= 0) continue;
		const far = Math.min(Math.max(Math.sqrt(strong / 0.012), 5), 30);
		/** 빛에서 (dx, dy, dz)만큼 떨어진 곳에 닿는 세기. */
		const flux = (dx, dy, dz, d2) => {
			let out = 1;
			if (facing) out = Math.max(0, (dx * facing[0] + dy * facing[1] + dz * facing[2]) / Math.sqrt(d2 + 0.05));
			if (lamp) {
				const down = -dy / Math.sqrt(d2 + 0.05);
				out = down < 0.12 ? 0 : Math.min((down - 0.12) / 0.3, 1) * (1.6 - 0.8 * down);  // 옆으로 넓게 퍼지는 등
			}
			const edge = Math.max(0, 1 - d2 / (far * far));
			return (out * edge * edge) / (Math.PI * (d2 + 0.35));
		};
		for (let j = Math.max(0, Math.floor((lateral + 22 - far) / cy)); j < Math.min(ny, (lateral + 22 + far) / cy); j++) {
			const dz = (j + 0.5) * cy - 22 - lateral;
			for (let k = Math.max(0, Math.floor((y - far) / cz)); k < Math.min(nz, (y + far) / cz); k++) {
				const dy = (k + 0.5) * cz - y;
				for (let i = Math.floor((s - far) / cx); i < (s + far) / cx; i++) {
					const dx = (i + 0.5) * cx - s;
					const d2 = dx * dx + dy * dy + dz * dz;
					if (d2 > far * far) continue;
					const e = flux(dx, dy, dz, d2);
					if (e <= 0) continue;
					const at = ((k * ny + j) * nx + (((i % nx) + nx) % nx)) * 4;
					const d = Math.sqrt(d2) + 1e-4;
					for (let c = 0; c < 3; c++) {
						const v = e * color[c];
						const cell = cells[c];
						cell[at] += v;
						cell[at + 1] -= (v * dx) / d;
						cell[at + 2] -= (v * dy) / d;
						cell[at + 3] -= (v * dz) / d;
					}
				}
			}
		}
		const [gx, gy] = [LAP / fx, 44 / fy];
		for (let j = Math.max(0, Math.floor((lateral + 22 - far) / gy)); j < Math.min(fy, (lateral + 22 + far) / gy); j++) {
			const dz = (j + 0.5) * gy - 22 - lateral;
			for (let i = Math.floor((s - far) / gx); i < (s + far) / gx; i++) {
				const dx = (i + 0.5) * gx - s;
				const d2 = dx * dx + y * y + dz * dz;
				if (d2 > far * far) continue;
				const e = (flux(dx, -y, dz, d2) * y) / Math.sqrt(d2 + 1e-4);
				const at = (j * fx + (((i % fx) + fx) % fx)) * 3;
				for (let c = 0; c < 3; c++) floor[at + c] += e * color[c];
			}
		}
	}
	const volume = (data) => {
		const t = new THREE.Data3DTexture(Uint16Array.from(data, half), nx, ny, nz);
		t.format = THREE.RGBAFormat;
		t.type = THREE.HalfFloatType;
		t.minFilter = t.magFilter = THREE.LinearFilter;
		t.wrapS = THREE.RepeatWrapping;
		t.wrapT = t.wrapR = THREE.ClampToEdgeWrapping;
		t.needsUpdate = true;
		return t;
	};
	[shared.lightR.value, shared.lightG.value, shared.lightB.value] = cells.map(volume);
	const ground = new Uint16Array(fx * fy * 4);
	for (let i = 0; i < fx * fy; i++) {
		for (let c = 0; c < 3; c++) ground[i * 4 + c] = half(floor[i * 3 + c]);
		ground[i * 4 + 3] = half(1);
	}
	const sheet = new THREE.DataTexture(ground, fx, fy, THREE.RGBAFormat, THREE.HalfFloatType);
	sheet.wrapS = THREE.RepeatWrapping;
	sheet.minFilter = sheet.magFilter = THREE.LinearFilter;
	sheet.needsUpdate = true;
	shared.lightFloor.value = sheet;
	shared.roadTable.value ??= roadTable();
	shared.noiseSheet.value ??= noiseSheet();
}
