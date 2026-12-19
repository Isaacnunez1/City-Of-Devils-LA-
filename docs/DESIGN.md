# City Of Devils (LA): design notes

Last updated: 2026-12-17. Items marked **(proposed)** are waiting for the owner's approval.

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

**The hard part (proposed):** every server is its own copy of the city, so the same house can't belong to two people in two servers.
- **Your setup belongs to you, not to the address.** Your layout and stock are saved to your account. When you join a server, you claim any free property of the same size (your favourite one, if it's free), and your setup loads into it.
- This is how most big Roblox roleplay games handle housing, and it avoids conflicts entirely.

**How to make a big city as a solo builder:**
- Build a **kit**: 4–6 house shells, 2 apartment blocks, 2 warehouse sizes, plus road pieces. Copy them hundreds of times with different colors and props. Every copy of a shell uses the same interior grid, so building works everywhere.
- Turn on **StreamingEnabled**, so phones only load what's near the player. It's required for a big map.
- Grow the city one district at a time. Version 1 is The Flats alone (about 30 rentable homes, 2 warehouses), and each big update opens a new district. Each new district gives players a reason to come back.

### The full map: owner's vision (2026-12-17)

One big map that mixes Los Angeles, the LA port and the border towns, spread out so nothing feels crowded. Proposed layout (names are drafts):

- **Several claimable hoods**, each like The Flats. Organizations run their operations there, and every hood has its own:
  - bank branch, mom-and-pop shops to extort (food, drinks, corner stores), hood restaurants, a used car lot or car dealer;
  - a few warehouses to rent;
  - **its own Black Market dealer, each with different stock and prices.** A hood with a better dealer is worth fighting over.
- **Each hood has its own culture**, like real LA neighborhoods, shown through food, music, murals, signs and architecture, never crime stereotypes. Crews of every background can claim any hood.
  - **Barrio Ceniza** (Latino): murals, panaderías, taquerías, a swap meet, lowriders, botánicas.
  - **Kingsdale** (African American): soul food, barbershops, churches, basketball courts, a swap meet, block-party streets.
  - **Jade Row** (Asian): stacked mini-mall signs, pho, Korean BBQ, boba, a night market, Vietnamese and Chinese bakeries.
  - **The Flats** (mixed working class): the starting hood.
- **Downtown:** towers, the main banks, the car dealerships.
- **The Industrial Belt:** warehouses, rail yards, the concrete river channel, chop shops, junkyards.
- **Port Diablo:** a container terminal, cranes, docks, piers. Smuggling by sea.
- **The Hills:** mansions, and wild Diablo Thorn.
- **La Línea:** a border town (border-city feel, like Tijuana or Calexico), a border fence and a checkpoint.
- **The desert:** a long, empty drive with dirt back roads, canyons, dry washes, an abandoned gas station, a motel, a ranch, a hidden dirt airstrip. Smuggling by land: the long route in and out of the city is the risk.
- Freeways connect it all. The approved layout is `docs/art/los-diablos-map.png`.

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
- **Knife (approved 2026-12-17):** a cheap melee weapon for close range. Suggested defaults (the owner can change them):
  - The Black Market dealer sells it for about $40, so it's the first weapon a broke player can afford.
  - About 35 damage per hit, a short reach, and roughly one swing per second.
  - It's **quiet**: no gunshot sound, so it doesn't trigger gunshot alerts. Cameras still catch it.
  - It takes one of the 3 weapon slots and is lost on death like everything else (lootable).
  - Using it on a player counts as a crime and ends new-player protection.
  - Moderate rating: no blood or gore, just a hit effect.
- **Weapons (built 2026-12-17, numbers waiting for the owner's approval).** Everybody has 100 health. Names are made up and nothing carries a brand, logo or marking. He sells them on three shelves: something cheap (Knife, Lil' Deuce, Block 9), something that hits hard (Six-Shot, Pump 12, Sevens) and something heavy (Buzzer, Chopper, K-47).

  | Weapon | Price | Damage (body / head / limb) | Rounds | Seconds between shots | Ammo | Pounds |
  |---|---|---|---|---|---|---|
  | Knife | $40 | 35 | none | 0.95 | none | 0.5 |
  | Lil' Deuce (tiny pocket pistol) | $120 | 21 / 60 / 13 | 7 | 0.15 | $15 for 14 | 1 |
  | Block 9 (the old Unmarked Pistol) | $250 | 34 / 100 / 19 | 12 | 0.13 | $30 for 12 | 2 |
  | Six-Shot (revolver) | $480 | 56 / 130 / 32 | 6 | 0.36 | $45 for 12 | 3 |
  | Pump 12 (shotgun) | $900 | 8 pellets: 13 / 22 / 8 each | 5 | 0.78 | $50 for 10 | 8 |
  | Buzzer (SMG) | $1,600 | 19 / 42 / 11 | 30 | 0.078 | $70 for 30 | 6 |
  | Sevens (high-end pistol) | $2,200 | 37 / 112 / 21 | 20 | 0.12 | $60 for 20 | 2.5 |
  | Chopper (short, no stock) | $4,200 | 36 / 100 / 23, drops fast past 60 studs | 30 | 0.10 | $85 for 30 | 7 |
  | K-47 (top rifle) | $8,500 | 43 / 130 / 27 | 30 | 0.108 | $110 for 30 | 10 |

  The Patrol Rifle stays with the raid team and can't be bought. The numbers are in `Shared.Items`.
- **Already in the test map:**
  - The phone contact, the "Where you stay at?" text, the address reply and the waypoint
  - Moving every 2 in-game days (one in-game day is 10 real minutes, with day and night)

## 4. Production stations (approved)

Like TB3: you buy machines and place them yourself.
- Machines come as **crates** from a shady supplier NPC.
- **Placing:** a see-through preview, green where it fits and red where it doesn't. R rotates, click places, and you can pick machines up again.
- **Where:**
  - **Owned or rented property:** placements are saved.
  - **Anywhere else on the map:** allowed, but it only lasts that session, and cops and rivals can find it.
- **One step per machine:** pods → press → still → mixing drum → canning bench. You carry things between machines yourself at first, and hired NPC workers do it later.
- **Version 1** had only 3 machines: planter, press and canning bench.
- **Now (Round 22), from the approved sheets:**
  - Growing: Pot (1 plant), Raised bed (3), Hydro rack (4, faster, waters itself)
  - Press, then a refinery: Boiler Still (tier 1), Column Refinery (tier 2), Cracker (tier 3, warehouse only)
  - Mixing drum with additive, booster or stabilizer, then the canning bench
  - Refining and mixing can be skipped, at lower octane
- **Nothing is produced while you're offline.** Things only happen while you're online.

## 5. Selling on the block: shoes on the wire (approved)

- On your block, buy a pair of shoes, tie the laces and hang them on the power line to **open shop**. You get a notification that buyers are coming.
- **Smart NPC buyers** walk up one or two at a time, wait their turn, flee shootouts and avoid the block for a while after a raid. **Better shoes** bring more or richer buyers.
- **The shoes cut both ways:** rivals and cops can see them. Rivals can cut them down, or hang their own over yours to take the block.
- **Lookouts** (NPC or player) warn you about cops. Tiers: one who shouts → a phone alert with a direction → one who spots unmarked cop cars.

## 6. Organizations (approved)

**Ranks:** Kingpin → Underboss → Captain (runs a district) → Crew Chief (runs one operation) → Soldier (dealer, enforcer, hitman, smuggler, collector) → Lookout → Associate (works with the organization, not a member). Laundering and all money matters belong to the Kingpin and Underboss.

**Staff:**
- **Real players** are free to recruit and can do any job. **Smart NPCs** cost wages, are predictable, and fill every role, so the game works with small servers.
- You start as a one-man army and delegate as you grow ("the CEO doesn't clean the toilets").
- NPCs run on normal game AI (pathfinding, behavior states). Real AI (a language model) is used only for special conversations, like negotiating or a report from your capo, because it costs money.

**Across servers:**
- The organization exists in every server. The Kingpin can be in one server and a soldier in another, and money still flows up.
- **The cut:** every job sends a cut up the chain, with each level taking a slice. The Kingpin sets the cut within a capped range (for example 10–30%).
- Members can ask the boss for money, or ask higher-ups for help growing their income.
- **Protection is real:** members can call NPC or player backup, and robbing a big organization's member brings revenge.
- Rules for leaving and betrayal, including flipping to a rival with secrets or stock (details later).

**Promotions:** based on how much money you make for the organization (hits, smuggling, selling Redline, the chop shop and other rackets). Hitting the target makes you eligible, and the Kingpin approves by hand through a phone notification with **Approve** and **Deny** buttons.

**Chain of command in each server:**
- The highest-ranking member online in a server runs the organization's operations there. If the Kingpin disconnects, the next highest rank takes over. Even a Soldier can get things started, and a higher rank automatically takes over when they join.
- **The Vault** is the main bank. Only the Kingpin and Underboss can use it, and every server's cut goes into it.
- **The Street Fund** is each server's operating money. It's spendable only on organization costs (wages, supplies, machines, ammo, bail, bribes) and can never be withdrawn as personal cash.
- The Kingpin sets a **standing budget** that moves from the Vault automatically when an acting boss takes charge, and can adjust any server's fund by hand while there. Leftovers return to the Vault when the server shuts down.
- **Earnings split automatically:** the worker's share, the acting boss's share, the cut to the Vault, and part refilling the Street Fund.
- **Oversight:** a spending log, a trust list (block or trust members), and a live alert to the Kingpin when someone becomes acting boss.
- **Kingpin and Underboss only:** the Vault, changing the cut, promotions, peace and alliances, organization-wide war, and selling organization property. Acting bosses can do everything else.

**Management** happens on both the phone and a laptop: members and ranks, NPC payroll, the Vault, the territory map, war, and promotion approvals.

## 7. Jobs by rank (approved)

Higher ranks unlock more kinds of illegal jobs.

**Associates:**
- Buy Redline wholesale from an organization (organizations compete on price and octane) and sell it themselves through the underground phone app.
- Pay a cut when selling on an organization's turf. Paying is optional, but lookouts may spot it and the organization can send a soldier.
- Take one-off **gigs** organizations post on the phone app (drive a car to the port, hold a package, watch a corner).
- Sell **information** to organizations (rival shoe spots, grow houses).
- **Trial period:** money made with an organization is tracked, and hitting a target triggers a recruitment offer the Kingpin approves.

**Soldiers:**
- Hit jobs, dealing at the shoes, and deliveries.
- **Smuggling:** Redline materials must be smuggled into the city, and Redline can be smuggled out at wholesale price. Whoever controls the routes (Port Diablo, La Línea) holds power.
  - **Drone runs over the border (owner's idea, 2026-12-17):** The Flats sits right against the border fence, so a rented house there is a launch spot. From inside, fly a drone loaded with street cans over the fence to a drop point on the other side. Suggested details: small loads only (a few cans), a battery limit, border patrol spotlights and sensors that can spot it, wind, and the drone can be shot down or crash, dropping its load for anyone to grab. Quick money, small amounts.
  - **The desert route (owner's idea, 2026-12-17):** 55-gallon drums are too big for drones and too heavy to carry, so bulk runs go by truck on the long desert drive. Suggested details: a truck or van with a few drums in the back, the checkpoint at La Línea to avoid, dirt back roads that take longer but are safer, border and highway patrols, dust clouds that show where you are from far away, rival crews ambushing the route, breakdowns and fuel stops at the abandoned gas station or motel, and the hidden airstrip for plane runs later. Big money, big risk. The longer and lonelier the route, the bigger the payout.
- **Car theft:** stolen cars are tracked for a short time, so you race to the organization's chop spot. Chop spots in your own territory are safer.
- **Gun running:** buy guns in bulk outside the city and sell retail to NPCs or players. Player gun runners can undercut the Black Market dealer, but only in bulk and at their own risk.

**Other rackets:** protection money from shops, a street tax on non-members selling in your territory, cargo theft at the port, loans, and laundering through front businesses.
- **Dirty and clean money:** crime pays in dirty cash, which only buys illegal things. Laundering it through a front business turns it into clean money for houses, cars and warehouses.
- **Not included:** gambling (banned by Roblox). "Carding" (credit card fraud) is on hold until Roblox's rules on real-world fraud are checked.

## 8. Territory, shops and the street (approved)

**Live territory:**
- A hood can only be claimed while players are online. Hang your shoes at the corner and hold the area for 3–5 minutes with no enemy members inside. The bar pauses when enemies enter.
- Members in that server and your lookouts get a phone alert when someone starts claiming your hood.
- A hood stays yours while any member is in that server, plus a grace period of about 5 minutes after the last one leaves. Then it's open to anyone.
- **Home turf advantage:** shop loyalty, fear and respect, and reputation are saved per organization, so you reclaim your usual hoods faster and rivals find them harder to hold.

**Shop extortion:**
- Shops everywhere, mom-and-pop and chains, all with **made-up names** (no real brands).
- **Mom-and-pop shops** pay little and scare easily. **Chains** pay more but have guards and call the cops faster.
- They pay weekly. A collector picks up the envelope, and rivals can rob the collector.
- Protection must be real: if you don't respond when a shop you protect gets hit, the owner stops paying. Rivals can flip shops. A map shows each district colored by who controls it.
- **Every owner has a personality.** Some give in after one broken window. Others stay tough after you beat their guard, break the window and wreck the shop. Then you beat the owner, and as a last resort you can kill them.
- A dead owner is replaced after 3–7 days by someone new, with a new name and a **random personality**. Killing is a hassle that costs you income, so players learn to protect cooperative owners.
- **Owners remember:** one you've protected fairly gets loyal and may tip you off when rivals come asking. A stubborn owner can go to a rival organization for protection.

**Fear and respect:**
- Every district tracks hidden **Fear** and **Respect**.
- **Fear** rises fast through brutality and gets obedience now. Fear without respect becomes **resentment**: people feel like hostages, snitch to cops, point rivals to you, switch shops to rivals, and won't hide you.
- **Respect** rises slowly through fair protection. Locals act as free lookouts, owners refuse rivals, and shops are harder to flip.

**Asking around:**
- Rival members can enter your hood and ask locals about "the people in charge". What they learn depends on fear, respect and resentment, in tiers: who runs the block, shoe spots, which shops pay, collector timing, grow house locations, the captain.
- Rivals can pay locals or threaten them. Threats raise fear and resentment.
- Loyal locals tip you off with a description of the people asking. **With lookouts posted there, the tip-off reaches the Kingpin and the chain immediately and reliably.**

**Personal street reputation:** notorious players become targets for ruthless players in other organizations trying to prove themselves.

## 9. War (approved)

- Wars are declared by hand, mostly over routes and hoods. Members get notified when their organization and another one are killing each other, which can heat up into a war.
- **An acting boss can declare war if attacked**, but that war only applies in their server.
- **Only the Kingpin or Underboss** can declare war across the whole organization.
- **KOS (kill on sight):** the Kingpin can order every active member in every server to war against a named organization.
  - Every member gets an instant alert, and the target's members are visibly marked.
  - The target organization is warned.
  - Starting a KOS costs something (a cooldown or a price from the Vault), so it stays rare.
  - Only the Kingpin can end it, by calling it off or through a peace deal.
- **Peace deals** can split routes and territory. **Alliances** are a must.

## 10. Police, jail and raids (approved)

- Smart **NPC cops** plus **player cops**.
- **Wanted levels:** if a camera catches your crime, you go on the wanted list, and cops hunt you for an arrest reward.
- **Corrupt cops:** when an NPC cop catches you, you can try to bribe them. Each cop has a personality.
- **Jail:** 15 minutes to 2 hours, depending on the crime. **The prison yard** is gameplay: make connections and run things from inside.
- **Raids:**
  - Each production property has a **suspicion meter**. It rises from smoke, noise, traffic, shootings nearby, power use, rats and bodies left nearby, and falls slowly when things are quiet. Vents and filters, soundproofing, a front business and spreading production all lower it.
  - **Warning signs** come first: an unmarked car down the street, lookout warnings, a corrupt cop's tip-off.
  - **The raid:** NPC SWAT breaches and clears the building, and player cops can join for a reward. You can run, fight (top wanted level), hide stock, or bribe a corrupt captain.
  - Raids only happen while an organization member is online in that server.
  - **Losses:** machines, Redline and cash inside are seized, except what's in a **hidden stash** (a buyable upgrade). Anyone inside goes to jail. The property is sealed for a few in-game days.
  - **Afterwards:** the property gets a cooldown. Cops must gather evidence again and get a new warrant before the next raid.
  - Player cops gather evidence (photos, asking around, car searches) to request warrants.
  - Arrested NPC workers don't snitch (not for now).

## 11. Death, looting and new players (approved)

- **When you die, you lose everything on you:** weapons, ammo, cash and Redline. Players have to bank, launder, and keep stash houses.
- **Your body stays** for a couple of minutes. Anyone can hold E for a few seconds to open your inventory, then take items one by one or "Take all", up to a carry limit. Your crew gets a phone alert with the location. Player cops can search bodies and confiscate Redline and guns for a reward.
- **Respawn** at a random spot anywhere on the map. **No revenge rule:** you can go straight back.
- **Leaving mid-fight** kills you on the spot, and you leave your body and items behind.
- **New players are protected** until their first crime. Then a warning appears: *"You've chosen this life. Now deal with the consequences."*

## 12. Security and anti-cheat (approved)

1. **Server authority:** the server owns money, inventory, damage, health, purchases, ranks, territory and the Vault. Every request from a player's device is checked for ownership, ammo, distance, fire rate, line of sight and rate limits.
2. **Detection:**
   - Server-side movement checks (speed, teleport, fly, noclip) snap players back first and build a suspicion score.
   - Combat checks: shooting through walls, impossible accuracy or kill speed.
   - Trap remotes that no legitimate player ever fires.
   - Flags for impossible earnings.
3. **Anti-dupe:** session locking on saved data, transfers that complete fully or not at all, a ledger of every money movement, and versioned data for rollbacks.
4. **Admin tools:** an admin panel (kick, ban, freeze, spectate, ledger lookup, rollback), Roblox's ban API including alt accounts, a report button that attaches evidence, a kill log, and Discord alerts.
5. **Hygiene:** no free models with scripts, no sketchy plugins, and a security review of every update.

**Bans:**
- **Instant auto-ban** only for proof lag can't cause: trap remotes, impossible values, money from nowhere.
- **Lag-like signs** only kick and watch. Only a high suspicion score over time leads to a ban.
- **First ban:** 1 week. Returning accounts stay flagged, and any new alarm means a permanent ban.
- **Moderators:** friends and moderators with limited powers, and hired staff later.

## 12b. The screen, the phone and the first job (owner's decisions, 2026-12-17)

These replace `docs/art/main-hud.png` and `main-hud-full.png` wherever they disagree. The owner's verdict on the tracker card, minimap, money boxes and the box-job tutorial: "it makes it look like an AI mobile game."

**Removed:** the minimap; the top-left card with "Los Diablos", the street, the time and the current job; the cash and bank boxes at the top right; the box-job tutorial and its arrows; the bar-style "Phone" button at the bottom.

**What stays on screen:**
- **Survival bars:** health with more detail than a flat red strip (for example damage ticks, bleeding or injury states, a flash when hit), plus **stamina**, **thirst** and **hunger**. Thirst and hunger go down over time. Food and drinks (no alcohol) come from the mom-and-pop shops, restaurants and taco trucks, which gives players a reason to use them. Running low hurts stamina and then health. Keep them small, gritty and readable, not glossy.
- The item bar, and the phone (below).

**Money:**
- **Cash in hand** is only seen in your inventory.
- **Bank balance** is only seen in the phone's **Bank** app (account and balance).

**The phone:**
- A real phone, drawn as a phone (like `docs/art/phone-ui.png`), in the **bottom-right** corner.
- **Closed:** it sits tucked away, with only the top part of the phone peeking up from the bottom edge of the screen (the time and notification icons are visible).
- **Open** (click it, or press P): the whole phone slides up in the bottom-right corner.
- A **Maps** app you can open any time the phone is out: the city map, where you are, and any marks you've earned (an accepted delivery, the dealer's address).

**The first job: deliveries (replaces the box run):**
- A new player meets an NPC on the street who has product he needs to move. He hands it over, and his number saves in your phone.
- Delivery requests from people and contacts then come in through the phone. **Accept** one and the drop-off is automatically marked in the Maps app. Walk or drive there and hand it over to get paid.
- No arrows on the ground and no tutorial: the phone and the people in the world are the guidance.
- **Deliveries stay inside The Flats** (owner, 2026-12-18). It's the beginner job, done on foot by players without cars, so drop-offs never go to La Línea, Frontera West or other districts, even as the map grows. Longer or out-of-town runs belong to later, higher-paying jobs.
- What's delivered must stay within the rules in section 14 (packages, parcels or Redline cans; never anything drug-like).

**Beto's trust (owner, 2026-12-18):** the more deliveries you finish for Beto, the more he trusts you, and he moves you up to bigger jobs. The owner approved all of this, including the choices below (numbers can be tuned):
- **New face (start):** on foot, 3 boxes at a time, drop-offs only in The Flats.
- **Regular (about 15 deliveries):** 5 boxes at a time, a little more pay, and he texts you first when he has work.
- **Trusted (about 40 deliveries):** he **lends you his old van** for van runs: a load of 8 to 12 boxes and several drop-offs in other districts (La Línea, Frontera West, the port, and new districts as they're built). Much better pay. The van stays his: bring it back to his spot when the run is done. Once you own a car you can use your own car for these runs too.
- Trust goes down when you lose boxes (death, robbed), let orders time out, or wreck or abandon the van. Wreck it and the repair comes out of your pay; abandon it and he won't lend it again for a while. Fall far enough and you're back to walking.
- The boxes are hot goods ("fell off a truck"), so cops who search the van can find them, the same as any trunk search.
- Later, a top level can lead into bigger rank jobs (box trucks, warehouse and port runs).

**Owner's first real playtest (2026-12-18): fixes and changes.**
1. **ATMs blocking shop doors (Flats):** some ATMs outside shops stand in the doorway so you can't walk in. Move every ATM beside the door, against the wall, never in front of an entrance. Check every shop in every district.
2. **Cars and people:** NPC drivers should see people in the road: slow down, brake, honk, and drive around them, the way real drivers do. Getting hit should be rare and feel real: you get knocked down hard (thrown, then lying on the ground for a few seconds), you're hurt (a limp for a while), and then you get up and keep going unless it killed you.
3. **A guide (this updates the "no tutorial" rule):** without any introduction it's too hard to understand the game. Still no stock pop-ups, glowing arrows or tracker card. Instead:
   - On your first day, a contact (a cousin or old friend from the block) texts you a few short messages: where you are, how to make your first money (Beto), how the phone works, food and water, the cops.
   - A **Guide app** on the phone you can open any time: short, plain pages on making money, renting a place, Redline from plant to can, selling, crews and blocks, cops and jail, dirty and clean cash. New pages unlock (with a text) as you reach new things.
   - Small hints when you're close to something you haven't used yet (the ATM, the landlord's sign, the first shop).
4. **Car fires are a crime you see happen:** no more cars that start burning by themselves with people lining up. An NPC (or a player) walks up, pours fuel, lights it and runs. People nearby see it, react and call it in; the cops come looking for whoever did it. Players can do it too, and it's a crime with heat (arson). Then the crowd gathers to watch.
5. **Finding your way, in the world:** the city is big and confusing. Landmarks you can see from far away: tall lit pole signs over important places (the bank, the chop shop, Ray's, the ER, the car lot, the warehouses, the port, Beto's corner), green street signs at corners pointing to districts, and freeway signs at the ramps. When you pin a place in the Maps app, a faint marker shows in the sky over it, only for you, until you get there or remove the pin.
6. **A real Maps app:** not just blocks with names and grey buildings. It shows the actual buildings, and every place you can use is marked with a small icon and its name: shops, restaurants, the bank and ATMs, Ray's, the chop shop, the landlord, the car lot, job spots, the ER, the police station, the port, warehouses, your homes. Tap an icon to see what it is and pin it. Secret places (the dealer, stash houses, Fausto's alley) only show once you know about them.
   - **Owner, later the same day: it's hard to tell where you are, it's all flat blocks and streets with no depth.** So the map becomes a real picture of the city seen from above, like a satellite map: roofs, trees, pools, parking lots, cars, the freeways and the river, made from the actual city (shot from straight above in pieces and stitched, redone whenever the city is rebuilt), not drawn boxes. On top of it: street names, district names, the icons above, and **you as an arrow that points the way you're facing**. The map starts centered on you and follows you; drag to look around, pinch or scroll to zoom from the whole city down to one block, a button to snap back to you, north always up with a small compass. Light and colours stay gritty and muted, like the rest of the phone.
7. **Aiming in first or third person (your choice):** when you aim, you can shoot in first person (real sights, no crosshair, as now) or in third person over the shoulder. Scroll the mouse wheel to move between them: scroll in all the way for first person, scroll out for third person and pull the camera back further (on phones, pinch). Third person has no sights to look through, so it shows a small, dim, plain aiming dot only while you aim, and it's a little less accurate than using the sights (the dot never shows when you're not aiming). A setting can remember which view you like.
8. **The Black Market dealer gets a name (alias):** "Black Market" with a red mask logo isn't specific enough. The Flats dealer is **Lefty** (real name Ramón Arriaga, which only comes up if you ask). His phone contact is saved as "Lefty", with a photo of his own face (cut from his model) instead of a logo, and his first text introduces him ("It's Lefty. Somebody said you need something."). Prompts and dialog say "Lefty", not "Black Market". "Black Market" stays only as what people on the street call it. Every hood's dealer (section 2) gets his own alias, face and way of talking, so players learn who sells what: suggested Lefty (The Flats), El Santo (Barrio Ceniza), Preacher (Kingsdale), Mr. Lau (Jade Row), Gauge (the Industrial Belt and the port), Mr. Price (Downtown). Names can change.
9. **Reloading looks wrong:** the reload motion is a little off, and while running the magazine floats away from the hands. The magazine must stay in the hand the whole time (out of the gun, to the pocket or the ground, the new one from the belt into the gun), whatever the body is doing: running, crouching, jumping, turning, in first and third person and as seen by other players. Running while reloading works, but the hands follow the running motion together with the gun and magazine. Check every gun, the full and the empty reload, and the shotgun loading shells one at a time.
10. **Fists:** you can always fight with your hands.
   - **Fists start in slot 1** on the item bar, and you can move them or take them off it into your pockets to free the number (owner, 2026-12-19). They're not an item: you can't drop, sell or lose them, and they don't count toward the 3 weapons. Weapons move to slots 2 to 4, and the things you eat, drink or use to 5 and 6. Press 1 (or tap it) to put your fists up; press again to drop them.
   - **Fighting:** click to punch (left and right jabs in turn), hold for a heavier swing, right click to block (takes most of the hit, drains stamina). Punching uses stamina, so you can't just spam it. Hits land where you aim, with our own punch, block, flinch and stagger moves (no stock animations), real hit sounds, and the other person's head snaps back.
   - **What a fight does:** fists hurt, but they don't kill. Take enough hits and you're knocked out: on the ground for about 10 seconds, then you get up hurt. While someone is knocked out they can be robbed (hands-up rules). Only weapons can finish somebody.
   - **It's a crime:** starting a fight is assault, with a little heat if a cop or camera sees it; defending yourself isn't. New-player protection still applies.
   - **People fight back:** NPCs who get hit fight, run or call it in, depending on who they are, and the street fights in "happenings" use the same fist moves.
11. **Pulled over with a 4-star wanted level, the owner couldn't pull a gun:** the item bar hides in cars ("no guns from behind the wheel"), so the number keys did nothing, the "hands up" choice came up instead, and the mouse was set free so you couldn't aim. Fix (all approved by the owner, including drive-bys with one-handed guns from the driver's seat):
   - **Guns work in cars.** Passengers can shoot out of the windows with any gun. The driver can only use one-handed guns (pistols, the revolver, small SMGs) out of the side window, and steers badly while doing it. The item bar shows in cars, with what can't be used there greyed out. Shooting from a car is a crime like any shooting.
   - **Getting out fast:** pressing the key to get out while cops are on you is quick (no slow door animation), and you can have your gun out as you step out.
   - **Hands up is only ever on purpose:** it only goes up when you press H (or tap its button). Nothing else (number keys, the cop's order, getting out of the car) raises your hands for you, and the cop's order never takes control away from you: you choose to give up, run or fight.
   - **The mouse is never left free by mistake:** when the hands-up card or any prompt closes, aiming and the camera come straight back. Test the whole scene: driving wanted, cops box you in, try to shoot, try to give up, try to run, on PC, phone and controller.
12. **The Flats are finished as a layout (owner, 2026-12-18):** "exactly how I envisioned." Don't rebuild, re-lay, pack tighter or move anything in The Flats. Only the fixes above (like moving ATMs off doorways) and new small things players use (signs, icons, the guide) may go in, without changing the streets, buildings or homes.
13. **Test tools for the owner (admins only):** the owner got jailed while playtesting and had no way out to keep testing. Add to the admin panel, for admins only (the owner and `Config.Admins`), working in Studio and in the published game: **Release from jail** (any player), **Clear wanted level**, **Heal / get up**, **Give test cash** (also in the live game, logged in the ledger as admin money), and **Go to a place** (a list: Beto, the ER, the dealer, each district). Every use is logged. Never offered to normal players.
14. **County Jail, a whole world inside (owner, 2026-12-18):** the staff are **correctional officers, not police**, and the jail has so much to do that some players won't want to leave. As many things to do inside as outside.
   - **Staff:** correctional officers (COs) in their own uniform (khaki or dark green, "County Corrections" patch, keys, radio, baton and pepper spray, no guns inside), a sergeant, a booking officer, a nurse, a commissary clerk, and a tower officer with a rifle over the yard. They run count, walk the tiers, search cells, break up fights and take people to the hole. Rename the deputies (Officer Hale, Officer Ruiz, Officer Stark) and give them CO lines.
   - **The building:** booking (photo, prints, property bag, the uniform), housing units (two tiers of cells around a dayroom with tables, a TV showing the city news, phones and showers), the chow hall, the yard (basketball court, pull-up bars, weight pile, handball wall, bleachers), commissary window, laundry, kitchen, library, infirmary, visiting room, chapel/classroom, the hole (solitary), the tower and the gate. Realistic, worn, institutional: painted cinder block, steel, fluorescent light, a few murals.
   - **A daily schedule on the game clock:** count, chow, yard, jobs, free time in the dayroom, lockdown at night. COs call it out; missing count is trouble.
   - **Money inside:** your "books" (a jail account). Friends and your crew put money on it from the phone (Bank app); jail jobs pay a little into it. Between inmates, the money is **soups (instant noodles) and stamps**, traded hand to hand.
   - **Commissary:** noodles, chips, coffee, snacks, soap, better shoes, a radio and headphones, writing paper and stamps. Food and drink count for hunger and thirst.
   - **Jobs:** laundry (exists), kitchen, mopping the tiers, the library cart, barber. Jobs pay to your books and take time off; steady workers become **trustees**, who can go more places.
   - **Things to do:** pickup basketball (a real game with a score, against players and NPCs), the weight pile and pull-ups (working out over time makes your character a bit more built, which carries outside and makes your fists hit harder), handball, dominoes and chess just for bragging rights (never for stakes, section 14), reading in the library (pages that teach you things, like a better chance with a lockpick), watching the news, writing letters.
   - **People and respect:** inmates with names, routines and stories (living like the city's residents), tables in the chow hall that belong to groups (made-up, no real gangs), respect inside that carries out to your street reputation, fights in the yard with fists, recruiting for your crew. Doing favors for the right person inside gets you a number you can use when you're out: a new contact, a better price, a new job.
   - **Hustles:** a smuggled phone (exists), the soup economy, tattoos (players with a tattoo kit can give tattoos, which stay on outside), haircuts, a homemade blade (a crime; found in a search, it adds time), stash spots in your cell, cell searches (shakedowns).
   - **Visits and calls:** players outside can book a visit from the phone and come to the visiting room; calls from the dayroom phones to your crew.
   - **Getting out:** your time, bail, your crew paying, laundry time (exists), the drain (exists), and bigger escape plans with help from outside (the laundry truck, a transfer from the infirmary). When your time is done you get your property bag back and walk out the gate to the bus stop.
   - The numbers (sentence lengths, pay, prices) stay in `Shared.County`, as now.
15. **Beto's clients, real people (owner, 2026-12-18):** the texts are too samey ("told my cousin you'd come through"), and whoever comes to the door is a random face with a stock thank-you. Make every client a person:
   - **A cast of clients who live in The Flats,** ideally the same residents who walk around the neighborhood (`Server.Lives`), so you see them on the street later and they know you. Each has a name, a face and clothes that stay the same, a home, a voice, and their own way of texting (spelling, emojis or none, short or long, Spanish or English).
   - **Personalities, for example:** the impatient one who texts "??" after two minutes; the paranoid one who wants it left by the side gate and only opens a crack; the grandma who gives you a plate or a cold drink with the money (fills hunger or thirst); the big tipper; the cheapskate who tries to pay less (you can push back); the gamer who never comes out and sends his little brother; the mechanic who has you bring it into his garage; the woman who checks the box before she pays; the guy who isn't home and tells you to wait or come back; the night-shift nurse who only answers in the evening.
   - **Different hand-offs:** front door, porch, through a window, side gate, back alley, garage, a car out front, a neighbor taking it in. Dogs bark, music plays inside, kids answer the door.
   - **They remember you:** the first order comes through Beto ("Beto gave me your number"); after that the client is saved in your phone under their own name and texts you directly. Fast, careful deliveries make them like you (better tips, more orders, sometimes a tip-off or a favor); late or lost boxes make them stop ordering or complain to Beto (less trust).
   - **Small surprises, now and then:** a client tries to stiff you, a cop car is parked on their street so they tell you to circle the block, the wrong person opens the door, a client asks for a second box tomorrow.
   - Keep it inside The Flats for beginners, and keep the boxes as stereos, sneakers and car parts (section 14).
16. **"You've chosen this life" is too much (owner, 2026-12-18):** the full-screen message on your first crime covers the screen and almost pauses the game. Keep the meaning (from your first crime on, other players can fight and rob you), but make it subtle:
   - **No full-screen message and no pause.** The game never stops or blocks you for it.
   - While you're still protected, the health bar has a small, quiet mark (a thin outline or small badge on its end) that shows you're protected. On your first crime it **cracks and fades away** with a short sound, in the moment, while you keep playing.
   - **A phone notification** slides in like any other ("You're in it now. People can come for you."), and soon after a text from Beto, or your first-day contact, says it in their own words ("Heard what you did. You're out here for real now. Watch your back.").
   - The Guide app gets a page about it (what protection was, what changed).
17. **Carjacking someone who's inside, shown and fair (owner, 2026-12-18):** today it's a held prompt and the person pops out. Make it a scene you see, and make a gun matter:
   - **The scene:** you yank the door open; the driver either gets out with their hands up and backs away, or you reach in, grab them by the shirt and drag them out onto the street (they stumble or fall), and you climb in. Seen the same way by everyone nearby, using our own moves (no stock animations).
   - **No gun out:** they don't have to give it up. Most hit the gas and drive off (you can get knocked down by the door or dragged a bit if you hang on), lock the doors, or get out and fight you with their fists (DESIGN item 10). Only scared or weak people give it up.
   - **Gun out (pointed at them):** much more likely they comply: hands up, they get out and back away, sometimes begging or cursing. A few still floor it or fight, especially tough types or people who are armed themselves, and some call the cops once you're gone.
   - **When the driver is a player:** the robber with a gun gets a few seconds of "get out of the car"; the driver chooses: get out with hands up (the normal hands-up rules), or floor it and risk getting shot. Without a gun, it's a struggle: the robber tries to pull while the driver can hit the gas or punch. New players stay protected.
   - It stays a crime (carjacking), witnesses react, and the car may have an alarm or tracker as now.

## 13. Also planned (approved)

- **Suggestions/Bugs tool** in the game, with player priority, constant fixes and updates.
- **Cars:** owning, a garage, customization, insurance, and the Redline boost.
- **Character identity:** clothes, tattoos, and made-up organization colors and logos.
- **City events:** police crackdowns, shipments at the port, blackouts.
- **Proximity voice chat** (Roblox requires age verification for it).
- **Monetization:** undecided. Prefer passes that make the game easier and more worth it over looks-only items, without selling raw power.

## 13b. Owner's additions (approved 2026-12-18)

Build in this order, after the map and Beto's trust. Numbers are suggestions to tune.

**1. Street races and takeovers.** Redline is race fuel, so racing is where the demand comes from.
- Night meetups (under the freeways, the port lots, the industrial streets): players and NPC racers, smoke, a crowd, cars doing donuts. A racer texts you the time and place.
- Sprint races on city streets and freeways. A car running Redline is clearly faster, so racers want to buy it (and NPC racers are buyers for cans).
- Cops break meetups up: racing and takeovers are crimes with heat; everyone scatters.
- Prizes come from the organizer (cash, street reputation, parts), never from bets or putting your car up. **No wagering of any kind** (section 14: gambling is banned).

**2. Dirty cash and clean cash.**
- Money from crime (Redline, theft, robbery, protection) is dirty cash. Money from jobs (deliveries count as dirty, legit jobs as clean) is clean.
- Spending or depositing large amounts of dirty cash draws attention: the bank flags it, police heat and suspicion go up.
- **Front businesses** make dirty cash clean, a little at a time with a cut: a laundromat, a car wash, a taco truck. Players can buy them; crews can fight over them.
- **The broker (owner, 2026-12-17):** a specialist NPC turns a weekly amount of dirty cash into crypto, keeping 20%. The coins sit in a Crypto Wallet app on your phone; each coin's price moves, and selling sends what it's worth at that moment to your bank. Made-up coins only (no real coin names), and prices follow what happens in the city so it plays like a market, not a bet (section 14: no gambling; check Roblox's rules on crypto before publishing).
- The Bank app shows the clean balance; dirty cash stays cash in hand or in a stash.

**3. Decorating your home.** Furniture, posters, a couch, a TV, lights, rugs, crew colors on the walls, bought from shops and placed like machines. It stays with the home and makes break-ins and raids hurt more. Placed pieces count toward a limit so phones stay fast.

**4. Legit side jobs.** Lower risk, clean pay, and a cover story when cops ask what you do: tow truck driver, mechanic at Ray's, port dockworker, cook on a taco truck.

**5. Camera app and car radio.**
- A Camera app on the phone with a photo mode (hide the screen, tilt, filters that fit the gritty look). Players share screenshots, which advertises the game.
- Car radio stations with original music and a made-up DJ who talks about what happens in the city (raids, wars, races). Music must be original or properly licensed.

**6. Crew identity in the world.** A crew that holds a block long enough leaves its mark: its tag on walls, its colors on a corner mural, its shoes on the wire. Taking a block means painting over the old crew's tag. Tags are made-up designs picked from a set (no free drawing, no real gang signs or colors; section 14).

**7. Crew heists.** Bigger jobs for several players together: an armored truck on its route, a container at the port, a warehouse safe. Planning by phone, roles (driver, lookout, muscle), alarms and police response.

**8. Getting hurt instead of just dying.** At zero health you go down first. Teammates can drag you to cover or help you up; you can crawl. If you get to the hospital (walked, driven or by ambulance), the ER bill comes out of your bank. If you're finished off or bleed out, it's the normal harsh death (section 11). Light blood only (Moderate rating).

**Also, from the owner's conversation:** before adding many more systems, the owner plus 2 to 5 friends play a real session to find what's fun, confusing or broken.

## 14. Roblox rules (checked Dec 2026, check again before publishing)

- **Drugs:** banned, including made-up drugs that look or act like real ones.
- **Violence:** "Moderate" allows moderate violence and light realistic blood (ages 9+). "Restricted" (verified 18+) allows strong violence and heavy realistic blood. Extreme violence is not allowed. **Target: Moderate.**
- **Organized crime:** a rule covers "association with organized crime". It is unclear how this applies to made-up crews. Use made-up names, no real gang signs or colors, and don't glorify real crime groups.
- **Gambling:** both simulated and real gambling are banned.
- **Publishing:** ages 16+ needs an account in good standing that is at least 2 days old, plus an age check. All ages also needs 2-factor verification, plus either Premium for 2 months or a refundable fee of 1,000 Robux.
- **Fallback if needed:** killed shop owners are shown as knocked out and "leaving town" instead.
- Still to check: how robbing, killing players, extortion and killing shop owners affect the rating, and the Help Center pages on Content Maturity Labels and Restricted Content (open them in a browser).

Sources:
- https://create.roblox.com/docs/en-us/production/promotion/content-ratings.md
- https://about.roblox.com/community-standards
- Alcohol is listed among the Restricted (18+) descriptors: https://en.help.roblox.com/hc/articles/8862768451604
- Counterfeit cash is already a Roblox game (Counterfeit Tycoon): https://www.destructoid.com/counterfeit-tycoon-codes/

## 15. Leaving Roblox later

The design, the art direction and the fans can move to a new platform. The code is Luau and the maps are Roblox places, so most of the game would have to be rebuilt in another engine, such as Unity, Unreal or Godot. Keep this design document up to date so that rebuild is faster.
