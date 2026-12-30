// 장면을 모아 한 장씩 그린다. 언제의 모습인지는 drive.js가 시간만 보고 정한다.
import * as THREE from 'three';
import { buildBus, buildCar, buildTruck, RIDE, WHEELS } from './car.js';
import { buildCity } from './city.js';
import { makeDecals } from './decals.js';
import { camera as viewAt, DURATION, hero as heroAt, SIZES, traffic as trafficAt } from './drive.js';
import { Film } from './film.js';
import { buildGround, TAPS } from './ground.js';
import { carInks, PAINTS, SIGNAL } from './ink.js';
import { bake, CARS, shared, VIEW } from './light.js';
import { buildSky } from './sky.js';
import { buildSpray } from './spray.js';

const LENS = 0.007;  // 렌즈 구멍의 반지름(m). 먼 불빛만 아주 조금 번진다.
const HERO = 1;    // 랠리카만 보이는 층. 주변 풍경을 찍을 때 뺀다.
const HEAD = { hero: 1.25, bus: 0.9, truck: 0.8 };
const pose = (object, m) => {
	object.position.set(m.x, m.bounce ?? 0, m.z);
	object.rotation.set(m.pitch ?? 0, -m.heading, -(m.roll ?? 0), 'YXZ');
};

/** 고르게 흩어지는 수열. */
const halton = (i, base) => {
	let [f, r] = [1, 0];
	for (; i > 0; i = Math.floor(i / base)) r += (f /= base) * (i % base);
	return r;
};

/** 깜빡이 모양을 왼쪽과 오른쪽으로 가른다. */
function sides(geometry) {
	const index = [[], []];
	const { position } = geometry.attributes;
	for (let i = 0; i < position.count; i += 3) index[position.getX(i) < 0 ? 0 : 1].push(i, i + 1, i + 2);
	return index.map((list, k) => [k ? 1 : -1, geometry.clone().setIndex(list)]);
}

/** 차 한 종류를 여러 대 그린다. 몸과 바퀴를 재질마다 한 번에 그린다. */
class Fleet {
	constructor(scene, made, inks, count, spots) {
		this.count = count;
		this.wheels = spots;
		this.parts = [];
		const holder = new THREE.Matrix4().makeTranslation(0, RIDE, 0);
		for (const [name, geometry] of Object.entries(made.body.build())) {
			geometry.applyMatrix4(holder);
			if (name === 'amber') for (const [side, half] of sides(geometry)) this.parts.push(Object.assign(this.mesh(scene, half, inks[name], count, name), { side }));
			else this.parts.push(this.mesh(scene, geometry, inks[name], count, name));
		}
		this.tyres = Object.entries(made.wheel.build()).map(([name, geometry]) => this.mesh(scene, geometry, inks[name], count * 4, name));
	}

	mesh(scene, geometry, ink, count, name) {
		const mesh = new THREE.InstancedMesh(geometry, ink, count);
		mesh.name = name;
		mesh.frustumCulled = false;
		scene.add(mesh);
		return mesh;
	}

	set(list) {
		const [body, wheel, spin] = [new THREE.Object3D(), new THREE.Object3D(), new THREE.Matrix4()];
		list.forEach((car, i) => {
			pose(body, car);
			body.updateMatrix();
			for (const mesh of this.parts) {
				mesh.setMatrixAt(i, body.matrix);
				if (mesh.name === 'paint') mesh.setColorAt(i, PAINTS[car.paint]);
				if (mesh.name === 'amber') mesh.setColorAt(i, SIGNAL[car.blink === mesh.side ? 1 : 0]);
			}
			let k = i * 4;
			for (const side of [-1, 1]) {
				for (const z of this.wheels.z) {
					wheel.position.set(side * this.wheels.x, this.wheels.y, z);
					wheel.rotation.set(-car.wheel, side < 0 ? Math.PI : 0, 0, 'XYZ');
					wheel.updateMatrix();
					spin.multiplyMatrices(body.matrix, wheel.matrix);
					for (const mesh of this.tyres) mesh.setMatrixAt(k, spin);
					k++;
				}
			}
		});
		for (const mesh of [...this.parts, ...this.tyres]) {
			mesh.count = mesh.name && this.parts.includes(mesh) ? list.length : list.length * 4;
			mesh.instanceMatrix.needsUpdate = true;
			if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
		}
	}
}

class Opening {
	constructor() {
		this.renderer = new THREE.WebGLRenderer({ antialias: false, preserveDrawingBuffer: true, powerPreference: 'high-performance' });
		this.renderer.toneMapping = THREE.NoToneMapping;
		this.scene = new THREE.Scene();
		this.scene.fog = new THREE.FogExp2(0, 0.001);  // 안개 셰이더(light.js)를 켜는 표시
		this.eye = new THREE.PerspectiveCamera(42, 16 / 9, 0.15, 2500);
		this.under = new THREE.PerspectiveCamera(42, 16 / 9, 0.15, 2500);
		this.eye.rotation.order = this.under.rotation.order = 'YXZ';
		this.eye.layers.enable(HERO);
		this.under.layers.enable(HERO);

		const decals = makeDecals();
		this.inks = carInks(decals);
		this.city = buildCity();
		bake(this.city.lights);
		this.ground = buildGround();
		this.sky = buildSky();
		this.scene.add(this.sky, this.city.group, this.ground.group);
		this.addCars(decals);

		this.cube = new THREE.WebGLCubeRenderTarget(512, { type: THREE.HalfFloatType, generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter });
		this.probe = new THREE.CubeCamera(0.3, 2500, this.cube);
		this.scene.add(this.probe);
		this.pmrem = new THREE.PMREMGenerator(this.renderer);
		this.previews = 0;
	}

	addCars(decals) {
		this.hero = new THREE.Group();
		const made = buildCar('hatch', decals, true);
		this.signals = [];
		const hang = (geometry, ink) => {
			const mesh = new THREE.Mesh(geometry, ink);
			mesh.position.y = RIDE;
			this.hero.add(mesh);
			return mesh;
		};
		for (const [name, geometry] of Object.entries(made.body.build())) {
			if (name === 'amber') this.signals = sides(geometry).map(([side, half]) => ({ side, ink: hang(half, this.inks.hero.amber[side < 0 ? 0 : 1]).material }));
			else hang(geometry, this.inks.hero[name] ?? this.inks[name]);
		}
		this.spinners = [];
		const wheel = Object.entries(made.wheel.build());
		for (const z of WHEELS.z) {
			for (const side of [-1, 1]) {
				const [hub, tyre] = [new THREE.Group(), new THREE.Group()];
				hub.position.set(side * WHEELS.x, WHEELS.y, z);
				for (const [name, geometry] of wheel) {
					const mesh = new THREE.Mesh(geometry, this.inks[name]);
					mesh.rotation.y = side < 0 ? Math.PI : 0;
					tyre.add(mesh);
				}
				hub.add(tyre);
				this.hero.add(hub);
				this.spinners.push({ hub, tyre, front: z < 0 });
			}
		}
		this.spray = buildSpray();
		this.hero.traverse((o) => o.layers.set(HERO));
		this.spray.mesh.layers.set(HERO);
		this.scene.add(this.hero, this.spray.mesh);

		this.fleets = {};
		const cars = trafficAt(0);
		for (const key of new Set(cars.map((c) => (c.paint === 'cab' ? 'cab' : c.look)))) {
			const count = cars.filter((c) => (c.paint === 'cab' ? 'cab' : c.look) === key).length;
			const shape = key === 'bus' ? buildBus(decals) : key === 'truck' ? buildTruck(decals) : buildCar(key === 'cab' ? 'sedan' : key, decals, false, key === 'cab');
			this.fleets[key] = new Fleet(this.scene, shape, this.inks, count, shape.wheels ?? WHEELS);
		}
	}

	/** 모든 것을 t초의 자리에 놓는다. */
	place(t) {
		const me = heroAt(t);
		pose(this.hero, me);
		for (const { hub, tyre, front } of this.spinners) {
			hub.rotation.y = front ? -me.steer : 0;
			tyre.rotation.x = -me.wheel;
		}
		for (const { side, ink } of this.signals) ink.color.copy(SIGNAL[me.blink === side ? 1 : 0]);
		this.spray.set(t);
		const cars = trafficAt(t);
		for (const [key, fleet] of Object.entries(this.fleets)) fleet.set(cars.filter((c) => (c.paint === 'cab' ? 'cab' : c.look) === key && c.s - me.s < VIEW));

		const near = [{ ...me, look: 'hero', dir: 1 }, ...cars.map((c) => ({ ...c, far: Math.abs(c.s - me.s - 24) })).sort((a, b) => a.far - b.far)].slice(0, CARS);
		near.forEach((c, i) => {
			const [length, width] = SIZES[c.look];
			shared.carAt.value[i].set(c.x, c.z, Math.sin(c.heading), -Math.cos(c.heading));
			shared.carSize.value[i].set(length / 2, width / 2, HEAD[c.look] ?? 0.75, c.look === 'hero' ? 0.62 : 0.4);
		});
		const ahead = new THREE.Vector2(Math.sin(me.heading), -Math.cos(me.heading));
		shared.beamTo.value.copy(ahead);
		shared.beamAt.value.set(me.x + ahead.x * 1.9, 0.62, me.z + ahead.y * 1.9);
		this.city.follow(me.s);
		this.ground.follow(me.s);

		const view = viewAt(t, this.eye.aspect);
		this.eye.position.set(view.x, view.y, view.z);
		this.eye.rotation.set(view.pitch, -view.yaw, -view.roll);
		this.eye.fov = view.fov;
		// 길바닥 아래에서 올려다보는 거울 카메라. 번진 반사가 화면 밖을 넘보므로 조금 넓게 찍는다.
		this.under.position.set(view.x, -view.y, view.z);
		this.under.rotation.set(-view.pitch, -view.yaw, view.roll);
		this.under.fov = view.fov * 1.22;
		this.sky.position.copy(this.eye.position);
		return me;
	}

	/** 랠리카 자리에서 본 주변 풍경. 차체와 유리에 비친다. */
	look(me) {
		this.probe.position.set(me.x, 0.95, me.z);
		this.ground.uniforms.mirrorOn.value = 0;
		this.scene.environment = null;
		this.probe.update(this.renderer, this.scene);
		this.ground.uniforms.mirrorOn.value = 1;
		this.env = this.pmrem.fromCubemap(this.cube.texture, this.env ?? null);
		this.scene.environment = this.env.texture;
		shared.envAt.value.set(me.x, 0.95, me.z, me.lateral);
		shared.envWay.value = me.heading;
	}

	resize(width, height) {
		this.renderer.setPixelRatio(1);
		this.renderer.setSize(width, height, false);
		this.film = new Film(this.renderer, width, height);
		this.eye.aspect = this.under.aspect = width / height;
		const [w, h] = [Math.round(width * 0.8), Math.round(height * 0.8)];
		this.mirror = new THREE.WebGLRenderTarget(w, h, {
			type: THREE.HalfFloatType, generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter, anisotropy: 16, depthTexture: new THREE.DepthTexture(w, h, THREE.FloatType),
		});
		this.ground.uniforms.mirror.value = this.mirror.texture;
		this.ground.uniforms.mirrorDepth.value = this.mirror.depthTexture;
	}

	/**
	 * t초의 화면 한 장. count번 나눠 그려 섞는다. shutter는 셔터가 열린 시간(초).
	 * 셔터는 서서히 열렸다 닫힌다: 처음과 끝 순간은 옅게 섞어 번진 자국의 끝이 부드럽다.
	 */
	draw(t, count, shutter, canvas = false) {
		const r = this.renderer;
		const { film, eye, under, ground } = this;
		const { width, height } = film;
		film.clear();
		r.setClearColor(0x000000, 1);
		const frame = Math.round(t * 1000);
		ground.uniforms.spread.value = 7.5 / Math.sqrt(count * TAPS);
		const noise = [(frame * 29) % 64, (frame * 47) % 64];
		shared.jitter.value.set(0, ...noise);
		if (!canvas || this.previews++ % 4 === 0) this.look(this.place(t));  // 미리 볼 때는 가끔만 찍어 빨리 그린다
		for (let i = 0; i < count; i++) {
			const when = (2 * i + 1) / count - 1;  // 셔터가 열린 동안을 -1에서 1까지로 본 순간
			const me = this.place(t + (when * shutter) / 2);
			shared.jitter.value.set(i, ...noise);
			under.updateProjectionMatrix();
			under.updateMatrixWorld();
			ground.group.visible = false;
			r.setRenderTarget(this.mirror);
			r.clear();
			r.render(this.scene, under);
			ground.group.visible = true;
			ground.uniforms.mirrorSee.value.multiplyMatrices(under.projectionMatrix, under.matrixWorldInverse);
			ground.uniforms.mirrorBack.value.copy(ground.uniforms.mirrorSee.value).invert();

			// 화소 안에서, 그리고 렌즈 안에서 조금씩 자리를 옮긴다. 랠리카가 있는 거리에 초점이 맞는다.
			const [turn, out] = [2 * Math.PI * halton(i + 1, 3), LENS * Math.sqrt(halton(i + 1, 2))];
			const [dx, dy] = [Math.cos(turn) * out, Math.sin(turn) * out];
			const scale = height / (2 * Math.tan((eye.fov * Math.PI) / 360) * Math.hypot(me.x - eye.position.x, me.z - eye.position.z));
			eye.translateX(dx);
			eye.translateY(dy);
			eye.setViewOffset(width, height, ((i + 0.5) * 0.7548776662) % 1 - 0.5 - dx * scale, ((i + 0.5) * 0.5698402910) % 1 - 0.5 + dy * scale, width, height);
			r.setRenderTarget(film.shot);
			r.clear();
			r.render(this.scene, eye);
			film.add(((1 - when * when) * 3 * count) / (2 * count * count + 1));  // 모두 더하면 1
		}
		film.develop(frame, {}, canvas);
	}
}

const world = new Opening();

/** render.mjs가 부른다. */
window.opening = {
	prepare(width, height, samples, fps) {
		world.resize(width, height);
		Object.assign(this, { samples, shutter: 0.65 / fps });
		return `${width}x${height}, 한 장에 ${samples}번, 거리 삼각형 ${Math.round(world.city.triangles / 1000)}천 개, 빛 ${world.city.lights.length}개`;
	},
	async shoot(t) {
		world.draw(t, this.samples, this.shutter);
		await fetch('/frame', { method: 'POST', body: world.film.pixels() });
	},
	world,
};

if (!location.search.includes('still')) {
	// 바로 보기: 화질을 낮춰 되풀이해 튼다.
	document.body.append(world.renderer.domElement);
	world.resize(960, 540);
	const start = performance.now();
	const step = () => {
		world.draw(((performance.now() - start) / 1000) % DURATION, 2, 1 / 90, true);
		requestAnimationFrame(step);
	};
	step();
}
