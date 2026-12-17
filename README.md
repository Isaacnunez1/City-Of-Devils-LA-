# City Of Devils (LA)

An open-world Roblox crime game set in **Los Diablos**, a made-up city based on Los Angeles. You start broke, rent any house, grow and refine **Redline** (illegal street-race fuel), buy guns from the Black Market, and build a crew that takes over the city. Inspired by The Bronx 3 and Drill City.

**Status:** first test map. The scripts are ready to paste into Roblox Studio.

| File | What it is |
|---|---|
| [docs/DESIGN.md](docs/DESIGN.md) | Decisions, game design and Roblox rules |
| [docs/ROADMAP.md](docs/ROADMAP.md) | What we build, in what order |
| [docs/TEST-MAP.md](docs/TEST-MAP.md) | What the first test map includes and how to judge it |
| [docs/STUDIO-GUIDE.md](docs/STUDIO-GUIDE.md) | Step-by-step guide to building it in Roblox Studio as a beginner |
| [place/CityOfDevilsLA-Test.rbxlx](place/CityOfDevilsLA-Test.rbxlx) | **Ready-made test map. Open it in Roblox Studio.** ([top-down map](docs/test-map.svg)) |
| [roblox/GameServer.server.lua](roblox/GameServer.server.lua) | Server script: money, saving, job, ATM, Black Market, guns, robbing |
| [roblox/ClientMain.client.lua](roblox/ClientMain.client.lua) | Player-side script: notifications and gun clicks |

## Rebuilding the place file (optional, for later)

The place file is generated from `tools/build_project.py` and the scripts in `roblox/` using [Rojo](https://rojo.space):

```bash
python3 tools/build_project.py
rojo build default.project.json -o place/CityOfDevilsLA-Test.rbxlx
```

Once you make changes inside Studio, Studio is your main copy. Don't rebuild over it, or you'll lose those changes.
