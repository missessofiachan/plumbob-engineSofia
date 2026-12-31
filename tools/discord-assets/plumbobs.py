"""Procedural faceted Plumbob badges (512x512, transparent)."""
import math

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 512
SCALE = 4
CANVAS = SIZE * SCALE

# key -> (dark, base, light, glow, glow strength)
PALETTES = {
    "plumbob_bright_green": ((0, 140, 20), (40, 255, 40), (225, 255, 200), (60, 255, 60), 1.0),
    "plumbob_green": ((0, 70, 35), (20, 165, 75), (170, 240, 185), (30, 180, 90), 0.55),
    "plumbob_yellow": ((150, 95, 0), (255, 205, 25), (255, 248, 185), (255, 205, 40), 0.65),
    "plumbob_orange": ((125, 45, 0), (245, 122, 0), (255, 212, 140), (255, 125, 0), 0.65),
    "plumbob_red": ((90, 0, 10), (215, 15, 35), (255, 160, 150), (240, 20, 40), 0.75),
    "plumbob_idle": ((35, 95, 80), (105, 190, 165), (232, 250, 246), (150, 210, 215), 0.4),
    "plumbob_fire": ((100, 0, 0), (230, 30, 20), (255, 185, 120), (255, 90, 0), 0.6),
    "plumbob_burglar": ((55, 32, 0), (175, 105, 5), (250, 205, 100), (255, 165, 0), 0.55),
    "plumbob_grim": ((14, 6, 24), (72, 48, 96), (178, 158, 205), (135, 75, 210), 0.9),
}


def _points(*pairs):
    """Convert 512px design coordinates to the supersampled canvas."""
    return [(x * SCALE, y * SCALE) for x, y in pairs]


def _box(x0, y0, x1, y1):
    return [x0 * SCALE, y0 * SCALE, x1 * SCALE, y1 * SCALE]


def _layer():
    return Image.new("RGBA", (CANVAS, CANVAS))


def _tint(mask, colour, strength=1.0):
    layer = Image.new("RGBA", mask.size, colour + (0,))
    layer.putalpha(mask.point(lambda v: min(255, int(v * strength))))
    return layer


def _mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def _normalise(v):
    length = math.sqrt(sum(c * c for c in v))
    return tuple(c / length for c in v)


def _faces():
    """Visible faces of a six-sided bipyramid, tilted slightly toward the viewer."""
    half_height, radius, sides = 220, 142, 6
    tilt = math.radians(9)

    def rotate(x, y, z):
        return (x, y * math.cos(tilt) - z * math.sin(tilt), y * math.sin(tilt) + z * math.cos(tilt))

    ring = []
    for i in range(sides):
        angle = math.radians(i * 360 / sides + 14)
        ring.append(rotate(radius * math.cos(angle), 0, radius * math.sin(angle)))

    faces = []
    for apex_y in (half_height, -half_height):
        apex = rotate(0, apex_y, 0)
        for i in range(sides):
            tri = [apex, ring[i], ring[(i + 1) % sides]]
            u = [tri[1][k] - tri[0][k] for k in range(3)]
            v = [tri[2][k] - tri[0][k] for k in range(3)]
            normal = _normalise((u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]))
            centre = [sum(p[k] for p in tri) / 3 for k in range(3)]
            if sum(n * c for n, c in zip(normal, centre)) < 0:
                normal = tuple(-n for n in normal)
            if normal[2] > 0:
                screen = _points(*[(256 + p[0], 256 - p[1]) for p in tri])
                faces.append((screen, normal, apex_y > 0))
    return faces


def _crystal(palette):
    dark, base, light, _, _ = palette
    body = _layer()
    draw = ImageDraw.Draw(body)
    key = _normalise((-0.55, 0.6, 0.6))
    half = _normalise((key[0], key[1], key[2] + 1))
    faces = _faces()
    for polygon, normal, upper in faces:
        diffuse = max(0.0, sum(a * b for a, b in zip(normal, key)))
        level = min(1.0, 0.08 + 0.68 * diffuse + (0.08 if upper else 0.0))
        colour = _mix(dark, base, level / 0.55) if level < 0.55 else _mix(base, light, (level - 0.55) / 0.6)
        specular = max(0.0, sum(a * b for a, b in zip(normal, half))) ** 24
        draw.polygon(polygon, fill=_mix(colour, (255, 255, 255), specular * 0.3) + (255,))
    silhouette = body.getchannel("A")

    core = Image.new("L", body.size)
    ImageDraw.Draw(core).ellipse(_box(196, 170, 300, 350), fill=105)
    core = ImageChops.multiply(core.filter(ImageFilter.GaussianBlur(38 * SCALE)), silhouette)
    body.alpha_composite(_tint(core, light))

    edges = _layer()
    edge_draw = ImageDraw.Draw(edges)
    for polygon, _, _ in faces:
        edge_draw.line(polygon + polygon[:1], fill=light + (150,), width=3 * SCALE, joint="curve")
    edges.putalpha(ImageChops.multiply(edges.getchannel("A"), silhouette))
    body.alpha_composite(edges)

    glint = Image.new("L", body.size)
    ImageDraw.Draw(glint).polygon(_points((210, 150), (236, 112), (222, 190), (176, 232)), fill=110)
    glint = ImageChops.multiply(glint.filter(ImageFilter.GaussianBlur(4 * SCALE)), silhouette)
    body.alpha_composite(_tint(glint, (255, 255, 255)))
    return body


def _halo(body, palette):
    """Dark rim, coloured glow and drop shadow behind the crystal."""
    silhouette = body.getchannel("A")
    out = _layer()

    shadow = ImageChops.offset(silhouette, 8 * SCALE, 11 * SCALE)
    out.alpha_composite(_tint(shadow.filter(ImageFilter.GaussianBlur(9 * SCALE)), (0, 0, 0), 0.5))

    glow = silhouette.filter(ImageFilter.GaussianBlur(17 * SCALE))
    out.alpha_composite(_tint(glow, palette[3], palette[4] * 1.5))

    rim = silhouette.filter(ImageFilter.GaussianBlur(3 * SCALE)).point(lambda v: 255 if v > 20 else 0)
    out.alpha_composite(_tint(rim.filter(ImageFilter.GaussianBlur(SCALE)), _mix(palette[0], (0, 0, 0), 0.45)))
    out.alpha_composite(body)
    return out


def _flame(draw, x, y, height, width, colour):
    draw.polygon(_points(
        (x, y), (x - width * 0.5, y - height * 0.18), (x - width * 0.46, y - height * 0.5),
        (x - width * 0.2, y - height * 0.36), (x - width * 0.08, y - height * 0.72),
        (x + width * 0.12, y - height), (x + width * 0.14, y - height * 0.66),
        (x + width * 0.36, y - height * 0.56), (x + width * 0.3, y - height * 0.74),
        (x + width * 0.52, y - height * 0.36), (x + width * 0.44, y - height * 0.12)), fill=colour)


def _fire(image):
    aura = _layer()
    draw = ImageDraw.Draw(aura)
    for x, y, height, width in ((165, 400, 270, 150), (350, 405, 300, 155), (256, 470, 250, 250)):
        _flame(draw, x, y, height, width, (255, 80, 0, 235))
        _flame(draw, x, y - 8, height * 0.68, width * 0.62, (255, 190, 0, 245))
    out = aura.filter(ImageFilter.GaussianBlur(2 * SCALE))
    out.alpha_composite(image)

    badge = ImageDraw.Draw(out)
    badge.ellipse(_box(300, 300, 442, 442), fill=(30, 5, 5, 255), outline=(255, 200, 40, 255), width=8 * SCALE)
    _flame(badge, 371, 424, 108, 88, (255, 95, 0, 255))
    _flame(badge, 371, 422, 68, 52, (255, 225, 60, 255))
    return out


def _burglar(image):
    draw = ImageDraw.Draw(image)
    black, white = (12, 10, 14, 255), (255, 255, 255, 255)
    mask = _points((78, 214), (150, 200), (226, 214), (256, 232), (286, 214), (362, 200), (434, 214),
                   (420, 282), (356, 306), (292, 292), (256, 266), (220, 292), (156, 306), (92, 282))
    draw.polygon(mask, fill=black)
    draw.line(mask + mask[:1], fill=(255, 190, 40, 255), width=6 * SCALE, joint="curve")
    draw.polygon(_points((134, 250), (168, 230), (214, 250), (174, 268)), fill=white)
    draw.polygon(_points((298, 250), (344, 230), (378, 250), (338, 268)), fill=white)

    draw.ellipse(_box(308, 318, 432, 442), fill=(255, 176, 0, 255), outline=black, width=9 * SCALE)
    draw.rounded_rectangle(_box(359, 340, 381, 398), radius=10 * SCALE, fill=black)
    draw.ellipse(_box(358, 406, 382, 430), fill=black)
    return image


def _grim(image):
    wisps = _layer()
    draw = ImageDraw.Draw(wisps)
    for points in (((150, 330), (92, 398), (132, 396), (104, 452), (222, 392)),
                   ((362, 330), (420, 398), (380, 396), (408, 452), (290, 392)),
                   ((214, 390), (256, 494), (298, 390))):
        draw.polygon(_points(*points), fill=(105, 70, 150, 180))
    out = wisps.filter(ImageFilter.GaussianBlur(8 * SCALE))
    out.alpha_composite(image)

    eyes = _layer()
    draw = ImageDraw.Draw(eyes)
    for points in (((168, 214), (236, 240), (228, 272), (184, 262)), ((344, 214), (276, 240), (284, 272), (328, 262))):
        draw.polygon(_points(*points), fill=(190, 255, 235, 255))
    out.alpha_composite(_tint(eyes.getchannel("A").filter(ImageFilter.GaussianBlur(9 * SCALE)), (130, 255, 220), 1.6))
    out.alpha_composite(eyes)
    return out


DECORATIONS = {"plumbob_fire": _fire, "plumbob_burglar": _burglar, "plumbob_grim": _grim}


def render(key):
    palette = PALETTES[key]
    image = _halo(_crystal(palette), palette)
    if key in DECORATIONS:
        image = DECORATIONS[key](image)
    return image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
