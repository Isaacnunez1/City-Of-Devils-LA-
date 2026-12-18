// The whole map to scale, for docs/MAP.md: node map-plan.js && bash shot.sh map-plan 2048 1536
// Studs: x goes east, z goes south, (0, 0) is the ATM in The Flats.
const fs = require('fs')
const W = -1460, N = -1420, S = 0.6 // map version 2 (Dec 17): smaller, everything closer
const X = x => ((x - W) * S).toFixed(1), Z = z => ((z - N) * S).toFixed(1)
const D = [ // name, colour, x1, z1, x2, z2, blocks
  ['The Flats', '#e8b93c', -350, -350, 350, 210], ['Fence Row', '#e8b93c', -350, 350, 350, 500],
  ['Kingsdale', '#8d5bb0', -910, -350, -350, 210], ['Downtown', '#5f87ad', -490, -1380, 350, -960],
  ['Jade Row', '#c2609a', 490, -1330, 1050, -960], ['Barrio Ceniza', '#cf4636', 490, -380, 1050, 56],
  ['The Industrial Belt', '#7d7a78', -1380, -1380, -1045, -380], ['Port Diablo', '#3b8f99', -1380, -380, -1045, 420],
  ['La Línea', '#e27a35', 490, 70, 1330, 490]]
const sea = 'M-1460 -1420 L-1400 -1420 Q-1370 -1100 -1405 -800 Q-1430 -560 -1395 -380 L-1395 300 L-1260 520 L-1100 600 Q-1020 700 -1050 827 L-1460 827 Z'
const F = { // freeways
  'D1': ['DIABLO FWY', [[-1440, -900], [420, -900]], [[-560, -900], [-560, -500], [-480, -420], [420, -420]]],
  'R7': ['RIVER FWY', [[420, -1410], [420, 280]]],
  'P4': ['PORT FWY', [[-1190, -900], [-1190, -455], [-1085, -380], [-1085, 280]]],
  'B6': ['BORDER FWY', [[-1085, 280], [976, 280]]],
  'C3': ['CANYON FWY', [[420, -1340], [1050, -1340], [1250, -1180], [1816, -1120]]],
  '66': ['DESERT HWY 66', [[420, 350], [420, 468], [1440, 468], [1440, -40], [1816, -110]]] }
const dirt = [[1500, -1153], [1560, -990], [1720, -880], [1600, -720], [1380, -660], [1300, -520], [1480, -430], [1700, -400], [1640, -260], [1690, -150], [1700, 40], [1600, 160], [1560, 300], [1700, 360], [1700, 470], [1700, 640]]
// rounded corners, so the length is close to what you'd really drive
const smooth = p => { let q = p; for (let k = 0; k < 3; k++) { const n = [q[0]]; for (let i = 0; i < q.length - 1; i++) { const [a, b] = [q[i], q[i + 1]]; n.push([a[0] * .78 + b[0] * .22, a[1] * .78 + b[1] * .22], [a[0] * .22 + b[0] * .78, a[1] * .22 + b[1] * .78]) } n.push(q[q.length - 1]); q = n } return q }
const highway = [[-130, -100], [-70, -70], [210, -70], [420, 100], [420, 468], [910, 468], [910, 500]]
const toDirt = [[-130, -100], [-70, -70], [210, -70], [420, -200], [420, -1340], [1050, -1340], [1250, -1180], [1500, -1153]]
const len = p => Math.round(p.slice(1).reduce((s, q, i) => s + Math.hypot(q[0] - p[i][0], q[1] - p[i][1]), 0))
console.log('highway route', len(highway), '| city to dirt road', len(toDirt), '| dirt road', len(smooth(dirt)))
for (const d of D) console.log(d[0].padEnd(20), 'x', d[2], 'to', d[4], ' z', d[3], 'to', d[5], ' ', d[4] - d[2], 'x', d[5] - d[3], ' blocks', Math.round((d[4] - d[2]) / 140) * Math.round((d[5] - d[3]) / 140))
const line = (p, c, w, x = '') => `<polyline points="${p.map(q => X(q[0]) + ',' + Z(q[1])).join(' ')}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round" ${x}/>`
const text = (t, x, z, s, c = '#fff', a = 'middle') => `<text x="${X(x)}" y="${Z(z)}" font-size="${s}" fill="${c}" text-anchor="${a}" paint-order="stroke" stroke="#111" stroke-width="${s / 4}" stroke-linejoin="round">${t}</text>`
let o = `<rect width="2048" height="1536" fill="#b98f5e"/>`
o += `<path d="M${X(-1460)} ${Z(-1420)}H${X(1050)}V${Z(500)}H${X(-1460)}Z" fill="#8d8566"/><rect x="${X(-904)}" y="${Z(-920)}" width="${(704 + 904) * S}" height="${504 * S}" fill="#5f6b41"/>`
for (let i = 0, s = 11; i < 70; i++) { s = s * 16807 % 2147483647; const x = -880 + s % 1560; s = s * 16807 % 2147483647; const z = -900 + s % 470, r = 20 + s % 50; o += `<ellipse cx="${X(x)}" cy="${Z(z)}" rx="${r}" ry="${r * .55}" fill="#4f5a35" opacity=".55"/>` }
for (let i = 0, s = 29; i < 90; i++) { s = s * 16807 % 2147483647; const x = 1130 + s % 680; s = s * 16807 % 2147483647; const z = -1400 + s % 1880, r = 8 + s % 34; o += `<ellipse cx="${X(x)}" cy="${Z(z)}" rx="${r}" ry="${r * .5}" fill="#95683c" opacity=".6"/>` }
o += `<path d="${sea.replace(/(-?\d+) (-?\d+)/g, (_, a, b) => X(+a) + ' ' + Z(+b))}" fill="#28505f"/>`
o += line([[-985, -1380], [-985, 620]], '#8f948f', 72) + line([[-985, -1380], [-985, 640]], '#3f7c8c', 26)
for (const d of D) {
  o += `<rect x="${X(d[2])}" y="${Z(d[3])}" width="${(d[4] - d[2]) * S}" height="${(d[5] - d[3]) * S}" fill="${d[1]}" opacity=".62"/>`
  for (let x = d[2]; x <= d[4]; x += 140) o += line([[x, d[3]], [x, d[5]]], '#3b3a3a', 4); for (let z = d[3]; z <= d[5]; z += 140) o += line([[d[2], z], [d[4], z]], '#3b3a3a', 4)
  o += `<rect x="${X(d[2])}" y="${Z(d[3])}" width="${(d[4] - d[2]) * S}" height="${(d[5] - d[3]) * S}" fill="none" stroke="${d[1]}" stroke-width="5"/>` }
for (const [x, z] of [[-1380, -200], [-1380, -60], [-1380, 80], [-1380, 220]]) o += line([[x, z], [x - 90, z + 50]], '#6e6a62', 14)
o += `<rect x="${X(-228)}" y="${Z(-228)}" width="228" height="228" fill="none" stroke="#fff" stroke-width="5" stroke-dasharray="12 7"/>`
o += line(smooth(dirt), '#f1ddb0', 8, 'stroke-dasharray="16 9"')
for (const k in F) for (const p of F[k].slice(1)) o += line(p, '#5a4210', 17) + line(p, '#f0bd35', 11) + line(p, '#5a4210', 2)
o += line([[-925, 500], [1820, 500]], '#4a2f1c', 12) + line([[-925, 500], [1820, 500]], '#93694a', 5, 'stroke-dasharray="3 5"')
o += line([[910, 490], [910, 827]], '#3b3a3a', 12) + `<rect x="${X(850)}" y="${Z(465)}" width="60" height="35" fill="#eee" stroke="#a22" stroke-width="5"/>`
const S2 = [['San Miguel Church', 700, -140], ['Checkpoint', 910, 570], ['Gap in the fence', 1700, 560], ['Wash under Hwy 66', 1693, -87]]
for (const s of S2) o += `<circle cx="${X(s[1])}" cy="${Z(s[2])}" r="7" fill="#fff" stroke="#a22" stroke-width="4"/>` + text(s[0], s[1], s[2] + 48, 19)
for (const d of D) o += text(d[0].toUpperCase(), (d[2] + d[4]) / 2, (d[3] + d[5]) / 2 + (d[0] === 'The Flats' ? -195 : d[0] === 'The Industrial Belt' ? -200 : 10), d[0] === 'Fence Row' ? 24 : 32)
o += text('built today', 0, 12, 24) + text('THE HILLS', -100, -720, 34) + text('THE DESERT', 1500, -800, 38) + text('THE BORDER', -200, 700, 34) + text('OCEAN', -1290, 720, 24) + text('RIVER', -985, -700, 20)
for (const [k, x, z] of [['D1', -760, -900], ['R7', 420, -1200], ['P4', -1190, -700], ['B6', -640, 280], ['C3', 760, -1340], ['66', 1150, 468]]) o += `<rect x="${+X(x) - 24}" y="${+Z(z) - 18}" width="48" height="36" rx="8" fill="#9d2a20" stroke="#fff" stroke-width="3"/>` + `<text x="${X(x)}" y="${+Z(z) + 9}" font-size="25" fill="#fff" text-anchor="middle">${k}</text>` + text(F[k][0], x, z - 52, 18)
o += `<g transform="translate(1640,1470)"><path d="M0 0H307M0 -9V9M307 -9V9" stroke="#fff" stroke-width="5"/><text x="154" y="-14" font-size="24" fill="#fff" text-anchor="middle">512 studs</text></g>` + `<text x="1975" y="60" font-size="40" fill="#fff" text-anchor="middle">N ↑</text>`
fs.writeFileSync(__dirname + '/map-plan.html', `<meta charset="utf8"><body style="margin:0"><svg width="2048" height="1536" font-family="Arial Narrow, Arial" font-weight="700">${o}</svg></body>`)
