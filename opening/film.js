// 화질 처리: 조금씩 다른 순간을 여러 번 그려 섞고(계단 현상, 움직임 번짐), 빛 번짐과 색을 입힌다.
import * as THREE from 'three';

/** 후처리 앞에서 막는 밝기 상한. 점 하나가 너무 밝아 번짐이 튀는 일을 막는다. */
export const CAP = 9;

const screen = new THREE.Mesh(new THREE.PlaneGeometry(2, 2));
screen.frustumCulled = false;
const stage = new THREE.Scene();
stage.add(screen);
const eye = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);

/** 화면 전체에 그리는 셰이더 하나. */
class Pass {
	constructor(fragmentShader, uniforms = {}, extra = {}) {
		this.uniforms = Object.fromEntries(Object.entries(uniforms).map(([key, value]) => [key, { value }]));
		this.material = new THREE.ShaderMaterial({
			vertexShader: 'varying vec2 vUv; void main() { vUv = uv; gl_Position = vec4(position.xy, 0.0, 1.0); }',
			fragmentShader, uniforms: this.uniforms, depthTest: false, depthWrite: false, ...extra,
		});
	}

	draw(renderer, target, values = {}) {
		for (const [key, value] of Object.entries(values)) this.uniforms[key].value = value;
		screen.material = this.material;
		renderer.setRenderTarget(target);
		const clearing = renderer.autoClear;
		renderer.autoClear = false;  // 앞서 섞은 그림을 지우지 않는다
		renderer.render(stage, eye);
		renderer.autoClear = clearing;
	}
}

const target = (w, h, type, more = {}) => new THREE.WebGLRenderTarget(Math.max(1, Math.round(w)), Math.max(1, Math.round(h)), {
	type, format: THREE.RGBAFormat, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter, depthBuffer: false, generateMipmaps: false, ...more,
});

export class Film {
	constructor(renderer, width, height) {
		this.renderer = renderer;
		this.width = width;
		this.height = height;
		this.shot = target(width, height, THREE.HalfFloatType, { depthBuffer: true });
		this.sum = target(width, height, THREE.FloatType, { minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter });
		this.mean = target(width, height, THREE.HalfFloatType);
		this.print = target(width, height, THREE.UnsignedByteType);
		this.down = [];
		this.up = [];
		for (let i = 1; i <= 8; i++) {
			const [w, h] = [width / 2 ** i, height / 2 ** i];
			if (Math.min(w, h) < 3) break;
			this.down.push(target(w, h, THREE.HalfFloatType));
			this.up.push(target(w, h, THREE.HalfFloatType));
		}

		this.adding = new Pass(`
			uniform sampler2D shot; uniform float share; uniform float cap; varying vec2 vUv;
			void main() {
				vec3 c = max(texture2D(shot, vUv).rgb, vec3(0.0));
				c *= min(1.0, cap / max(max(c.r, max(c.g, c.b)), 1e-4));
				gl_FragColor = vec4(c * share, share);
			}`, { shot: null, share: 1, cap: CAP }, {
			transparent: true, blending: THREE.CustomBlending, blendEquation: THREE.AddEquation, blendSrc: THREE.OneFactor, blendDst: THREE.OneFactor,
		});
		this.copying = new Pass('uniform sampler2D from; varying vec2 vUv; void main() { gl_FragColor = vec4(texture2D(from, vUv).rgb, 1.0); }', { from: null });
		this.shrinking = new Pass(`
			uniform sampler2D from; uniform vec2 dot_; varying vec2 vUv;
			vec3 at(float x, float y) { return texture2D(from, vUv + vec2(x, y) * dot_).rgb; }
			void main() {
				vec3 c = at(0.0, 0.0) * 0.125;
				c += (at(-1.0, -1.0) + at(1.0, -1.0) + at(-1.0, 1.0) + at(1.0, 1.0)) * 0.125;
				c += (at(-2.0, 0.0) + at(2.0, 0.0) + at(0.0, -2.0) + at(0.0, 2.0)) * 0.0625;
				c += (at(-2.0, -2.0) + at(2.0, -2.0) + at(-2.0, 2.0) + at(2.0, 2.0)) * 0.03125;
				gl_FragColor = vec4(c, 1.0);
			}`, { from: null, dot_: new THREE.Vector2() });
		this.growing = new Pass(`
			uniform sampler2D small; uniform sampler2D here; uniform vec2 dot_; uniform float keep; varying vec2 vUv;
			vec3 at(float x, float y) { return texture2D(small, vUv + vec2(x, y) * dot_).rgb; }
			void main() {
				vec3 c = at(0.0, 0.0) * 4.0 + (at(-1.0, 0.0) + at(1.0, 0.0) + at(0.0, -1.0) + at(0.0, 1.0)) * 2.0;
				c = (c + at(-1.0, -1.0) + at(1.0, -1.0) + at(-1.0, 1.0) + at(1.0, 1.0)) / 16.0;
				gl_FragColor = vec4(mix(texture2D(here, vUv).rgb, c, keep), 1.0);
			}`, { small: null, here: null, dot_: new THREE.Vector2(), keep: 0.62 });
		this.printing = new Pass(`
			uniform sampler2D picture; uniform sampler2D soft; uniform float glow; uniform float exposure; uniform float seed; uniform float aspect; uniform float top;
			varying vec2 vUv;
			float hash(vec2 p) {  // 자리와 장면 번호만으로 정해지는 노이즈
				vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973) + seed);
				q += dot(q, q.yzx + 33.33);
				return fract((q.x + q.y) * q.z);
			}
			vec3 curve(vec3 x) {
				vec3 a = x * x, b = a * a;
				return 15.5 * b * a - 40.14 * b * x + 31.96 * b - 6.868 * a * x + 0.4298 * a + 0.1191 * x - 0.00232;
			}
			vec3 film(vec3 c) {  // AgX: 아주 밝은 색도 제 빛깔을 지키며 하얗게 넘어간다
				c = mat3(0.842479062, 0.042328242, 0.042375655, 0.0784336, 0.878468636, 0.0784336, 0.079223745, 0.079166127, 0.879142974) * c;
				c = clamp((log2(max(c, vec3(1e-7))) + 12.47393) / 16.5, 0.0, 1.0);
				c = curve(c);
				float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
				c = pow(max(c, vec3(0.0)), vec3(1.16));
				c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.32);
				return mat3(1.196879005, -0.052896852, -0.052971636, -0.098020881, 1.15190313, -0.09804345, -0.099029744, -0.098961177, 1.151073673) * c;
			}
			void main() {
				vec3 c = mix(texture2D(picture, vUv).rgb, texture2D(soft, vUv).rgb, glow);
				vec2 p = (vUv - 0.5) * vec2(aspect / 1.777, 1.0) * 2.0;
				c *= 1.0 - 0.20 * smoothstep(0.55, 1.75, dot(p, p));  // 가장자리를 살짝 누른다
				vec2 title = (vUv - vec2(0.5, 0.88)) / vec2(0.34, 0.17);  // 위쪽 글자 자리를 어둡게 비운다
				c *= mix(1.0, top, smoothstep(0.60, 0.95, vUv.y)) * (1.0 - 0.45 * exp(-dot(title, title)));
				c = film(c * exposure);
				float grain = hash(gl_FragCoord.xy) + hash(gl_FragCoord.xy + 71.7) - 1.0;
				float l = dot(c, vec3(0.33));
				c += grain * (1.15 / 255.0 + 0.010 * smoothstep(0.0, 0.2, l) * (1.0 - smoothstep(0.35, 0.95, l)));
				gl_FragColor = vec4(c, 1.0);
			}`, { picture: null, soft: null, glow: 0.11, exposure: 1.6, seed: 0, aspect: width / height, top: 0.5 });
	}

	clear() {
		this.renderer.setRenderTarget(this.sum);
		this.renderer.setClearColor(0x000000, 0);
		this.renderer.clear(true, false, false);
		this.count = 0;
	}

	/** 방금 그린 this.shot을 share만큼 섞는다. */
	add(share) {
		this.adding.draw(this.renderer, this.sum, { shot: this.shot.texture, share });
	}

	/** 섞은 그림에 번짐과 색을 입혀 this.print에, canvas가 참이면 화면에도 그린다. */
	develop(seed, look = {}, canvas = false) {
		const r = this.renderer;
		this.copying.draw(r, this.mean, { from: this.sum.texture });
		let from = this.mean;
		for (const to of this.down) {
			this.shrinking.draw(r, to, { from: from.texture, dot_: new THREE.Vector2(1 / from.width, 1 / from.height) });
			from = to;
		}
		for (let i = this.down.length - 2; i >= 0; i--) {
			const small = i === this.down.length - 2 ? this.down[i + 1] : this.up[i + 1];
			this.growing.draw(r, this.up[i], { small: small.texture, here: this.down[i].texture, dot_: new THREE.Vector2(1 / small.width, 1 / small.height) });
		}
		const values = { picture: this.mean.texture, soft: this.up[0].texture, seed: (seed * 0.61803) % 1, ...look };
		this.printing.draw(r, this.print, values);
		if (canvas) this.printing.draw(r, null, values);
	}

	/** 완성된 그림의 RGBA 바이트. 아래 줄부터 담긴다. */
	pixels() {
		const bytes = new Uint8Array(this.width * this.height * 4);
		this.renderer.readRenderTargetPixels(this.print, 0, 0, this.width, this.height, bytes);
		return bytes;
	}
}
