#!/usr/bin/env python3
"""Build and validate the Discord Rich Presence art for Plumbob Engine."""
import argparse
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True

from PIL import Image

import cards
import game_art
import plumbobs

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
DISCORD_SOURCES = HERE.parents[1] / "sofia/SimsSDL/Discord"
FORMATTER = DISCORD_SOURCES / "DiscordPresenceFormatter.cs"

SMALL_KEYS = tuple(plumbobs.PALETTES)
LARGE_KEYS = (*cards.FALLBACKS, *cards.CARDS)
ALL_KEYS = (*SMALL_KEYS, *LARGE_KEYS)

CODE_KEY = re.compile(r'"((?:plumbob|hood|mode|season|sims1)_[a-z0-9_]+)"')
BASE_URL = re.compile(r'(const string AssetBaseUrl = ")[^"]*(";)')
MAX_URL_LENGTH = 256


def cross_check():
    """The keys the C# code can send must be exactly the keys built here."""
    used = set()
    for source in DISCORD_SOURCES.glob("*.cs"):
        used |= set(CODE_KEY.findall(source.read_text(encoding="utf-8")))
    missing, unused = sorted(used - set(ALL_KEYS)), sorted(set(ALL_KEYS) - used)
    if missing or unused:
        raise SystemExit(f"error: asset keys out of sync (not built: {missing}; not used by code: {unused})")


def validate():
    found = {path.name for path in OUT.iterdir()}
    expected = {f"{key}.png" for key in ALL_KEYS}
    errors = [f"missing {name}" for name in sorted(expected - found)]
    errors += [f"unexpected {name}" for name in sorted(found - expected)]
    for key in ALL_KEYS:
        path = OUT / f"{key}.png"
        if not path.is_file():
            continue
        with Image.open(path) as image:
            image.load()
            width, height = image.size
            if image.format != "PNG" or width != height or width < 512:
                errors.append(f"{path.name}: {image.format} {width}x{height}")
            if key in SMALL_KEYS and (image.mode != "RGBA" or image.getpixel((0, 0))[3] != 0):
                errors.append(f"{path.name}: background is not transparent")
    if errors:
        raise SystemExit("error: validation failed\n  " + "\n  ".join(errors))


def check_base_url(url):
    url = url.rstrip("/")
    if url:
        if not re.fullmatch(r"https://[A-Za-z0-9._~/%-]+", url):
            raise SystemExit("error: --github-raw-base must be a plain https:// URL")
        longest = max(len(f"{url}/{key}.png") for key in ALL_KEYS)
        if longest > MAX_URL_LENGTH:
            raise SystemExit(f"error: asset URLs reach {longest} characters (limit {MAX_URL_LENGTH})")
    return url


def set_base_url(url):
    source = FORMATTER.read_bytes().decode("utf-8")
    updated, count = BASE_URL.subn(lambda m: m.group(1) + url + m.group(2), source)
    if count != 1:
        raise SystemExit(f"error: AssetBaseUrl constant not found in {FORMATTER}")
    FORMATTER.write_bytes(updated.encode("utf-8"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--game-dir", help="Sims install containing UIGraphics/ (auto-detected in Steam libraries)")
    source.add_argument("--no-game-art", action="store_true", help="only original art; safe to publish")
    parser.add_argument(
        "--github-raw-base", metavar="URL",
        help="make the engine load images from URL/<key>.png; pass '' to go back to uploaded asset keys. "
             "Implies --no-game-art unless --game-dir is given")
    args = parser.parse_args()

    cross_check()
    base_url = None if args.github_raw_base is None else check_base_url(args.github_raw_base)
    skip_game = args.no_game_art or (bool(base_url) and not args.game_dir)
    game_dir = None if skip_game else game_art.find_game_dir(args.game_dir)
    extracted = game_art.extract(game_dir) if game_dir else {}

    OUT.mkdir(exist_ok=True)
    for key in ALL_KEYS:
        if key in SMALL_KEYS:
            image = plumbobs.render(key)
        else:
            image = extracted.get(key) or cards.render(key)
        image.save(OUT / f"{key}.png", optimize=True)
    validate()

    print(f"OK: {len(ALL_KEYS)} assets in {OUT}, all keys match the C# code")
    print(f"game art ({game_dir or 'none used'}): {', '.join(extracted) or '-'}")
    placeholders = [key for key in cards.FALLBACKS if key not in extracted]
    print(f"placeholders you may swap for screenshots: {', '.join(placeholders) or '-'}")
    print(f"drawn cards, also swappable: {', '.join(cards.CARDS)}")

    if base_url is not None:
        set_base_url(base_url)
        print(f"AssetBaseUrl set to {base_url!r}; rebuild the engine to apply it")
        if base_url and extracted:
            print("WARNING: game art is Electronic Arts' property; do not publish: " + ", ".join(extracted),
                  file=sys.stderr)


if __name__ == "__main__":
    main()
