// Two pictures: an ordinary phone wallpaper (ui-wall.png, 584 x 1220) and the worn paint on the
// survival bars (ui-bar.png, 512 x 64, white so it can be any colour). node phone.js, then shot.sh.
const fs = require('fs'), path = require('path')
const wall = '<body style="margin:0;width:584px;height:1220px;overflow:hidden;background:linear-gradient(172deg,#0b1420 0%,#16293a 30%,#31465a 52%,#8a6a62 70%,#3a2a35 84%,#120f18 100%)">' +
 '<svg width="584" height="1220" style="position:absolute"><defs><filter id="b" x="-60%" y="-300%" width="220%" height="700%"><feGaussianBlur stdDeviation="46"/></filter><filter id="c"><feGaussianBlur stdDeviation="1.2"/></filter>' +
 '<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2c3140"/><stop offset="1" stop-color="#12131c"/></linearGradient><linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#171a25"/><stop offset="1" stop-color="#07080d"/></linearGradient></defs>' +
 '<ellipse cx="420" cy="800" rx="300" ry="70" fill="#d39a72" opacity=".5" filter="url(#b)"/><ellipse cx="120" cy="700" rx="260" ry="40" fill="#b98478" opacity=".35" filter="url(#b)"/>' +
 '<path filter="url(#c)" d="M0 890 C70 850 120 846 190 862 S310 790 400 800 S520 846 584 806 V1220 H0z" fill="#4a4552" opacity=".75"/>' +
 '<path d="M0 960 C90 910 160 936 230 914 S360 868 430 900 S540 930 584 896 V1220 H0z" fill="url(#g)"/><path d="M0 1030 C110 990 190 1046 300 1010 S470 960 584 1004 V1220 H0z" fill="url(#h)"/></svg></body>'
fs.writeFileSync(path.join(__dirname, 'wall.html'), wall)
let seed = 7; const r = () => (seed = (seed * 16807) % 2147483647) / 2147483647
let nicks = ''
for (let i = 0; i < 46; i++) { const x = r() * 512, top = r() < .5, w = 2 + r() * 13, h = 2 + r() * 9; nicks += `<path d="M${x} ${top ? -1 : 65} l${w / 2} ${top ? h : -h} l${w / 2} ${top ? -h : h}z" fill="#000"/>` }
for (let i = 0; i < 60; i++) { const x = r() * 512, y = r() * 64, l = 8 + r() * 46; nicks += `<path d="M${x} ${y} l${l} ${(r() - .5) * 7}" stroke="#000" stroke-width="${.6 + r() * 1.8}" opacity="${.25 + r() * .5}"/>` }
for (let i = 0; i < 90; i++) nicks += `<circle cx="${r() * 512}" cy="${r() * 64}" r="${.6 + r() * 2.4}" fill="#000" opacity="${.3 + r() * .5}"/>`
fs.writeFileSync(path.join(__dirname, 'bar.html'), '<body style="margin:0;background:transparent"><svg width="512" height="64"><defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#d8d8d8"/><stop offset=".4" stop-color="#fff"/><stop offset="1" stop-color="#8c8c8c"/></linearGradient><mask id="m"><rect width="512" height="64" fill="#fff"/>' + nicks + '</mask></defs><rect width="512" height="64" fill="url(#s)" mask="url(#m)"/></svg></body>')
