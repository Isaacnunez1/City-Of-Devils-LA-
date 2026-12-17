# City Of Devils (LA)

An open-world Roblox crime game set in **Los Diablos**, a made-up city based on Los Angeles. You start broke, rent any house, grow and refine **Redline** (illegal street-race fuel), buy guns from the Black Market, and build a crew that takes over the city. Inspired by The Bronx 3 and Drill City.

**Status:** Phase 2 (renting, growing, pressing and canning Redline) built; see [docs/PROGRESS.md](docs/PROGRESS.md). Phase 1 (foundations) built: saving, inventory, death and looting, new-player protection, anti-cheat, admin panel, feedback button. Also built: a full city map, city sound, and our own small interface (no tutorial, on purpose: you fade in on a random block and figure it out). The up-to-date game is the cloud place **City Of Devils (LA)** in Roblox Studio.

| File | What it is |
|---|---|
| [docs/DESIGN.md](docs/DESIGN.md) | Decisions, game design and Roblox rules |
| [docs/ROADMAP.md](docs/ROADMAP.md) | What we build, in what order |
| [docs/PROGRESS.md](docs/PROGRESS.md) | What was built, what to test, decisions made while you were away |
| [docs/TEST-MAP.md](docs/TEST-MAP.md) | What the first test map includes and how to judge it |
| [docs/STUDIO-GUIDE.md](docs/STUDIO-GUIDE.md) | Step-by-step guide to building it in Roblox Studio as a beginner |
| [place/CityOfDevilsLA-Test.rbxlx](place/CityOfDevilsLA-Test.rbxlx) | The old grey-box test map (out of date: no city). ([top-down map](docs/test-map.svg)) |
| [src/server/](src/server) | Server scripts: saving, what everyone looks like (`Looks`), inventory, combat, death and looting, protection, security, moderation, admin, feedback, the map's job/ATM/dealer, the phone, renting and room interiors, machines, the supplier, everyone walking around (`People`), shoes on the wire and lookouts (`Corner`), phone orders (`Orders`), organizations (`Orgs`, saved by `OrgStore`), who runs each block (`Territory`), shop owners (`Shops`), what the shops sell and the clothes you own (`Stores`), asking around (`Street`), your name on the street (`Reputation`), conversations (`Dialog`) |
| [src/client/](src/client) | Player-side scripts: the fade-in, messages, button prompts, money display, phone, loot window, pockets and storage, machine placing, the shop, front doors, feedback box, admin panel, the first-person gun (`Guns`, `GunFx`), how bodies hold guns and lean (`Bodies`), walking and running, the item bar, what people say (`Talk`), your organization on the phone (`Crew`), the map and claims (`Turf`), conversations (`Dialog`), shelves and racks in shops (`Stock`), night lights, city sound |
| [src/shared/](src/shared) | `Config` (every tweakable number), `Items`, `Goods` (stacks of things you carry) and `Rooms` (room sizes and what fits) |
| [tools/build_city.luau](tools/build_city.luau) | Builds the city map. Copy of `ServerStorage.CityBuilder` in the place |
| [tools/build_art.luau](tools/build_art.luau) | Makes the palms, trees, bushes and ground/wall surfaces. Copy of `ServerStorage.CityArt`. |
| [tools/build_gun.luau](tools/build_gun.luau) | Models the pistol, the hands, the bullet hole and the chain-link wire. Copy of `ServerStorage.GunArt` |
| [tools/build_models.luau](tools/build_models.luau) | Rebuilds the models in `ServerStorage.CityAssets` (houses, apartments, cars, taco truck, street props, plants, gun) and the surfaces from their Roblox asset IDs. The city builder needs them |

## Rebuilding part of the city

In Studio's Command Bar (not while playing), run one stage, for example:

```lua
require(game.ServerStorage.CityBuilder:Clone()).street()
```

Each stage deletes and rebuilds its own folder in `Workspace.City`, so hand-made changes inside that folder are lost. Keep your own builds outside `Workspace.City`.

## Rebuilding the place file (optional, for later)

The place file is generated from `tools/build_project.py` and the scripts in `src/` using [Rojo](https://rojo.space):

```bash
python3 tools/build_project.py
rojo build default.project.json -o place/CityOfDevilsLA-Test.rbxlx
```

Once you make changes inside Studio, Studio is your main copy. Don't rebuild over it, or you'll lose those changes.
