// The neighborhood from above, 1 pixel = 1 stud, the middle of the city in the middle of a 1024 px square.
// flats.json = [x, z, wide, deep, turned] for every building; ask Studio for a fresh one after rebuilding the city.
const fs = require('fs')
const B = JSON.parse(fs.readFileSync(__dirname + '/flats.json')), ROADS = [-210, -70, 70, 210]
let seed = 11; const rnd = (a = 0, b = 1) => { seed = (seed * 16807) % 2147483647; return a + (b - a) * seed / 2147483647 }
let s = `<rect x="-512" y="-512" width="1024" height="1024" fill="#1b1d21"/>`
for (let x = -4; x < 4; x++) for (let z = -4; z < 4; z++) { // the rest of the city, dimmer
  if (x >= -1 - 1 && x <= 1 && z >= -2 && z <= 1) {} // ours is drawn below
  const cx = x * 140, cz = z * 140; if (cx >= -280 && cx <= 450 && cz >= -280 && cz <= 140) continue
  for (let k = 0; k < 9; k++) { const w = rnd(16, 34), h = rnd(16, 34); s += `<rect x="${cx + rnd(-50, 50 - w)}" y="${cz + rnd(-50, 50 - h)}" width="${w}" height="${h}" fill="#25282d"/>` }
}
for (const x of [-140, 0, 140]) for (const z of [-140, 0, 140]) s += `<rect x="${x - 52}" y="${z - 52}" width="104" height="104" fill="#23262b"/>`
for (const x of [-280, -140, 0, 140]) s += `<rect x="${x - 52}" y="-332" width="104" height="104" fill="#23262b"/>` // the north row
for (const z of [-140, 0, 140]) s += `<rect x="-332" y="${z - 52}" width="104" height="104" fill="#23262b"/>` // the west column
for (const z of [-280, -140, 0, 140]) s += `<rect x="228" y="${z - 52}" width="152" height="104" fill="#23262b"/>` // the deep blocks by the freeway
const road = (w, c, r) => { for (const a of r) s += `<path d="M${a} -512V512M-512 ${a}H512" stroke="${c}" stroke-width="${w}"/>` }
road(26, '#111316', [...ROADS, -350, -490]); road(20, '#3a3e45', [-350, -490]); road(22, '#555a62', ROADS)
s += `<path d="M-350 -512V512" stroke="#555a62" stroke-width="22"/><path d="M-350 -512V512" stroke="#6d727a" stroke-width="1.200" stroke-dasharray="10 9"/>` // Kingsdale Ave
s += `<path d="M-512 -350H512" stroke="#555a62" stroke-width="22"/><path d="M-512 -350H512" stroke="#6d727a" stroke-width="1.200" stroke-dasharray="10 9"/>` // Sereno St
s += `<path d="M-512 350H512" stroke="#555a62" stroke-width="22"/><path d="M-512 350H512" stroke="#6d727a" stroke-width="1.200" stroke-dasharray="10 9"/>` // Frontera St
s += `<rect x="-512" y="502" width="1024" height="10" fill="#2b2420"/><path d="M-512 500H512" stroke="#7a4a30" stroke-width="3"/>` // the border fence
for (const a of ROADS) s += `<path d="M${a} -512V512M-512 ${a}H512" stroke="#6d727a" stroke-width="1.200" stroke-dasharray="10 9"/>`
s += `<rect x="-381" y="377" width="853" height="123" fill="#2a2723"/>` // Fence Row: dirt yards down to the border
for (let x = -290; x < 472; x += 58) s += `<path d="M${x} 380V500" stroke="#34322e" stroke-width="1"/>`
s += `<path d="M420 -512V512" stroke="#111316" stroke-width="64"/><path d="M420 -512V512" stroke="#7b818b" stroke-width="52"/><path d="M420 -512V512" stroke="#4a4f57" stroke-width="3"/>` // R7, the River Freeway
s += `<path d="M-512 280H512" stroke="#111316" stroke-width="64"/><path d="M-512 280H512" stroke="#7b818b" stroke-width="52"/><path d="M-512 280H512" stroke="#4a4f57" stroke-width="3"/>` // B6, the Border Freeway, over R7
for (const [x, z, w, d, r] of B) s += `<rect x="${x - w / 2}" y="${z - d / 2}" width="${w}" height="${d}" transform="rotate(${-r} ${x} ${z})" fill="#3a3e46" stroke="#4d525b" stroke-width="1.500"/>`
fs.writeFileSync(__dirname + '/map.html', `<body style="margin:0;overflow:hidden"><svg width="1024" height="1024" viewBox="-512 -512 1024 1024" style="display:block">${s}</svg></body>`)
