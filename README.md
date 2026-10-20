# Meadow Crossing — university game project

Godot **4.7.1**, GDScript, 2D Compatibility renderer. No add-ons required.

## Play Stage 2

1. Import `project.godot` in Godot.
2. Press **F6** with `Scenes/Main.tscn` open, or **F5** to run the project.
3. Find the **golden key inside the orchard** in the northwest.
4. Cross the river at the bridge, reach the **old coop in the northeast**, and
   interact with the door to finish the map. Eggs are optional.

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Move in eight directions | WASD or arrows | Left stick |
| Aim | Mouse; movement direction if no mouse aiming | Right stick |
| Fire (hold for repeated shots) | Left click or Space | Right trigger or right shoulder |
| Use the exit when nearby | E | A / bottom face button |
| Restart the whole attempt | R | Back / Select |
| Select the focused retry button | Enter / Space / click | A / bottom face button |

### Gameplay rules

- The cat starts with **three hearts**. Chicken contact costs one heart and grants
  **1.1 seconds of protection**, shown by blinking, plus a small collision-safe
  knockback. Hearts do not regenerate automatically.
- **Five chickens** patrol near their nests, chase visible nearby players, and
  return home when the player escapes or leads them too far. A grid pathfinder
  built from actual collision shapes routes them around fences and over the bridge.
- Each chicken takes **two laser hits**. Lasers have unlimited ammunition, a short
  firing cooldown, and a limited range. Solid terrain stops shots.
- **Twenty eggs** can be collected once per attempt. There is no shop yet.
- Picking up the key changes the objective and unlocks the coop. Stand in the
  marked area just below its door and press the interaction button.
- At zero hearts, a retry screen appears. Retrying rebuilds the **current map**
  with three hearts, restored enemies and pickups, and zeroed time/eggs/kills.
  R / Back performs the same full restart; it is no longer a free teleport.
- The result screen shows time, eggs, defeated chickens, and surviving hearts.
  Completion emits a summary including remaining hearts, ready for Stage 3's
  level manager to carry into the next map.

Only the first map exists at this stage. Completing it shows results and offers
a replay; it does **not** load a nonexistent second map. Additional maps, saved
records/unlocks, main/settings/pause menus, music/SFX, lighting, and shaders remain
for the next stages. Results currently last only for the active attempt.

## First map

`Scenes/Levels/Level01.tscn` is an editable, hand-laid-out 64 × 44 tile meadow
(1024 × 704 world pixels). Follow the path east and north, cross the river at the
wooden bridge, and continue to the old coop. The orchard has a three-tile gate on
its southern side. Water, fences, tree trunks, rocks, and the coop are solid;
flowers and grass are not. The cat can walk behind tree canopies.

The game renders at 640 × 360, opens at 1280 × 720, and uses nearest-neighbor
filtering and integer window scaling for crisp pixel art. The camera is zoomed
2× and stays within the map. The Compatibility renderer supports the planned
2D lighting and shaders without needing the original Forward+ renderer.

## Project layout

- `Scenes/Main.tscn` — composes the level, player, and exploration HUD.
- `Scripts/main.gd` — attempt lifecycle, inventory, combat wiring, and completion.
- `Scenes/Actors/Player.tscn` — reusable cat, foot collider, blaster, animation, camera.
- `Scripts/Actors/player.gd` — movement, aiming, firing, health, and camera limits.
- `Scenes/Actors/Chicken.tscn` — animated enemy, foot collider, contact and laser hitboxes.
- `Scripts/Actors/chicken.gd` — idle/patrol/chase/return/dead state machine.
- `Scenes/Combat/Laser.tscn` — swept-ray projectile, with range and lifetime limits.
- `Scenes/Levels/Level01.tscn` — terrain, bridge, fences, props, spawn marker.
- `Scenes/Levels/MeadowGameplay.tscn` — editable chicken, nest, egg, key, exit placements.
- `Scripts/Levels/base_level.gd` — level metadata, collision-sampled navigation, and visibility.
- `Scenes/Gameplay/` — reusable pickups and interactive exit.
- `Resources/World/meadow_tiles.tres` — shared tile atlases and collision shapes.
- `Resources/Player/cat_frames.tres` — four walking and four idle animations.
- `Scenes/UI/ExplorationHUD.tscn` — objectives, hearts, items, timer, hints, and result/retry UI.
- `Tests/smoke_test.gd` — automated movement, collision, and map checks.
- `Tests/gameplay_test.gd` — combat, AI, collectibles, death, restart, and completion checks.
- `Tests/playthrough_test.gd` — full input-driven route with all enemies active.
- `Tools/build_meadow.gd` — optional map-authoring tool; not used during play.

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
godot --headless --path . --quit-after 120
```

The optional, destructive map rebuild command is:

```text
godot --headless --path . --script Tools/build_meadow.gd
```

Existing artwork remains under `Assets`; no original images are modified.
Check the asset packs' licenses and add the required credits before submission.
