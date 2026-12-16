# Building the test map in Roblox Studio (beginner guide)

Expect about 20 minutes with the ready-made file, or 1–2 hours if you build it by hand. Everything here is free.

> Studio's menus move between updates. If a button isn't where this guide says, look for the same name in the **File** menu or the top tabs, or search for it in Studio's own help.

## Part 1: Setup (15 min)

1. **Secure your Roblox account.** On roblox.com go to Settings → Security and turn on 2-step verification. You'll need it to publish later, and it protects the game if your account gets targeted.
2. **Install Studio.** Go to create.roblox.com, click **Start Creating**, and install Roblox Studio. Sign in with the same account.
3. **New place.** Click **New** and choose the **Baseplate** template. You'll see a grey floor with a spawn pad.
4. **Save it to Roblox now.** Choose File → **Save to Roblox As…**, name it `City Of Devils (LA) - Test`, and leave it private. Saving to Roblox gives you version history, and saving is required in step 13.

## Fast route: open the ready-made map (recommended)

The whole test map is already built for you in [`place/CityOfDevilsLA-Test.rbxlx`](../place/CityOfDevilsLA-Test.rbxlx). It includes the streets, buildings, cover, ATM, job spots, the dealer NPC, his 5 hidden spots and both scripts. Here's [the top-down map](test-map.svg).

1. Do steps 1–2 from Part 1 below (secure your account, install Studio).
2. **Download the file.** On github.com, open this repository, switch the branch dropdown to `claude/adoring-allen-ds2kpw`, open the `place` folder, click `CityOfDevilsLA-Test.rbxlx`, then click the **Download raw file** button (the arrow icon at the top right of the file view).
3. **Open it.** In Studio, choose **File → Open from File…** and pick the downloaded file. (Double-clicking the file usually works too.)
4. **Save it to Roblox:** File → **Save to Roblox As…**, name it `City Of Devils (LA) - Test`, and keep it private.
5. **Turn on saving:** step 14 below.
6. **Test:** Part 5 below.

Then read Part 2 to learn your way around the screen. Skip Parts 3 and 4 unless you want to build the map yourself for practice. Moving blocks around in the ready-made map is the best way to learn: you can't break the scripts as long as you keep the names `JobPickup`, `JobDropoff`, `ATM`, `BlackMarket` and `DealerSpots`.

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
6. Select **SpawnLocation**. In Properties, set **Duration** to `3`. That's the spawn protection. Move it to one corner.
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

## Part 4: Adding the scripts (10 min)

12. **Server script.** In Explorer, hover over **ServerScriptService**, click the **+**, and choose **Script**. Rename it `GameServer`. Double-click it, delete the `print("Hello world!")` line, and paste in everything from [`roblox/GameServer.server.lua`](../roblox/GameServer.server.lua).
13. **Player script.** In Explorer, open **StarterPlayer**, hover over **StarterPlayerScripts**, click **+**, and choose **LocalScript**. Rename it `ClientMain` and paste in [`roblox/ClientMain.client.lua`](../roblox/ClientMain.client.lua).
    - A **Script** runs on Roblox's server, which players can't tamper with. A **LocalScript** runs on each player's device, which hackers *can* change. That's why all the money logic sits in the server script.
14. **Turn on saving.** Open **Game Settings** (Home tab, or File menu) → **Security** and turn on **Enable Studio Access to API Services**. Click Save. Without this step the game still runs, but cash won't save, and Output shows a warning.

## Part 5: Testing (15 min)

15. **Solo test:** press **Play** (F5). Check that:
    - Cash and Bank appear in the player list at the top right.
    - Walking to JobPickup shows a "Pick up box" prompt. Press E and a brown box appears in front of you.
    - Delivering at JobDropoff pops up "+$50".
    - At the ATM, E deposits (hold 1 second) and R withdraws $100.
    - With $250 in cash, the dealer sells you an unmarked pistol (E). Press 1 to equip it and click to shoot. A yellow tracer appears. Hover over it in the hotbar to see your ammo. R at the dealer buys more rounds.
    - After that first purchase, a "New contact saved" message pops up. Press **P** → **Black Market** → **Send: "Where you stay at?"**. About 2 seconds later he texts an address, and a red **Black Market** marker shows his location through walls. Walk to him and the marker disappears.
    - To test the dealer moving without waiting 20 minutes, temporarily set `DayLengthMinutes = 1` and `DealerMoveEveryDays = 1` at the top of `GameServer`. He then moves every minute, and the sky goes from day to night quickly. Put the numbers back afterwards.
    - Press **Stop** (Shift+F5). Play again, and your Bank and the dealer contact should still be there.
16. **Robbery test:** go to the **Test** tab, set Clients to **2**, and press **Start**. Three windows open: a server and two players. As player 1, do a few runs and *don't* bank. As player 2, buy a gun from the dealer and shoot player 1. A green cash bag should drop, and player 2 can hold E to grab it. Close all the windows with **Cleanup** or **Stop**.

## If something breaks

| Symptom | Fix |
|---|---|
| No prompts appear | A part name is wrong (`ATM`, not `Atm`; `BlackMarket`, not `Black Market`). Output shows `Infinite yield possible on 'Workspace:WaitForChild("ATM")'`. |
| Red error text in Output | Click the error and it jumps to the line. Copy the error into chat and I'll fix it. |
| Cash doesn't save | Step 14, and the place must be saved to Roblox (step 4). |
| Parts fall over or slide | Tick **Anchored**. |
| Dealer never moves | Check that the folder is called exactly `DealerSpots`, sits directly in Workspace, and holds at least 2 parts. |
| Dealer floats or sinks after moving | Move the spot parts so they sit flat on the ground. He stands 3 studs above each one. |

## What's next

After your first play session, write down what was fun and what was boring in `docs/TEST-MAP.md`. The next steps are:
1. Tune the numbers.
2. Add the Suggestions/Bugs button.
3. Build the **second test map**: one rentable house where you place planters and a press, grow Diablo Thorn and make your first cans of Redline.
4. Add a car (and the Redline boost).
5. Add an NPC boss who gives runs.
