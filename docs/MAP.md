# The map plan

**Status: approved by the owner on 2026-12-17.** Build it step by step, test each step on an emulated phone, and commit after each one.

This fits the approved picture (`docs/art/los-diablos-map.png`) into a size Roblox and phones can handle. The same plan drawn to scale:

![The map plan](art/map-plan.png)

## Size
- The whole map is **4,096 × 3,072 studs**, as in the picture's game scale box.
- Positions are in studs. **(0, 0) is the ATM in The Flats.** x goes east, z goes south.
- The map runs from x -1960 to 2136 and from z -2245 to 827.
- Nothing already built has to move. Homes, shops, saves and the jail stay where they are.

## Districts
Every hood uses the street grid The Flats already has: one block every 140 studs. A finished block can be reused anywhere, and streets line up between districts.

| District | x from / to | z from / to | Size | Blocks | What makes it different |
|---|---|---|---|---|---|
| **The Flats** | -350 / 350 | -350 / 210 | 700 × 560 | 20 | Where you start. Mixed working class. 9 blocks are built |
| **Fence Row** (part of The Flats) | -350 / 350 | 350 / 500 | 700 × 150 | 5 | Homes whose back yards touch the border fence. Drone runs start here |
| **Barrio Ceniza** | 490 / 1050 | -910 / -210 | 560 × 700 | 20 | Murals, bakeries, swap meet, San Miguel Church |
| **Kingsdale** | -910 / -350 | -350 / 210 | 560 × 560 | 16 | Soul food, barbershops, churches, basketball courts |
| **Jade Row** | -630 / 350 | -1610 / -1190 | 980 × 420 | 21 | Stacked mini-malls, night market, the Jade Gate |
| **Downtown** | -490 / 350 | -1050 / -490 | 840 × 560 | 24 | Towers, main banks, car dealerships, Civic Center |
| **The Industrial Belt** | -1610 / -1050 | -1330 / -490 | 560 × 840 | 24 | Warehouses, rail yard, chop shops, junkyards |
| **Port Diablo** | -1750 / -1120 | -420 / 420 | 630 × 840 | 30, much of it dock | Container terminal, cranes, piers |
| **La Línea** | 490 / 1330 | 70 / 490 | 840 × 420 | 18 | Border town and the checkpoint |
| **The Hills** | -1840 / 490 | -2245 / -1680 | 2,330 × 565 | winding roads | Mansions, the observatory, wild Diablo Thorn |
| **The Desert** | 1050 / 2136 | -2245 / 500 | 1,086 × 2,745 | none | Long and empty |

- **The river channel** runs north to south at x -980. It's 140 studs wide with its concrete banks.
- **The border fence** runs along z 500, from the river to the east edge.
- **South of the fence** is 327 studs of the other side: scrub, dirt tracks and the drone drop points.

### Two small changes from the picture
1. The picture has rounded district borders. Here they follow whole blocks, so the streets connect.
2. Border Fwy passes between The Flats and the fence, as in the picture, so the old blocks don't touch the fence. **Fence Row** is the strip south of the freeway that does.

## Freeways
| Sign | Name | Route |
|---|---|---|
| D1 | Diablo Fwy | From the northwest coast over the river, then around Downtown |
| R7 | River Fwy | North to south at x 420, from The Hills to Border Fwy |
| P4 | Port Fwy | From D1 around The Industrial Belt, then past Port Diablo |
| B6 | Border Fwy | East to west at z 280, between The Flats and Fence Row |
| C3 | Canyon Fwy | From R7 east into the north desert |
| 66 | Desert Hwy 66 | From the B6 and R7 junction east, past La Línea |

In town they run on bridges about 26 studs up, with streets, parking and camps underneath. The overpass in the golden hour picture is R7. In the desert they run on the ground.

## Making the desert feel far
Roblox miles are short, so distance comes from the road and from what you can see.
- The dirt road bends between ridges, so you never see the next stretch. Haze hides the rest.
- Dirt is slower than pavement, and a truck full of drums is slower still.
- There are only eight or so places out there, with a long empty stretch between them: the abandoned gas station, ranch, airstrip, motel, canyon and dry washes.

Two ways to the border for a truck full of drums, starting from Rust St:

| | Length | About how long | Risk |
|---|---|---|---|
| **Highway** | 1,750 studs | Under a minute, plus the wait at the checkpoint | Trucks get searched. Highway patrol |
| **Back roads** | 7,050 studs (2,780 paved, 4,270 dirt) | 3 to 4 minutes | Ambushes, border patrol, dust that gives you away, breakdowns |

The times are estimates from today's truck speeds. I'd rather test the drive early and stretch it with more bends than find out late. The gap in the fence can only be reached by the back road: a canyon keeps people from cutting across from Hwy 66.

## Keeping it smooth on phones
- **Nobody's device holds the whole map.** The game already loads the city in pieces around you. Today it aims for 1,024 studs around the player, which would be four districts at once. I'd start testing at 512 to 640.
- **Far away is cheap.** Towers, hills and freeways get simple stand-ins for a distance, so you still see Downtown from The Flats.
- **Parts per block:** The Flats uses about 1,000 parts a block today. New blocks should stay near 600, with more detail from meshes and textures. That puts the city near 110,000 parts in all, and the desert adds very little.
- **People and cars** only exist near players. Far away they run as numbers, as residents already do.
- **Each district gets tested on an emulated phone** before the next one starts. If it isn't smooth, I cut detail there first.

## Order to build in
Each step can be played when it's done.

1. **Finish The Flats.** The starter corner from your picture, the rest of its blocks, Fence Row, the border fence, and the B6 and R7 bridges. The rest of the city shows as far-away shapes. *Opens drone runs.*
2. **The ground.** Rough land, coast, river and all the freeways, with no districts. You can drive the whole map and we can judge the distances while changing them is still easy.
3. **La Línea and the south desert.** The checkpoint, Hwy 66 and the back roads. *Opens truck runs.* (Round 42 built the town, Hwy 66, the checkpoint and the back road. Hwy 66 ended up along the border fence in front of La Línea, and barriers along it keep people off the way to the gap.)
4. **Barrio Ceniza.** The second hood to claim. Organizations finally have something to fight over.
5. **The Industrial Belt.** Warehouses, chop shop, junkyard. *Opens car theft.*
6. **Port Diablo.** *Opens smuggling by sea, and the dealer's container yard spot.*
7. **Kingsdale**, then **Jade Row.**
8. **Downtown.**
9. **The Hills and the north desert.**

## Smuggling routes this map has to support
From DESIGN.md section 7:
- **Drone runs:** from a rented house on Fence Row, with street cans only. Over the fence at z 500 to a drop point on the other side.
- **Truck runs:** 55-gallon drums in a truck or van. Highway and checkpoint, or the back roads and the gap in the fence.

## What the owner decided (2026-12-17)
1. Build from this plan.
2. Keep Fence Row.
3. Keep the order, with Barrio Ceniza moved up to step 4, right after La Línea and the south desert.
