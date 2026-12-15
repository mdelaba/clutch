# Clutch

Arcade-style 2D dragon breeding in Godot 4.7. Breed dragons, work out the genes they hide, sell to the market, and breed the Legend. Rules and decisions: [DESIGN.md](DESIGN.md). Asset sources: [CREDITS.md](CREDITS.md).

## Play

- In the browser: [mdelaba.github.io/clutch](https://mdelaba.github.io/clutch/) (the `gh-pages` branch holds the Web export; saves stay in that browser)
- Linux build: `build/linux/Clutch.x86_64`
- From source: `godot --path .`

Controls: click dragons, the nest and the panel buttons. Space pauses, 1/2/3 set speed 1x/2x/4x. The game saves every in-game day and on quit (`user://clutch.json`).

## Layout

- `scripts/sim/`: scene-free simulation. `data.gd` (every tuning number), `dragon.gd`, `lineage.gd` (what the player can deduce about hidden genes), `world.gd` (state, time, market, every player action, saving), `bot.gd` (test player).
- `scripts/view/`: `ranch.gd` (island, nest, incubators, animations), `dragon_view.gd` (layered, tinted dragon), `egg_view.gd`, `art.gd`.
- `scripts/ui/`: `side_panel.gd` (tabs), `ui.gd` (theme and widgets). `scripts/main.gd` ties it together; `scripts/sfx.gd` is the audio autoload.

## Tests

Use a throwaway `XDG_DATA_HOME` so test runs never touch real saves.

```
godot --headless --path . --script tests/test_sim.gd                     # inheritance ratios, deduction soundness, save round trip
godot --headless --path . --script tests/sim_run.gd -- days=250 seeds=8 skill=1   # bot balance (skill 0 = random)
godot --path . -- --new --nosave --seed=5 --bot=300 --select=first --reveal=1 --tab=ranch --shot=out.png   # screenshot
```

`--bot=N` plays N game-seconds with the bot first; `--tab` is ranch, orders, shop, ups or dex.

## Rebuilding assets

```
python3 tools/make_art.py && godot --headless --path . --import
python3 tools/make_sfx.py
# music: copy tools/audio/clutch.mjs and gm_cl.mjs into ~/Documents/Sneke/beat-studio/render (it has the node_modules), then
node clutch.mjs ranch out.wav && ffmpeg -i out.wav -c:a libvorbis -q:a 4 assets/audio/music.ogg
```

## Build

`godot --headless --path . --export-release "Linux" build/linux/Clutch.x86_64`
