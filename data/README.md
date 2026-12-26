# Game data

Everything the story and battles are made of lives here as JSON, separate from the engine in `scripts/`.

| File | What it holds |
|---|---|
| `terrain.json` | Map tiles by letter: move cost per move type (`foot`, `armor`; 99 = impassable), defence %, avoid %, healing per turn |
| `classes.json` | Classes: weapon type, move type, base stats, growth per level, tier names by level, skills learned before the first promotion |
| `paths.json` | The promotion tree of each hero class: `a`/`b` at the second tier, then `aa`/`ab`/`ba`/`bb`. Each has a name, description, growth, one-time `promo` bonus, skills, and optional `range`, `mov`, `crit`, `avoid`, `regen` |
| `skills.json` | Skills and spells |
| `items.json` | Weapons, body armour and robes, helmets, boots, accessories, consumables |
| `heroes.json` | The player's heroes |
| `npcs.json` | Named villains and bystanders (name + look), used for portraits and as `"npc"` on an enemy |
| `story.json` | Title, prologue, endings |
| `stages/NN.json` | One battle each, played in order of `no` |

## Equipment and illustrations

Every item has a picture at `assets/items/<id>.svg`. The five equipment slots are `weapon`, `armor`,
`helmet`, `boots` and `acc`. Robes occupy the body armour slot. Helmets and boots default to empty
for older saves. For visible gear, `colors` contains two hex swatches for the primary material and
trim. Weapon `rank` controls dimensions and ornament, and `style` selects the helmet or boot material.
The class and promotion still supply the base outfit. Use `scripts/looks.gd` for item-specific details.

- Use `variant: true` for specialist weapons. Their item ID selects a custom weapon shape in
  `Chibi.weapon`. They stay out of automatic enemy loadouts. Set `caster: true` for caster-only gear.
- Equipment can change `hp` and `mp` limits, `atk`, `def`, `spd`, `mag` and `mov`. The hero record stores
  base stats, so a load or level-up never adds gear bonuses twice.
- `hit`, `avoid` and `crit` are additive percentage points for physical attacks. The fitting room compares
  these equipment bonuses. The actual battle forecast also accounts for speed, terrain and the target.
- An optional `tip` explains a tradeoff in the fitting room. Add new items to the appropriate chapter
  shops or rewards. Loading an older save adds missing stock from the last completed chapter.

## Stage file

```json
{
  "id": "s01", "no": 1, "chapter": "第一章　…", "title": "…",
  "mood": "day | dusk | night | fog | snow | hall",
  "music": "battle",
  "map": ["GGFF…", "…"],
  "deploy": [[x, y], …],
  "max": 6,
  "join": ["heroId", …],
  "enemies": [{"cls": "bandit", "lv": 1, "x": 9, "y": 3, "ai": "charge"}],
  "allies": [{"cls": "soldier", "lv": 3, "x": 1, "y": 1, "name": "村民兵"}],
  "win": {"type": "rout"},
  "lose": {"units": ["rayne"]},
  "objective": "击退所有匪徒",
  "intro": [["旁白", "…"], ["雷恩", "…", "rayne"]],
  "events": [{"turn": 2, "say": […], "spawn": [enemy, …]}, {"hp": "volk", "below": 0.5, "say": […]}, {"dead": "volk", "say": […]}],
  "outro": […],
  "reward": {"gold": 300, "items": ["herb"]},
  "shop": ["herb", "potion", …]
}
```

- `map`: rows of terrain letters from `terrain.json`, all the same width. x counts from 0 at the left, y from 0 at the top row. 14–20 wide, 10–14 tall.
- `music`: the chapter's theme, a file name in `assets/audio/music/` without `.ogg`. Each chapter has its own: `battle`, `forest`, `bridge`, `dark`, `night`, `snow`, `castle`, `boss`.
- `deploy`: where the party starts, in party order (the lord first). At least `max` tiles, all walkable and empty.
- `join`: heroes who join the party just before this battle (after the intro).
- Enemy fields: `cls` (a class id), `lv`, `x`, `y`, `ai` (`charge` goes for the nearest foe; `hold` waits until a foe comes within reach; `guard` never moves), and optionally `boss`, `name`, `npc` (takes the name and look from `npcs.json`), `id` (for events), `weapon`, `drop` (an item id given when it falls), `look`.
- `allies`: green units that fight on the player's side by themselves; same fields as an enemy.
- `win.type`: `rout` (all enemies down), `boss` (the unit with `boss` down), `reach` (`"at": [x, y]`, any hero ends a move there), `survive` (`"turns": n`, hold until the end of turn n).
- `lose.units`: heroes who must not fall; the lord by default.
- Dialogue lines are `[speaker name, text, portrait]`; the portrait is a hero id or an `npcs.json` key and may be left out.
- `events`: `turn` fires at the start of that player turn; `hp` + `below` fires once when that unit's HP drops under the fraction; `dead` fires when that unit falls. Each may `say` lines and `spawn` enemies.
- `shop`: what the camp merchant sells after this battle.
