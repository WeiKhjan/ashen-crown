# 灰冠纪 · Ashen Crown

An original 3D tactics RPG made entirely in Godot 4.6: Q版 (chibi) characters in a
European medieval world, and every fight played out right on the map — no separate battle screen.

- **Turn-based grid battles**: move, attack, skills, items, counterattacks, flanking and high ground,
  terrain cover, weapon match-ups, status effects.
- **On-map combat**: the camera pushes in and the figures swing, shoot, cast, flinch and fall where they stand.
- **Eight heroes, each with their own promotion tree**: a choice at level 7 and another at level 13, four final
  classes per hero and 32 in all, each with its own skills, traits and outfit.
- **Eight chapters** with dialogue, mid-battle events and reinforcements, four kinds of victory
  (rout, defeat the leader, reach a point, hold out), a camp with equipment and a merchant, and two endings.
- **A theme for every chapter**: each battle has its own music, from the misty forest to the throne room.
- **Characters built in code**: one rigged body dressed in layered cloth, mail, plate and fur
  per class, rank and side, so a promotion changes how a hero looks.

## Screens

| | |
|---|---|
| ![Title](docs/ui_title.jpg) | ![Movement and terrain preview](docs/s1_move_route.jpg) |
| ![Commands](docs/s1_move_menu.jpg) | ![Combat on the map](docs/s1_attack_2.jpg) |
| ![Thunder strike](docs/s4_thunder.jpg) | ![Camp on mobile](docs/ui_camp.jpg) |
| ![Promotion previews](docs/ui_path.jpg) | ![Promotion tree](docs/ui_tree.jpg) |

## Play

Installers for **Windows** and **Android**, and an unsigned package for **iOS**, are on this repository's
Releases page. To make a new release, raise `packaging/VERSION`
and push to `main`; the workflow fills in the other version numbers.

To work on the game, open the folder in **Godot 4.6** and press Play.

| | |
|---|---|
| Click / tap a hero | select, hover a blue tile to preview the route and terrain bonuses, then click to move |
| Menu | attack, skill, item, wait |
| Click an enemy | see how far it can reach |
| Drag | pan the camera |
| Wheel / pinch | zoom |
| Q / E | turn the camera |
| Right click / Esc / 取消 / Android back | step back |
| Space | end the turn |

## Layout

| Path | What |
|---|---|
| `data/` | The whole game as JSON: classes, skills, items, heroes, stages, story. See `data/README.md`. |
| `scripts/rules.gd`, `field.gd`, `ai.gd` | The rules: stats, damage, movement, enemy AI. No rendering. |
| `scripts/battle.gd` | One battle: turns, orders, on-map combat, events. |
| `scripts/board.gd` | Builds the 3D battlefield from a stage's tile map. |
| `scripts/chibi.gd`, `looks.gd` | The Q版 figures and their wardrobe. |
| `scripts/hud.gd`, `camp.gd`, `title.gd`, `story.gd`, `main.gd` | Screens and game flow. |
| `tests/` | `autoplay` plays every stage AI-against-AI without a window; `*_shot` scenes take screenshots. |
| `tools/validate.py` | Checks the data files. |

## Checks

```sh
python3 tools/validate.py
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/presentation.tscn  # motion, release cues and effect cleanup
godot --headless --fixed-fps 60 --path . res://tests/presentation.tscn -- --phone
godot --headless --path . res://tests/orders.tscn     # drives a battle through the player's controls
godot --headless --path . res://tests/autoplay.tscn   # every stage, AI against AI
godot --headless --path . -- --auto                    # the whole game from new game to ending
```

For a visual check with Xvfb and software Vulkan, set `VK_ICD_FILENAMES` to the
Lavapipe ICD on your machine. The following examples capture the route, run and
command menu, a thunder cast and two mobile promotion screens. Use a skill ID from `data/skills.json` to
inspect a specific effect.

```sh
bash tools/shot.sh res://tests/battle_shot.tscn -- --stage=1 --do=move --out=/tmp
bash tools/shot.sh res://tests/battle_shot.tscn -- --stage=4 --do=skill --spell=thunder --out=/tmp
bash tools/shot.sh res://tests/ui_shot.tscn --rendering-method mobile -- --phone --what=path,tree --out=/tmp
```

## Making your own campaign

Stages and story are plain data. Add `data/stages/09.json`, describe the map with terrain letters,
place enemies, choose its music, write the dialogue, and the engine builds the 3D field from it. `data/README.md`
documents every field.

## Credits

Code is original to this project. Art, music and sound come from free libraries; see `CREDITS.md`.
