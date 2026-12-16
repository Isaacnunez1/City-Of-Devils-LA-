"""Draws docs/test-map.svg, a top-down view of default.project.json (north is up)."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
tree = json.loads((ROOT / "default.project.json").read_text())["tree"]["Workspace"]
S, OFF = 2.5, 160  # pixels per stud, map half-size

def box(props):
    (x, _, z) = props["CFrame"]["CFrame"]["position"]
    sx, _, sz = props["Size"]
    return (x - sx / 2 + OFF) * S, (z - sz / 2 + OFF) * S, sx * S, sz * S, (x + OFF) * S, (z + OFF) * S

def fill(props):
    r, g, b = (int(c * 255) for c in props["Color"])
    return f"rgb({r},{g},{b})"

out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{320*S}" height="{320*S}" font-family="Arial" font-size="13">']
labels = []
for name, obj in tree.items():
    if name.startswith("$"):
        continue
    if name == "DealerSpots":
        for spot, sp in obj.items():
            if spot.startswith("$"):
                continue
            *_, cx, cy = box(sp["$properties"])
            out.append(f'<circle cx="{cx}" cy="{cy}" r="6" fill="none" stroke="#ff4040" stroke-width="2" stroke-dasharray="3,2"/>')
        continue
    if name == "BlackMarket":
        *_, cx, cy = box(obj["Torso"]["$properties"])
        labels.append((cx, cy - 10, "Dealer (moves)", "#ff6060"))
        out.append(f'<circle cx="{cx}" cy="{cy}" r="5" fill="#ff4040"/>')
        continue
    p = obj["$properties"]
    x, y, w, h, cx, cy = box(p)
    opacity = 1 if p.get("Transparency", 0) < 1 else 0
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill(p)}" fill-opacity="{opacity}" stroke="#222" stroke-width="0.5"/>')
    if name in ("JobPickup", "JobDropoff", "ATM", "SpawnLocation"):
        labels.append((cx, cy - 12, name, "#ffffff"))
for cx, cy, text, color in labels:
    out.append(f'<text x="{cx}" y="{cy}" text-anchor="middle" fill="{color}" stroke="#000" stroke-width="3" paint-order="stroke" font-weight="bold">{text}</text>')
out.append(f'<text x="10" y="{320*S-12}" fill="#ddd">Dashed red circles: hidden dealer spots. North is up. The map is 320 x 320 studs.</text>')
out.append("</svg>")
(ROOT / "docs" / "test-map.svg").write_text("\n".join(out))
print("wrote docs/test-map.svg")
