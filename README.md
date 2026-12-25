# Block Attack

A native Godot port of the rising-block puzzle RPG. Swap two neighboring tiles to build horizontal or vertical matches, then spend the resulting mana or combat meters on abilities. The route crosses four shuffled biomes. Recruit the Warrior along the way and fight as either hero on the same board.

**[Play in your browser](https://jdrush89.github.io/block-swap-puzzle-godot/)**. The web build is redeployed to GitHub Pages on every push to `main`.

Open `project.godot` in **Godot 4.5** and press **F6** from `main.tscn` or **F5** from the project. From the command line:

```sh
godot --path .
```

| Action | Controls |
|---|---|
| Move and swap | Arrows or WASD, then Space or Enter. Click a board tile to move and swap. |
| Raise and hint | Tap Shift to raise the stack quickly until the next row is fully visible; hold it to keep raising row after row. The fast raise is equally quick on every difficulty. H highlights a match or setup move. |
| Abilities and items | 1–8 use spells or skills, Z/X/C drink potions, E uses an equipment ability. With several enemies, single-target spells and skills (Fireball, Slash, Concussion, Shield Bash) show 1–N badges by the enemies: press a number or click one to cast, or press Esc or the same ability key to cancel. The Controls tab can switch this to always hit the first enemy or the lowest HP. Tab cycles targets. |
| Switch and pause | Hold Q after recruiting the Warrior. Escape pauses. |

Use **Encyclopedia & Practice** on the title screen to play any of the 44 enemy entries with either character. Cycle **Loadout** to try their other spells or skills. Practice never modifies the campaign checkpoint. Campaign progress is saved locally when you enter the route map; quitting mid-fight resumes at the prior map checkpoint. No Spark account, runtime, or service is required. The browser build saves progress in the browser's local storage.

The port preserves the original portraits where available, class-specific block symbols, regional encounters, summons and boss phases. It ports the React campaign systems: all 31 equipment items with their slot rules, passives and active abilities; 16 potions with drop odds and a three-slot belt; the shop, blacksmith, bonfire, shrines, the Water Mirage event and the Warrior ally; level-up element or meter choices and spell or skill learning every third level; the eight Wizard spells and six Warrior skills with their level 2 upgrades; and the timed Bonus Round after the final boss or a defeat. Manage gear from the pause menu's **Gear** tab between fights. Every weapon also has a weapon meter, shown under the hero's portrait in battle: blocks cleared by the active hero's matches (chains included) fill it, and when full it strikes the selected enemy (or the lowest-HP enemy with that targeting option) and keeps the leftover blocks. The starting staff deals 1 damage every 12 blocks; rarer weapons need fewer blocks or hit harder.

A few deliberate departures fix gaps in the source: resources are awarded once per finished chain using the displayed chain multiplier, shrine blessings apply every listed stat, wand combo passives trigger as described, Mana Burning drains one mana of each color every three seconds, and defeated enemies are tracked for the Bonus Round on every victory. Portraits without source art use illustrated placeholders.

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

The [Pages workflow](.github/workflows/pages.yml) installs Godot 4.5.1 and its Web templates, runs the regression tests, exports the single-threaded `Web` preset (GitHub Pages can't send the cross-origin isolation headers that threaded builds need), and deploys `build/web`. Run it manually from the Actions tab with **Run workflow**.

Portraits reused from the [React original](https://github.com/jdrush89/block-swap-puzzle) retain their [MIT notice](assets/LICENSE).
