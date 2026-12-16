# City Of Devils (LA): design notes

Last updated: 2026-12-16. Items marked **(proposed)** are waiting for the owner's approval.

**Decided:** the game is called **City Of Devils (LA)**, the city is **Los Diablos** (a made-up city based on Los Angeles), and the product is **Redline**.
**Rejected:** drugs (Roblox bans them, including made-up drugs). Bootleg sneakers (too close to "Shanghai Plug Simulator"). Counterfeit cash (Roblox already has *Counterfeit Tycoon*). Bootleg alcohol (on Roblox, alcohol pushes a game into the 18+ Restricted rating).

## 1. Product: "Redline", illegal street-race fuel (approved)

**The story.** *Diablo Thorn* is a red desert plant that grows only in the hills around Los Diablos. Refined, its resin becomes **Redline**: an untraceable racing fuel that makes any car absurdly fast. It was banned after a street takeover on the 10 freeway ended in a fireball. Now every racer, chop shop, smuggler and the cartel across the border wants it, and the police seize every can they find.

**The steps mirror the original drug plan (grow, extract, refine, mix, package):**

| Step | Station (you buy it and place it, Schedule I-style) | In → out |
|---|---|---|
| 1. Grow | Planters: pots, then raised beds, then hydro racks. Soil, water and grow lights all matter. | Seeds → thorn pods |
| 2. Press | Resin press | Pods → crude resin |
| 3. Refine | Still, then column refinery, then industrial cracker. It needs heat and solvent. | Resin → raw Redline |
| 4. Mix | Mixing drum: add boosters, dye and stabilizer | Raw → a named blend (sets its price and its effect on cars) |
| 5. Package | Canning bench, then drum filler | Blend → street cans, jerry cans, sealed 55-gal drums |

**Quality is measured as an octane rating** (for example, 94 is trash and 130 or more is "Hellfire"). Seeds, soil, gear tier and mix recipe all affect it. Each strain and recipe gets a name, which players love to show off.

**Players can use it too.** Pour a can into your car for a nitro boost with a red flame, to escape the cops or chase a rival. Crews compete over who has the best fuel. Some of what you make goes to your own crew's cars, and the rest you sell.

**Where it sells:**
- Racers at night meetups and takeovers, which attract cops
- Your claimed block
- Orders on your phone app, delivered by car or on foot
- Chop shops
- Bulk drums to the border organization, by truck or drone

**Why it works:**
- No other game we found uses it. (A web search found no Roblox game that grows a plant into illegal race fuel. Nobody can promise an idea has never been used, so search Roblox once more before you announce it.)
- Fuel cans and barrels look nothing like drugs, and nobody consumes the product, so it doesn't "mimic drugs in appearance or behavior".
- LA street racing and takeover culture fits the hood setting and the car focus.
- Cars become part of the economy rather than just transport.

**Wording rules** to stay clear of moderation:
- Say "octane", never "purity".
- Say "mix" or "blend", never "cut".
- Never use "plug", "trap", "bag" or "re-up" in the UI.
- Show cans and drums only, never powders, baggies or syringes. The product is never eaten, drunk or smoked.

**Second business, later:** the chop shop, which strips stolen cars for parts and reuses the same station and building system.

## 2. The city: Los Diablos (big, and every house is rentable)

**Districts, all made up and based on LA:**
- **The Flats.** The starting hood: cheap rentals, backyards and garages.
- **Port Diablo.** Docks, containers and big warehouses.
- **Downtown.** Banks, rich buyers and lofts.
- **The Industrial Belt.** Cheap warehouses, rail yards and the river channel.
- **La Línea.** The border strip with drone routes.
- **The Hills.** Mansions, and the wild Diablo Thorn grows here.

Freeways connect every district.

**Every house can be rented. You can start a grow anywhere.**
- Walk up to any house, apartment, garage or storage unit and hold E on the door to see the rent. Pay rent every in-game day, either from the bank or automatically.
- Inside, you **place stations freely**: plants, presses, stills and tables, with grid snapping, rotation and moving things around. It works like Schedule I. Your layout saves.
- A bigger property means more space and more power capacity. A garage holds 4 planters. A warehouse holds 60 planters plus a full refinery line.
- **Warehouses** (Industrial Belt and the port) are the late-game expansion: more space, a loading dock, room for trucks, and spots to put **hired players or NPC workers** later.
- **Missed rent** means eviction. Your stations go to an impound lot, and you pay to get them back.
- **Risk:** police raids get more likely as your property draws more power and traffic. Rival players can break in and steal finished cans. This keeps the paranoia of hood games alive.

**The hard part, decided now (proposed):** every server is its own copy of the city, so the same house can't belong to two people in two servers.
- **Your setup belongs to you, not to the address.** Your layout and stock are saved to your account. When you join a server, you claim any free property of the same size (your favourite one, if it's free), and your setup loads into it.
- This is how most big Roblox roleplay games handle housing, and it avoids conflicts entirely.

**How to make a big city as a solo builder:**
- Build a **kit**: 4–6 house shells, 2 apartment blocks, 2 warehouse sizes, plus road pieces. Copy them hundreds of times with different colors and props. Every copy of a shell uses the same interior grid, so building works everywhere.
- Turn on **StreamingEnabled**, so phones only load what's near the player. It's required for a big map.
- Grow the city one district at a time. Version 1 is The Flats alone (about 30 rentable homes, 2 warehouses), and each big update opens a new district. Each new district gives players a reason to come back.

## 3. Weapons: the Black Market

- Legal stores don't sell guns. Every gun comes from a **Black Market dealer**, an NPC who sells **unmarked weapons and ammo** (no serial numbers).
- **Finding him the first time** is up to you: word of mouth, exploring, or a tip from the NPC boss.
- **His contact saves in your phone** after your first purchase. He texts you: "Save this number. I don't stay in one spot."
- **He moves** to a new hidden spot every few in-game days (2 by default): an alley, under a bridge, behind the port.
- **To find him again**, open your phone → Black Market → send the ready-made text **"Where you stay at?"** A couple of seconds later he replies with a made-up address, such as *"1187 Calle Ceniza. Come alone."*, and a **waypoint** appears on your screen, visible through walls, with the distance.
- **The waypoint disappears** when you get within 15 studs of him. It also clears if he moves before you arrive, so you have to text again.
- The contact is saved with your account, so you only have to find him once.
- **Later:** show the waypoint on a city map or minimap as well. Some other players could get the contact as a reward, or a contact could be stolen by robbing someone's phone.
- Higher ranks or crew reputation unlock better stock.
- Ammo is separate and limited, so it is a running cost.
- **Already in the test map:**
  - Unmarked pistol ($250, 12 rounds) and ammo ($30 for 12 rounds)
  - The phone contact, the "Where you stay at?" text, the address reply and the waypoint
  - Moving every 2 in-game days (one in-game day is 10 real minutes, with day and night)

## 4. Progression

Broke → Hustler → Block Boss → Kingpin → War

| Stage | Unlocks |
|---|---|
| Broke | Box runs for the NPC boss, Black Market pistol, renting a garage |
| Hustler | Diablo Thorn seeds, a house grow, phone orders |
| Block Boss | Claim a block, rent a warehouse, hire 1–2 players |
| Kingpin | Crew, port contracts, drones and trucks, better Black Market stock |
| War | Crew-against-crew turf wars during scheduled windows |

## 5. Core rules

- **Carried cash** drops when you die, so anyone can take it. **Banked cash** is safe. The tension of the game comes from this.
- Spawn protection lasts about 3 seconds.
- Wars run only in scheduled windows, so nobody loses everything while offline.
- Light blood only, and no gambling. Any paid random item must show numeric odds.
- **The server decides** money, damage and purchases from day one, and the client only sends requests. This won't stop every cheat, but it stops "give me money" and "god mode" cheats, the main reasons players quit.
- Later: an in-game **Suggestions / Bugs** button, and a regular "you asked, we fixed" changelog.

## 6. Version 1 scope

- The Flats: about 30 rentable homes and 2 warehouses
- Placing grow and refinery stations
- One Redline tier
- A Black Market dealer, two or three guns, and robbing
- NPC box runs and phone deliveries
- One block to claim
- Saving, and the feedback button

Full crews, smuggling, wars and more districts come later.

## 7. Roblox rules (checked Dec 2026, check again before publishing)

- **Drugs:** banned, including made-up drugs that look or act like real ones.
- **Violence:** "Moderate" allows moderate violence and light realistic blood (ages 9+). "Restricted" (verified 18+) allows strong violence and heavy realistic blood. Extreme violence is not allowed. **Target: Moderate.**
- **Organized crime:** a rule covers "association with organized crime". It is unclear how this applies to made-up crews. Use made-up names, no real gang signs or colors, and don't glorify real crime groups.
- **Gambling:** both simulated and real gambling are banned.
- **Publishing:** ages 16+ needs an account in good standing that is at least 2 days old, plus an age check. All ages also needs 2-factor verification, plus either Premium for 2 months or a refundable fee of 1,000 Robux.
- Still to check: how robbing and killing players affects the rating, and the Help Center pages on Content Maturity Labels and Restricted Content (open them in a browser).

Sources:
- https://create.roblox.com/docs/en-us/production/promotion/content-ratings.md
- https://about.roblox.com/community-standards
- Alcohol is listed among the Restricted (18+) descriptors: https://en.help.roblox.com/hc/articles/8862768451604
- Counterfeit cash is already a Roblox game (Counterfeit Tycoon): https://www.destructoid.com/counterfeit-tycoon-codes/

## 8. Leaving Roblox later

The design, the art direction and the fans can move to a new platform. The code is Luau and the maps are Roblox places, so most of the game would have to be rebuilt in another engine, such as Unity, Unreal or Godot. Keep this design document up to date so that rebuild is faster.
