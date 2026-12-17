# First test map

> **Update:** the grey-box layout below has been replaced in Studio by a full city (see `tools/build_city.luau`). The goal and the things to judge are the same.

**Goal:** prove the core loop is fun with 2–4 friends. This tests the money-and-fighting loop only. The Redline grow and the house rentals get their own test map next before building anything else.

> Earn cash → carry it (risky) → bank it (safe) → buy a Black Market gun → rob or get robbed.

## Layout (one flat baseplate, about 250 × 250 studs)

```
   [JobPickup]                             [BlackMarket]
   warehouse                            dealer NPC in an alley
       |                                         |
       |  ~100 studs of open street, a few       |
       |  walls/cars for cover (ambush zone)     |
       |                                         |
   [SpawnLocation] -------- [ATM] ---------- [JobDropoff]
                         (middle)              loading dock
```

The distances matter:
- The pickup and drop-off are far apart, so every run crosses the open street.
- The ATM sits in the middle, so you have to choose: bank now, or do one more run while carrying cash.
- The dealer is tucked away, so walking there with $250 is itself a risk.

## What the scripts do

| Thing | How it works |
|---|---|
| Job | Press E at JobPickup and a box appears in your hands. Press E at JobDropoff to get **+$50 carried**. A delivery made in under 5 seconds is refused. |
| ATM | E deposits all your cash. R withdraws $100. |
| Black Market | E: $250 from **carried** cash buys an unmarked pistol with 12 rounds (25 damage, 4 hits to kill). R: $30 for 12 more rounds. You lose the gun and its ammo when you die. |
| Dealer contact | Your first purchase saves "Black Market" in your phone (P key). Every 2 in-game days (20 real minutes) he moves to a random spot in the `DealerSpots` folder. Texting "Where you stay at?" gets his address and a waypoint, which disappears when you reach him. The contact saves with your account. |
| Day and night | One in-game day lasts 10 real minutes, starting at 8 AM. |
| Death | You lose **everything** you carry (cash and weapons). It stays on your body for 2 minutes. Anyone can hold E for 3 seconds to search it and take items one by one, or Take all (3 weapons max). |
| Respawn | After 5 seconds, at one of 8 random spots in the city, with a 3-second force field. |
| Leaving mid-fight | Leaving within 30 seconds of shooting or being shot counts as dying: your body stays with everything on it. |
| New players | Can't be hurt until their first crime (shooting someone, looting someone else's body, buying from the Black Market). Then: "You've chosen this life." |
| Saving | Cash, Bank, guns (with ammo), contacts and protection save automatically, once the place is saved to Roblox with API access on. A save can only be open in one server at a time, which blocks duplication. |
| Security | Every request is checked. Moving too fast snaps you back. Cheat tools trip hidden traps (instant ban). The Admin button shows players, logs, ledgers and feedback. |

## Questions this test should answer

1. Is a box run fun, or a chore? How many runs before people get bored?
2. Do people actually bank, or gamble on carrying cash?
3. Does robbing feel exciting or just unfair? Is $50 per run the right amount?
4. Do 3 seconds of spawn protection stop spawn-killing?
5. Is the dealer too easy or too hard to find? Should he move more or less often?

Write the answers in this file after each play session. The numbers live in `ReplicatedStorage → Shared → Config`.

6. Is 2 minutes long enough to get back to your body? Is 3 seconds of holding E too long or too short?
7. Did anyone get snapped back or kicked while playing normally? (That means the anti-cheat needs loosening.)

## Not in this test (on purpose)

Cars, crews, block claiming, NPC buyers, Redline, real models and art. Basic grey blocks are fine.
