# City Of Devils (LA): brief for Claude

Read this first, every session. The full design is in `docs/DESIGN.md`, the build order in `docs/ROADMAP.md`.

## Who you're working with
- The owner is a solo, first-time Roblox developer. They are a **3D modeler and designer** who knows **no code**, works on a low budget, and has played hood games like The Bronx 3 and Drill City for years.
- **Roles:** the owner does design, concept and playtesting. **You do all the coding, and as much of the building and 3D work as you can**, as realistically as you can. Ask for their modeling help only where it really matters (signature models, characters).
- Talk in plain language. Never ask them to edit code or follow long technical guides. Build it yourself in their open Studio (Roblox_Studio MCP), playtest it yourself, and fix your own errors before handing it over.
- They judge the game by **how it looks and feels when they press Play**. "Looks like a game from 2015" is their worst verdict: no stock Roblox pop-ups, prompts, block figures or bright UI.

## The game in one paragraph
**City Of Devils (LA)** is an open-world Roblox crime game set in **Los Diablos**, a made-up city based on Los Angeles. You start broke in the hood, work small jobs, buy an unmarked gun from a **Black Market** dealer who moves around and texts you his address, rent any house, and grow a desert plant (**Diablo Thorn**) into **Redline**: illegal street-race fuel, sold in cans and drums to racers, chop shops and the border organization. Players build **organizations** (Kingpin → Underboss → Captain → Crew Chief → Soldier → Lookout → Associate) that work across servers, take over territory live, extort shops, fight rival crews, and dodge police raids. Death is harsh: you lose everything you carry, and your body can be looted. It's a hood/crime life sim in the spirit of The Bronx 3, Drill City, Schedule I (production) and FiveM roleplay servers (organizations). Make everything **original**: never copy another game's map, names, art or assets.

## Look and feel
- **LA, at street level:** wide asphalt streets with lane markings and curbs, cracked sidewalks, stucco apartments and bungalows, strip malls, corner stores, taco trucks, chain-link fences, alleys, graffiti, palm trees, power lines (shoes get hung on them; see the design doc), freeway overpasses, warehouses by the port.
- **Mood:** gritty, crude and run-down, never shiny, bright or happy. Mood benchmarks: The Bronx 3 and Drill City (mood only, never their assets). Faded dirty colors, smog, trash, boarded windows, bars, old beat-up cars, layered hand-sprayed graffiti (never typed fonts or clean bright colors). Dim smoggy sunsets, orange sodium streetlights at night, light fog or haze. Use Roblox materials, lighting (Future), Atmosphere and color correction well.
- **No tutorial, no welcome notice, no objective card** (owner's decision, 2026-12-16). Like The Bronx 3, you spawn without knowing what's going on. Guidance lives in the world: signs, addresses, people talking, texts, small prompts when you're close. The only markers are ones you earned (the dealer's text, your own body).
- **Hyper realism in every aspect** (owner, 2026-12-16): Drill City clips are the starting point, "improved tenfold". Everyone, players and NPCs, is the same **R15** body with layered clothes from `Server.Looks` (never R6, never stock avatars). Guns are first person with real hands, sights, recoil, brass and magazine reloads: no crosshair.
- **Realism:** use detailed models for anything players see up close, not boxes built from parts. `generate_mesh` in Studio works well; add results to `tools/build_models.luau`.
- Phone-based UI fits the theme: contacts, texts, waypoints, notifications.

## Hard rules
- **Roblox rules:** no drugs, real or made-up. Redline is race fuel, never consumed, shown only as cans and drums. Say "octane", never "purity"; "mix" or "blend", never "cut". Never use "plug", "trap", "bag" or "re-up" in the UI. No alcohol (pushes the age rating to 18+). Carding is on hold. Details are in DESIGN.md section 14.
- **The server decides everything** (money, items, damage, positions). Clients only ask. Validate every remote. Phase 1 already has the security layer (`src/server/Security.lua`): use `Security.on` for new remotes.
- **Never lose player data:** use `Data` (session-locked) and `Inventory`. Log money moves in the ledger.
- No offline production. NPC staff cost wages; players are free.

## Code layout (Rojo)
- `src/shared` → ReplicatedStorage.Shared (`Config` holds every tunable number, plus `Items`)
- `src/server` → ServerScriptService.Server (`Main.server.lua` wires the modules)
- `src/client` → StarterPlayerScripts.Client (`ClientMain.client.lua` loads the UI modules)
- `tools/build_project.py` + `rojo build` → `place/CityOfDevilsLA-Test.rbxlx` (the grey-box test map)
- Keep the repo and the Studio place in sync: whatever you build in Studio, export it back into `src/` (and the map builder, or a saved place) and commit it, so nothing exists only in Studio.

## Where we are
- Phase 0 (test loop) and Phase 1 (foundations: saving, inventory, death and looting, new-player protection, anti-cheat, admin panel, feedback button) are written. The owner tried the place on 2026-12-17 and found it **ugly and confusing**.
- The Flats is built as a gritty LA neighborhood, with the no-tutorial opening, our own interface and city sound. Tested solo and with 2 players (`StudioTestService`).
- Phase 2 (Redline v1) is built: rentable homes, landlord, supplier, machine placing, planter → press → canning bench, storage, break-ins.
- Round 2 (2026-12-16): first-person gun, `Looks`, sprint and stamina, item bar, sick-yellow streetlights, chain-link fences. `docs/PROGRESS.md` has details.
- Phase 3 (2026-12-16) is built: people on the sidewalks, shoes on the wire with buyers in line, phone orders, tier-1 lookouts.
- Phase 4 (2026-12-16) is built: organizations on the phone (Crew tab), the cut, Vault, Street Fund, acting boss, promotions.
- Phase 5 (2026-12-16) is built: claiming blocks, 11 shops with owners who pay protection, fear/respect/resentment, asking around, street reputation, the Map tab.
- Round 6 (2026-12-17): all 11 shops have real interiors where you buy things (`Shared.Stock`, `Server.Stores`), everyone has low-end hood clothes (`Shared.Threads`), and Crown Threads sells better ones.
- **Body shape (owner's sheet, 2026-12-17):** everyone, players and NPCs, is the Robloxian 2.0 shape set in `Looks.MAN`: blocky rounded head, big shoulders, curled hands, wide legs and feet, about 4.8 heads tall. Never small bodies with big realistic heads ("funko pops"). Check new clothes on this body: most catalog items are made for thinner ones.
- **Street types (owner's NPC template, 2026-12-17):** people on the street come from eight outfit types in `Looks.KINDS` (Block, Tank, Hustler, Drill, Local, Vet, Crew, Casual). Faces are our own drawings (`CityArt` `Art.face`) on one blank head. New clothes must be unbranded: no real logos, ever.
- **Living city (owner's brief, 2026-12-17):** realistic, worn world with stylized rounded characters, on purpose. Audit and stages A to G are in `docs/LIVING-CITY.md`; they come before Phase 6.
- **Guns (Round 9):** a gun is data. Looks, motion, sounds and handling are in `Shared.Weapons`; price, damage and ammo in `Shared.Items`; accuracy math in `Shared.Ballistics`; recordings in `Shared.Sounds`. Client: `Guns` (your hands), `Bodies` (everybody else, own arm solver because Roblox IK caps the wrist at 30 degrees), `Audio` (every sound), `Fx` (every particle, pooled), `Settings`. Models come from `tools/build_gun.luau`.
- **Movement (Round 10):** `Movement` turns the controls into momentum (`Config.Grip`, `SprintGrip`), `Climb` is getting over things, `View` is the third-person camera. All body motion (lean, limp, landing, head turns, crouch) is in `Bodies`, for players and NPCs alike.
- **Weather (Round 11):** kinds of weather are data in `Shared.Skies`; `Server.Weather` picks one and tracks how wet the ground is (workspace attributes `Weather`, `Wet`, `Bolt`). Client: `Sky` owns ALL ambient light, haze and clouds (never set those anywhere else), `Rain`, `Ground` (wet streets), `Breeze` (trees, trash). In a Studio test, set workspace attribute `ForceWeather` on the server to change it. New surfaces come from `tools/build_art.luau`; a shop needs a `DryFloor` (`CityBuilder.floors`).
- **People (Round 12):** `Server.Lives` is who they can be (names, voices, jobs and schedules, lines: data only), `Server.Residents` is how they live (spots, plans, memory, news, reactions), `Server.People` is a body that can walk, sit, turn and talk. 30 residents always run as numbers and get a body near players. What they think of you is in player data `Known`. Hand poses are the model attribute `Act` (`ACTS` in `Client.Bodies`).
- **Street (Round 13):** `Server.Trade` is how each shop is doing (prices, what's left, saved in the `City_v1` data store), `Server.Happenings` is street events (one entry each in `KINDS`; in a Studio test set workspace attribute `ForceEvent` to `Fight`, `Vendor`, `CarFire` or `PowerCut`), `Server.Objects` is benches and trash. `Stores.shelf(part, name)` turns any part into somewhere to buy things.
- **Streaming (Round 14):** the city loads in pieces, so a player's device never has all of it. Client code must never list the city once at the start: use tags or `DescendantAdded` and undo your changes when a part leaves. Anything that follows bodies uses `Client.Folks`. Facts about the whole map are worked out on the server (the `Outside` tag for what rain reaches). After rebuilding the city run `CityBuilder.streaming()`. To test, set `StreamingTargetRadius` to 128, then put it back to 1024.
- **Police (Round 15):** `Shared.Law` is the data (crimes and their heat, levels, fines, the six cops and their lines). `Server.Wanted` is what they have on you, plus the cameras (tag `SecurityCamera`, placed by `CityBuilder.cameras()`). `Server.Police` is the cops and arrests; `Police.booked` decides what happens after an arrest. A new crime calls `Protection.crime(player, what, kind)` with a kind from `Law.Crimes`. In tests, never `require` a server module from the Studio command tool: it makes a second copy (with its own anti-cheat that kicks you). Use a temporary Script.
- **Current step:** the owner asked (2026-12-16) for the roadmap to be built phase by phase without waiting. `docs/PROGRESS.md` says what's done, what's next and what they still have to test.
