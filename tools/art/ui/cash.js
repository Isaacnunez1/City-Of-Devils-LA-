// the stack of bills, cut out of the approved loot window sheet
const P = require('../png.js'), m = P.read(__dirname + '/../../../docs/art/loot-window.png')
const o = P.crop(m, 140, 350, 380, 494, 256, 154)
const W = 256, H = 154, dark = i => Math.max(o.d[i * 4], o.d[i * 4 + 1], o.d[i * 4 + 2]) < 46
const seen = new Uint8Array(W * H), q = []
for (let x = 0; x < W; x++) q.push(x, (H - 1) * W + x); for (let y = 0; y < H; y++) q.push(y * W, y * W + W - 1)
while (q.length) { const i = q.pop(); if (seen[i] || !dark(i)) continue; seen[i] = 1; const x = i % W, y = i / W | 0; if (x) q.push(i - 1); if (x < W - 1) q.push(i + 1); if (y) q.push(i - W); if (y < H - 1) q.push(i + W) }
for (let i = 0; i < W * H; i++) if (seen[i]) o.d[i * 4 + 3] = 0
P.write(__dirname + '/../serve/ui-cash.png', o)
