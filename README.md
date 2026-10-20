# Meadow Crossing — university game project

Godot **4.7.1**, GDScript, 2D Compatibility renderer. No add-ons required.

## Play Stage 1

1. Import `project.godot` in Godot.
2. Press **F6** with `Scenes/Main.tscn` open, or **F5** to run the project.
3. Move with **WASD**, **arrow keys**, or a **gamepad's left stick**.
4. Press **R** to return to the starting clearing.

This is the exploration foundation, not the finished game. Combat, chickens,
collectibles, hearts, exits, menus, audio, saves, and the other two levels are
deliberately left for later stages. The old coop is only an exit landmark for now.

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
- `Scenes/Actors/Player.tscn` — reusable cat, foot collider, animation, camera.
- `Scripts/Actors/player.gd` — movement, facing, spawn placement, camera limits.
- `Scenes/Levels/Level01.tscn` — terrain, bridge, fences, props, spawn marker.
- `Scripts/Levels/base_level.gd` — level title, bounds, and spawn reference.
- `Resources/World/meadow_tiles.tres` — shared tile atlases and collision shapes.
- `Resources/Player/cat_frames.tres` — four walking and four idle animations.
- `Scenes/UI/ExplorationHUD.tscn` — level title and control hints.
- `Tests/smoke_test.gd` — automated movement, collision, and map checks.
- `Tools/build_meadow.gd` — optional map-authoring tool; not used during play.

### Editing the map

Open `Scenes/Levels/Level01.tscn`. Select a `TileMapLayer` to paint tiles, or move
props under `Props`. Keep `SpawnPoint` on clear ground and leave the bridge and
orchard gate unobstructed. `WaterBackground` is decorative; `WaterCollisions`
contains the solid water tiles. Remove a collision tile wherever a new crossing
should be possible. Physics layers are named in Project Settings.

The initial scene was baked by the authoring tool so it does not regenerate
when you play. **Do not rerun the tool after editing the map unless you intend
to replace those edits.**

## Checks

Using the path to your Godot executable in place of `godot`:

```text
godot --headless --path . --editor --import
godot --headless --path . --script Tests/smoke_test.gd
godot --headless --path . --quit-after 120
```

The optional, destructive map rebuild command is:

```text
godot --headless --path . --script Tools/build_meadow.gd
```

Existing artwork remains under `Assets`; no original images are modified.
Check the asset packs' licenses and add the required credits before submission.
