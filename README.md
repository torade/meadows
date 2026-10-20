# Meadow Crossing — university game project

Godot **4.7.1**, GDScript, 2D Compatibility renderer. No add-ons required.

## Play Stage 3

1. Import `project.godot` in Godot.
2. Press **F5** to open the level picker. Only the first map is unlocked initially.
3. Choose **PLAY**, collect the golden key, and interact with the coop door to
   finish the map. Eggs are optional.
4. Choose **NEXT LEVEL** to continue with your surviving hearts, or return to
   **LEVEL SELECT** to replay an unlocked map. Clearing level three wins the game.
5. Finished maps show their best time, highest egg count, clear count, and **TOP 10**.

The game opens **maximized in a normal window**, not fullscreen. You can restore
or resize it using the title-bar controls. If Godot embeds the game inside the
editor, pop the preview out into its own window to use the larger window size.

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Move in eight directions | WASD or arrows | Left stick |
| Aim | Mouse; movement direction if no mouse aiming | Right stick |
| Fire (hold for repeated shots) | Left click or Space | Right trigger or right shoulder |
| Use the exit when nearby | E | A / bottom face button |
| Restart the whole attempt | R | Back / Select |
| Return to level select (abandons the attempt) | Esc | Start |
| Select the focused retry button | Enter / Space / click | A / bottom face button |
| Navigate menu buttons | Arrows / Tab | D-pad / left stick |

### Gameplay rules

- The cat starts with **three hearts**. Chicken contact costs one heart and grants
  **1.1 seconds of protection**, shown by blinking, plus a small collision-safe
  knockback. Hearts do not regenerate automatically.
- **Chickens** patrol near their nests, chase visible nearby players, and
  return home when the player escapes or leads them too far. A grid pathfinder
  built from actual collision shapes routes them around fences and over the bridge.
- Chickens take **two laser hits** in levels one and two, **three** in level three.
  Lasers have unlimited ammunition, a short
  firing cooldown, and a limited range. Solid terrain stops shots.
- Eggs can be collected once per attempt: **20 / 24 / 28** across the three maps.
  There is no shop or spendable egg bank yet; records track eggs per completed run.
- Picking up the key changes the objective and unlocks the coop. Stand in the
  marked area just below its door and press the interaction button.
- At zero hearts, a retry screen appears. Retrying rebuilds the **current map**
  with three hearts, restored enemies and pickups, and zeroed time/eggs/kills.
  R / Back performs the same full restart; it is no longer a free teleport.
- The result screen shows time, eggs, defeated chickens, surviving hearts, and
  whether you set a new best time. Clearing a map permanently unlocks the next.
- **NEXT LEVEL** carries your remaining hearts forward. Starting/replaying from
  level select always gives three hearts. Retrying never sends you to level one.

All three maps and the campaign victory screen now work. Settings/pause menus,
music/SFX, adaptive music, lighting, and shaders remain for the next stages.
The save schema already preserves music/SFX volume values for the settings UI.

## Campaign and difficulty

| Level | Map | Size (tiles) | Chickens | Chase speed | Hits to defeat |
| --- | --- | --- | --- | --- | --- |
| 1 | Meadow Crossing | 64 × 44 | 5 | 56 | 2 |
| 2 | Riverbend Grove | 72 × 48 | 7 | 62 | 2 |
| 3 | Bramble Watch | 80 × 52 | 9 | 68 | 3 |

- **Meadow Crossing:** find the northwest orchard key, then cross east to the coop.
- **Riverbend Grove:** use the western bridge to head north, cross the northern
  bridge east, and go south to the fruit-grove key. Return north over the eastern
  bridge to reach the coop. There is no shortcut across the southern river.
- **Bramble Watch:** head north through the bridges and courtyard gates to the
  northeast key. Return south and cross east to the final coop. Faster, tougher
  guards defend the longer route. Detection ranges also increase across maps.

## Saves and records

Progress auto-saves after each successful clear to `user://meadows_save.json`.
On Windows this is normally:

```text
%APPDATA%\Godot\app_userdata\GameDevProject\meadows_save.json
```

The versioned JSON stores unlocked maps, clears per map, fastest times, most eggs,
and the ten fastest successful runs per map (with eggs, kills, and remaining
hearts). Equal times rank higher egg counts first, then higher chicken defeats.
The best egg count is independent of the top-ten time list. Failed/abandoned
attempts do not create records. Selecting a map does not reset saved records.

Writes use a temporary file and keep the previous valid save as `.bak`. An
unreadable primary can recover from that backup. Invalid/missing data falls back
safely, and loading never deletes the original files. A save failure is reported
on-screen; progress still works in memory for that session. This is **not** a
mid-level save system: the key, eggs, timer, current health, and enemy positions
are not resumed after closing the game.

## First map

`Scenes/Levels/Level01.tscn` is an editable, hand-laid-out 64 × 44 tile meadow
(1024 × 704 world pixels). Follow the path east and north, cross the river at the
wooden bridge, and continue to the old coop. The orchard has a three-tile gate on
its southern side. Water, fences, tree trunks, rocks, and the coop are solid;
flowers and grass are not. The cat can walk behind tree canopies.

The game uses a 640 × 360 logical layout and starts maximized, with 1280 × 720
as its restored window size. Canvas items render at the actual window resolution
with nearest-neighbor filtering. At 1280 × 720, the camera's 1.5× zoom draws each
world-art pixel as 3 × 3 screen pixels. Integer window scaling keeps the HUD
crisp and adapts to the available screen space. The camera still shows approximately 427 × 240
world pixels, follows in the physics update without easing, and stays within the
map. Walking animations run at 10 fps; movement speed remains 80 world pixels/s.
There is no motion-blur effect. The Compatibility renderer supports the planned
2D lighting and shaders without needing the original Forward+ renderer.

## Project layout

- `Scenes/Main.tscn` — composes the level, player, and exploration HUD.
- `Scripts/main.gd` — loads the selected map; attempt lifecycle, combat, saves, and transitions.
- `Scenes/UI/LevelSelect.tscn` — launch screen, map locks, best records, and TOP 10 overlay.
- `Scripts/Progress/level_catalog.gd` — ordered map definitions and difficulty descriptions.
- `Scripts/Progress/progress_store.gd` — `Progress` autoload; validated atomic saves and session selection.
- `Scenes/Actors/Player.tscn` — reusable cat, foot collider, blaster, animation, camera.
- `Scripts/Actors/player.gd` — movement, aiming, firing, health, and camera limits.
- `Scenes/Actors/Chicken.tscn` — animated enemy, foot collider, contact and laser hitboxes.
- `Scripts/Actors/chicken.gd` — idle/patrol/chase/return/dead state machine.
- `Scenes/Combat/Laser.tscn` — swept-ray projectile, with range and lifetime limits.
- `Scenes/Levels/Level01.tscn` — terrain, bridge, fences, props, spawn marker.
- `Scenes/Levels/MeadowGameplay.tscn` — editable chicken, nest, egg, key, exit placements.
- `Scenes/Levels/Level02.tscn`, `Level03.tscn` — distinct editable later-map terrain.
- `Scenes/Levels/Gameplay02.tscn`, `Gameplay03.tscn` — later-map enemies and collectibles.
- `Scripts/Levels/base_level.gd` — level metadata, collision-sampled navigation, and visibility.
- `Scenes/Gameplay/` — reusable pickups and interactive exit.
- `Resources/World/meadow_tiles.tres` — shared tile atlases and collision shapes.
- `Resources/Player/cat_frames.tres` — four walking and four idle animations.
- `Scenes/UI/ExplorationHUD.tscn` — objectives, hearts, items, timer, hints, and result/retry UI.
- `Tests/smoke_test.gd` — automated movement, collision, and map checks.
- `Tests/gameplay_test.gd` — combat, AI, collectibles, death, restart, and completion checks.
- `Tests/playthrough_test.gd` — full three-map input-driven campaign with all enemies active.
- `Tests/progression_test.gd` — all-map connectivity, unlocks, transitions, menus, and disk save/recovery.
- `Tools/build_meadow.gd` — optional map-authoring tool; not used during play.
- `Tools/build_later_levels.gd` — optional authoring tool for levels two and three only.

### Editing the map

Open `Scenes/Levels/Level01.tscn`. Select a `TileMapLayer` to paint tiles, or move
props under `Props`. Keep `SpawnPoint` on clear ground and leave the bridge and
orchard gate unobstructed. `WaterBackground` is decorative; `WaterCollisions`
contains the solid water tiles. Remove a collision tile wherever a new crossing
should be possible. Physics layers are named in Project Settings.

Open `Scenes/Levels/MeadowGameplay.tscn` to edit gameplay placements independently
of terrain. Keep chicken homes and collectible centers on clear ground. Moving a
chicken should also move its matching nest sprite. Enemy navigation is rebuilt
from the edited map automatically when an attempt begins.

The later maps use `Level02.tscn` / `Level03.tscn` and their corresponding
`Gameplay02.tscn` / `Gameplay03.tscn`. Map metadata controls key hints and objectives,
so each map uses its own route instructions rather than the first map's text.

The initial scene was baked by the authoring tool so it does not regenerate
when you play. **Do not rerun the tool after editing the map unless you intend
to replace those edits.**

## Checks

Using the path to your Godot executable in place of `godot`:

```text
godot --headless --path . --editor --import
godot --headless --path . --fixed-fps 60 --script Tests/smoke_test.gd
godot --headless --path . --fixed-fps 60 --script Tests/gameplay_test.gd
godot --headless --path . --fixed-fps 60 --script Tests/playthrough_test.gd
godot --headless --path . --fixed-fps 60 --script Tests/progression_test.gd
godot --headless --path . --quit-after 120
```

Tests install an in-memory progress store; save/recovery tests use a uniquely
named directory under `%LOCALAPPDATA%\Temp\opencode`. They never write gameplay
results to your real save file or unlock your real campaign.

The optional, destructive first-map rebuild command is:

```text
godot --headless --path . --script Tools/build_meadow.gd
```

Later-map rebuilding is guarded against accidental overwrites. After backing up
any editor changes, explicitly opt in with:

```text
godot --headless --path . --script Tools/build_later_levels.gd -- --overwrite
```

Existing artwork remains under `Assets`; no original images are modified.
Check the asset packs' licenses and add the required credits before submission.
