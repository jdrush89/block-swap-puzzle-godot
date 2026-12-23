# Block Attack

A native Godot port of the rising-block puzzle RPG. Swap two neighboring tiles to build horizontal or vertical matches, then spend the resulting mana or combat meters on abilities. The route crosses four shuffled biomes. Recruit the Warrior along the way and fight as either hero on the same board.

Open `project.godot` in **Godot 4.5** and press **F6** from `main.tscn` or **F5** from the project. From the command line:

```sh
godot --path .
```

| Action | Controls |
|---|---|
| Move and swap | Arrows or WASD, then Space or Enter. Click a board tile to move and swap. |
| Raise and hint | Hold Shift to speed up the stack. H highlights a match or setup move. |
| Abilities and potion | 1–4 use abilities, 5 uses a health potion. Tab cycles targets. |
| Switch and pause | Hold Q after recruiting the Warrior. Escape pauses. |

Use **Encyclopedia & Practice** on the title screen to play any of the 35 enemy entries with either character. Cycle **Loadout** to try their other spells or skills. Practice never modifies the campaign checkpoint. Campaign progress is saved locally when you enter the route map; quitting mid-fight resumes at the prior map checkpoint. No Spark account, runtime, browser, or service is required.

The port preserves the original portraits where available, class-specific block symbols, regional encounters, summons and boss phases. Its campaign uses a smaller set of equipment, shrine blessings and events than the React game. Encounter tuning and some secondary ability effects differ, and portraits without source art use illustrated placeholders.

## Development

The battle owns a seeded, fixed-step simulation. Match detection separates intact runs from connected groups and unique cells; the board claims cells before animation and applies clears, garbage conversion and gravity without animation callbacks writing to the grid. Input and rendering are in `game.gd`; board mechanics, combat, and persistence are in `board.gd`, `battle.gd`, and `route.gd`.

```sh
godot --headless --path . --editor --import
godot --headless --path . --script tests/regression.gd
godot --headless --path . --script tests/playthrough.gd
```

Run the playthrough without `--headless` and pass `-- --screenshots=/absolute/output/dir` to capture rendered screens. To export a local macOS preview, install the matching official Godot export template and run:

```sh
godot --headless --path . --export-release macOS /absolute/output/BlockAttack.zip
```

Portraits reused from the [React original](https://github.com/jdrush89/block-swap-puzzle) retain their [MIT notice](assets/LICENSE).
