# Living city: audit and build order

Written 2026-12-17, after the owner asked for a hyperrealistic gun system and a neighborhood that keeps living when the player does nothing. This sits on top of [ROADMAP.md](ROADMAP.md): stages A to G below come before Phase 6 (police).

**Look rule:** characters stay rounded and stylized (the owner's body sheet). The world around them is as realistic as Roblox allows. The contrast is on purpose.

## What the audit found

| System | Today | What's missing |
|---|---|---|
| Guns | One pistol, good feel, but every number is written into one file | More gun classes, recoil that settles, crouch, put-away motion, real metal and polymer surfaces, accuracy the server works out |
| Effects | New parts and emitters on every shot, one kind of bullet hole | Pooling, a different hit for each material, glass, quality levels |
| Sound | One shot and one tail, the same everywhere | Indoor, outdoor, far away and behind walls; bullets passing; cloth; footsteps |
| Movement | Walk, run, breath | Crouch, momentum, weight, steps you hear on each surface |
| People | 7 walkers and the corner buyers, picking random spots | Names, personality, a place to be at each hour, memory of you, friends and enemies, cheap when far away |
| Weather and light | A clock and a fixed smog | Rain, marine layer, heat, wind, wet streets |
| Materials | Stock Roblox materials with grime decals | Our own worn concrete, stucco, asphalt and painted metal with imperfections |
| Buildings | 11 shops and rentals open up | Doors, switches, dumpsters, vending machines and other things you can use |
| Economy | Fixed prices | Shops with stock and good or bad weeks, prices that react to what players do, saved per neighborhood |
| Events | None | Street takeovers, power cuts, fights, car fires, vendors setting up |
| Vehicles | Parked props only | Everything (this is Phase 8) |
| Performance | No streaming, 10,000 parts, every NPC at full detail | Streaming, distance-based NPCs, quality settings |

## Build order

Each stage only leans on the ones above it.

- **A. Foundations (built, Round 9):** settings screen (graphics, camera shake, head movement), pooled effects, one sound module with acoustics.
- **B. Gun system v2 (built, Round 9):** weapons as data, four classes, recoil, accuracy, crouch and lean, reloads shared by first and third person, hits by material.
- **C. Movement (built, Round 10):** momentum, footsteps by surface, body weight, natural camera in third person.
- **D. Weather, light and materials (built, Round 11):** rain, fog, wind, wet streets, our own surfaces, dim interiors.
- **E. People with lives** (built, Round 12)**:** one brain, many people. Names, jobs, schedules, traits, memory, relationships, reactions. Far away they're only numbers; close up they're bodies.
- **F. The neighborhood:** usable objects, shops with stock and fortunes, events (built, Round 13), streaming (built, Round 14).
- **G. Vehicles:** joins Phase 8 (cars). Traffic needs E and F first.
- Then Phase 6 (police), 7 (raids), 9 (smuggling) and 10 (war). Police use the brains from E, so building them later makes them better.

## How it stays modular

- **Data apart from behavior.** A gun is an entry in `Shared.Weapons` and `Items`. Its motion, sounds, effects and handling can each be swapped without touching code. NPCs, events and objects follow the same rule.
- **The server decides** damage, ammo, accuracy and money. Devices only draw.
- **One place per job:** `Audio` plays every sound, `Fx` makes every particle, `Settings` holds every quality choice.

## What Roblox won't let us do

- No ray-traced reflections. Metal reflects the sky and a blurry version of the surroundings.
- Built-in acoustics (echo and sounds behind walls) need newer devices. Older ones hear a simpler version.
- Server Authority and the new Character Controller both have to be switched on by the owner in Studio, and both would mean rewriting movement. Not now.
