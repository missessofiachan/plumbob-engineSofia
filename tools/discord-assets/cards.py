"""Original 1024x1024 large-image cards. These contain no game artwork."""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import plumbobs

SIZE = 1024
WHITE = (255, 255, 255)
CYAN = (110, 235, 255)

FONTS = (
    "/usr/share/fonts/google-noto/NotoSans-Black.ttf",
    "/usr/share/fonts/google-noto/NotoSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
)


def _font(size):
    for path in FONTS:
        if Path(path).is_file():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size)


def _card(top, bottom):
    gradient = Image.new("RGB", (1, SIZE))
    for y in range(SIZE):
        t = y / (SIZE - 1)
        gradient.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return gradient.resize((SIZE, SIZE)).convert("RGBA")


def _title(image, text):
    draw = ImageDraw.Draw(image)
    size = 104
    while draw.textlength(text, font=_font(size)) > 900:
        size -= 4
    draw.text((SIZE / 2, 860), text, font=_font(size), anchor="mm", fill=WHITE,
              stroke_width=8, stroke_fill=(0, 0, 40))


def _scatter(image, seed, colour, shape, count=38):
    rng = random.Random(seed)
    layer = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(layer)
    for _ in range(count):
        x, y, r = rng.randrange(40, 984), rng.randrange(40, 760), rng.randrange(10, 26)
        shape(draw, x, y, r, colour + (rng.randrange(90, 190),), rng.random() * math.tau)
    image.alpha_composite(layer)


def _dot(draw, x, y, r, colour, _):
    draw.ellipse((x - r / 2, y - r / 2, x + r / 2, y + r / 2), fill=colour)


def _leaf(draw, x, y, r, colour, angle):
    c, s = math.cos(angle), math.sin(angle)
    outline = ((-1.4, 0), (-0.5, -0.7), (0.6, -0.5), (1.4, 0), (0.6, 0.5), (-0.5, 0.7))
    draw.polygon([(x + r * (px * c - py * s), y + r * (px * s + py * c)) for px, py in outline], fill=colour)


def _flake(draw, x, y, r, colour, angle):
    for arm in range(6):
        a = angle + arm * math.pi / 3
        draw.line((x, y, x + r * math.cos(a), y + r * math.sin(a)), fill=colour, width=4)


def _person(draw):
    draw.ellipse((412, 170, 612, 370), fill=WHITE)
    draw.rounded_rectangle((322, 402, 702, 720), radius=150, fill=WHITE)
    draw.polygon(((452, 402), (512, 500), (572, 402)), fill=CYAN)


def _house(draw):
    draw.polygon(((192, 430), (512, 180), (832, 430)), fill=CYAN)
    draw.rectangle((282, 420, 742, 730), fill=WHITE)
    draw.rectangle((462, 560, 562, 730), fill=(30, 50, 140))
    for x in (325, 605):
        draw.rectangle((x, 485, x + 94, 579), fill=(30, 50, 140))


def _sofa(draw):
    draw.rounded_rectangle((262, 270, 762, 560), radius=70, fill=CYAN)
    for x in (170, 744):
        draw.rounded_rectangle((x, 420, x + 110, 660), radius=50, fill=WHITE)
    draw.rounded_rectangle((260, 500, 764, 640), radius=36, fill=WHITE)
    draw.line((512, 505, 512, 635), fill=(30, 50, 140), width=8)
    for x in (230, 764):
        draw.rectangle((x, 660, x + 30, 710), fill=WHITE)


def _flower(draw):
    draw.line((512, 440, 512, 750), fill=(40, 130, 60), width=34)
    _leaf(draw, 590, 640, 62, (70, 170, 80), -0.6)
    for i in range(6):
        a = i * math.pi / 3
        x, y = 512 + 145 * math.cos(a), 390 + 145 * math.sin(a)
        draw.ellipse((x - 98, y - 98, x + 98, y + 98), fill=(255, 140, 190))
    draw.ellipse((412, 290, 612, 490), fill=(255, 220, 60))


def _sun(draw):
    for i in range(12):
        a = i * math.pi / 6
        draw.line((512 + 215 * math.cos(a), 430 + 215 * math.sin(a),
                   512 + 310 * math.cos(a), 430 + 310 * math.sin(a)), fill=(255, 205, 40), width=38)
    draw.ellipse((342, 260, 682, 600), fill=(255, 225, 60))


def _big_leaf(draw):
    """Maple leaf: the left half is mirrored to make the right."""
    half = ((512, 130), (462, 250), (402, 222), (428, 392), (326, 300), (306, 358), (190, 340),
            (232, 456), (180, 482), (356, 612), (336, 668), (500, 642))
    draw.polygon(half + tuple((1024 - x, y) for x, y in reversed(half)), fill=(240, 120, 30))
    draw.line((512, 300, 512, 750), fill=(120, 50, 10), width=18)


def _big_flake(draw):
    for arm in range(6):
        a = arm * math.pi / 3
        x, y = 512 + 290 * math.cos(a), 440 + 290 * math.sin(a)
        draw.line((512, 440, x, y), fill=WHITE, width=30)
        for side in (-0.7, 0.7):
            bx, by = 512 + 175 * math.cos(a), 440 + 175 * math.sin(a)
            draw.line((bx, by, bx + 90 * math.cos(a + side), by + 90 * math.sin(a + side)), fill=WHITE, width=22)


# key -> (title, top colour, bottom colour, icon, particle shape, particle colour)
CARDS = {
    "mode_cas": ("Create-a-Family", (40, 70, 185), (5, 8, 75), _person, _dot, CYAN),
    "mode_build": ("Build Mode", (30, 105, 165), (5, 8, 75), _house, _dot, CYAN),
    "mode_buy": ("Buy Mode", (20, 120, 120), (5, 8, 75), _sofa, _dot, CYAN),
    "season_spring": ("Spring", (130, 210, 245), (60, 140, 90), _flower, _leaf, (255, 190, 215)),
    "season_summer": ("Summer", (30, 140, 235), (240, 150, 60), _sun, _dot, (255, 250, 200)),
    "season_autumn": ("Autumn", (150, 70, 40), (60, 25, 30), _big_leaf, _leaf, (255, 170, 40)),
    "season_winter": ("Winter", (60, 110, 180), (15, 30, 80), _big_flake, _flake, WHITE),
}

# Stand-ins used when the game's own artwork is unavailable.
FALLBACKS = {
    "sims1_logo": ("The Sims", (50, 90, 200), (5, 8, 75)),
    "hood_neighborhood": ("Neighborhood", (90, 165, 90), (20, 65, 45)),
    "hood_downtown": ("Downtown", (90, 90, 150), (20, 20, 55)),
    "hood_vacation": ("Vacation Island", (40, 185, 220), (210, 165, 90)),
    "hood_oldtown": ("Old Town", (170, 125, 80), (65, 40, 30)),
    "hood_studiotown": ("Studio Town", (215, 90, 130), (70, 20, 70)),
    "hood_magictown": ("Magic Town", (100, 50, 160), (15, 8, 45)),
}


def render(key):
    if key in CARDS:
        title, top, bottom, icon, particle, particle_colour = CARDS[key]
        image = _card(top, bottom)
        _scatter(image, key, particle_colour, particle)
        icon(ImageDraw.Draw(image))
    else:
        title, top, bottom = FALLBACKS[key]
        image = _card(top, bottom)
        _scatter(image, key, WHITE, _dot)
        bob = plumbobs.render("plumbob_green").resize((700, 700), Image.Resampling.LANCZOS)
        image.alpha_composite(bob, (162, 80))
    _title(image, title)
    return image.convert("RGB")
