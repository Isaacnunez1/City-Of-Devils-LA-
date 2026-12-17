const fs = require('fs'), path = require('path')
const out = (n, b) => fs.writeFileSync(path.join(__dirname, n + '.html'), `<body style="margin:0;background:transparent;overflow:hidden">${b}</body>`)
let seed = 7; const rnd = (a = 0, b = 1) => { seed = (seed * 16807) % 2147483647; return a + (b - a) * seed / 2147483647 }
// a fan palm: trunk and a ball of drooping fronds, all one colour
function palm(x, base, h, r, col) {
  let s = `<path d="M${x - r * .07} ${base} Q${x + r * .05} ${base - h / 2} ${x - r * .03} ${base - h} L${x + r * .04} ${base - h} Q${x + r * .14} ${base - h / 2} ${x + r * .09} ${base}Z" fill="${col}"/>`
  const top = base - h
  for (let i = 0; i < 17; i++) {
    const a = -Math.PI * 1.22 + i / 16 * Math.PI * 1.440 + rnd(-.06, .06), L = r * rnd(.8, 1.08)
    const ex = x + Math.cos(a) * L, ey = top + Math.sin(a) * L * .85 + L * .28, mx = x + Math.cos(a) * L * .6, my = top + Math.sin(a) * L * .75
    s += `<path d="M${x} ${top} Q${mx} ${my} ${ex} ${ey}" stroke="${col}" stroke-width="${r * .035}" fill="none"/>`
    for (let k = 3; k < 12; k++) { // the fingers of each frond
      const t = k / 11, px = (1 - t) ** 2 * x + 2 * t * (1 - t) * mx + t * t * ex, py = (1 - t) ** 2 * top + 2 * t * (1 - t) * my + t * t * ey
      const f = L * .34 * Math.sin(Math.min(t * 1.4, 1) * 2.200 + .4)
      for (const side of [-1, 1]) { const b = a + side * .75 + .12; s += `<path d="M${px} ${py} L${px + Math.cos(b) * f} ${py + Math.sin(b) * f + f * .3}" stroke="${col}" stroke-width="${r * .03}" stroke-linecap="round"/>` }
    }
  }
  return s
}
function skyline(x0, x1, base, tall, col, lights) {
  let s = '', x = x0
  while (x < x1) {
    const m = 1 - Math.abs((x - (x0 + x1) / 2) / ((x1 - x0) / 2)), w = rnd(.5, 1) * tall * .2, h = tall * (.1 + Math.pow(m, .7) * (rnd() > .55 ? rnd(.5, .95) : rnd(.08, .4)))
    s += `<rect x="${x}" y="${base - h}" width="${w + 1}" height="${h}" fill="${col}"/>`
    if (rnd() > .6) s += `<rect x="${x + w * .3}" y="${base - h - tall * .05}" width="${w * .4}" height="${tall * .06}" fill="${col}"/>`
    if (rnd() > .8) s += `<rect x="${x + w * .48}" y="${base - h - tall * .16}" width="2" height="${tall * .16}" fill="${col}"/>`
    if (lights) for (let k = 0; k < w * h / 90; k++) if (rnd() > .6) s += `<rect x="${x + 2 + rnd() * (w - 5)}" y="${base - h + 4 + rnd() * (h - 6)}" width="1.800" height="2.600" fill="${lights}" opacity="${rnd(.3, .9)}"/>`
    x += w * rnd(.8, 1.05)
  }
  return s
}
const noise = (id, f, amt, o = 3) => `<filter id="${id}" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="${f}" numOctaves="${o}" seed="4"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  ${amt}"/></filter>`
const svg = (w, h, b) => `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" style="display:block">${b}</svg>`
// red city panel (loot window header, big message, alert)
{
  const w = 1024, h = 400, k = '#12090a'
  let b = `<defs><linearGradient id="r" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4a1414"/><stop offset=".55" stop-color="#8e2422"/><stop offset="1" stop-color="#c23a2c"/></linearGradient>${noise('n', '.012 .02', '0 0 0 1.900 -.75')}${noise('g', .35, '0 0 0 3 -1.700')}</defs>`
  b += `<rect width="${w}" height="${h}" fill="url(#r)"/><rect width="${w}" height="${h}" filter="url(#n)" opacity=".7"/>`
  b += skyline(200, 800, 372, 250, k) + skyline(0, 1024, 380, 70, k) + palm(850, 390, 235, 88, k) + palm(960, 392, 140, 62, k) + palm(90, 392, 150, 60, k)
  b += `<rect y="364" width="${w}" height="40" fill="${k}"/><rect width="${w}" height="${h}" filter="url(#g)" opacity=".28"/>`
  out('city', svg(w, h, b))
}
// the lock screen: sundown over the neighborhood
{
  const w = 512, h = 1024, k = '#160d16'
  let b = `<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2d2036"/><stop offset=".22" stop-color="#6b3550"/><stop offset=".42" stop-color="#c2524a"/><stop offset=".58" stop-color="#ee8a4c"/><stop offset=".68" stop-color="#f3a95e"/><stop offset="1" stop-color="#5a2a30"/></linearGradient><radialGradient id="u"><stop offset="0" stop-color="#ffd98a"/><stop offset=".26" stop-color="#ffc46a"/><stop offset=".3" stop-color="#ff9d50" stop-opacity=".55"/><stop offset="1" stop-color="#ff8040" stop-opacity="0"/></radialGradient><linearGradient id="f" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#160d16" stop-opacity="0"/><stop offset="1" stop-color="#0c080c"/></linearGradient>${noise('n', '.006 .03', '0 0 0 2.400 -1.050', 5)}</defs>`
  b += `<rect width="${w}" height="${h}" fill="url(#s)"/><rect width="${w}" height="560" filter="url(#n)" opacity=".42"/>`
  b += `<circle cx="330" cy="560" r="150" fill="url(#u)"/>`
  b += `<g opacity=".6">${skyline(120, 480, 660, 130, '#7a3848')}</g>` + skyline(0, 512, 690, 46, '#4d2636', '#ffc070')
  // houses with lit windows
  for (const [x, y, hw, hh] of [[-20, 740, 190, 74], [180, 748, 150, 60], [330, 738, 210, 78]]) {
    b += `<path d="M${x - 12} ${y} L${x + hw / 2} ${y - hh * .5} L${x + hw + 12} ${y}Z" fill="${k}"/><rect x="${x}" y="${y}" width="${hw}" height="${hh + 40}" fill="#1d1119"/>`
    for (const t of [.18, .62]) b += `<rect x="${x + hw * t}" y="${y + hh * .28}" width="${hw * .17}" height="${hh * .36}" fill="#ffb560"/><rect x="${x + hw * t + hw * .08}" y="${y + hh * .28}" width="2" height="${hh * .36}" fill="#2a1512"/>`
  }
  for (const [x, t, l] of [[196, 400, 60], [410, 470, 46]]) { // power poles
    b += `<rect x="${x}" y="${t}" width="7" height="420" fill="${k}"/><rect x="${x - l / 2}" y="${t + 16}" width="${l + 7}" height="5" fill="${k}"/><rect x="${x - l / 2.600}" y="${t + 40}" width="${l * .8 + 7}" height="5" fill="${k}"/>`
  }
  for (let i = 0; i < 5; i++) b += `<path d="M-10 ${380 + i * 12} Q100 ${450 + i * 11} ${170 + i * 14} ${416 + (i > 2 ? 24 : 0)} Q310 ${500 + i * 7} ${392 + i * 11} ${486 + (i > 2 ? 24 : 0)} Q470 ${520 + i * 4} 520 ${500 + i * 9}" stroke="${k}" stroke-width="1.700" fill="none"/>`
  b += palm(70, 800, 330, 120, k) + palm(462, 800, 380, 128, k) + palm(290, 790, 170, 62, '#23131f')
  b += `<rect y="680" width="${w}" height="334" fill="url(#f)"/><rect y="806" width="${w}" height="220" fill="#0d090d"/>`
  out('sunset', svg(w, h, b))
}
// an arrow painted in light on the road
{
  const a = 'M128 30L236 132L236 206L128 112L20 206L20 132Z'
  out('arrow', svg(256, 256, `<defs><filter id="b" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="11"/></filter><linearGradient id="l" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff7a55"/><stop offset="1" stop-color="#ff4326"/></linearGradient></defs><path d="${a}" fill="#ff4020" opacity=".55" filter="url(#b)"/><path d="${a}" fill="url(#l)"/>`))
}
