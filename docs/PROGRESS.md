# Progress log

Newest round first. Each round says what was built, how to test it, and the choices I made without you, so you can change any of them.

## Needs you
- **Turn on saving in Studio:** Game Settings > Security > "Enable Studio Access to API Services". Until then nothing you do in a Studio test is remembered, and I can't test that goods and homes are still there after you rejoin.
- **Play it and tell me what feels wrong.** I can check that things work and how they look, but not whether they're fun.

## Next up
1. Phase 3: shoes on the wire, smart buyers, phone orders, lookouts
2. Phase 4: organizations
3. Then the rest of [ROADMAP.md](ROADMAP.md) in order

---

## Round 1 (Dec 16, 2026): Phase 2, Redline v1

### What's in
- **18 places to rent** (6 houses, 12 studios). Look for FOR RENT signs on front doors. Every place has its own address and a run-down room inside.
- **Lenny, the landlord**, texts you. Rent comes out of your bank each in-game day (10 minutes). Miss it and you get 5 minutes before he throws you out and keeps your stuff until you pay him $150.
- **Chuy, the supplier**, behind the gas station on 7th. He sells machines, seeds, soil and empty cans. You carry machines out in a crate everyone can see.
- **Setting machines up:** a see-through copy turns green where it fits and red where it doesn't. Click to place, R to turn, X to cancel.
- **The work:** soil, seeds and water in the planter, pods into the press, resin and empty cans into the canning bench. Plants that never dry out and better soil give higher octane, and higher octane sells for more.
- **Storage:** a shelf anyone in the room can open, and a floor stash only you can see.
- **Break-ins:** another player can kick your door in (8 seconds) and take what's on your shelves. New players are protected until their first crime.
- **Pockets** (G) shows what you carry. You can carry 30 weight. Goods fall with your body when you die.

### How to test it
1. Do a few box runs, put money in the ATM, and rent a place with a FOR RENT sign.
2. Read your phone. Find Chuy and buy a planter, seeds and soil. Open Pockets (G) to set the planter up at home.
3. Grow, press and can one batch. Sell the cans back to Chuy.
4. With a second player: get one of you to commit a crime (buying a machine counts), then have the other kick the door in.

### What I checked
Solo: renting, missed rent and eviction, getting your stuff back, buying, carry limit, placing, the full grow-press-can chain, storage. With two players: protected homes can't be broken into, kicking a door in works and ends your own protection, shelf theft works, the stash stays hidden, selling only works next to Chuy, goods drop on death and can be looted.

**Not checked:** saving across a rejoin (see "Needs you"), phones/tablets and controllers.

### Choices I made
- **No objective guide.** You asked for one tonight, but earlier you said no tutorial at all, so I kept it out. The only guidance is in the world: signs, the landlord's text and people's phones. Tell me if you did want one.
- **Rooms are separate from the houses outside.** You fade in and out through the door. Real walk-in houses would need every house model rebuilt hollow.
- **Buying a machine counts as your first crime**, so protection ends there.
- **Chuy buys your cans, at a bad price** ($30 at 90 octane), so the loop pays before street selling exists.
- **Machines can stand outside too**, 4 at most. They go into Lenny's storage when you leave the game.
- **Rent:** studio $60 a day, house $120.
- **The floor stash holds goods and cash, not guns yet.**
