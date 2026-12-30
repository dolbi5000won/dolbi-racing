// 뒷바퀴가 젖은 길에서 일으키는 물보라. 차가 지나간 자리(drive.js)와 시간만으로 정해진다.
import * as THREE from 'three';
import { DURATION, hero } from './drive.js';
import { dice, lerp, smooth } from './kit.js';
import { CARS, shared, TOWN } from './light.js';

/** 바퀴 하나가 1초에 내는 덩이 수와 한 덩이가 떠 있는 시간(초). */
const RATE = 60;
const LIFE = 0.28;
const DRAG = 1.5;
const LOOP = RATE * DURATION;

/** t초에 떠 있는 물보라 덩이들. */
export function puffs(t) {
	const list = [];
	for (let k = Math.floor((t - LIFE) * RATE) + 1; k <= t * RATE; k++) {
		const age = t - k / RATE;
		const u = age / LIFE;
		const me = hero(k / RATE);
		const [ahead, right] = [[Math.sin(me.heading), -Math.cos(me.heading)], [Math.cos(me.heading), Math.sin(me.heading)]];
		for (const side of [-1, 1]) {
			const roll = dice((((k % LOOP) + LOOP) % LOOP) * 2 + (side + 1) / 2 + 5000);
			// 처음에는 차를 따라 튀어 나가다가 공기에 막혀 뒤처진다.
			const along = -1.5 + (me.speed * roll.between(0.75, 0.92) * (1 - Math.exp(-DRAG * age))) / DRAG;
			const across = side * (0.78 + roll.between(-0.09, 0.09) + roll.between(-0.5, 1.3) * age);
			const size = lerp(0.1, 0.5, Math.sqrt(u)) * roll.between(0.75, 1.25);
			list.push({
				id: `${k}${side}`,
				x: me.x + ahead[0] * along + right[0] * across,
				y: 0.05 + size * 0.35 + roll.between(0.3, 1.5) * age - 1.4 * age * age,
				z: me.z + ahead[1] * along + right[1] * across,
				size, alpha: smooth(0, 0.16, u) * (1 - u) ** 1.4 * roll.between(0.55, 1), seed: roll(),
			});
		}
	}
	return list;
}

export function buildSpray() {
	const most = 2 * Math.ceil(LIFE * RATE + 1);
	const geometry = new THREE.InstancedBufferGeometry();
	geometry.setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0], 3));
	geometry.setIndex([0, 1, 2, 0, 2, 3]);
	const spot = new THREE.InstancedBufferAttribute(new Float32Array(most * 4), 4);  // 자리와 크기
	const kind = new THREE.InstancedBufferAttribute(new Float32Array(most * 2), 2);  // 짙기와 무늬
	geometry.setAttribute('spot', spot);
	geometry.setAttribute('kind', kind);
	const mesh = new THREE.Mesh(geometry, new THREE.ShaderMaterial({
		uniforms: shared, transparent: true, depthWrite: false,
		vertexShader: /* glsl */`
			attribute vec4 spot;
			attribute vec2 kind;
			varying vec3 vWorld;
			varying vec2 vAt;
			varying vec2 vKind;
			void main() {
				vAt = position.xy;
				vKind = kind;
				vec3 right = vec3(viewMatrix[0][0], viewMatrix[1][0], viewMatrix[2][0]);
				vec3 up = vec3(viewMatrix[0][1], viewMatrix[1][1], viewMatrix[2][1]);
				vWorld = spot.xyz + (right * position.x + up * position.y) * spot.w;
				gl_Position = projectionMatrix * viewMatrix * vec4(vWorld, 1.0);
			}`,
		fragmentShader: /* glsl */`
			${TOWN}
			uniform vec4 carAt[${CARS}];
			varying vec2 vAt;
			varying vec2 vKind;
			void main() {
				float far = dot(vAt, vAt);
				if (far > 1.0) discard;
				float wisp = texture(noiseSheet, vAt * 0.09 + vKind.y * vec2(7.3, 3.9)).g;
				float body = (1.0 - far) * (1.0 - far) * smoothstep(0.25, 0.8, wisp + 0.35 * (1.0 - far));
				float alpha = vKind.x * body * smoothstep(0.0, 0.10, vWorld.y) * 0.105;
				// 거리의 빛과, 가까운 미등의 붉은빛을 받는다.
				vec2 d = vWorld.xz - carAt[0].xy;
				vec2 q = vec2(-dot(d, carAt[0].zw) - 2.05, dot(d, vec2(-carAt[0].w, carAt[0].z)));
				float red = 0.0;
				for (int side = -1; side <= 1; side += 2) red += 0.030 / (0.12 + q.x * q.x + pow(q.y - 0.56 * float(side), 2.0) + pow(vWorld.y - 0.7, 2.0));
				vec3 c = townGlow(vWorld) * 1.9 + vec3(0.03) + vec3(1.0, 0.07, 0.04) * red;
				gl_FragColor = vec4(c, alpha);
			}`,
	}));
	mesh.frustumCulled = false;
	mesh.renderOrder = 5;
	return {
		mesh,
		set(t) {
			const list = puffs(t);
			list.forEach((p, i) => {
				spot.setXYZW(i, p.x, p.y, p.z, p.size);
				kind.setXY(i, p.alpha, p.seed);
			});
			geometry.instanceCount = list.length;
			spot.needsUpdate = kind.needsUpdate = true;
		},
	};
}
