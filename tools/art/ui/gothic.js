// "Los Diablos" in blackletter for the lock screen, and red scratches for the home screen
const fs = require('fs')
fs.writeFileSync(__dirname + '/gothic.html', `<body style="margin:0"><div style="width:512px;height:128px;line-height:122px;text-align:center;color:#f4efe9;white-space:nowrap;font:92px 'Old English Text MT';text-shadow:0 2px 10px #0008">Los Diablos</div></body>`)
let s = 7; const r = () => (s = (s * 16807) % 2147483647) / 2147483647
const stroke = (pts, w) => { let o = ''; for (let k = 0; k < 9; k++) { const j = () => (r() - .5) * 26
  o += `<path d="M${pts.map(p => (p[0] + j()).toFixed(1) + ' ' + (p[1] + j()).toFixed(1)).join(' Q').replace(/Q([^Q]+) Q/g, 'Q$1 ')}" stroke-width="${(w * (.2 + r() * .9)).toFixed(1)}" opacity="${(.25 + r() * .55).toFixed(2)}" stroke-dasharray="${40 + r() * 120} ${r() * 9}"/>` } return o }
const L = [[[40,210],[70,90],[96,40]],[[96,40],[110,130],[130,200]],[[130,200],[150,90],[176,30]],[[190,40],[180,130],[170,215]],[[190,44],[300,70],[214,120]],[[214,120],[320,150],[176,212]],[[330,30],[318,120],[306,220]],[[330,36],[440,110],[310,214]],[[20,236],[220,212],[470,226]],[[60,250],[260,232],[400,246]],[[420,30],[440,120],[400,210]]]
fs.writeFileSync(__dirname + '/scratch.html', `<body style="margin:0"><svg width="512" height="256" viewBox="0 0 512 256" fill="none" style="transform:rotate(-7deg) skewX(-14deg) scale(.86)" stroke="#9a2a1e" stroke-linecap="round">${L.map(p => stroke(p, 2.6)).join('')}</svg></body>`)
