// The soft round glow around a street lamp or neon sign: node tools/art/glow.js out.png
// With "streak" after the name: a light mirrored on a wet street, broken up by ripples.
const fs = require('fs'), zlib = require('zlib');
const streak = process.argv[3] === 'streak';
const wave = (v, k) => Math.sin(v * 0.21 + k) * 0.5 + Math.sin(v * 0.47 + k * 2.3) * 0.3 + Math.sin(v * 1.13 + k * 4.1) * 0.2;
const N = 256, raw = Buffer.alloc(N * (N * 4 + 1));
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
	const d = Math.hypot(x - N / 2 + 0.5, y - N / 2 + 0.5) / (N / 2);
	const a = Math.max(0, 1 - d) ** 2 * 0.6 + Math.exp(-((d / 0.16) ** 2)) * 0.4;
	const along = Math.abs(y - N / 2 + 0.5) / (N / 2), off = (x - N / 2 + 0.5) / (N / 2) - wave(y, 1.7) * 0.16;
	const ripple = 0.5 + 0.5 * wave(y + Math.abs(off) * 14, 0.4);
	const s = Math.exp(-((off / (0.2 + 0.16 * ripple)) ** 2)) * (1 - along) ** 1.3 * (0.35 + 0.65 * ripple) * (Math.abs(x - 127.5) > 124 ? 0 : 1);
	const i = y * (N * 4 + 1) + 1 + x * 4;
	raw[i] = raw[i + 1] = raw[i + 2] = 255;
	raw[i + 3] = Math.round(255 * (streak ? s : Math.min(a, 1) * Math.min(1, Math.max(0, (1 - d) * 12))));
}
const table = [...Array(256)].map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc = b => { let c = ~0; for (const v of b) c = table[(c ^ v) & 255] ^ (c >>> 8); return ~c >>> 0; };
const chunk = (type, data) => { const t = Buffer.concat([Buffer.from(type), data]), l = Buffer.alloc(4), c = Buffer.alloc(4); l.writeUInt32BE(data.length); c.writeUInt32BE(crc(t)); return Buffer.concat([l, t, c]); };
const head = Buffer.alloc(13); head.writeUInt32BE(N, 0); head.writeUInt32BE(N, 4); head.set([8, 6, 0, 0, 0], 8);
fs.writeFileSync(process.argv[2], Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
