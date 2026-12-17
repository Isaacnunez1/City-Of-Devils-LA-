"""
Writes default.project.json: the first test map, described in code.

  python3 tools/build_project.py
  rojo build default.project.json -o place/CityOfDevilsLA-Test.rbxlx

Rojo (https://rojo.space) turns the project file + the scripts in src/
into a place file that Roblox Studio opens directly.
Ground level is Y = 0. Positions are the CENTER of each part.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

def rgb(r, g, b):
    return [r / 255, g / 255, b / 255]

def part(pos, size, color, material="SmoothPlastic", **extra):
    props = {
        "Anchored": True,
        "Size": list(size),
        "CFrame": {"CFrame": {"position": list(pos),
                              "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}},
        "Color": rgb(*color),
        "Material": material,
        "TopSurface": "Smooth",
        "BottomSurface": "Smooth",
    }
    props.update(extra)
    return {"$className": "Part", "$properties": props}

def on_ground(x, z, size, color, material="SmoothPlastic", **extra):
    return part((x, size[1] / 2, z), size, color, material, **extra)

CONCRETE = (120, 120, 125)
BRICK = (125, 70, 55)
STUCCO = (200, 180, 150)
DARK = (45, 45, 50)

workspace = {"$className": "Workspace"}
n = {"count": 0}

def add(name, obj):
    workspace[name] = obj

def add_numbered(prefix, obj):
    n["count"] += 1
    workspace[f"{prefix}{n['count']:02d}"] = obj

# Ground ----------------------------------------------------------------
add("Baseplate", part((0, -1, 0), (320, 2, 320), (55, 55, 60), "Asphalt"))
# sidewalks around the four central blocks
for x in (-50, 50):
    for z in (-50, 50):
        add_numbered("Sidewalk", part((x, 0.15, z), (44, 0.3, 44), (150, 150, 150), "Concrete"))

# Fallback spawn (the scripts normally pick a random SpawnPoint instead) ----
add("SpawnLocation", {
    "$className": "SpawnLocation",
    "$properties": {
        "Anchored": True,
        "Size": [8, 1, 8],
        "CFrame": {"CFrame": {"position": [-120, 0.5, 120],
                              "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}},
        "Duration": 0,  # the scripts add the 3-second force field
        "Color": rgb(90, 30, 30),
        "Material": "SmoothPlastic",
        "TopSurface": "Smooth",
    },
})

# The four central blocks, each split by an alley -------------------------
# NW block: alley runs north-south at x = -50
add_numbered("Building", on_ground(-59, -50, (12, 24, 30), BRICK, "Brick"))
add_numbered("Building", on_ground(-41, -50, (12, 18, 30), STUCCO, "Concrete"))
# NE block: alley runs east-west at z = -50
add_numbered("Building", on_ground(50, -59, (30, 30, 12), CONCRETE, "Concrete"))
add_numbered("Building", on_ground(50, -41, (30, 14, 12), BRICK, "Brick"))
# SW block: alley runs east-west at z = 50
add_numbered("Building", on_ground(-50, 41, (30, 16, 12), STUCCO, "Concrete"))
add_numbered("Building", on_ground(-50, 59, (30, 22, 12), BRICK, "Brick"))
# SE block: alley runs north-south at x = 50
add_numbered("Building", on_ground(41, 50, (12, 26, 30), CONCRETE, "Concrete"))
add_numbered("Building", on_ground(59, 50, (12, 20, 30), STUCCO, "Concrete"))

# Warehouse (job pickup) and loading dock (job drop-off) -----------------
add_numbered("Building", on_ground(-115, -115, (34, 20, 34), (95, 95, 100), "CorrodedMetal"))
add_numbered("Building", on_ground(115, 115, (34, 16, 34), (110, 90, 70), "Concrete"))
add("JobPickup", on_ground(-92, -92, (4, 6, 4), (150, 105, 60), "Wood"))
add("JobDropoff", on_ground(92, 92, (4, 6, 4), (230, 170, 40), "Metal"))

# ATM in the middle of the crossroads -------------------------------------
add("ATM", on_ground(0, 0, (3, 6, 2), (40, 160, 70), "Metal"))

# Cover: parked "cars" and low walls on the streets ------------------------
for x, z, sx, sz, c in [
    (0, -40, 6, 12, (150, 30, 30)), (22, 25, 12, 6, (30, 60, 150)),
    (-25, 12, 6, 12, (220, 220, 220)), (-80, 0, 6, 12, (30, 30, 30)),
    (80, -15, 12, 6, (200, 160, 30)), (-10, 85, 12, 6, (90, 90, 95)),
    (95, 40, 6, 12, (120, 20, 60)), (-60, -95, 12, 6, (40, 110, 60)),
]:
    add_numbered("Car", on_ground(x, z, (sx, 4, sz), c, "Metal"))
for x, z, sx, sz in [(40, 0, 1, 14), (-40, -5, 1, 14), (0, 45, 14, 1),
                     (-100, 60, 14, 1), (100, -70, 1, 14), (-130, -40, 14, 1)]:
    add_numbered("Wall", on_ground(x, z, (sx, 5, sz), CONCRETE, "Concrete"))

# Black Market dealer: a simple block NPC ----------------------------------
# The script moves him to a random DealerSpot when the server starts.
def npc(x, z):
    hoodie, jeans, skin = (25, 25, 28), (40, 55, 90), (140, 100, 75)
    p = lambda dx, y, size, color, **e: part((x + dx, y, z), size, color, **e)
    return {
        "$className": "Model",
        "HumanoidRootPart": p(0, 3, (2, 2, 1), hoodie, Transparency=1, CanCollide=False),
        "Torso": p(0, 3, (2, 2, 1), hoodie),
        "Head": p(0, 4.5, (2, 1, 1), skin),
        "Hood": p(0, 4.6, (2.2, 1.3, 1.2), hoodie),
        "Left Arm": p(-1.5, 3, (1, 2, 1), hoodie),
        "Right Arm": p(1.5, 3, (1, 2, 1), hoodie),
        "Left Leg": p(-0.5, 1, (1, 2, 1), jeans),
        "Right Leg": p(0.5, 1, (1, 2, 1), jeans),
    }

add("BlackMarket", npc(-50, -50))

# Hidden spots the dealer moves between: name = the address he texts you.
spots = {"$className": "Folder"}
for name, (x, z) in {
    "1187 Calle Ceniza (back alley)": (-50, -45),
    "42 Ash Alley": (55, -50),
    "Behind 900 Flats Ave": (-45, 50),
    "Under the loading dock, 7th & Diablo": (50, 55),
    "Behind the warehouse on Rust St": (-136, -110),
}.items():
    spots[name] = part((x, 0.1, z), (4, 0.2, 4), (255, 0, 0),
                       Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False)
add("DealerSpots", spots)

# Random respawn spots around the city (invisible). Add more by copying one.
points = {"$className": "Folder"}
for i, (x, z) in enumerate([(-120, 120), (0, -110), (110, 0), (-100, -20),
                            (20, 110), (130, -130), (15, -15), (-60, 110)], 1):
    points[f"Point{i:02d}"] = part((x, 0.1, z), (4, 0.2, 4), (0, 200, 255),
                                   Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False)
add("SpawnPoints", points)

project = {
    "name": "CityOfDevilsLA-Test",
    "tree": {
        "$className": "DataModel",
        "Workspace": workspace,
        "ReplicatedStorage": {
            "$className": "ReplicatedStorage",
            "Shared": {"$path": "src/shared"},
        },
        "ServerScriptService": {
            "$className": "ServerScriptService",
            "Server": {"$path": "src/server"},
        },
        "StarterPlayer": {
            "$className": "StarterPlayer",
            "StarterPlayerScripts": {
                "$className": "StarterPlayerScripts",
                "Client": {"$path": "src/client"},
            },
        },
    },
}

(ROOT / "default.project.json").write_text(json.dumps(project, indent=2) + "\n")
print("wrote default.project.json")
