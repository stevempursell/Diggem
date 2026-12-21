"""Procedural texture sets for Diggem's models, made with numpy inside Blender.

Each set is a tileable 512 px albedo, an occlusion/roughness/metallic map
(glTF packing: R unused, G roughness, B metallic) and a normal map. They are
painted rather than photographic: brushy blotches of colour, chipped paint
showing primer and bare metal, scratches, grime, so flat-shaded models pick up
a hand-painted surface. kit.mat() wires them into materials and the glTF
export embeds them in each .glb.

Sets:
  paint_<colour>   one albedo per paint colour, sharing paint_orm / paint_n
  steel, rubber, rock, fabric   neutral albedos, tinted by the material colour
"""

import os
import tempfile

import bpy
import numpy as np

SIZE = 512
CACHE = os.path.join(tempfile.gettempdir(), "diggem_textures_v6")
_images = {}


def _rng(seed):
    return np.random.default_rng(seed)


def fbm(seed, falloff=2.0, lo=0.0, hi=1.0, stretch=(1.0, 1.0)):
    """Tileable noise in 0..1: white noise filtered to 1/f^falloff in frequency space.
    lo/hi (in cycles per tile, as fractions of SIZE/2) band-limit it; stretch makes it streaky."""
    white = _rng(seed).standard_normal((SIZE, SIZE))
    fy = np.fft.fftfreq(SIZE)[:, None] * SIZE * stretch[1]
    fx = np.fft.fftfreq(SIZE)[None, :] * SIZE * stretch[0]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    filt = 1.0 / f ** (falloff / 2.0 + 0.5)
    half = SIZE / 2
    filt *= (f >= lo * half) & (f <= max(hi * half, 1.0))
    filt[0, 0] = 0.0
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * filt))
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def blur(img, radius):
    """Tileable gaussian blur through the FFT."""
    fy = np.fft.fftfreq(SIZE)[:, None]
    fx = np.fft.fftfreq(SIZE)[None, :]
    g = np.exp(-2 * (np.pi * radius) ** 2 * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(np.fft.fft2(img) * g))


def scratches(seed, count, length=(30, 160), bias=None):
    """Thin straight scratches, wrapped at the edges. Returns a 0..1 mask."""
    rnd = _rng(seed)
    mask = np.zeros((SIZE, SIZE))
    for _ in range(count):
        x, y = rnd.uniform(0, SIZE, 2)
        a = rnd.uniform(0, np.pi) if bias is None else rnd.normal(bias, 0.25)
        n = int(rnd.uniform(*length))
        t = np.arange(n)
        xs = (x + np.cos(a) * t).astype(int) % SIZE
        ys = (y + np.sin(a) * t).astype(int) % SIZE
        fade = np.sin(np.pi * t / n) * rnd.uniform(0.4, 1.0)
        np.maximum.at(mask, (ys, xs), fade)
    return mask


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def to_srgb(lin):
    lin = np.clip(lin, 0.0, 1.0)
    return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)


def _save(name, rgb, srgb):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, name + ".png")
    if rgb.ndim == 2:
        rgb = np.stack([rgb] * 3, -1)
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((SIZE, SIZE, 1))], -1).astype(np.float32)
    img = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    img.pixels.foreach_set(rgba[::-1].ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


# ---------------------------------------------------------------------------
# The shared layers of painted metal, computed once.

_paint = {}


def _paint_layers():
    if _paint:
        return _paint
    blotch = fbm(11, 2.6, hi=0.04)                    # big soft patches of tone
    brush = fbm(12, 1.6, lo=0.02, hi=0.5, stretch=(0.18, 1.0))  # brush strokes
    fine = fbm(13, 1.0, lo=0.2)                        # orange-peel grain
    chip_src = fbm(14, 2.0, lo=0.01, hi=0.1) * 0.45 + fbm(15, 1.3, lo=0.06, hi=0.6) * 0.55
    chips = smoothstep(0.70, 0.715, chip_src)          # hard-edged flakes, a few percent
    primer = smoothstep(0.675, 0.69, chip_src) * (1 - chips)
    dirt = smoothstep(0.45, 0.8, fbm(16, 2.2, hi=0.08)) * 0.8
    drips = smoothstep(0.6, 0.9, fbm(17, 2.0, lo=0.01, hi=0.3, stretch=(1.0, 0.08))) * 0.5
    scr = np.clip(scratches(18, 70) + blur(scratches(19, 25, (60, 220)), 0.8), 0, 1)
    _paint.update(blotch=blotch, brush=brush, fine=fine, chips=chips, primer=primer, dirt=dirt, drips=drips, scr=scr)
    return _paint


def paint_albedo(colour):
    L = _paint_layers()
    c = np.array(colour)[None, None, :]
    tone = 0.86 + 0.22 * L["blotch"] + 0.12 * (L["brush"] - 0.5) + 0.04 * (L["fine"] - 0.5)
    rgb = c * tone[..., None]
    # Sun-faded patches drift a little toward a warmer, paler version of the paint.
    fade = smoothstep(0.55, 0.9, L["blotch"])[..., None] * 0.18
    rgb = rgb * (1 - fade) + (rgb * 0.6 + np.array([0.20, 0.17, 0.12]) * 0.4 + 0.05) * fade
    grime = np.clip(L["dirt"] * 0.3 + L["drips"] * 0.32, 0, 0.6)[..., None]
    rgb = rgb * (1 - grime) + np.array([0.05, 0.04, 0.035]) * grime
    scr = L["scr"][..., None] * 0.5
    rgb = rgb * (1 - scr) + (rgb * 1.5 + 0.08) * scr
    primer = L["primer"][..., None]
    rgb = rgb * (1 - primer) + np.array([0.16, 0.06, 0.035]) * primer      # red oxide primer
    chips = L["chips"][..., None]
    metal = 0.22 + 0.1 * L["fine"][..., None]
    rgb = rgb * (1 - chips) + metal * np.array([1.0, 0.98, 0.95]) * chips
    return to_srgb(rgb)


def paint_orm():
    L = _paint_layers()
    rough = 0.62 + 0.14 * (L["brush"] - 0.5) + 0.2 * L["dirt"] - 0.15 * L["scr"]
    rough = rough * (1 - L["chips"]) + 0.42 * L["chips"]
    metal = L["chips"] * 0.85
    return np.stack([np.ones_like(rough), np.clip(rough, 0.2, 1.0), metal], -1)


def paint_normal():
    L = _paint_layers()
    h = 0.5 * L["blotch"] + 0.05 * L["fine"] + 0.08 * L["brush"] - 0.35 * blur(L["chips"] + 0.5 * L["primer"], 0.7) - 0.15 * L["scr"]
    return normal_from_height(h, 9.0)


def steel_set():
    streak = fbm(21, 1.2, lo=0.02, stretch=(0.04, 1.0))
    blotch = fbm(22, 2.4, hi=0.06)
    fine = fbm(23, 0.8, lo=0.3)
    scr = np.clip(scratches(24, 120, (20, 200)), 0, 1)
    stain = smoothstep(0.6, 0.85, fbm(25, 2.0, hi=0.1))
    rust = smoothstep(0.78, 0.9, fbm(26, 1.6, lo=0.04, hi=0.5))
    tone = 0.74 + 0.16 * blotch + 0.14 * (streak - 0.5) + 0.05 * (fine - 0.5)
    rgb = np.stack([tone, tone, tone * 1.02], -1)
    rgb *= (1 - 0.35 * stain[..., None])
    rgb = rgb * (1 - rust[..., None] * 0.7) + np.array([0.42, 0.20, 0.10]) * rust[..., None] * 0.7
    rgb += scr[..., None] * 0.22
    rough = np.clip(0.48 + 0.2 * (streak - 0.5) + 0.3 * rust + 0.2 * stain - 0.2 * scr, 0.2, 1.0)
    metal = np.clip(0.75 - 0.7 * rust - 0.3 * stain, 0, 1)
    h = 0.3 * streak + 0.1 * fine - 0.3 * scr + 0.15 * blur(rust, 1.0)
    return to_srgb(rgb), np.stack([np.ones_like(rough), rough, metal], -1), normal_from_height(h, 6.0)


def rubber_set():
    grain = fbm(31, 0.6, lo=0.25)
    blotch = fbm(32, 2.2, hi=0.08)
    dust = smoothstep(0.55, 0.85, fbm(33, 1.8, lo=0.01, hi=0.2))
    tone = 0.62 + 0.2 * blotch + 0.12 * (grain - 0.5)
    rgb = np.stack([tone, tone, tone], -1)
    rgb = rgb * (1 - dust[..., None] * 0.5) + np.array([0.95, 0.85, 0.72]) * dust[..., None] * 0.5
    rough = np.clip(0.85 + 0.1 * dust + 0.1 * (grain - 0.5), 0, 1)
    h = 0.5 * grain + 0.3 * blotch
    return to_srgb(rgb), np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], -1), normal_from_height(h, 5.0)


def rock_set():
    big = fbm(41, 2.4, hi=0.1)
    mid = fbm(42, 1.8, lo=0.03, hi=0.4)
    ridged = 1 - np.abs(fbm(43, 2.0, lo=0.01, hi=0.2) * 2 - 1)
    cracks = smoothstep(0.93, 0.99, ridged)
    tone = 0.55 + 0.3 * big + 0.2 * (mid - 0.5)
    warm = fbm(44, 2.2, hi=0.05)[..., None]
    rgb = tone[..., None] * (np.array([1.0, 0.96, 0.98]) * (1 - warm) + np.array([1.05, 0.9, 0.82]) * warm)
    rgb *= (1 - 0.7 * cracks[..., None])
    rough = np.clip(0.88 + 0.1 * (mid - 0.5), 0, 1)
    h = 0.7 * big + 0.3 * mid - 0.6 * cracks
    return to_srgb(rgb), np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], -1), normal_from_height(h, 14.0)


def fabric_set():
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    k = 2 * np.pi * 96 / SIZE
    weave = 0.5 + 0.25 * np.sin(x * k) * np.sin(y * k) + 0.25 * np.sin((x + y) * k * 0.5)
    blotch = fbm(51, 2.2, hi=0.08)
    wear = smoothstep(0.6, 0.9, fbm(52, 1.8, lo=0.01, hi=0.2))
    tone = 0.6 + 0.18 * (weave - 0.5) + 0.2 * blotch + 0.2 * wear
    rgb = np.stack([tone, tone, tone * 1.02], -1)
    rough = np.clip(0.9 - 0.15 * wear, 0, 1)
    h = 0.6 * weave + 0.4 * blotch
    return to_srgb(rgb), np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], -1), normal_from_height(h, 5.0)


NEUTRAL = {"steel": steel_set, "rubber": rubber_set, "rock": rock_set, "fabric": fabric_set}
NEUTRAL_MEAN = {"steel": 0.74, "rubber": 0.62, "rock": 0.55, "fabric": 0.6}   # linear mean tone, to un-tint by


def image(name, build, srgb):
    """Load a cached texture, building it the first time."""
    img = _images.get(name)
    if img is not None and img.name in bpy.data.images:
        return img
    path = os.path.join(CACHE, name + ".png")
    if not os.path.exists(path):
        _save(name, build(), srgb)
    img = bpy.data.images.load(path, check_existing=True)
    img.name = name
    img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    _images[name] = img
    return img


def paint_images(colour_name, colour):
    return (
        image(f"paint_{colour_name}_albedo", lambda: paint_albedo(colour), True),
        image("paint_orm", paint_orm, False),
        image("paint_n", paint_normal, False),
    )


_neutral_cache = {}


def neutral_images(kind):
    def part(i):
        def build():
            if kind not in _neutral_cache:
                _neutral_cache[kind] = NEUTRAL[kind]()
            return _neutral_cache[kind][i]
        return build

    return (
        image(f"{kind}_albedo", part(0), True),
        image(f"{kind}_orm", part(1), False),
        image(f"{kind}_n", part(2), False),
    )
