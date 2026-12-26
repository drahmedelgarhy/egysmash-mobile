#!/usr/bin/env python3
"""Deterministic offline-baked seamless PBR detail map generator for EGYSMASH.

Generates tileable 256x256 tangent-space RGB normal maps (OpenGL convention:
+X right, +Y up, +Z out), calibrated grayscale roughness maps, gentle cavity
AO maps, a seamless Voronoi water caustics web, and a 128x128 RGBA8 soft radial
contact AO shadow disk into assets/materials/.

Usage:
    python3 tools/generate_pbr_maps.py
"""

from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image


OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "materials"
SIZE = 256
CONTACT_AO_SIZE = 128
SEED = 20261226


def _smoothstep(t: np.ndarray) -> np.ndarray:
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def tileable_value_noise(
    size: int, freq_x: int, freq_y: int, rng: np.random.Generator
) -> np.ndarray:
    """Seamless periodic 2D value noise with exact integer wrapping periods."""
    grid = rng.random((freq_y, freq_x), dtype=np.float32)

    ys = (np.arange(size, dtype=np.float32) / size) * freq_y
    xs = (np.arange(size, dtype=np.float32) / size) * freq_x

    y0 = np.floor(ys).astype(np.int32) % freq_y
    x0 = np.floor(xs).astype(np.int32) % freq_x
    y1 = (y0 + 1) % freq_y
    x1 = (x0 + 1) % freq_x

    fy = _smoothstep(ys - np.floor(ys))[:, None]
    fx = _smoothstep(xs - np.floor(xs))[None, :]

    v00 = grid[np.ix_(y0, x0)]
    v10 = grid[np.ix_(y0, x1)]
    v01 = grid[np.ix_(y1, x0)]
    v11 = grid[np.ix_(y1, x1)]

    top = v00 * (1.0 - fx) + v10 * fx
    bot = v01 * (1.0 - fx) + v11 * fx
    return top * (1.0 - fy) + bot * fy


def tileable_fbm(
    size: int,
    base_fx: int,
    base_fy: int,
    octaves: int,
    rng: np.random.Generator,
    persistence: float = 0.5,
) -> np.ndarray:
    """Multi-octave seamless periodic fBm normalized to [0, 1]."""
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    amp_sum = 0.0
    fx = base_fx
    fy = base_fy
    for _ in range(octaves):
        # Clamp frequency to half size to stay well below Nyquist.
        cfx = min(fx, size // 2)
        cfy = min(fy, size // 2)
        acc += amp * tileable_value_noise(size, max(1, cfx), max(1, cfy), rng)
        amp_sum += amp
        amp *= persistence
        fx *= 2
        fy *= 2
    acc /= max(amp_sum, 1e-6)
    lo, hi = float(acc.min()), float(acc.max())
    if hi - lo > 1e-6:
        acc = (acc - lo) / (hi - lo)
    return acc


def periodic_blur(arr: np.ndarray, sigma_x: float, sigma_y: float | None = None) -> np.ndarray:
    """Separable circular Gaussian blur via FFT (100% seamless)."""
    if sigma_y is None:
        sigma_y = sigma_x
    h, w = arr.shape
    fy = np.fft.fftfreq(h).astype(np.float32)[:, None]
    fx = np.fft.fftfreq(w).astype(np.float32)[None, :]
    kernel = np.exp(
        -2.0 * (np.pi ** 2) * ((fx * sigma_x) ** 2 + (fy * sigma_y) ** 2)
    )
    out = np.fft.ifft2(np.fft.fft2(arr) * kernel).real
    return out.astype(np.float32)


def height_to_normal(height: np.ndarray, strength: float) -> np.ndarray:
    """Compute seamless tangent-space RGB normal map via periodic Scharr filter.

    Uses OpenGL/Godot tangent-space convention:
      +X (R > 128) points right (+U)
      +Y (G > 128) points up (-row, +V)
      +Z (B > 128) points out of surface toward viewer
    """
    h = height.astype(np.float32)
    # Periodic neighbors via np.roll (zero edge seams)
    tl = np.roll(np.roll(h, 1, axis=0), 1, axis=1)
    tc = np.roll(h, 1, axis=0)
    tr = np.roll(np.roll(h, 1, axis=0), -1, axis=1)
    ml = np.roll(h, 1, axis=1)
    mr = np.roll(h, -1, axis=1)
    bl = np.roll(np.roll(h, -1, axis=0), 1, axis=1)
    bc = np.roll(h, -1, axis=0)
    br = np.roll(np.roll(h, -1, axis=0), -1, axis=1)

    # Scharr 3x3 gradient kernels (normalized by 32.0)
    dh_dx = ((3.0 * tr + 10.0 * mr + 3.0 * br) - (3.0 * tl + 10.0 * ml + 3.0 * bl)) / 32.0
    dh_dy_down = ((3.0 * bl + 10.0 * bc + 3.0 * br) - (3.0 * tl + 10.0 * tc + 3.0 * tr)) / 32.0

    # OpenGL tangent-space: nx = -dh/du, ny = -dh/dv = +dh/d(row)
    nx = -dh_dx * strength
    ny = dh_dy_down * strength
    nz = np.ones_like(h, dtype=np.float32)

    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    rgb = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], axis=-1)
    return np.clip(np.round(rgb * 255.0), 0, 255).astype(np.uint8)


def map_range_u8(arr: np.ndarray, out_min: float, out_max: float) -> np.ndarray:
    lo, hi = float(arr.min()), float(arr.max())
    norm = (arr - lo) / max(hi - lo, 1e-6)
    val = out_min + norm * (out_max - out_min)
    return np.clip(np.round(val * 255.0), 0, 255).astype(np.uint8)


def save_rgb(name: str, data: np.ndarray) -> None:
    Image.fromarray(data, mode="RGB").save(OUT_DIR / name, format="PNG", optimize=True)


def save_gray(name: str, data: np.ndarray) -> None:
    Image.fromarray(data, mode="L").save(OUT_DIR / name, format="PNG", optimize=True)


def save_rgba(name: str, data: np.ndarray) -> None:
    Image.fromarray(data, mode="RGBA").save(OUT_DIR / name, format="PNG", optimize=True)


def tileable_voronoi_f2_minus_f1(
    size: int, num_cells: int, rng: np.random.Generator
) -> np.ndarray:
    """Seamless toroidal Voronoi F2 - F1 distance field in [0, 1]."""
    pts = rng.random((num_cells, 2), dtype=np.float32)  # (x, y) in [0, 1)
    coords = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)
    yy, xx = np.meshgrid(coords, coords, indexing="ij")

    d1 = np.full((size, size), 1e9, dtype=np.float32)
    d2 = np.full((size, size), 1e9, dtype=np.float32)

    for px, py in pts:
        dx = np.abs(xx - px)
        dx = np.minimum(dx, 1.0 - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, 1.0 - dy)
        dist = np.sqrt(dx * dx + dy * dy)

        mask1 = dist < d1
        d2 = np.where(mask1, d1, np.minimum(d2, dist))
        d1 = np.where(mask1, dist, d1)

    edge = d2 - d1
    edge /= max(float(edge.max()), 1e-6)
    return edge


def build_wood_maps(rng: np.random.Generator) -> None:
    coords = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    yy, xx = np.meshgrid(coords, coords, indexing="ij")

    num_planks = 4
    plank_pos = yy * num_planks
    plank_frac = plank_pos - np.floor(plank_pos)
    plank_id = np.floor(plank_pos).astype(np.int32)

    # Subtle bevel groove between horizontal planks
    edge_dist = np.minimum(plank_frac, 1.0 - plank_frac)
    groove = 1.0 - _smoothstep(edge_dist / 0.055)  # 1 inside groove, 0 on flat face

    # Slight vertical end-joint staggered per plank
    end_offsets = np.array([0.15, 0.62, 0.37, 0.83], dtype=np.float32)
    xj = np.abs((xx - end_offsets[plank_id]) % 1.0)
    xj = np.minimum(xj, 1.0 - xj)
    end_groove = (1.0 - _smoothstep(xj / 0.014)) * 0.65

    plank_seam = np.maximum(groove, end_groove)

    # Slight height variation per plank so planks catch light differently
    plank_tone = np.array([0.0, 0.16, -0.10, 0.08], dtype=np.float32)[plank_id]

    # Oak grain: flowing anisotropic rings + pores
    warp_oak = tileable_fbm(SIZE, 3, 4, 4, rng)
    grain_wave_oak = np.sin(
        (yy * 14.0 + warp_oak * 2.2 + plank_tone * 3.0) * 2.0 * np.pi
    ) * 0.5 + 0.5
    fine_fibers_oak = tileable_fbm(SIZE, 4, 36, 4, rng, persistence=0.55)
    pores_oak = tileable_fbm(SIZE, 12, 64, 3, rng, persistence=0.6)
    pores_oak = np.clip((pores_oak - 0.62) / 0.38, 0.0, 1.0)

    oak_h = (
        0.52 * fine_fibers_oak
        + 0.34 * grain_wave_oak
        + 0.14 * plank_tone
        - 0.22 * pores_oak
        - 0.72 * plank_seam
    )
    oak_h = periodic_blur(oak_h, 0.55, 0.45)

    # Maple grain: tighter, silkier, gentler pores and subtler seam
    warp_maple = tileable_fbm(SIZE, 4, 5, 4, rng)
    grain_wave_maple = np.sin(
        (yy * 20.0 + warp_maple * 1.45 - plank_tone * 2.5) * 2.0 * np.pi
    ) * 0.5 + 0.5
    fine_fibers_maple = tileable_fbm(SIZE, 6, 44, 4, rng, persistence=0.5)
    maple_h = (
        0.56 * fine_fibers_maple
        + 0.32 * grain_wave_maple
        + 0.10 * plank_tone
        - 0.48 * plank_seam
    )
    maple_h = periodic_blur(maple_h, 0.55, 0.45)

    save_rgb("mat_wood_oak_normal.png", height_to_normal(oak_h, strength=2.6))
    save_rgb("mat_wood_maple_normal.png", height_to_normal(maple_h, strength=1.85))

    # Calibrated satin/matte wood roughness in [0.58, 0.78]
    rough_base = 0.65 * (1.0 - fine_fibers_oak) + 0.25 * pores_oak + 0.35 * plank_seam
    save_gray("mat_wood_roughness.png", map_range_u8(rough_base, 0.58, 0.78))

    # Gentle plank crevice AO in [0.78, 1.0] (never dirty or black!)
    ao_field = 1.0 - np.clip(0.85 * plank_seam + 0.15 * pores_oak, 0.0, 1.0)
    ao_field = periodic_blur(ao_field, 0.9)
    ao_val = 0.78 + 0.22 * np.clip(ao_field, 0.0, 1.0)
    save_gray("mat_wood_ao.png", np.clip(np.round(ao_val * 255.0), 0, 255).astype(np.uint8))


def build_sandstone_maps(rng: np.random.Generator) -> None:
    coords = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    yy, xx = np.meshgrid(coords, coords, indexing="ij")

    # Dressed Egyptian ashlar stone joints: 4 rows x 2 columns running bond
    rows = 4
    cols = 2
    ry = yy * rows
    row_id = np.floor(ry).astype(np.int32)
    ry_frac = ry - np.floor(ry)

    rx = (xx * cols + 0.5 * (row_id % 2)) % cols
    col_id = np.floor(rx).astype(np.int32)
    rx_frac = rx - np.floor(rx)

    dy = np.minimum(ry_frac, 1.0 - ry_frac)
    dx = np.minimum(rx_frac, 1.0 - rx_frac)

    # Slight organic wobble along mortar seams
    wobble = (tileable_fbm(SIZE, 8, 8, 3, rng) - 0.5) * 0.014
    horiz_mortar = 1.0 - _smoothstep((dy + wobble) / 0.052)
    vert_mortar = 1.0 - _smoothstep((dx + wobble * 0.6) / 0.028)
    mortar = np.maximum(horiz_mortar, vert_mortar)

    # Sedimentary bedding strata + fine sandstone grit + tiny wind pits
    strata_warp = tileable_fbm(SIZE, 3, 6, 3, rng)
    strata = np.sin((yy * 9.0 + strata_warp * 0.9) * 2.0 * np.pi) * 0.5 + 0.5
    grit_med = tileable_fbm(SIZE, 16, 16, 4, rng, persistence=0.58)
    grit_fine = tileable_fbm(SIZE, 48, 48, 2, rng, persistence=0.6)
    pits = np.clip((0.36 - grit_med) / 0.36, 0.0, 1.0) ** 1.4

    block_seed = np.array(
        [[0.00, 0.06], [-0.04, 0.05], [0.03, -0.05], [-0.02, 0.04]], dtype=np.float32
    )
    block_h = block_seed[row_id % rows, col_id % cols]

    sand_h = (
        0.22 * strata
        + 0.34 * grit_med
        + 0.24 * grit_fine
        + block_h
        - 0.20 * pits
        - 0.68 * mortar
    )
    sand_h = periodic_blur(sand_h, 0.5)

    save_rgb("mat_sandstone_normal.png", height_to_normal(sand_h, strength=3.0))

    # Matte natural sandstone roughness in [0.74, 0.90]
    rough = 0.45 * grit_fine + 0.30 * pits + 0.45 * mortar
    save_gray("mat_sandstone_roughness.png", map_range_u8(rough, 0.74, 0.90))

    # Gentle mortar seam AO in [0.76, 1.0]
    ao_field = 1.0 - np.clip(0.88 * mortar + 0.16 * pits, 0.0, 1.0)
    ao_field = periodic_blur(ao_field, 1.1)
    ao_val = 0.76 + 0.24 * np.clip(ao_field, 0.0, 1.0)
    save_gray(
        "mat_sandstone_ao.png",
        np.clip(np.round(ao_val * 255.0), 0, 255).astype(np.uint8),
    )


def build_marble_maps(rng: np.random.Generator) -> None:
    coords = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    yy, xx = np.meshgrid(coords, coords, indexing="ij")

    warp1 = tileable_fbm(SIZE, 3, 3, 4, rng, persistence=0.55)
    warp2 = tileable_fbm(SIZE, 6, 6, 4, rng, persistence=0.52)

    vein_field = np.sin((xx * 2.0 + yy * 1.0 + warp1 * 1.9 + warp2 * 0.55) * 2.0 * np.pi)
    vein = np.exp(-((vein_field) ** 2) / 0.085).astype(np.float32)
    micro_polish = tileable_fbm(SIZE, 12, 12, 3, rng, persistence=0.45)

    # Very subtle vein micro-relief (polished royal marble!)
    marble_h = -0.35 * vein + 0.18 * micro_polish
    marble_h = periodic_blur(marble_h, 0.8)

    save_rgb("mat_marble_normal.png", height_to_normal(marble_h, strength=1.85))

    # Polished stone roughness in [0.34, 0.48] (veins slightly less glossy)
    rough = 0.65 * vein + 0.35 * micro_polish
    save_gray("mat_marble_roughness.png", map_range_u8(rough, 0.34, 0.48))


def build_stone_maps(rng: np.random.Generator) -> None:
    coords = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    yy, xx = np.meshgrid(coords, coords, indexing="ij")

    # Subtle carved chamfered block border + chiseled stipple relief
    ex = np.minimum(xx, 1.0 - xx)
    ey = np.minimum(yy, 1.0 - yy)
    edge = np.minimum(ex, ey)
    bevel = _smoothstep(edge / 0.07)

    # Chisel marks (angled cellular facets + rock noise)
    facets = tileable_voronoi_f2_minus_f1(SIZE, 36, rng)
    rock = tileable_fbm(SIZE, 8, 8, 4, rng, persistence=0.58)
    stipple = tileable_fbm(SIZE, 32, 32, 3, rng, persistence=0.55)
    chisel = np.sin((xx * 18.0 + yy * 18.0 + rock * 2.2) * 2.0 * np.pi) * 0.5 + 0.5

    stone_h = (
        0.34 * rock
        + 0.24 * facets
        + 0.18 * stipple
        + 0.12 * chisel
        + 0.28 * bevel
    )
    stone_h = periodic_blur(stone_h, 0.55)

    save_rgb("mat_stone_normal.png", height_to_normal(stone_h, strength=5.2))

    # Carved stone roughness in [0.62, 0.78]
    rough = 0.45 * (1.0 - facets) + 0.35 * stipple + 0.20 * (1.0 - bevel)
    save_gray("mat_stone_roughness.png", map_range_u8(rough, 0.62, 0.78))


def build_metal_maps(rng: np.random.Generator) -> None:
    # Fine directional horizontal brushed metal micro-grooves
    brush_coarse = tileable_fbm(SIZE, 2, 48, 3, rng, persistence=0.55)
    brush_fine = tileable_fbm(SIZE, 4, 112, 2, rng, persistence=0.6)
    subtle_roll = tileable_fbm(SIZE, 4, 4, 2, rng, persistence=0.4)

    metal_h = 0.52 * brush_coarse + 0.38 * brush_fine + 0.10 * subtle_roll
    # Stretch horizontally to keep directional brush feel silky
    metal_h = periodic_blur(metal_h, sigma_x=1.4, sigma_y=0.25)

    save_rgb("mat_metal_normal.png", height_to_normal(metal_h, strength=1.15))

    # Authentic metallic sheen variation in [0.18, 0.38]
    rough = 0.55 * (1.0 - brush_coarse) + 0.30 * brush_fine + 0.15 * subtle_roll
    save_gray("mat_metal_roughness.png", map_range_u8(rough, 0.18, 0.38))


def build_enamel_maps(rng: np.random.Generator) -> None:
    # Ultra-fine subtle hammered/lacquer orange-peel micro-grain
    peel = tileable_fbm(SIZE, 20, 20, 3, rng, persistence=0.5)
    macro = tileable_fbm(SIZE, 6, 6, 2, rng, persistence=0.45)

    enamel_h = 0.62 * peel + 0.38 * macro
    enamel_h = periodic_blur(enamel_h, 0.9)

    save_rgb("mat_enamel_normal.png", height_to_normal(enamel_h, strength=1.45))

    # Balanced glossy enamel/plastic roughness in [0.22, 0.34]
    rough = 0.58 * macro + 0.42 * peel
    save_gray("mat_enamel_roughness.png", map_range_u8(rough, 0.22, 0.34))


def build_water_caustics(rng: np.random.Generator) -> None:
    # Dual-scale seamless Voronoi cellular light web with liquid domain warp
    c1 = tileable_voronoi_f2_minus_f1(SIZE, 24, rng)
    c2 = tileable_voronoi_f2_minus_f1(SIZE, 44, rng)

    # Smooth ridge response eliminates flat polygonal cell patches
    web1 = np.exp(-(c1 ** 2) / 0.009).astype(np.float32)
    web2 = np.exp(-(c2 ** 2) / 0.012).astype(np.float32)
    raw = np.clip(0.80 * web1 + 0.45 * web2, 0.0, 1.0)

    # Periodic fBm domain warp for natural curved sun-refracted ribbons
    warp_x = (tileable_fbm(SIZE, 4, 4, 3, rng) - 0.5) * 14.0
    warp_y = (tileable_fbm(SIZE, 4, 4, 3, rng) - 0.5) * 14.0
    yy, xx = np.meshgrid(np.arange(SIZE), np.arange(SIZE), indexing="ij")
    sx = np.mod(np.round(xx + warp_x).astype(np.int32), SIZE)
    sy = np.mod(np.round(yy + warp_y).astype(np.int32), SIZE)
    caustics = raw[sy, sx]
    caustics = periodic_blur(caustics, 1.0)
    lo, hi = float(caustics.min()), float(caustics.max())
    caustics = (caustics - lo) / max(hi - lo, 1e-6)
    caustics = np.power(caustics, 1.28)
    save_gray("mat_water_caustics.png", np.clip(np.round(caustics * 255.0), 0, 255).astype(np.uint8))


def build_contact_ao() -> None:
    # 128x128 RGBA8 smooth radial Gaussian shadow disk
    # Warm dark shadow tint (0.06, 0.04, 0.02), peak alpha 0.48 -> 0.0 at edges
    lin = np.linspace(-1.0, 1.0, CONTACT_AO_SIZE, dtype=np.float32)
    yy, xx = np.meshgrid(lin, lin, indexing="ij")
    r2 = xx * xx + yy * yy
    r = np.sqrt(r2)

    gauss = np.exp(-r2 / 0.22).astype(np.float32)
    # Smooth window reaching exact 0.0 at r >= 0.96 so quad borders never clip visibly
    window = 1.0 - _smoothstep((r - 0.55) / 0.41)
    alpha = gauss * window * 0.48
    alpha = np.where(r >= 0.97, 0.0, alpha)

    rgba = np.zeros((CONTACT_AO_SIZE, CONTACT_AO_SIZE, 4), dtype=np.uint8)
    rgba[..., 0] = int(round(0.06 * 255.0))
    rgba[..., 1] = int(round(0.04 * 255.0))
    rgba[..., 2] = int(round(0.02 * 255.0))
    rgba[..., 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    save_rgba("mat_contact_ao.png", rgba)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(SEED)

    build_wood_maps(rng)
    build_sandstone_maps(rng)
    build_marble_maps(rng)
    build_stone_maps(rng)
    build_metal_maps(rng)
    build_enamel_maps(rng)
    build_water_caustics(rng)
    build_contact_ao()

    total_bytes = 0
    print(f"Generated PBR maps in {OUT_DIR}:")
    for p in sorted(OUT_DIR.glob("*.png")):
        sz = p.stat().st_size
        total_bytes += sz
        im = Image.open(p)
        arr = np.asarray(im)
        if im.mode == "RGB":
            rm, gm, bm = arr[..., 0].mean(), arr[..., 1].mean(), arr[..., 2].mean()
            print(f"  {p.name:28s} {im.size[0]}x{im.size[1]} {im.mode:4s} {sz:6d} B | mean RGB=({rm:5.1f},{gm:5.1f},{bm:5.1f})")
        elif im.mode == "RGBA":
            am = arr[..., 3]
            print(f"  {p.name:28s} {im.size[0]}x{im.size[1]} {im.mode:4s} {sz:6d} B | alpha=[{am.min()},{am.max()}] edge_max={max(am[0].max(), am[-1].max(), am[:,0].max(), am[:,-1].max())}")
        else:
            print(f"  {p.name:28s} {im.size[0]}x{im.size[1]} {im.mode:4s} {sz:6d} B | val=[{arr.min()/255:.2f},{arr.max()/255:.2f}] mean={arr.mean()/255:.2f}")
    print(f"Total folder size: {total_bytes} bytes ({total_bytes / 1024.0:.1f} KB)")
    assert total_bytes < 750 * 1024, f"Exceeded 750 KB budget: {total_bytes}"


if __name__ == "__main__":
    main()
