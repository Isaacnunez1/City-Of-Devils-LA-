# First test map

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
| Robbing | When you die, all your carried cash drops as a green bag. Anyone can hold E for half a second to grab it. The bag disappears after 60 seconds. |
| Spawn protection | 3-second force field (a SpawnLocation setting) |
| Saving | Cash and Bank save automatically. The gun does not. |

## Questions this test should answer

1. Is a box run fun, or a chore? How many runs before people get bored?
2. Do people actually bank, or gamble on carrying cash?
3. Does robbing feel exciting or just unfair? Is $50 per run the right amount?
4. Do 3 seconds of spawn protection stop spawn-killing?
5. Is the dealer too easy or too hard to find? Should he move more or less often?

Write the answers in this file after each play session, then change the numbers at the top of `GameServer.server.lua`.

## Not in this test (on purpose)

Cars, phone, crews, block claiming, NPCs, the feedback button, real models and art. Basic grey blocks are fine.
