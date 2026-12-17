// the LOS DIABLOS logo, cut out of the approved phone sheet: white letters, red city
const P = require('../png.js')
const m = P.read(__dirname + '/../../../docs/art/phone-ui.png')
const k = m.w / 1774, x1 = 24 * k, y1 = 2 * k, x2 = 474 * k, y2 = 88 * k, W = 512, H = Math.round(512 * (y2 - y1) / (x2 - x1))
const o = P.make(W, 128), s = P.crop(m, x1, y1, x2, y2, W, H)
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const i = (y * W + x) * 4, r = s.d[i], g = s.d[i + 1], b = s.d[i + 2]
  const a = Math.max(0, Math.min(1, (196 - g) / 130)), red = r - g > 45
  P.put(o, x, y + (128 - H >> 1), red ? [232, 66, 44, Math.min(1, (196 - g) / 110) * 255] : [242, 238, 232, a * 255])
}
P.write(__dirname + '/../serve/ui-logo.png', o); console.log(m.w, k, H)
const d = P.make(W, 128); for (let i = 0; i < d.d.length; i += 4) { const a = o.d[i + 3] / 255; for (let c = 0; c < 3; c++) d.d[i + c] = o.d[i + c] * a + 20 * (1 - a); d.d[i + 3] = 255 } P.write(__dirname + '/../serve/ui-logodark.png', d)
