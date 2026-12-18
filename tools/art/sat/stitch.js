// The satellite map: 16 straight-down Studio shots (sIJ.jpg, camera at x = -1086 + 844 I, z = -1104.5 + 539 J,
// 1.1 studs a pixel, 771 x 579) laid into one 3072 x 2048 picture whose top-left is x -1510, z -1423,
// cut into six 1024 tiles (serve/sat-C-R.png). Muted to match the phone. Run: node sat/stitch.js
const fs = require('fs'), path = require('path'), { execSync } = require('child_process')
const S = 1.1, X0 = -1510, Z0 = -1423, D = __dirname
let imgs = ''
for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) {
  const x = (-1086 + 844 * i - X0) / S - 385.5, y = (-1104.5 + 539 * j - Z0) / S - 289.5
  imgs += `<img src="s${i}${j}.jpg" style="position:absolute;left:${x.toFixed(2)}px;top:${y.toFixed(2)}px;width:771px;height:579px">`
}
const edge = '"/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"'
fs.mkdirSync(path.join(D, '../serve'), { recursive: true })
for (let c = 0; c < 3; c++) for (let r = 0; r < 2; r++) {
  const html = `<body style="margin:0;overflow:hidden;background:#000"><div style="position:absolute;left:${-1024 * c}px;top:${-1024 * r}px;width:3072px;height:2048px;filter:saturate(0.72) brightness(0.74) contrast(1.08) sepia(0.12)">${imgs}</div></body>`
  const f = path.join(D, `tile.html`); fs.writeFileSync(f, html)
  const url = 'file:///' + f.replace(/\\/g, '/').replace(/ /g, '%20')
  const out = path.join(D, `../serve/sat-${c}-${r}.png`)
  execSync(`${edge} --headless=new --disable-gpu --user-data-dir="${path.join(D, 'prof')}" --hide-scrollbars --window-size=1024,1024 --screenshot="${out}" "${url}"`, { shell: 'bash', stdio: 'ignore' })
  console.log(out, fs.statSync(out).size)
}
fs.rmSync(path.join(D, 'tile.html')); fs.rmSync(path.join(D, 'prof'), { recursive: true, force: true })
