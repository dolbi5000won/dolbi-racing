import assert from 'node:assert/strict';
import { test } from 'node:test';
import * as THREE from 'three';
import { buildBus, buildCar, buildTruck, RIDE, STYLES, WHEELS } from './car.js';

/** 그림판 대신, 어떤 그림을 붙였는지만 적어 둔다. */
const notebook = () => {
	const used = [];
	return { used, rect: (name) => (used.push(name), [0, 0, 1, 1]) };
};
const corners = (batch, layer) => {
	const { p } = batch.layers.get(layer);
	return Array.from({ length: p.length / 3 }, (_, i) => p.slice(i * 3, i * 3 + 3));
};

/** 빛줄기를 쏘아 볼 수 있게 모든 면을 모은다. */
const meshes = (batch) => Object.entries(batch.build())
	.map(([name, geometry]) => Object.assign(new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ side: THREE.DoubleSide })), { name }));

test('랠리카의 앞뒤 번호판이 같다', () => {
	const sheet = notebook();
	buildCar('hatch', sheet, true);
	assert.deepEqual(sheet.used.filter((name) => name.startsWith('plate')), ['plateHero', 'plateHero']);
});

test('모든 바퀴가 바닥에 닿고 차체는 바닥에 닿지 않는다', () => {
	const cars = ['hatch', 'sedan', 'coupe', 'compact', 'suv'].map((style) => [style, buildCar(style, notebook(), style === 'hatch')]);
	for (const [name, { body, wheel, wheels = WHEELS }] of [...cars, ['bus', buildBus(notebook())], ['truck', buildTruck(notebook())]]) {
		const low = Math.min(...[...wheel.layers.keys()].flatMap((layer) => corners(wheel, layer).map((q) => q[1])));
		assert.ok(Math.abs(low + wheels.y) < 0.004, `${name} 바퀴 아래 끝 ${low + wheels.y}m`);
		for (const layer of body.layers.keys()) for (const q of corners(body, layer)) assert.ok(q[1] + RIDE > 0.015, `${name} ${layer} ${q[1] + RIDE}m`);
	}
});

test('범퍼 높이에서는 차체의 흰 면이 밖으로 나오지 않는다', () => {
	const parts = meshes(buildCar('hatch', notebook(), true).body).filter(({ name }) => ['paint', 'matte', 'accent'].includes(name));
	const seen = [];
	for (const end of [-1, 1]) {
		for (let angle = 20; angle <= 60; angle += 2) {
			for (const y of [-0.24, -0.18, -0.12, -0.1]) {
				const out = new THREE.Vector3(Math.sin((angle * Math.PI) / 180), 0, end * Math.cos((angle * Math.PI) / 180));
				const from = new THREE.Vector3(0, y, end * 1.2).addScaledVector(out, 3);
				const [first] = new THREE.Raycaster(from, out.negate()).intersectObjects(parts);
				if (first?.object.name === 'paint') seen.push(`${end < 0 ? '앞' : '뒤'} ${angle}도 높이 ${y}`);
			}
		}
	}
	assert.deepEqual(seen, []);
});

test('지붕과 앞뒤 유리 사이로 건너편이 비치지 않는다', () => {
	const seen = [];
	for (const [style, { roof }] of Object.entries(STYLES)) {
		const parts = meshes(buildCar(style, notebook(), false).body);
		const hit = (from, way) => new THREE.Raycaster(new THREE.Vector3(...from), new THREE.Vector3(...way)).intersectObjects(parts)[0];
		for (const [side, end, [half, edge, z]] of [['앞', -1, roof[0]], ['뒤', 1, roof[3]]]) {
			for (const u of [-0.87, -0.47, -0.23, 0.03, 0.29, 0.61, 0.79]) {  // 면과 면이 맞닿은 선은 비켜 간다
				const top = hit([half * u, 3, z - end * 0.01], [0, -1, 0]).point.y;
				for (let y = edge + 0.002; y < top - 0.002; y += 0.005) {
					const wall = hit([half * u, y, z + end * 0.2], [0, 0, -end]);
					if (!wall || wall.distance > 0.25) seen.push(`${style} ${side} ${u} 높이 ${y.toFixed(3)}`);
				}
			}
		}
	}
	assert.deepEqual(seen, []);
});
