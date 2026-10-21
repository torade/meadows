# Meadow Crossing — university game project

Godot **4.7.1**, GDScript, 2D Compatibility renderer. No add-ons required.

## Play the four-level campaign

1. Import `project.godot` in Godot.
2. Press **F5** to open the level picker. Only the first map is unlocked initially.
3. Choose **PLAY**, collect the golden key, and interact with the coop door to
   finish the map. Eggs are optional.
4. Choose **NEXT LEVEL** to continue with your surviving hearts, or return to
   **LEVELS** to replay an unlocked map. Clearing level four wins the game.
5. Finished maps show their best time, highest egg count, clear count, and **TOP 10**.

The game opens **maximized in a normal window**, not fullscreen. You can restore
or resize it using the title-bar controls. If Godot embeds the game inside the
editor, pop the preview out into its own window to use the larger window size.

Each map's mission instructions stay on screen until you click **OK** (or use
Enter / Space / gamepad A on the focused button). They then fade out over 0.25
seconds. Key-found route instructions work the same way. Gameplay, projectiles,
damage protection, and the level timer are paused while reading and fading.
Only the small level-name/status panels and compact **VOL** / **MENU** buttons remain during exploration; controls
are shown in the instruction card rather than a permanent full-width HUD strip.
Gameplay HUD text is reduced from 14 to 10, with smaller icons and panel padding.
Brief damage notifications and nearby-door prompts still appear when relevant.

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Move in eight directions | WASD or arrows | Left stick |
| Aim | Mouse; movement direction if no mouse aiming | Right stick |
| Fire (hold for repeated shots) | Left click or Space | Right trigger or right shoulder |
| Use the exit when nearby | E | A / bottom face button |
| Restart the whole attempt | R | Back / Select |
| Open / close the pause menu | Esc / MENU button | Start |
| Audio settings (pauses gameplay) | F1 / VOL button | Y / top face button |
| Select the focused retry button | Enter / Space / click | A / bottom face button |
| Navigate menu buttons | Arrows / Tab | D-pad / left stick |

### Gameplay rules

- The cat starts with **three hearts**. Chicken contact costs one heart and grants
  **1.1 seconds of protection**, shown by blinking, plus a small collision-safe
  knockback. Hearts do not regenerate automatically.
- **Chickens** patrol near their nests, chase visible nearby players, and
  return home when the player escapes or leads them too far. A grid pathfinder
  built from actual collision shapes routes them around fences and over the bridge.
- Chickens take **two laser hits** in levels one and two, **three** in levels three and four.
  Lasers have unlimited ammunition, a short
  firing cooldown, and a limited range. Solid terrain stops shots.
- Chicken sprites and shadows are **10% larger**, and world egg sprites/shadows
  are **30% smaller**. Foot colliders, hitboxes, and pickup radii are unchanged.
- Eggs can be collected once per attempt: **20 / 24 / 28 / 32** across the four maps.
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

All four maps, the campaign victory screen, positional chicken audio, health-adaptive
music, saved audio settings, pause navigation, dynamic nighttime lighting, and
water/fog shaders now work.

## Pause and navigation

During a level, **Esc**, gamepad **Start**, or **MENU** opens a menu with exactly
three actions:

- **Settings** opens the existing saved audio controls. Closing them returns to
  the pause menu, keeping gameplay and music paused.
- **Levels** shows the same campaign cards, locks, records, and TOP 10 as the
  launch screen. Browsing does not discard the current attempt. **BACK TO MENU**
  or Esc / gamepad B returns to the pause menu; **PLAY** deliberately starts the
  selected map fresh with three hearts. Newly earned unlocks/records refresh here.
- **Resume** continues the current level without reloading. Pressing **Esc again**
  (or Start / B) does the same thing from the pause menu.

Player/enemy movement, lasers, damage protection, the record timer, music, and
ongoing sound effects pause throughout navigation. Your position, hearts, eggs,
key, and enemies remain unchanged. Instruction cards still require OK; returning
from pause never skips them. Results remain results rather than resuming a
finished attempt. Their explicit **LEVELS** button opens the main picker.

Esc goes back one screen at a time: settings/rankings → levels (if opened there)
→ pause menu → current level. The direct **VOL / F1 / Y** shortcut still returns
to the screen that opened it. Keyboard/gamepad focus stays within each modal.

## Audio and settings

- `Assets/Audio/chicken.wav` plays as occasional calls from each chicken, with
  staggered timing and a slight pitch variation. Calls fade with distance and are
  silent beyond **160 world pixels** (10 tiles). The listener follows the cat,
  even when the camera reaches an edge of the map.
- `Assets/Audio/chicken_die.wav` plays once at the kill location when a chicken
  dies. It belongs to the level's effects container rather than the deleted
  chicken, so the recording is not cut off. It has a longer positional range.
- `Assets/Audio/flowerbed_fields_background.wav` loops during active gameplay.
  Its persistent player **pauses**, rather than restarts, in level selection,
  the pause menu, settings, instruction cards, and results. Continuing play resumes the same track.
- The two chicken recordings are imported as mono one-shots for spatial playback;
  the music retains stereo and is imported as a loop. **Original WAV files are
  not modified.** Base gains compensate for the very quiet cluck and much louder
  death recording. A master limiter protects against overlapping peaks.
- Music adapts to health: **3 hearts = 1.00×**, **2 hearts = 1.10×**, and
  **1 heart = 1.20×** playback speed. Changes blend at 0.10× per second (up to
  two seconds for the full range), without restarting the track or raising its
  volume. Speeding up the existing recording also raises its pitch slightly.
  Only the music changes; sound effects retain their normal playback speeds.
  Tempo blending freezes alongside playback in menus/instructions/results. A retry
  or fresh level selection resets to normal; NEXT LEVEL uses the carried hearts.

Open **SETTINGS** in the level picker, or use the compact **VOL** button / **F1** /
gamepad **Y** during play. The panel provides **Master**, **Background music**,
**All sound effects**, **Chicken calls**, and **Chicken deaths** sliders. Changes
apply immediately; **SAVE & CLOSE** (or Esc / gamepad B) saves them to the existing
progress file. Master scales all audio; All sound effects scales both chicken
categories. Zero percent truly mutes a category. Keyboard arrows, D-pad, and mouse
input all work. Gameplay and its timer are paused while adjusting settings.

Fresh-save defaults are Master 80%, music 70%, SFX 100%, calls 80%, and deaths 80%.
Existing saved music/SFX preferences are preserved, with defaults supplied only
for new categories. Audio bus routing is editable in `default_bus_layout.tres`.

## Campaign and difficulty

| Level | Map | Size (tiles) | Chickens | Chase speed | Hits to defeat |
| --- | --- | --- | --- | --- | --- |
| 1 | Meadow Crossing | 64 × 44 | 5 | 56 | 2 |
| 2 | Riverbend Grove | 72 × 48 | 7 | 62 | 2 |
| 3 | Bramble Watch | 80 × 52 | 9 | 68 | 3 |
| 4 | Moonlit Hollow (night) | 88 × 58 | 12 | 72 | 3 |

- **Meadow Crossing:** find the northwest orchard key, then cross east to the coop.
- **Riverbend Grove:** use the western bridge to head north, cross the northern
  bridge east, and go south to the fruit-grove key. Return north over the eastern
  bridge to reach the coop. There is no shortcut across the southern river.
- **Bramble Watch:** head north through the bridges and courtyard gates to the
  northeast key. Return south and cross east to the eastern coop. Faster, tougher
  guards defend the longer route. Detection ranges also increase across maps.
- **Moonlit Hollow:** follow torchlit western bridges north, then cross east to
  the northeast courtyard key. Return south, cross east to the middle bridge,
  head west to the last bridge, and finish at the southeast coop. Six crossings,
  twelve faster patrols, and reduced visibility make this the final challenge.

The picker uses a two-column scrolling grid so all four maps remain readable at
the minimum window size. Mouse wheel, keyboard, and gamepad work; focusing a card
automatically scrolls it into view. Both the launch and paused pickers share it.

## Night lighting and shader effects

Level four enables `nighttime` on the shared level script. The first three maps
remain daytime maps. Your torch uses the supplied `Assets/torch_anim.png` (four
16 × 16 frames at 8 fps), follows the cat, and swaps sides when facing left.
Twenty-one fixed torches mark crossings, junctions, and the key/exit areas.

- **Dynamic lighting:** blue `CanvasModulate` ambient darkness plus warm
  `PointLight2D` pools. The carried light moves with the player; independently
  phased flicker changes every torch's energy over time. Trees, rocks, fences,
  and the coop use `LightOccluder2D` shadows. The carried light's ~154-pixel radius
  exceeds night patrol detection (116 pixels), keeping threats readable.
- **Water shimmer:** `Shaders/water_shimmer.gdshader` adds moving world-space
  ripple highlights to water in **all levels**. It changes color rather than
  distorting atlas UVs, preserving pixel edges, shoreline geometry, and bridges.
- **Night-only fog:** `Shaders/night_fog.gdshader` blends two drifting procedural
  noise scales into a subtle blue haze, thinning around the cat's torch. Fog is
  world-anchored, not attached to the screen, and never covers menus or the HUD.
- **Pause integration:** water/fog clocks, light flicker, and flame animations
  freeze in instructions, menus, settings, and results, then continue on Resume.
  Leaving a night map removes its darkness, lights, fog, and shadows.

These provide separate assignment evidence: lighting varies across space/time,
and two actual custom canvas shaders improve the environmental presentation.
All effects work with the existing **Compatibility** renderer; no Forward+,
screen-reading distortion, or additional art packs are required.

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
Older saves with a valid level-three clear automatically unlock Moonlit Hollow,
preserving existing records and settings. Merely reaching level three does not.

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
There is no motion-blur effect. The Compatibility renderer supports the implemented
2D lighting and shaders without needing the original Forward+ renderer.

## Project layout

- `Scenes/Main.tscn` — composes the level, player, and exploration HUD.
- `Scripts/main.gd` — loads the selected map; attempt lifecycle, combat, saves, and transitions.
- `Scenes/UI/LevelSelect.tscn` — launch screen, map locks, best records, and TOP 10 overlay.
- `Scripts/Progress/level_catalog.gd` — ordered map definitions and difficulty descriptions.
- `Scripts/Progress/progress_store.gd` — `Progress` autoload; validated atomic saves and session selection.
- `Scripts/Audio/game_audio.gd` — `GameAudio` autoload; persistent music, mixer volumes, and death cues.
- `Scenes/UI/AudioSettings.tscn` — reusable, saved volume panel for menus and gameplay.
- `default_bus_layout.tres` — Master, Music, SFX, ChickenCalls, and ChickenDeaths buses.
- `Scenes/Actors/Player.tscn` — reusable cat, foot collider, blaster, animation, camera.
- `Scripts/Actors/player.gd` — movement, aiming, firing, health, and camera limits.
- `Scenes/Actors/Chicken.tscn` — animated enemy, foot collider, contact and laser hitboxes.
- `Scripts/Actors/chicken.gd` — idle/patrol/chase/return/dead state machine.
- `Scenes/Combat/Laser.tscn` — swept-ray projectile, with range and lifetime limits.
- `Scenes/Levels/Level01.tscn` — terrain, bridge, fences, props, spawn marker.
- `Scenes/Levels/MeadowGameplay.tscn` — editable chicken, nest, egg, key, exit placements.
- `Scenes/Levels/Level02.tscn`, `Level03.tscn` — distinct editable later-map terrain.
- `Scenes/Levels/Gameplay02.tscn`, `Gameplay03.tscn` — later-map enemies and collectibles.
- `Scenes/Levels/Level04.tscn`, `Gameplay04.tscn` — editable nighttime terrain, torches, and final-map encounters.
- `Scripts/Levels/base_level.gd` — level metadata, collision-sampled navigation, and visibility.
- `Scripts/World/level_environment.gd` — level-scoped shader clocks, ambient darkness, carried light, and occluders.
- `Scenes/World/Torch.tscn`, `Scripts/World/torch.gd` — reusable animated/flickering torch.
- `Resources/World/warm_light.tres` — soft radial light falloff texture.
- `Shaders/` — water shimmer and night-only drifting fog canvas shaders.
- `Scenes/Gameplay/` — reusable pickups and interactive exit.
- `Resources/World/meadow_tiles.tres` — shared tile atlases and collision shapes.
- `Resources/Player/cat_frames.tres` — four walking and four idle animations.
- `Scenes/UI/ExplorationHUD.tscn` — objectives, hearts, items, timer, hints, and result/retry UI.
- `Tests/smoke_test.gd` — automated movement, collision, and map checks.
- `Tests/gameplay_test.gd` — combat, AI, collectibles, death, restart, and completion checks.
- `Tests/playthrough_test.gd` — full four-map input-driven campaign with all enemies active.
- `Tests/progression_test.gd` — all-map connectivity, unlocks, transitions, menus, and disk save/recovery.
- `Tests/presentation_test.gd` — sprite proportions, compact HUD, real GUI OK clicks, fade, and reading-time pause checks.
- `Tests/audio_test.gd` — spatial cues, music pause/resume, live sliders, input, saved volumes, and older-save compatibility.
- `Tests/pause_test.gd` — real MENU/Esc input, preserved attempts, nested settings/levels/rankings, focus, and results.
- `Tests/adaptive_music_test.gd` — health-driven speed ramps, paused blends, retries, carried hearts, and unchanged mixer levels.
- `Tests/nighttime_test.gd` — lighting, fog/water shaders, old-save unlocks, scrolling picker, night/day transitions, and real rendered-pixel checks.
- `Tools/build_meadow.gd` — optional map-authoring tool; not used during play.
- `Tools/build_later_levels.gd` — optional authoring tool for levels two and three only.
- `Tools/build_night_level.gd` — optional guarded authoring tool for level four only.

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

The later maps use `Level02.tscn` / `Level03.tscn` / `Level04.tscn` and their corresponding
`Gameplay02.tscn` / `Gameplay03.tscn` / `Gameplay04.tscn`. Map metadata controls key hints and objectives,
so each map uses its own route instructions rather than the first map's text.
Night torches are editable instances under `Level04/Props`. Edit the ambient color,
carried light, or fog parameters in `Scripts/World/level_environment.gd`; edit
torch light radius/color and flame animation in `Scenes/World/Torch.tscn`.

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
godot --headless --path . --fixed-fps 60 --script Tests/presentation_test.gd
godot --headless --path . --fixed-fps 60 --script Tests/audio_test.gd
godot --headless --path . --fixed-fps 60 --script Tests/pause_test.gd
godot --headless --path . --fixed-fps 60 --script Tests/adaptive_music_test.gd
godot --headless --path . --fixed-fps 60 --script Tests/nighttime_test.gd
godot --headless --path . --quit-after 120
```

Tests install an in-memory progress store; save/recovery tests use a uniquely
named directory under `%LOCALAPPDATA%\Temp\opencode`. They never write gameplay
results to your real save file or unlock your real campaign.

Audio/settings tests also use isolated saves. Headless tests exercise transport
state without starting inaudible WAV voices on Godot's Dummy audio driver. To
exercise actual playback and view the panel, run `Tests/audio_test.gd` without
`--headless`; optional `-- --capture-dir=<folder>` saves rendered UI previews.
Run `Tests/nighttime_test.gd` without `--headless` to compile/render both shaders
and verify that actual water/fog pixels change over time. The same capture option
saves daytime water, night spawn/bridge, pause, four-map picker, and victory previews.

The optional, destructive first-map rebuild command is:

```text
godot --headless --path . --script Tools/build_meadow.gd
```

Later-map rebuilding is guarded against accidental overwrites. After backing up
any editor changes, explicitly opt in with:

```text
godot --headless --path . --script Tools/build_later_levels.gd -- --overwrite
```

The night map has a separate guarded builder; it never rebuilds levels 1–3:

```text
godot --headless --path . --script Tools/build_night_level.gd -- --overwrite
```

Existing artwork remains under `Assets`; no original images are modified.
Check the asset packs' licenses and add the required credits before submission.
