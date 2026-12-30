// 장면을 영상이나 그림으로 뽑는다. 화면에 뜨지 않는 Chrome이나 Edge가 그리고 ffmpeg가 묶는다.
//
//   node render.mjs                     out/opening.mp4 (1920x1080, 초당 30장, 20초)
//   node render.mjs --still=3.2,8.5     out/still_03.20.png, out/still_08.50.png
//   node render.mjs --watch             브라우저로 미리 보기(화질을 낮춰 바로 보여 준다)
//
// 바꿀 수 있는 값: --size=3840x2160 --fps=60 --samples=64 --from=0 --to=20 --out=out/이름.mp4
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json' };
const args = Object.fromEntries(process.argv.slice(2).map((a) => {
	const [key, ...value] = a.replace(/^--/, '').split('=');
	return [key, value.join('=') || true];
}));
const [width, height] = String(args.size ?? '1920x1080').split('x').map(Number);
const fps = Number(args.fps ?? 30);
const samples = Number(args.samples ?? 64);
const page = String(args.page ?? 'index.html');

// ---- 파일을 내주고 그림을 받는 서버 ----

let receive = null;
const server = createServer(async (request, response) => {
	if (request.method === 'POST' && receive) {
		const parts = [];
		for await (const part of request) parts.push(part);
		await receive(Buffer.concat(parts));
		response.end('ok');
		return;
	}
	const path = normalize(join(HERE, decodeURIComponent(new URL(request.url, 'http://x').pathname)));
	if (!path.startsWith(HERE) || !existsSync(path) || !extname(path)) {
		response.writeHead(404).end();
		return;
	}
	response.writeHead(200, { 'content-type': TYPES[extname(path)] ?? 'application/octet-stream', 'cache-control': 'no-store' });
	response.end(readFileSync(path));
});
await new Promise((done) => server.listen(Number(args.port ?? 0), '127.0.0.1', done));
const home = `http://127.0.0.1:${server.address().port}/${page}`;

if (args.watch) {
	console.log(`브라우저에서 여세요: ${home}\n끝내려면 Ctrl+C를 누르세요.`);
} else {
	try {
		await shoot();
	} finally {
		server.close();
		server.closeAllConnections();
	}
}

// ---- 숨은 브라우저 ----

async function openBrowser(url) {
	const exe = [
		process.env.CHROME_PATH,
		...['ProgramFiles', 'ProgramFiles(x86)', 'LOCALAPPDATA'].flatMap((root) => [
			join(process.env[root] ?? '', 'Google/Chrome/Application/chrome.exe'), join(process.env[root] ?? '', 'Microsoft/Edge/Application/msedge.exe')]),
		'/usr/bin/google-chrome', '/usr/bin/chromium', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
	].find((path) => path && existsSync(path));
	if (!exe) throw new Error('Chrome이나 Edge를 찾지 못했습니다. CHROME_PATH에 실행 파일의 자리를 넣어 주세요.');
	const profile = mkdtempSync(join(tmpdir(), 'dolbi-opening-'));  // 쓰던 브라우저의 설정과 섞이지 않게 한다
	const child = spawn(exe, [
		'--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run', '--no-default-browser-check',
		'--disable-extensions', '--disable-background-networking', '--disable-component-update', '--mute-audio', '--hide-scrollbars',
		'--ignore-gpu-blocklist', '--enable-gpu', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', 'about:blank',
	], { stdio: 'ignore' });
	const portFile = join(profile, 'DevToolsActivePort');
	const patience = Date.now() + 30000;
	while (!existsSync(portFile) || !readFileSync(portFile, 'utf8').includes('\n')) {
		if (Date.now() > patience) throw new Error('브라우저가 켜지지 않았습니다.');
		await new Promise((done) => setTimeout(done, 50));
	}
	const port = readFileSync(portFile, 'utf8').split('\n')[0];
	const tab = await (await fetch(`http://127.0.0.1:${port}/json/new?${encodeURIComponent(url)}`, { method: 'PUT' })).json();
	const socket = new WebSocket(tab.webSocketDebuggerUrl);
	await new Promise((done, fail) => {
		socket.onopen = done;
		socket.onerror = fail;
	});
	const waiting = new Map();
	let count = 0;
	const send = (method, params = {}) => new Promise((done, fail) => {
		waiting.set(++count, { done, fail });
		socket.send(JSON.stringify({ id: count, method, params }));
	});
	socket.onmessage = ({ data }) => {
		const { id, result, error, method, params } = JSON.parse(data);
		if (id) {
			const { done, fail } = waiting.get(id);
			waiting.delete(id);
			if (error) fail(new Error(error.message));
			else done(result);
		} else if (method === 'Runtime.consoleAPICalled') {
			console.log(`[${params.type}]`, ...params.args.map((a) => a.value ?? a.description ?? a.type));
		} else if (method === 'Runtime.exceptionThrown') {
			console.log('[오류]', params.exceptionDetails.exception?.description ?? params.exceptionDetails.text);
		}
	};
	await send('Runtime.enable');
	return {
		async run(expression) {
			const { result, exceptionDetails } = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
			if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
			return result.value;
		},
		async close() {
			await Promise.race([send('Browser.close').catch(() => {}), new Promise((done) => setTimeout(done, 3000))]);
			if (child.exitCode === null) child.kill();
			await new Promise((done) => setTimeout(done, 400));
			rmSync(profile, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 });
		},
	};
}

// ---- 뽑기 ----

/** 날것의 그림을 받아 파일로 묶는 ffmpeg. */
function encoder(file, options) {
	mkdirSync(dirname(file), { recursive: true });
	const child = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', `${width}x${height}`, '-r', String(fps), '-i', '-', ...options, file], { stdio: ['pipe', 'inherit', 'inherit'] });
	const finished = new Promise((done, fail) => {
		child.on('error', () => fail(new Error('ffmpeg를 실행하지 못했습니다.')));
		child.on('exit', (code) => (code === 0 ? done() : fail(new Error(`ffmpeg가 ${code}로 끝났습니다.`))));
	});
	return {
		write: (frame) => new Promise((done) => (child.stdin.write(frame) ? done() : child.stdin.once('drain', done))),
		end: () => {
			child.stdin.end();
			return finished;
		},
	};
}

async function shoot() {
	const browser = await openBrowser('about:blank');
	try {
		await browser.run(`new Promise((done) => { location.href = ${JSON.stringify(`${home}?still${args.query ? `&${args.query}` : ''}`)}; setTimeout(done, 50); })`).catch(() => {});
		for (let i = 0; !(await browser.run('Boolean(window.opening)').catch(() => false)); i++) {
			if (i > 300) throw new Error('장면이 열리지 않았습니다.');
			await new Promise((done) => setTimeout(done, 100));
		}
		console.log(await browser.run(`window.opening.prepare(${width}, ${height}, ${samples}, ${fps})`));
		if (args.still) {
			for (const t of String(args.still).split(',').map(Number)) {
				const file = join(HERE, args.out && args.out !== true ? String(args.out).replace('*', t.toFixed(2)) : `out/still_${t.toFixed(2).padStart(5, '0')}.png`);
				const start = Date.now();
				const picture = encoder(file, ['-vf', 'vflip', '-frames:v', '1']);
				receive = picture.write;
				await browser.run(`window.opening.shoot(${t})`);
				await picture.end();
				console.log(`${file} (${((Date.now() - start) / 1000).toFixed(1)}초)`);
			}
			return;
		}
		const { DURATION } = await import('./drive.js');
		const [from, to] = [Number(args.from ?? 0), Number(args.to ?? DURATION)];
		const total = Math.round((to - from) * fps);
		const file = join(HERE, String(args.out ?? 'out/opening.mp4'));
		const film = encoder(file, ['-vf', 'vflip,scale=out_color_matrix=bt709:out_range=tv', '-c:v', 'libx264', '-preset', 'slow', '-crf', String(args.crf ?? 14),
			'-x264-params', 'aq-mode=3:aq-strength=0.9:deblock=-1,-1', '-pix_fmt', 'yuv420p', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-movflags', '+faststart']);
		receive = film.write;
		const start = Date.now();
		for (let i = 0; i < total; i++) {
			await browser.run(`window.opening.shoot(${from + i / fps})`);
			const spent = (Date.now() - start) / 1000;
			if ((i + 1) % fps === 0 || i + 1 === total) console.log(`${i + 1}/${total}장, ${spent.toFixed(0)}초 지남, 약 ${((spent / (i + 1)) * (total - i - 1)).toFixed(0)}초 남음`);
		}
		await film.end();
		console.log(file);
	} finally {
		await browser.close();
	}
}
