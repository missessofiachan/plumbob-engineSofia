"""Large images cropped from a local, legally owned Sims install.

The extracted artwork belongs to Electronic Arts: keep it out of the repository.
"""
import io
import os
import re
import struct
from pathlib import Path

from PIL import Image, ImageChops, ImageEnhance, ImageFilter

SIZE = 1024
GAME_NAMES = ("The Sims Legacy Collection", "The Sims", "The Sims Complete Collection")

# key -> (layers as (archive entry, offset), left edge of the 600x600 crop, brightness)
RECIPES = {
    "sims1_logo": ((("Other\\setup.bmp", (0, 0)),), 90, 1.0),
    "hood_neighborhood": ((("Nbhd\\NScreen.BMP", (0, 0)),), 100, 1.05),
    "hood_downtown": ((("Downtown\\DScreen.bmp", (0, 0)),), 40, 1.05),
    "hood_vacation": ((("VIsland\\visland.bmp", (0, 0)),
                       ("VIsland\\visland_waves001.bmp", (0, 0)),
                       ("VIsland\\visland_port.bmp", (0, 0))), 0, 1.0),
    "hood_oldtown": ((("Community\\NScreen_unleashed.bmp", (0, 0)),
                      ("Community\\NScreen_unleashed_waves001.bmp", (0, 0))), 100, 1.05),
    "hood_studiotown": ((("Studiotown\\DScreen.bmp", (0, 0)),), 0, 1.0),
    "hood_magictown": ((("Magicland\\DScreen.bmp", (0, 0)),
                        ("Magicland\\DScreen_waves1.bmp", (0, 62))), 200, 1.3),
}


def _steam_roots():
    home = Path.home()
    roots = [
        home / ".local/share/Steam",
        home / ".steam/steam",
        home / ".var/app/com.valvesoftware.Steam/.local/share/Steam",
        home / "Library/Application Support/Steam",
    ]
    if program_files := os.environ.get("ProgramFiles(x86)"):
        roots.append(Path(program_files) / "Steam")
    for root in list(roots):
        libraries = root / "steamapps/libraryfolders.vdf"
        if libraries.is_file():
            text = libraries.read_text(encoding="utf-8", errors="replace")
            roots += [Path(p.replace("\\\\", "\\")) for p in re.findall(r'"path"\s+"([^"]+)"', text)]
    for base, pattern in (("/var/mnt", "*/SteamLibrary"), ("/mnt", "*/SteamLibrary"), ("/run/media", "*/*/SteamLibrary")):
        roots += sorted(Path(base).glob(pattern))
    return roots


def _archive_path(game_dir):
    return Path(game_dir) / "UIGraphics" / "UIGraphics.far"


def find_game_dir(explicit=None):
    if explicit:
        if not _archive_path(explicit).is_file():
            raise SystemExit(f"error: no UIGraphics/UIGraphics.far under {explicit}")
        return Path(explicit)
    for root in _steam_roots():
        for name in GAME_NAMES:
            candidate = root / "steamapps/common" / name
            if _archive_path(candidate).is_file():
                return candidate
    return None


class FarArchive:
    """Reader for the Sims 1 FAR version 1a container."""

    def __init__(self, path):
        self._data = Path(path).read_bytes()
        if self._data[:12] != b"FAR!byAZ\x01\x00\x00\x00":
            raise ValueError(f"not a FAR v1 archive: {path}")
        manifest = struct.unpack_from("<I", self._data, 12)[0]
        count = struct.unpack_from("<I", self._data, manifest)[0]
        position = manifest + 4
        self._entries = {}
        for _ in range(count):
            size, _, offset, length = struct.unpack_from("<IIII", self._data, position)
            position += 16
            name = self._data[position:position + length].decode("latin-1")
            position += length
            self._entries[name.lower()] = (offset, size)

    def image(self, name):
        """Decode an entry, turning the game's magenta colour key transparent."""
        offset, size = self._entries[name.lower()]
        image = Image.open(io.BytesIO(self._data[offset:offset + size])).convert("RGBA")
        red, green, blue, alpha = image.split()
        key = ImageChops.multiply(
            ImageChops.multiply(red.point(lambda v: 255 * (v > 240)), green.point(lambda v: 255 * (v < 16))),
            blue.point(lambda v: 255 * (v > 240)))
        image.putalpha(ImageChops.subtract(alpha, key))
        return image


def _render(archive, key):
    layers, left, brightness = RECIPES[key]
    canvas = archive.image(layers[0][0])
    for name, offset in layers[1:]:
        canvas.alpha_composite(archive.image(name), offset)
    crop = canvas.crop((left, 0, left + 600, 600))
    # Any remaining colour-key pinholes get a neutral dark water tone instead of magenta.
    flat = Image.new("RGBA", crop.size, (30, 40, 70, 255))
    flat.alpha_composite(crop)
    image = flat.convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    image = image.filter(ImageFilter.UnsharpMask(radius=2, percent=70, threshold=2))
    return ImageEnhance.Brightness(image).enhance(brightness)


def extract(game_dir):
    """Return {asset key: image} for every recipe the install can satisfy."""
    archive = FarArchive(_archive_path(game_dir))
    images = {}
    for key in RECIPES:
        try:
            images[key] = _render(archive, key)
        except KeyError as missing:
            print(f"note: {key}: game has no {missing}, using a generated card")
    return images
