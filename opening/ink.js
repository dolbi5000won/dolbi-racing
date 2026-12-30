// 차의 재질. car.js가 면마다 붙인 이름으로 고른다. 차체에는 그때그때 찍은 주변 풍경이 비친다.
import * as THREE from 'three';
import { glowing, lit } from './light.js';

/** 꺼진 깜빡이와 켜진 깜빡이. */
export const SIGNAL = [0.12, 8].map((power) => new THREE.Color('#ff7a10').multiplyScalar(power));

/** 다른 차의 색. */
export const PAINTS = Object.fromEntries(Object.entries({
	teal: '#0f5f66', silver: '#9ea4a8', cream: '#cfc4a6', red: '#8f1713', blue: '#1b4f9e', black: '#0c0d10', graphite: '#33383d',
	white: '#d6d6d0', cab: '#c98a14', green: '#2c7a45', navy: '#14233f',
}).map(([name, hex]) => [name, new THREE.Color(hex)]));

const bulb = (color, power) => glowing(new THREE.MeshBasicMaterial({ color: new THREE.Color(color).multiplyScalar(power) }));

export function carInks(decals) {
	const paint = (color, more) => lit(new THREE.MeshPhysicalMaterial({
		color, vertexColors: true, roughness: 0.42, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.03, side: THREE.DoubleSide,
	}), { headlight: false, ...more });
	const matte = (more) => lit(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.62, side: THREE.DoubleSide }), more);
	const decal = (more) => lit(new THREE.MeshStandardMaterial({ map: decals.texture, roughness: 0.4, transparent: true, polygonOffset: true, polygonOffsetFactor: -1, side: THREE.DoubleSide }), more);
	const glass = { color: '#04060a', roughness: 0.02, metalness: 0, ior: 1.6, side: THREE.DoubleSide };
	const mine = { headlight: false, hero: true };
	return {
		paint: paint('#ffffff'),
		matte: matte(),
		metal: lit(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.26, metalness: 1, side: THREE.DoubleSide })),
		lens: lit(new THREE.MeshPhysicalMaterial({ vertexColors: true, roughness: 0.2, clearcoat: 1, clearcoatRoughness: 0.03, emissive: '#ff1408', emissiveIntensity: 0.16 })),
		glass: lit(new THREE.MeshPhysicalMaterial(glass)),
		decal: decal(),
		lit: glowing(new THREE.MeshBasicMaterial({ map: decals.texture, transparent: true, color: new THREE.Color(1.3, 1.3, 1.3) })),
		head: bulb('#fff1d6', 26),
		tail: bulb('#ff1206', 7),
		amber: bulb('#ffffff', 1),  // 색은 깜빡일 때마다 main.js가 정한다
		rain: bulb('#ff0a06', 10),
		dash: glowing(new THREE.MeshBasicMaterial({ vertexColors: true })),
		cab: bulb('#ffb648', 1.6),
		/** 랠리카만 쓰는 재질. */
		hero: {
			paint: paint('#dedbd0', mine),
			accent: paint('#1f8f8a', mine),
			matte: matte(mine),
			amber: [bulb('#ffffff', 1), bulb('#ffffff', 1)],  // 왼쪽, 오른쪽
			decal: decal(mine),
			// 안이 비치는 유리. 비친 빛은 그대로 두고 뒤만 어둡게 한다.
			glass: lit(new THREE.MeshPhysicalMaterial({ ...glass, opacity: 0.42, transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor })),
		},
	};
}
