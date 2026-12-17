# Building the test map in Roblox Studio (beginner guide)

Expect about 20 minutes with the ready-made file, or 1–2 hours if you build it by hand. Everything here is free.

> Studio's menus move between updates. If a button isn't where this guide says, look for the same name in the **File** menu or the top tabs, or search for it in Studio's own help.

## Part 1: Setup (15 min)

1. **Secure your Roblox account.** On roblox.com go to Settings → Security and turn on 2-step verification. You'll need it to publish later, and it protects the game if your account gets targeted.
2. **Install Studio.** Go to create.roblox.com, click **Start Creating**, and install Roblox Studio. Sign in with the same account.
3. **New place.** Click **New** and choose the **Baseplate** template. You'll see a grey floor with a spawn pad.
4. **Save it to Roblox now.** Choose File → **Save to Roblox As…**, name it `City Of Devils (LA) - Test`, and leave it private. Saving to Roblox gives you version history, and saving is needed for step 14.

## Fast route: open the ready-made map (recommended)

The whole test map is already built for you in [`place/CityOfDevilsLA-Test.rbxlx`](../place/CityOfDevilsLA-Test.rbxlx), **scripts included**. It has the streets, buildings, cover, ATM, job spots, the dealer NPC with his 5 hidden spots, and 8 random respawn spots. Here's [the top-down map](test-map.svg).

1. Do steps 1–2 from Part 1 below (secure your account, install Studio).
2. **Download the file.** On github.com, open this repository, switch the branch dropdown to `claude/adoring-allen-ds2kpw`, open the `place` folder, click `CityOfDevilsLA-Test.rbxlx`, then click the **Download raw file** button (the arrow icon at the top right of the file view).
3. **Open it.** In Studio, choose **File → Open from File…** and pick the downloaded file. (Double-clicking the file usually works too.)
4. **Optional: save it to Roblox** (File → **Save to Roblox As…**, keep it private) and turn on saving (step 14). The game also runs without this; progress just isn't kept between tests.
5. **Test:** Part 5 below.

**Getting a new version:** when I update the game, download the file again and open it. If you've built things in your copy, tell me first, so I don't overwrite your work.

Then read Part 2 to learn your way around the screen. Skip Parts 3 and 4 unless you want to build the map yourself for practice. Moving blocks around in the ready-made map is the best way to learn: you can't break the scripts as long as you keep the names `JobPickup`, `JobDropoff`, `ATM`, `BlackMarket`, `DealerSpots` and `SpawnPoints`.

## Part 2: The 5 things on screen you'll use

| Panel | Where | What it's for |
|---|---|---|
| **Viewport** | middle | The 3D world. Hold right-click and use WASD to fly the camera. Q and E move down and up. |
| **Explorer** | right | A list of everything in the game. **Workspace** holds the world, and **ServerScriptService** holds server scripts. |
| **Properties** | right, under Explorer | The settings of whatever you've selected: size, color, name, Anchored. |
| **Output** | View tab → Output | Error messages. **Keep it open.** |
| **Toolbox** | View tab → Toolbox | Free models. ⚠️ **Don't use free models that contain scripts.** Many hide "backdoors" that let hackers control your game, the same thing that ruins the games you play. Plain buildings and props without scripts are fine. |

If Explorer or Properties is missing, open it from the **View** tab.

## Part 3: Building the map (30 min)

Basic moves:
- **Add a block:** Home (or Model) tab → **Part**.
- **Move / Scale / Rotate:** toolbar buttons, or **Ctrl+2 / Ctrl+3 / Ctrl+4**. Drag the colored handles.
- **Rename:** select the part in Explorer, press **F2**, type the name.
- **Anchored:** in Properties, tick **Anchored**. Unanchored parts fall over and can be pushed around. **Anchor everything you build.**

Steps:
5. Make the floor bigger: select **Baseplate** and set its Size to `250, 16, 250` in Properties (it may already be that size).
6. Select **SpawnLocation** and move it to one corner. (The scripts handle spawn protection themselves.)
7. Make three parts, each about 4 × 6 × 4, **Anchored**, and name them **exactly** as below (capitals matter):
   - `JobPickup`, in the far corner from the spawn (make it brown, the "warehouse")
   - `JobDropoff`, in the opposite corner, about 150 studs away
   - `ATM`, in the middle (green)
8. **The Black Market dealer (an NPC).** Open the **Avatar** tab and choose **Rig Builder** → **Block Rig** (R15). A dummy character appears. Rename it `BlackMarket` in Explorer. Expand it, select its **HumanoidRootPart** and tick **Anchored**, so he stands still. Put him in a hidden corner behind some walls.
   - If Rig Builder isn't there, use a plain anchored part named `BlackMarket`. It works the same.
   - **Spots he can move to:** in Explorer, hover over **Workspace**, click **+** and add a **Folder**. Rename it `DealerSpots`. Inside it, add 3–5 small flat parts (about 4 × 1 × 4), **Anchored**, with **CanCollide** off and **Transparency** set to `1` so nobody sees them. Put them in hidden places: alleys, behind buildings. **Name each one with a made-up address**, for example `1187 Calle Ceniza`, `42 Ash Alley` or `Under the 6th St Bridge`. That name is what he texts you.
   - The game moves him to a random spot as soon as it starts, so where you built him doesn't matter.
9. Add 6–10 big anchored blocks between them as walls or parked "cars" for cover. This is where robberies will happen.
10. Change any part's look in Properties with **Color** and **Material**, for example Concrete or Brick.
11. Press **Ctrl+S** often.

## Part 4: Where the scripts are

The scripts come inside the map file, so there's nothing to paste. In Explorer you'll find them here:
- **ServerScriptService → Server:** the server side (saving, money, guns, death, anti-cheat, admin). Players can't touch these.
- **ReplicatedStorage → Shared → Config:** every number you might want to change (job pay, prices, respawn time, how long bodies stay...). This is the one script you can safely edit yourself.
- **StarterPlayer → StarterPlayerScripts → Client:** what players see (phone, loot window, feedback box, admin panel).

A **Script** runs on Roblox's server, which players can't tamper with. A **LocalScript** runs on each player's device, which hackers *can* change. That's why every money, item and damage decision sits on the server.

14. **Turn on saving (optional).** Open **Game Settings** (Home tab, or File menu) → **Security** and turn on **Enable Studio Access to API Services**. This only appears once the place is saved to Roblox. Without it the game still runs: you get a "Saving is offline" pop-up and progress resets every test.

## Part 5: Testing (20 min)

In Studio **you are always an admin**, so you'll see an **Admin** button. Real players won't.

15. **Solo test:** press **Play** (F5). Check that:
    - You spawn at a random spot in the city with a short force field, and a blue **"New player · protected"** tag above your head.
    - Cash and Bank appear in the player list at the top right. Buttons at the bottom right: **Phone [P]**, **Feedback**, **Admin**.
    - **Job:** E at JobPickup gives you a box. Delivering at JobDropoff gives "+$50".
    - **ATM:** E deposits everything (hold 1 second), R withdraws $100.
    - **Black Market:** with $250 cash, E buys an unmarked pistol. The first purchase shows **"You've chosen this life."** and your protection tag disappears. R buys 12 more rounds. Hover over the gun in the hotbar to see its ammo.
    - **Phone:** after that first purchase, press **P** → **Black Market** → **Send: "Where you stay at?"**. He texts an address and a red marker shows the way.
    - **Feedback:** click **Feedback**, pick Suggestion or Bug, type something, Send. Then open **Admin → Feedback** and it's there.
    - **Admin:** **Players** shows everyone with their cash, bank and suspicion score. **+$500** (Studio only) gives you test cash. **Ledger** lists every money movement. **Log** shows kills, loot, crimes, kicks and bans.
    - **Dying:** reset your character (Esc → Reset Character). After a few seconds you respawn somewhere random, and your cash and gun are gone. Walk back to where you died: your body is lying there. Hold **E** on it for 3 seconds, and a window lets you take your stuff back. The body disappears after 2 minutes.
    - To see the dealer move without waiting 20 minutes, set `DayLengthMinutes = 1` and `DealerMoveEveryDays = 1` in **Shared → Config**. Put the numbers back afterwards.
16. **Two-player test:** go to the **Test** tab, set Clients to **2**, and press **Start**. Three windows open: a server and two players.
    - Player 2 shoots player 1 while player 1 is still **protected**: no damage, and player 2 is told they're protected.
    - Player 1 buys a gun (ends their protection). Player 2 buys a gun and kills player 1. Player 2 holds E on the body and takes the cash and gun one by one, or **Take all**. A player can carry 3 weapons at most.
    - **Leaving mid-fight:** shoot each other once, then close player 1's window within 30 seconds. Player 1's body should stay behind with everything they carried.
    - Close all the windows with **Cleanup** or **Stop**.

## If something breaks

| Symptom | Fix |
|---|---|
| No prompts appear | A part name is wrong (`ATM`, not `Atm`; `BlackMarket`, not `Black Market`). Output shows `Infinite yield possible on 'Workspace:WaitForChild("ATM")'`. |
| Red error text in Output | Click the error and it jumps to the line. Copy the error into chat and I'll fix it. |
| Cash doesn't save | Step 14, and the place must be saved to Roblox (step 4). Until then, a "Saving is offline" pop-up is normal. |
| You get kicked for "movement" while testing | Copy the Output text into chat. The anti-cheat may be too strict and need tuning. |
| Parts fall over or slide | Tick **Anchored**. |
| Dealer never moves | Check that the folder is called exactly `DealerSpots`, sits directly in Workspace, and holds at least 2 parts. |
| Dealer floats or sinks after moving | Move the spot parts so they sit flat on the ground. He stands 3 studs above each one. |

## What's next

After you test, tell me what felt good and what felt wrong (or write it in `docs/TEST-MAP.md`). Then Phase 2 starts: a rentable house, the supplier, placing machines, and your first cans of Redline. The full order is in [ROADMAP.md](ROADMAP.md).
