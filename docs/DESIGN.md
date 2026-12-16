# City of Devils: design notes

Last updated: 2026-12-16. Items marked **(proposed)** are waiting for the owner's approval.

## 1. Product: bootleg sneakers and streetwear (proposed)

Roblox bans drugs, including made-up drugs that look or act like real ones (see section 7). Bootleg sneakers keep every system from the original drug plan:

| Original idea | Sneaker version |
|---|---|
| Grow product | Hidden workshop. Better machines make better fakes ("tiers") |
| Sell on the block | Claim a street and sell there to NPCs |
| Dark-web orders | "Plug" resale app on your in-game phone, delivered by car or on foot |
| Work for a big NPC org | Run boxes for a bootleg boss before you go independent |
| Smuggling | Containers from the port, or drones over the border |

Why sneakers:
- They fit hood culture, and every player understands why a pair is worth money.
- They are easy to show in the game (boxes, shoe models), which helps you sell cosmetics later.
- Quality tiers fit the workshop upgrade path, just as drug quality would have.
- There are no drug references to fight with Roblox moderation.

Rules to keep it safe:
- **Made-up brands only.** No Nike, Jordan or Yeezy names, swooshes or look-alike logos. Using real trademarks is an intellectual-property risk, and Roblox removes that kind of content on reports. Example names: *Vantage*, *Aero Kings*, *Halo 9s*.
- Roblox has not confirmed in writing that "counterfeit goods" are allowed. No rule we found forbids them, and theft or heist themes are common on the platform. Before publishing, read the current Community Standards once more and look at how popular heist and robbery games are rated.

Second business, later: **chop shop**, which strips stolen cars for parts. It reuses the car system.

## 2. City: Los Diablos, based on Los Angeles

Los Angeles beats Chicago and New York for this game:
- It has a real **port** (Long Beach / San Pedro) and a land **border** to the south. Smuggling needs both, and Chicago has neither.
- Its wide streets, freeways and car culture make driving deliveries and truck hijacks fun.
- Its "City of Angels" nickname becomes **City of Devils**, the name of this repository.

Areas, all made up and based on LA:
- **The Flats.** The starting neighborhood, and the whole map for Version 1.
- **Port Diablo.** Docks, containers and the bootleg boss's warehouse.
- **Downtown.** Banks, rich NPC buyers and high-value robberies.
- **La Línea.** The border strip with drone routes.
- **The Hills.** Mansions that kingpins can buy as bases.

## 3. Name

- **Game:** *City of Devils*. Before going public, search Roblox for games with the same name. Fallback: *Los Diablos*.
- **City:** *Los Diablos*.
- **Crews:** players name their own crews. Block names of real gangs with a filter list, and run every crew name through Roblox's text filter (`TextService:FilterStringAsync`). Roblox requires this.

## 4. Progression

Broke → Hustler → Block Boss → Kingpin → War

| Stage | Unlocks |
|---|---|
| Broke | Box runs for the NPC boss, a cheap pistol |
| Hustler | Your own workshop and phone orders |
| Block Boss | Claim one block, hire one or two players |
| Kingpin | Crew, port contracts, drones and trucks |
| War | Crew-against-crew turf wars during scheduled windows |

## 5. Core rules

- **Carried cash** drops when you die, so anyone can take it. **Banked cash** is safe. The tension of the game comes from this.
- Spawn protection lasts about 3 seconds.
- Wars run only in scheduled windows, so nobody loses everything while offline.
- Light blood only, and no gambling. Any paid random item must show numeric odds.
- **The server decides** money, damage and purchases from day one, and the client only sends requests. This won't stop every cheat, but it stops "give me money" and "god mode" cheats, the main reasons players quit.
- Later: an in-game **Suggestions / Bugs** button, and a regular "you asked, we fixed" changelog.

## 6. Version 1 scope

One neighborhood (The Flats), two or three guns, robbing, NPC box runs, phone deliveries, one product tier, one block to claim, saving, and the feedback button. Full crews, smuggling and wars come later.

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

## 8. Leaving Roblox later

The design, the art direction and the fans can move to a new platform. The code is Luau and the maps are Roblox places, so most of the game would have to be rebuilt in another engine, such as Unity, Unreal or Godot. Keep this design document up to date so that rebuild is faster.
