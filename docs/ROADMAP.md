# City Of Devils (LA): roadmap

Last updated: 2026-12-17. The full design is in [DESIGN.md](DESIGN.md).

What was built and what to test, round by round: [PROGRESS.md](PROGRESS.md).

**Before Phase 6:** the living-city stages (guns, movement, weather, people with lives, neighborhood) in [LIVING-CITY.md](LIVING-CITY.md).

**How we work:** one phase at a time. I build it. You test it in Studio and tell me what's fun, what's broken and what's missing. We only move on once the phase plays well. Each phase adds to the same game; nothing is thrown away.

**Roles:** you handle design, ideas and testing. I handle code, building and as much of the 3D work as I can, and I'll ask for your modeling help only where it really matters.

## Phase 0: test loop (built, waiting on your test)
Earn cash, get robbed, bank it, find the Black Market dealer, buy a gun. Its job is to check that the basics feel right in Studio.
- [x] Box runs, ATM, dealer with gun and ammo, phone contact, waypoint, moving dealer, saving
- [ ] Your solo test and 2-player robbery test (see [TEST-MAP.md](TEST-MAP.md))

## Phase 1: foundations (built, waiting for your test)
Everything later depends on these, so they come first, done properly.
- A server-owned **inventory** (weapons, ammo, cash, Redline)
- **Saving with session locking** (no duplication) and a **money ledger**
- **Death rules:** lose everything on you, a **lootable body** for a couple of minutes, **random respawn**, death on leaving mid-fight
- **New-player protection** until the first crime, with the warning message
- **Security base:** request checks on everything, trap remotes, movement checks with snap-back and a suspicion score, ban rules (instant only on hard proof, 1 week first, permanent second)
- **Admin panel v1:** kick, ban, freeze, look up a player's ledger
- **Suggestions/Bugs button**, delivered somewhere you can read it

## Phase 2: Redline v1 (built, waiting for your test)
- A **rentable house**, with rent
- A **supplier NPC** who sells machine crates
- **Placement:** green/red preview, rotate, pick up, saved in your property
- **3 machines:** planter → press → canning bench, with octane quality
- **Hidden stash** upgrade

## Phase 3: selling, and the first smart NPCs (built, waiting for your test)
- **Shoes on the wire** to open shop
- **Smart NPC buyers** who walk up, queue and flee danger. This is our first real test of how far NPC AI can go on Roblox.
- **Phone orders** with deliveries
- **NPC lookouts**, tier 1

**Milestone: first friends-only playtest.** It's worth getting real players in at this point.

## Phase 4: organizations (built, waiting for your test)
- Create an organization, invite members, ranks
- **The cut** flowing up the chain, the **Vault** and the **Street Fund**
- **Acting boss** rules in each server
- Promotions with **Approve/Deny** on the phone
- Works **across servers**
- Management on the phone (laptop later)

## Phase 5: territory and the street (built, waiting for your test)
- **Live hood claiming** with the grace period
- **Shops** with owner personalities, weekly collection, replacement owners
- **Fear, respect and resentment**, and **asking around**
- **Street reputation**

## Phase 6: police (built, waiting for your test)
- [x] **Wanted levels** and cameras (Round 15)
- [x] **NPC cops** with personalities and bribes (Round 15)
- [x] **Jail** (15 min to 2 hours) (Round 16)
- [x] **Player cops** (Round 17)

## Phase 7: raids (built, waiting for your test)
- [x] **Suspicion meter**, warning signs, SWAT raids, seizures, cooldowns, warrants from player-cop evidence (Round 18)

## Phase 8: cars
- [x] Owning cars (sedan, SUV, van, box truck), trunks, tight pockets
- [x] A garage (phone app), the **Redline boost**
- [x] **Car theft** and the **chop shop**
- [x] **Traffic:** people who drive, park, walk in and drive off, and any car can be taken (Round 27)
- [x] **Police cars**, player cops searching cars, **car damage** (Round 28)

## Phase 9: smuggling and expansion
- [x] **Port Diablo** and **La Línea** districts (Rounds 42, 49)
- [x] Smuggling Redline materials in and Redline out (Rounds 48, 49)
- [x] **Drone runs** from Fence Row homes by the border fence: street cans only, battery, spotlights and sensors, wind, and a drone that can be shot down (built in Round 39)
- [x] **Truck runs** with 55-gallon drums across the desert: Hwy 66 and the checkpoint, or the back roads with patrols, dust, ambushes and breakdowns
- [x] **Gun running**: Hollis sells by the case at Sol Seco, buyers in the city text you (Round 106)
- [x] **Warehouses** to rent
- [x] **NPC production workers** (built 2026-12-17)

## Phase 10: war
- War declarations, server wars, **KOS**, **alliances**, **peace deals** (built 2026-12-17; splitting routes waits for smuggling)

**Milestone: public launch.** Publishing settings, the age rating questionnaire, and a final rules check.

## Owner's additions (approved 2026-12-18, after the map and Beto's trust)
Street races and takeovers, dirty and clean cash with front businesses, decorating your home, legit side jobs, a camera app and car radio, crew tags on held blocks, crew heists, going down before dying with the hospital. Details: DESIGN.md section 13b.

## Later
Prison yard gameplay, more districts (Downtown, The Industrial Belt, The Hills), city events (done: Round 110), proximity voice chat, character identity (clothes, tattoos, organization logos), the laptop, AI conversations with NPCs, and monetization.
