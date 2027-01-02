# Tilt Games: how the arcade is built

One Roblox experience, many small games, and the phone is the controller. We call the controller
system **Hands On**. The game lives in the "Tilt Games" place in Roblox; its code is also kept here.

## The one big rule

**Shared parts never know which game they're in.** If a shared script needs an `if game == "Maze"`,
the thing it's checking belongs in the game, not in the shared script.

## Where everything lives

| Place in Studio | On disk | What it is |
|---|---|---|
| `ReplicatedStorage/Shared/Arcade` | `src/Shared/Arcade` | Shared: `TiltMath`, `LiftDetector`, `SpeedMeter`, `SkinCatalog`, `GameCatalog`, `RollRecording` |
| `ReplicatedStorage/Shared/Games/<Id>` | `src/Shared/Games/<Id>` | One game's scripts: `Info`, `Client`, and any others |
| `ServerScriptService/Server` | `src/Server` | Shared, on the server: `ArcadeServer`, `PlayerData`, `Leaderboards`, `PlayerSteps` |
| `ServerScriptService/Server/Games/<Id>` | `src/Server/Games` | That game's referee |
| `StarterPlayerScripts/Client/Arcade` | `src/Client/Arcade` | Shared, on the phone: `ArcadeUI`, `PhoneSetup`, `TiltInput`, `LiftInput`, `RollingBall`, `BallLook`, `Effects` |
| `ReplicatedStorage/Assets/<Id>` | not synced | One game's models, such as the mazes |
| `ReplicatedStorage/Remotes` | not synced | Messages between phone and server |

`Shared`, `Server` and `Client` are the three folders Script Sync copies to disk.

## Rules for Script Sync and git

- **Only scripts and folders go inside `Shared`, `Server` and `Client`.** Script Sync ignores everything
  else, so models, remotes and sounds go in `Assets` or `Remotes`.
- **No attributes or tags on scripts.** They aren't written to disk and can be lost.
- **A game uses the same `<Id>` everywhere:** its scripts, its assets and its referee.
- **Git holds the code only.** Mazes, lighting and settings are backed up by Roblox's version history.
- **Push to GitHub with every commit.** The repo is public, so check for passwords and keys first.
- **Every commit message starts with the place version it matches**, like `v24: Add the toss game`.
  Save the place first, use that version number, then commit. To roll back, restore both: the commit and
  the same version in Roblox's version history. Otherwise the code may expect mazes or remotes that
  aren't there.
- Edit a script in Studio or on disk, not both at once.
- If Studio asks "Keep Studio" or "Keep Disk", read the list of changes first. Commit before choosing.
- Switching git branches changes the open place straight away. Commit first, and never publish from a
  half-finished branch.

The maze is the worked example. Copy its shape, and keep every number you might tune in one settings file.

## What to build

**Only games where the phone is the thing being tilted: a tray, a board, a steering wheel.** The maze works because the
phone really could be that toy. A phone can feel tilt, and a short lift, but not being moved around. Anything held and
moved through the air (a paddle, a cup on a string, a bat) can't be copied, however good its physics, so don't build
it. Paddle Up and Ball in a Cup were removed for this on 2026-12-31, after real testing. Their code is in commit
`cf2a728`. The notes on lifts and hits below were learned from them.

## Adding a game

1. **Pick an id** and never change it. It is the folder name and the key progress is saved under.
2. **`Shared/Games/<Id>/Info`** returns `name`, `tagline`, `hint`, `accent`, `order`, `maxStars` and
   `starsOf(save)`.
   `starsOf` must cope with an empty save. Stars from every game add up to unlock skins.
3. **`Shared/Games/<Id>/Client`** has `start(kit)` and returns `{ openMenu, close }`. `close` must stop the round
   and put everything away: the player is going to another game. Use only what is in the kit:

   | Kit | For |
   |---|---|
   | `kit.save`, `kit.assets`, `kit.stars()` | Progress, the game's folder in `Assets`, total stars |
   | `kit.phone.prepare(fn)` | Learn this phone's directions the first time. Call before every start |
   | `kit.phone.awaitFlat(fn)` / `.cancel()` | Wait for a flat phone / stop waiting. Call `cancel` in `openMenu` |
   | `kit.tilt.read()` / `.hasMotion()` / `.keysUsed` | Steering, sensor present, keyboard used |
   | `kit.newBall(position)` | The ball in the player's skin: `popUp`, `dropInto`, `push`, `getMood`... |
   | `kit.lift.available()` / `.listen` / `.listenForSpeed` + `.noteHit` / `.fastest` | Lifts, and how fast the phone is moving up |
   | `kit.effects` | Sounds (`knock`, `chime`...), confetti, `buzz()` |
   | `kit.showTray(shown)` | Hide the shared tray if the game doesn't use it. Always put it back |
   | `kit.ui` | `newMenuRow`, `newBar`, `newLabel`, `newButton`, `onlyIn`, `setMode`, `showMessage` |
   | `kit.showMenu()` | Show this game's menu page. `newMenuRow` rows go on that page only |
   | `kit.setBoards(boards, first)` | Describe the Top 10, or several with tabs |
   | `kit.setHelp(lines)`, `kit.showHelp(fn)` | What "How to play" says, and showing it the first time |
   | `kit.ui.addMessageMode(mode)` | Needed for a game's own results screen, so other games' buttons stay hidden |
   | `kit.newlyUnlockedSkins(starsBefore)` | Names of the skins just earned, or nil |
   | `kit.send(...)`, `kit.request(...)` | Talk to this game's referee |

4. **`Server/Games/<Id>`** (the referee) returns `newSave`, `mergeSave`, `onEvent`,
   `onRequest`, `boards` (`{}` if there are none) and `steps` (see "Seeing where players stop").
5. Run the checklist at the bottom.

The home screen makes a card for every game by itself.

**Experiments:** `TossTest`, `JumpCourse`, `RollTest` and `FeelTests`. Remove each once a real game replaces it.
`RollTest` rolls down a track seen from behind the ball. Each file in `Worlds` is a track and the place round it: its
sections, its looks, its light, the shape of the ground, and what stands and lives there. `RollTrack` lays the track and
`RollWorld` makes the place. Keep bends flat and change slope only on straights, or the ball hits small steps where the
pieces meet. To add a track, add a file to `Worlds` and its name to `RollSettings.tracks`.
- The place is made on the phone when it's picked, and `close()` puts the light and the empty ground back.
- The models are in `ReplicatedStorage.Assets.Roll`, in the Roblox place and **not in git**. They face -Z.
- Every surface has the same grip, whatever it looks like. Keep it that way, so that new looks don't change the feel.
- Phones: reuse a few models many times, and only cast shadows near the track. Both places stay under 350,000 triangles
  and 200 draw calls. Check `Stats.SceneTriangleCount` and `SceneDrawcallCount` in a playtest after adding things.
- `RollSounds` has every recording the tracks use, and each world picks from it in `sounds`. Recordings differ a lot in
  loudness: measure a new one with an `AudioAnalyzer` and set its `volume` to match. Phone speakers barely play anything
  below about 300 Hz, so choose higher recordings or speed low ones up.
- How loud a world's steady sounds are is in its `sounds`: `air`, and `rush` for the wind of going fast. Players found v75's
  too much, so keep them low. The bumps are the sounds they love.
- A barrier stands behind the start. A ball that's off the track anywhere for a second is put back (`offTrack`).
- `effects.finale` is the big finish for views from behind. `effects.celebrate` is the one for the tray.
- `TiltPicture` shows how to hold the phone: start tipped toward you, then tip forward. Any angle works, but not
  everyone finds that one by themselves.
- A game can set `ball.onHit` on a `RollingBall` to know what it touched and how hard.
Its Race button adds a computer's ball on a wider track. `RollRival` only decides how that ball tilts: it gets the same
pushes as the player, and the bumps are real physics. Its pace and its shoves are in `RollSettings.race`.

**Ghost races:** the Ghost button races the player's own best run on that track. Bests last for the visit; nothing is saved.
- Runs made Alone or against the ghost are recorded. Races against the computer's ball aren't, because that track is wider.
- `RollRecording` is the format: 10 positions a second, about 2.4 KB for 29 seconds. Never change what a version means.
- **Change a track's shape and its `layout` number in `Worlds` must go up**, or old ghosts will roll through the air.
- The clock starts when the player rolls off, and the ghost waits for that.
- Falls are part of the run: the clock keeps going, and the ghost falls and comes back where the player did.
  The gap display says "Ghost fell!" too, because the ghost may be out of sight.
- The gap compares times at the furthest point reached, so after a fall it grows until the lost ground is made up.
- `RollGhost` only draws. It's never solid and has no face or sound. Near the player's ball it fades a little and grows
  round it, because two balls in one place would hide it. Its look is in `RollSettings.ghost`.

**Feel tests:** `FeelTests` holds plain tests of ideas for the race plan, a file each: `DropTest` (a long, steep downhill) and
`PackTest` (five computer marbles), which `TestRoll` runs with `RollTest`'s track, place, sounds and pushes, `WakeTest` (learning the
phone's directions by playing) and `LobbyTest` (rolling around inside a giant
pinball machine to pick a game; `LobbyPlace` builds it and `ChunkyUI` has its buttons).
- They report nothing to the server. Keep it so, or they'd mix into the real tracks' charts.
- Flat ground tops out near 29 studs/s and a 22 degree slope near 116 (measured in Studio). Speed has to come from slopes.
- After real speed, leave 40 studs between rows of posts, or there's no time to steer.
- **Leaning bends:** a track section with `turn`, `radius` and `bank` leans in and can go downhill (`BankedBend` has the shape). At about
  95 studs/s a marble catches on the seams between small pieces and is thrown into the air, so what's seen there isn't solid. Each
  marble rolls on its own invisible, seamless piece that `BankFloor` moves along under it. Only `TestRoll` does that so far: a real
  track needs the same before it can have such a bend.
- **Bumps:** `BumpRules` adds a kick on top of the physics, which hardly moves a marble. Whoever drives into the other wins, and the
  other can hardly steer for half a second. Bumping someone off the track is meant to be a main strategy.
  Players found its force right in v93, so don't change it without a reason.
- **Flying off:** `FlyOff` makes the flight higher and slower than real. The camera and the race carry on. A close-up was tried in v93
  and taken out, because it broke up the action.
- **The lobby is a 3D place** seen from close behind the marble, as if it were an avatar. The pinball parts are mostly for show, with one
  gentle nudge from a bumper. Keep the ways to the portals clear, and keep tall things out from under the camera. A flat table seen
  from above was tried in v96 and looked 20 years out of date.
- **Buttons:** `ChunkyUI` is a first go at a new look (glossy, gold-edged, sinks when pressed). Only the lobby uses it so far.
- **Learning the phone:** `TipLearner` works out the axes from two tips. One tip the wrong way shows, because "away" is always a quarter
  turn to the left of "right". Two don't, so there must always be a check afterwards and a way to start over.
- **Tests seen from above:** use `PlainLight`. The usual noon light bleaches flat, smooth floors.
- **Checkpoints:** a section counts only once a marble has rolled 3 studs onto it (`RollCheckpoint`, also used by `RollTest`). Brushing
  past it while falling off a bridge doesn't.
- **Vibration:** the tests use `Effects.buzz(strength)`, so light bumps buzz less, and a light tick for every line crossed at speed.
- `PackDriver` works out a sensible speed from a track's slopes and bends, so it can drive any track. Its characters' paces
  (`SLOWEST`, `FASTEST`) set how hard the race is, and `CATCH_UP` how much it bends toward the player.
- The results show frames a second, because only a real phone can answer that.
- **Long races:** `LongRaces` runs the five courses in `FeelTests/Courses`. Each is a world like the ones in `RollTest/Worlds`, plus:
  - `difficulty` (the stars), and `rivalPace` to slow the computer marbles on easy courses.
  - `long = true`, which takes small things away while they're far off. A long course needs it to stay fast.
  - `raise`, to start higher up. Roblox destroys anything that falls below -500, and these tracks go down as much as 725 studs.
  - `boosts`, `movers` and `spinners` on straight sections (`RaceExtras`). A spinning bar leaves room to get past on both sides.
  - `ground = nil` for a course in the air.
- **Keep parts of a track 110 studs or more apart**, seen from above, or the ground of one rises over the other. Only a course without ground may
  cross itself.
- **Grass blades poke up through a track.** Use `LeafyGrass` beside it; it has none.
- **Animals need legs that move.** A model with `FrontLeg` and `BackLeg` parts gallops when it runs (see `pose` in `RollWorld`).
- Models for the courses are in the place, under `ReplicatedStorage.Assets.Roll`, not in git. Save the place after adding one.
- **The dungeon:** `DungeonTest` is a maze on two floors. `Dungeon/DungeonMap` has the floors as drawings (change the maze there) and
  `Dungeon/DungeonPlace` builds them. Its models are in `ReplicatedStorage.Assets.Dungeon`, in the place and not in git.
  - The floor overhead fades away while the marble is under it, and comes back halfway up the stairs.
  - A hole upstairs drops the marble onto the floor below, right under it, and play carries on. Keep the cell under every hole clear.
  - Stairs are far steeper than tilting can climb, so `STAIR_HELP` takes most of the slope away.
  - After changing a drawing, put the marble in every hole and check that it can still get out.

For a camera that looks at the ball from the side or from behind, set `ball.facing` toward the camera so its face shows.
`ball.popUp` takes the floor's height for games that aren't in the tray.

## Rules for saved progress

- Players' progress is the one thing we can't rebuild. When in doubt, don't touch it.
- `mergeSave` always keeps the better result, so an old copy can never erase a new one.
- Never rename or delete a saved field. Add new ones.
- Progress from a removed game (`Paddle`) stays in players' saves untouched. Never reuse that id.
- When a game is removed, its stars go too. Check that every skin can still be earned.
- The old top-level `best` and `bestRun` are still read, through the maze's `readLegacy`. Leave them.
- Never change a leaderboard's `store` name: the list would start again from nothing.
- Studio uses separate `_Studio` stores, so testing never touches real players.

## Rules for fairness

- The phone says what happened; the server decides whether to believe it.
- Time everything on the server too, and reject anything impossible.
- Ranked play is phone controls only. Reset `keysUsed` at the start and check it at the end.

## Seeing where players stop

`PlayerSteps` tells Roblox how far players get, and the Creator Hub draws it as funnels. Nothing is saved.

| Funnel | Steps | Split by |
|---|---|---|
| New players, once each | Joined, Picked a maze or track, Phone ready, Started rolling, Finished a maze or track, Started a different one | |
| `Maze`, every attempt | Picked, Started, Finished | Maze |
| `Roll`, every attempt | Picked, Started, Halfway, Finished | Track, and Alone, Race or Ghost |

- **Never renumber, rename or reuse a step.** The charts keep their history by number. Add new ones at the end.
- A new game's referee lists its `steps`, which must include "Started" and "Finished". It calls
  `context.beginAttempt(level)` when one is picked and `context.reachStep(level, step)` after checking each step.
- The server checks every step: in order, for something real, and not impossibly fast. Each player gets 12 attempts a minute.
- `RollSteps` does this for the Roll test. Its shortest allowed times suit 700-stud tracks: lower them for a shorter one.
- "Phone ready" includes players who skipped setup or didn't need it. Restarting a maze counts as a new attempt.
- Use funnels, not Roblox's progression events, which don't appear in any chart (January 2027). Ten funnels at most.
- Studio never sends analytics. Playtests print `[Steps]` lines instead. Charts take about a day after publishing.

## What we learned about phones

- **Phones disagree about which way is which.** The first Android phone and the first iPhone we tried
  reported different directions. Never assume; always go through `kit.phone.prepare`.
- Directions are remembered per player and per screen size, because Roblox doesn't say which device it is.
- Nobody finds a small calibrate link. Setup has to appear by itself.
- A tilted start feels like a broken game, so check for flat first and always offer "Start anyway".
- Lock the screen to portrait, or it rotates while you tilt.
- Flat is for games seen from above. For a view along the ground, let the player hold the phone how they like and make
  that "straight": `tilt.levelNow(false)` shortly after they tap Go. `true` would also tell the maze that angle is flat.
- Measure the screen with `kit.ui.fullScreenSize()`. The camera's own size leaves out the notch area.
- **Lift and toss games:** ask for a short, quick lift with both hands on the phone. Never ask for a throw,
  and never reward a harder movement beyond a gentle limit. On the first Android phone, comfortable lifts were 0.36 to 0.58 m/s and tilting never
  set one off, so `LiftDetector` counts anything from 0.28. The iPhone hasn't been tried yet.
- **A lift or a speed?** For "the player lifted", such as a jump, use `LiftInput.listen`. For "how fast was
  the phone moving when the ball landed", use `listenForSpeed`, `fastest(from, to)` and `noteHit` after each hit, and look a little either side
  of the moment (the paddle allows 0.15 s) so near misses still count. Its forgiveness is a first guess.
- Use `LiftInput` for lifts. It works out each phone's units and which way is up, and keeps checking.
- **People swing through a hit.** Tilt and lift are both still changing at the moment of impact, so read them a
  little after it as well. Reading the tilt only at impact made a full swing to the right go straight up.
- **Rolling has momentum, striking doesn't.** A rolling ball should take a moment to turn. A struck ball goes where
  the paddle points, whatever it was doing before.
- **Never trust a reading of the phone "at rest" without checking it was still.** One taken from a moving phone
  turned lifts upside down for the round, and the game then learned that as a fact about the phone (v38).
- **Anything learned about a phone must be able to be unlearned.** A wrong guess should cost a few lifts, not the visit.
- Test lift games with a phone that is already moving when the round starts, not only a still one.
- Roblox's newer motion controls can't be published yet (December 2026). When they can, only
  `TiltInput` should need to change.

## Rules for sharing the tray

- **Hidden isn't gone.** Every game's ball stays in the same tray, so anything hidden must also stop being
  solid. In v29 an invisible paddle ball blocked the maze ball. Use `ball.hide()` and `ball.popUp()`, which
  handle this, and destroy a game's own parts when the player leaves.

## Rules for being understood

- **Players read "marble", never "ball".** The code still says ball, and its names, saves and analytics stay that way.
- **A button says what a tap will do, not how things are now:** "Go to Beach" while in Winter, "Hide ghost" while it shows.
- Every game has a "How to play" page, in short plain sentences. It opens by itself before a player's first round.
- Say what counts for the Top 10, and what doesn't, wherever the Top 10 is shown.

## Look and feel

- **Keep the play area like the real world.** No aiming guides, rings or glows drawn on it. (The user, after v38: guide circles made it impossible to tell what was what.)
- Purple, yellow and chunky, like the artwork. Take colors from `kit.ui.colors`.
- The ball must stand out from every floor, wall and hole in every skin.
- Skins are data: add one to a pack in `SkinCatalog` and it appears in the picker and on the ball. Six fit in a pack.
  Original designs only, no characters that belong to someone.
- Every fall and every win gets a sound, a buzz and a face.

## Checklist before publishing

- [ ] Fake phone test: in Studio, set the `FakeGravity` attribute on Workspace from the client
- [ ] First-time setup on a simulated device the game hasn't seen
- [ ] Every level can be finished using tilt alone
- [ ] Losing, restarting and going back to the menu, including halfway through
- [ ] Play every other game and experiment first, then this one, without restarting: nothing is left in the way
- [ ] Leave and come back: progress, skin and phone directions are still there
- [ ] An existing player's old progress still loads
- [ ] The server refuses skipped, repeated and impossibly fast results
- [ ] It fits a phone with a notch, and a tablet
- [ ] No errors in the output
- [ ] Tried on a real Android phone and a real iPhone
