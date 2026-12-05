# Grand Theft Blox

An original open-world city game for Roblox. All the game's code lives in
this repository, and a free tool called **Rojo** copies it into Roblox
Studio for you, live, while Studio is open.

## What's in the game so far

- **A city that builds itself.** When you press Play, the game builds the
  city of **Palmhaven**: a 5 x 5 grid of blocks split into districts
  (Downtown, Market Square, Neon Row, Civic Center, Palm Heights,
  Ironworks, Auto Row and the Central Plaza). Nothing is placed by hand.
- **Every building can be walked into.** Glass doors slide open as you
  walk up, and each ground floor is furnished for what the place is:
  - **Money and business:** banks (tellers, vault door, deposit boxes),
    office towers (reception, elevators, meeting room), law and realty
    offices, a hotel lobby with a chandelier.
  - **Shops:** jewelry and watch stores, clothing and shoe stores, an
    electronics store with a TV wall, a supermarket, convenience stores,
    gas stations with pumps and a price sign, a pharmacy, bookstore,
    pawn shop, hardware store, florist, a car dealership with cars on
    turntables, and a gun store with a shooting range.
  - **Food and drink:** diners, coffee shops, a pizzeria with a brick
    oven, a burger place, a bakery and bars with pool tables.
  - **Fun:** nightclubs with a flashing dance floor and DJ booth, an
    arcade, a movie theater with a screen room, a gym, barber shops, a
    tattoo parlor and a laundromat.
  - **Public services:** a hospital (emergency beds, helipad on the roof),
    a police station (front desk, holding cells), a fire station with a
    fire truck.
  - **Homes:** apartment lobbies with mailboxes and elevators.
- **Street life.** Palm trees, benches, bins, bus stops, newspaper boxes
  and street-name signs, plus small parks and car parks.
- **Real traffic lights.** Every crossing has lights on mast arms over the
  lanes, walk / don't walk signs and white stop lines. Each crossing runs
  its own cycle (green, yellow, a moment of all-red, then the other road's
  turn), and neighbouring crossings are timed as a "green wave", so the
  lights never all change at once.
- **Where am I?** A minimap in the bottom-left corner turns with your
  camera and zooms out as you drive faster. Press **M** for the full city
  map: click anywhere to set a waypoint and a purple route shows the way
  (right-click clears it). Your district shows above the minimap, and
  walking into a building shows its name.
- **Eight kinds of vehicle**, each with its own size, look and handling:
  Pip Compact, Meridian Sedan, Palmhaven Cab, Vireo GT (sports car),
  Thunderhead (muscle car), Summit XL (SUV), Ranchhand (pickup) and
  Courier Van. They have automatic gearboxes, steering that tightens up at
  speed, tyres that can lose grip, body roll, spinning and steering wheels,
  brake and reversing lights, and headlights at night.
  - Walk up to any parked car and press **E** to get in.
  - **W / S**: gas, and brake (hold S to reverse)
  - **A / D**: steer
  - **Space**: handbrake (pull it in a corner to slide)
  - **F**: get out
- **AI traffic.** Cars drive themselves around the city in the right-hand
  lanes. They stop at red lights, stop on yellow if they safely can, wait
  for oncoming cars before turning left, keep their distance and stop for
  people in the road. Hit one hard and the driver loses control. Press
  **E** next to a traffic car to pull the driver out and take it (that
  earns a wanted star).
- **People walking around** the sidewalks.
- **Wanted stars.** Knock over people, smash street lamps and hydrants,
  steal cars from traffic or ram other cars, and stars appear in the top-right corner (up to 5). Stay out of
  trouble for about 15 seconds and they slowly go away.

> The city only appears **after you press Play**. In edit mode you'll still
> see an empty baseplate. That's normal.

---

## One-time setup (Mac)

You only do this once. It takes about 10 minutes.

### 1. Get the code onto your Mac with GitHub Desktop

1. Download and install **GitHub Desktop** from <https://desktop.github.com>.
2. Open it and sign in with your GitHub account.
3. Click **File → Clone Repository**, choose **Grand-Theft-Blox**, and click
   **Clone**. It goes to `Documents/GitHub/Grand-Theft-Blox` by default.

### 2. Install Rojo

1. Open the **Terminal** app (press Cmd + Space, type `Terminal`, press Enter).
2. If you don't have **Homebrew** yet, go to <https://brew.sh>, copy the
   command on that page, paste it into Terminal, and press Enter. Follow
   what it says (it may ask for your Mac password; typing it shows nothing,
   which is normal). At the end it may tell you to run two more lines:
   copy and run those too.
3. Paste this into Terminal and press Enter:

   ```
   brew install rojo
   ```

4. Check it worked:

   ```
   rojo --version
   ```

   You should see something like `Rojo 7.7.0`.

### 3. Install the Rojo plugin in Roblox Studio

1. Close Roblox Studio if it's open.
2. In Terminal, run:

   ```
   rojo plugin install
   ```

3. Open Roblox Studio again. You should see a **Rojo** button in the
   **Plugins** tab.

---

## Every time you want to play or test

1. **Start Rojo.** Open Terminal and paste these two lines (press Enter after each):

   ```
   cd ~/Documents/GitHub/Grand-Theft-Blox
   rojo serve
   ```

   Leave this Terminal window open. It should say Rojo is listening on port 34872.

2. **Open your place in Studio.** The first time, pick **New → Baseplate**.
   After that, open the place you saved.

3. **Connect.** In Studio go to the **Plugins** tab → **Rojo** → **Connect**.
   The game's scripts now appear in Studio under **ServerScriptService →
   Server**, **StarterPlayer → StarterPlayerScripts → Client** and
   **ReplicatedStorage → Shared**.

4. **Press Play** (or F5). The city builds itself (give it a few seconds) and you spawn in the plaza.
   A pink sports car is parked right next to you.

5. When you're done, stop the test, then in Terminal press **Ctrl + C** to
   stop Rojo.

## Getting new updates from Claude

When Claude makes changes, they arrive as a **pull request** on GitHub.

1. On GitHub, open the pull request and click **Merge pull request**
   (or ask Claude to explain what's in it first).
2. In Terminal, run:

   ```
   cd ~/Documents/GitHub/Grand-Theft-Blox
   git checkout main
   git pull origin main
   ```

3. If Rojo is running and connected, Studio updates by itself. Press Play
   to try the new version.

Want to try a change **before** merging it? In Terminal run
`git fetch origin` and then `git checkout <branch name>` with the pull
request's branch (it starts with `claude/`). Studio updates to that
version. Run `git checkout main` to go back when you're done.

## Saving and publishing your game

- **Save:** File → Save to Roblox (keeps a copy in your Roblox account).
- **Publish:** File → Publish to Roblox. Then set it to Public in the game
  settings on the Roblox website when you're ready for others to play.

## Changing simple settings

Open `src/shared/Config.luau` in any text editor (TextEdit works; use
**Format → Make Plain Text**). You can change things like how many parked
cars, traffic cars and people there are, how fast traffic drives, how
fast and grippy every car is, or how much trouble earns a star. Each
kind of vehicle's own speed, size and handling is in
`src/shared/VehicleTypes.luau`.
Save the file, and Rojo sends it to Studio. Press Play again to try it.

## Changing what's on each street

Open `src/server/World/CityLayout.luau`. Each city block is one line,
listing the four buildings on its corners, for example
`{ "Bank", "NW" }`. Swap `"Bank"` for any other kind (the full list is in
`src/server/World/BuildingTypes.luau`), save, and press Play. Add
`name = "My Bank"` inside the braces to rename it.

## If something goes wrong

- **The Rojo button says it can't connect:** make sure the Terminal window
  with `rojo serve` is still open and shows no error.
- **`rojo: command not found`:** step 2 of the one-time setup didn't finish.
  Run `brew install rojo` again.
- **Nothing happens when I press Play:** open **View → Output** in Studio
  and copy any red text to Claude.

## How the code is organised

| Folder | Goes into (in Studio) | What it's for |
| --- | --- | --- |
| `src/server` | ServerScriptService → Server | Builds the city, vehicles, AI traffic, people, wanted level |
| `src/server/World` | ServerScriptService → Server → World | Buildings, insides, furniture, street detail, city plan |
| `src/client` | StarterPlayer → StarterPlayerScripts → Client | Driving, dashboard, minimap and map, car animations, lights |
| `src/shared` | ReplicatedStorage → Shared | Settings, vehicle kinds and handling, street grid, traffic light timing |

`default.project.json` tells Rojo which folder goes where.
