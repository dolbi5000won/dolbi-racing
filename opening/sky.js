// 비 갠 밤하늘. 낮은 구름, 먼 건물 숲, 언덕 위에 불 켜진 탑을 셰이더로 그린다.
import * as THREE from 'three';
import { shared, TOWN } from './light.js';

export function buildSky() {
	const mesh = new THREE.Mesh(new THREE.SphereGeometry(1500, 48, 24), new THREE.ShaderMaterial({
		side: THREE.BackSide, depthWrite: false, uniforms: { ...shared },
		vertexShader: 'varying vec3 vWorld; void main() { vec4 p = modelMatrix * vec4(position, 1.0); vWorld = p.xyz; gl_Position = projectionMatrix * viewMatrix * p; }',
		fragmentShader: /* glsl */`
			${TOWN}
			float rnd(vec2 p) {
				vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
				q += dot(q, q.yzx + 33.33);
				return fract((q.x + q.y) * q.z);
			}
			/** x가 0보다 작으면 1. 경계는 픽셀 하나만큼 부드럽다. */
			float under(float x, float w) { return clamp(0.5 - 0.5 * x / w, 0.0, 1.0); }
			/** 폭이 wide인 건물이 늘어선 먼 거리 한 겹. */
			void row(inout vec3 c, vec2 p, float wide, float low, float vary, float seed, float dim, float w) {
				float id = floor(p.x / wide);
				float tall = low + vary * pow(rnd(vec2(id, seed)), 2.2);
				float narrow = wide * mix(0.36, 0.5, rnd(vec2(id, seed + 4.0)));
				float x = abs(p.x - (id + 0.5) * wide);
				float body = under(p.y - tall, w) * under(x - narrow, w);
				vec3 wall = airLight(normalize(vec3(p.x, 0.02, -1.0))) * dim;
				vec2 cell = vec2(0.0030, 0.0034);
				vec2 n = floor(p / cell);
				vec2 q = abs(p - (n + 0.5) * cell);
				float r = rnd(n + seed * 17.0);
				float lit = step(0.80, r) * under(q.x - 0.0009, w) * under(q.y - 0.0008, w);
				wall += mix(vec3(1.0, 0.70, 0.40), vec3(0.75, 0.88, 1.0), step(0.5, fract(r * 31.0))) * lit * (0.05 + 0.22 * fract(r * 77.0));
				c = mix(c, wall, body);
			}
			void main() {
				vec3 d = normalize(vWorld - cameraPosition);
				vec3 c = airLight(d);
				vec2 p = vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0)));
				float w = max(fwidth(p.y), 1e-5);
				// 도시 불빛에 밑이 물든 구름
				float cloud = texture(noiseSheet, vec2(p.x * 0.42 + 0.2, p.y * 1.3)).g * 0.65 + texture(noiseSheet, vec2(p.x * 1.1, p.y * 3.1 + 0.4)).a * 0.35;
				c += vec3(0.030, 0.020, 0.024) * smoothstep(0.42, 0.85, cloud) * exp(-max(p.y, 0.0) * 4.2);

				// 언덕과 탑
				float hill = 0.072 * exp(-pow((p.x + 0.035) / 0.17, 2.0)) + 0.030 * exp(-pow((p.x - 0.30) / 0.22, 2.0)) + 0.034 * exp(-pow((p.x + 0.46) / 0.2, 2.0))
					+ 0.006 * texture(noiseSheet, vec2(p.x * 1.7, 0.3)).g;
				vec3 slope = airLight(normalize(vec3(p.x, 0.03, -1.0))) * 0.42;
				float lampRow = step(0.93, rnd(floor(p / 0.0028))) * smoothstep(0.02, 0.06, hill - p.y) * step(p.y, hill);
				c = mix(c, slope + vec3(1.0, 0.75, 0.45) * lampRow * 0.05, under(p.y - hill, w));
				vec2 t = p - vec2(-0.030, 0.071);
				float x = abs(t.x);
				float shaft = under(x - mix(0.0021, 0.0013, clamp(t.y / 0.036, 0.0, 1.0)), w) * step(0.0, t.y) * step(t.y, 0.036);
				float pod = under(x - 0.0058 * smoothstep(0.024, 0.029, t.y) * (1.0 - smoothstep(0.036, 0.0395, t.y)), w) * step(0.024, t.y) * step(t.y, 0.0395);
				float mast = under(x - mix(0.0012, 0.0004, clamp((t.y - 0.036) / 0.03, 0.0, 1.0)), w) * step(0.036, t.y) * step(t.y, 0.066);
				c = mix(c, vec3(0.10, 0.34, 0.42) * (0.75 + 0.5 * t.y / 0.036), shaft);
				c = mix(c, mix(vec3(0.14, 0.42, 0.50), vec3(1.0, 0.86, 0.62) * 0.9, 1.0 - smoothstep(0.0, 0.0006, abs(t.y - 0.0325) - 0.0012)), pod);
				c = mix(c, vec3(0.30, 0.10, 0.09), mast);
				c += vec3(1.0, 0.10, 0.06) * 1.6 * exp(-dot(t - vec2(0.0, 0.066), t - vec2(0.0, 0.066)) / 1.6e-6);
				c += vec3(0.04, 0.12, 0.15) * exp(-length(vec2(t.x * 1.4, t.y - 0.030)) * 65.0);

				row(c, p + vec2(0.013, 0.0), 0.041, 0.022, 0.060, 3.0, 0.62, w);
				row(c, p, 0.029, 0.016, 0.040, 7.0, 0.46, w);
				gl_FragColor = vec4(c, 1.0);
			}`,
	}));
	mesh.frustumCulled = false;
	mesh.renderOrder = -10;
	return mesh;
}
