// 차에 붙이는 그림: 참가 번호, 번호판, 버스 창과 노선, 트럭 광고. 모두 캔버스에 코드로 그린다.
// 상호와 노선은 지어낸 것이고, 번호판은 실제로 쓰지 않는 번호다.
import { FONTS, pack, write } from './draw.js';
import { dice } from './kit.js';

const DRAWINGS = {
	door: [592, 320, (g, w, h) => {
		g.fillStyle = '#f4f3ee';
		g.beginPath();
		g.roundRect(4, 4, w - 8, h - 8, 26);
		g.fill();
		g.strokeStyle = '#14181d';
		g.lineWidth = 7;
		g.stroke();
		g.fillStyle = '#1f8f8a';
		g.fillRect(8, h - 74, w - 16, 44);
		write(g, '7', w * 0.5, h * 0.42, 240, 262, FONTS.head, { color: '#0d1013' });
		write(g, '차돌', w * 0.17, h * 0.3, 120, 66, FONTS.head, { color: '#1f8f8a' });
		write(g, '랠리', w * 0.83, h * 0.3, 120, 66, FONTS.head, { color: '#1f8f8a' });
		write(g, '솔섬 · 검은골 · 바람재 · 한강', w * 0.5, h - 52, w - 60, 32, FONTS.plain);
	}],
	plateHero: [512, 112, (g, w, h) => {
		g.fillStyle = '#f2f1ea';
		g.fillRect(0, 0, w, h);
		write(g, '차돌 0007', w / 2, h / 2, w - 60, 88, FONTS.bold, { color: '#15171a' });
	}],
	plate: [512, 112, (g, w, h) => {
		g.fillStyle = '#eceae2';
		g.fillRect(0, 0, w, h);
		write(g, '00가 0000', w / 2, h / 2, w - 60, 88, FONTS.bold, { color: '#17191c' });
	}],
	team: [384, 108, (g, w, h) => write(g, '차돌 랠리', w / 2, h / 2, w - 8, 92, FONTS.head, { color: '#1f8f8a' })],
	seven: [128, 116, (g, w, h) => write(g, '7', w / 2, h / 2, w, 112, FONTS.head, { color: '#14181d' })],
	cab: [384, 100, (g, w, h) => write(g, '택시', w / 2, h / 2, w - 90, 84, FONTS.head, { color: '#fff3d8' })],
	busSide: [2048, 230, (g, w, h) => {
		const roll = dice(41);
		g.fillStyle = '#0b0d10';
		g.fillRect(0, 0, w, h);
		for (let i = 0; i < 8; i++) {
			const [x, wide] = [i * 256 + 7, 242];
			const light = g.createLinearGradient(0, 0, 0, h);
			light.addColorStop(0, '#fff7e0');
			light.addColorStop(0.16, '#c9c6b8');
			light.addColorStop(0.7, '#6f716c');
			light.addColorStop(1, '#2d3033');
			g.fillStyle = light;
			g.fillRect(x, 8, wide, h - 16);
			g.fillStyle = '#ffffff';
			g.fillRect(x, 16, wide, 9);
			for (let k = 0; k < 2; k++) {
				const px = x + 40 + k * 120 + roll.between(-12, 12);
				g.fillStyle = '#274a5c';
				g.beginPath();
				g.roundRect(px - 34, 136, 68, 90, 14);
				g.fill();
				if (roll.chance(0.55)) {
					g.fillStyle = roll.pick(['#20242c', '#4a2f33', '#3a4046', '#54503f']);
					g.beginPath();
					g.arc(px, 104, 22, 0, 7);
					g.roundRect(px - 32, 124, 64, 90, 18);
					g.fill();
				}
			}
			g.fillStyle = '#d8b23c';
			g.fillRect(x + wide * 0.5, 8, 5, h - 16);
		}
	}],
	busName: [1024, 142, (g, w, h) => write(g, '차돌동 ↔ 바람재', w / 2, h / 2, w - 30, 108, FONTS.head)],
	busRear: [512, 242, (g, w, h) => {
		const light = g.createLinearGradient(0, 0, 0, h);
		light.addColorStop(0, '#d9d4c2');
		light.addColorStop(0.5, '#77796f');
		light.addColorStop(1, '#24272b');
		g.fillStyle = light;
		g.fillRect(0, 0, w, h);
		g.fillStyle = '#ffffff';
		g.fillRect(150, 14, 60, 60);
		g.fillRect(300, 14, 60, 60);
		for (const [x, c] of [[80, '#2a2f38'], [250, '#443036'], [420, '#30403c']]) {
			g.fillStyle = c;
			g.beginPath();
			g.arc(x, 128, 30, 0, 7);
			g.roundRect(x - 48, 156, 96, 100, 24);
			g.fill();
		}
	}],
	busRoute: [512, 88, (g, w, h) => {
		g.fillStyle = '#050505';
		g.fillRect(0, 0, w, h);
		write(g, '07', 70, h / 2, 120, 76, FONTS.bold, { color: '#ffb52e' });
		write(g, '차돌동 바람재', 322, h / 2, 340, 60, FONTS.bold, { color: '#ffb52e' });
	}],
	busFront: [512, 256, (g, w, h) => {
		const light = g.createLinearGradient(0, 0, 0, h);
		light.addColorStop(0, '#8d8c80');
		light.addColorStop(0.45, '#3e403d');
		light.addColorStop(1, '#0c0e10');
		g.fillStyle = light;
		g.fillRect(0, 0, w, h);
		g.fillStyle = '#e9e6d6';
		g.fillRect(170, 12, 172, 12);
		g.fillStyle = '#15181c';
		g.beginPath();
		g.arc(368, 138, 28, 0, 7);
		g.roundRect(320, 164, 98, 100, 24);
		g.fill();
	}],
	truckSide: [1024, 384, (g, w, h) => {
		g.fillStyle = '#1c6f9e';
		g.beginPath();
		g.moveTo(0, h);
		g.bezierCurveTo(w * 0.25, h * 0.62, w * 0.5, h * 1.02, w, h * 0.7);
		g.lineTo(w, h);
		g.fill();
		write(g, '솔섬수산', w * 0.58, h * 0.36, w * 0.68, 190, FONTS.head, { color: '#17506f' });
		write(g, '갯벌에서 식탁까지', w * 0.6, h * 0.63, w * 0.6, 52, FONTS.plain, { color: '#333a40' });
		g.fillStyle = '#e2593b';  // 물고기
		g.beginPath();
		g.ellipse(w * 0.13, h * 0.38, 92, 52, -0.12, 0, 7);
		g.moveTo(w * 0.05, h * 0.38);
		g.lineTo(w * 0.005, h * 0.24);
		g.lineTo(w * 0.01, h * 0.55);
		g.fill();
		g.fillStyle = '#fff';
		g.beginPath();
		g.arc(w * 0.185, h * 0.34, 11, 0, 7);
		g.fill();
	}],
	truckRear: [512, 204, (g, w, h) => {
		write(g, '솔섬수산', w / 2, h * 0.36, w - 30, 116, FONTS.head, { color: '#17506f' });
		write(g, '싱싱한 새벽을 싣고', w / 2, h * 0.8, w - 60, 40, FONTS.plain, { color: '#4a4f54' });
	}],
};

export const makeDecals = () => pack(2048, 2048, DRAWINGS);
