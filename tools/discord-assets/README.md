# Discord Rich Presence art

Builds the 23 images the engine refers to by name, into `out/` (git-ignored).

```sh
python3 tools/discord-assets/build_assets.py                     # auto-detects a Steam install
python3 tools/discord-assets/build_assets.py --game-dir <path>   # folder containing UIGraphics/
python3 tools/discord-assets/build_assets.py --no-game-art       # original art only
```

Requires Python 3.10+ and Pillow. If Pillow is missing, use a virtual environment:
`python3 -m venv .venv && .venv/bin/pip install pillow`, then run the script with `.venv/bin/python`.

The script validates each file (PNG, square, at least 512x512, transparent small badges) and fails
if the names differ from the keys in `sofia/SimsSDL/Discord/`.

## Upload

Drag every PNG from `out/` onto
<https://discord.com/developers/applications/1588223431621480519/rich-presence/assets>
and save. Keep the file names: they are the asset keys. Discord can take a few minutes to show new art.

## What comes from where

| Images | Source |
| --- | --- |
| `plumbob_*` | drawn by `plumbobs.py` |
| `sims1_logo`, `hood_*` | cropped from your game by `game_art.py`; generated cards without a game |
| `mode_*`, `season_*` | drawn by `cards.py` |

To use your own screenshot, upload it under the same name (square, 1024x1024 recommended).
Rerunning the script overwrites `out/`.

Game artwork is Electronic Arts' property. Do not commit or publicly host it.

## External URLs instead of uploaded assets

```sh
python3 tools/discord-assets/build_assets.py --github-raw-base https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<folder>
```

This rebuilds `out/` with original art only and rewrites `AssetBaseUrl` in
`DiscordPresenceFormatter.cs`. Copy the PNGs to that folder in a **public** repository, then rebuild the
engine with `./build.sh`. Passing `--game-dir` as well includes game art, which must not be published.

Go back to uploaded assets with `--github-raw-base ""`.
