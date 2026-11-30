#!/usr/bin/env python3
"""Clean the approved warrior pose sheets into innkeeper-style pixel cells.

Reads the six source JPEGs in tool/hero_art_src/warrior/sources/, segments
each figure from the dark background (connected components, sword and
shield stay attached, specks dropped), downscales with one standing
height across all poses and tiers, snaps to the innkeeper palette, and
paints a 1 px ink outline (32, 22, 18).

The B-sheet victory sword does not fit a 96×112 cell at innkeeper-like
body height, so cells are 96×168 with feet on y=164. This tool does not
hook the frames into the live rig.

Usage:
  python3 tool/hero_warrior_from_sheets.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_warrior_art import (
    INK,
    INK_RGB,
    SHEET_BG,
    SHEET_LABEL,
    SHEET_PANEL,
    build_palette,
    ink_outline,
    load_rgba,
    nn,
    quantize,
    repo_root,
    try_font,
)


ROOT = repo_root()
SRC_DIR = ROOT / "tool/hero_art_src/warrior/sources"
PROC_DIR = ROOT / "tool/hero_art_src/warrior/processed"
OUT4 = ROOT / "out4"
INNKEEPER_IDLE = ROOT / "tool/art_src/hero_warrior/ref/innkeeper_idle.png"

# 96×168: standing body ~100 px, victory sword still fits above the head.
CELL_W = 96
CELL_H = 168
FOOT_PAD = 4
BASELINE_Y = CELL_H - FOOT_PAD  # 164
TARGET_STANDING_H = 100  # idle / block-like standing bbox height in the cell

FRAME_ORDER = (
    "idle",
    "walk1",
    "walk2",
    "windup",
    "swing",
    "block",
    "dodge",
    "parry",
    "hit",
    "death",
    "victory",
)
A_POSES = ("idle", "walk1", "walk2", "windup", "swing")
B_POSES = ("block", "dodge", "parry", "hit", "death", "victory")
# Poses used to measure the sheet's standing scale (no raised sword, not crouched).
A_REF_POSES = ("idle", "walk1", "walk2")
B_REF_POSES = ("block", "parry", "hit")
TIERS = ("none", "low", "high")

SHEETS = {
    "high": {"a": "high_a.jpg", "b": "high_b.jpg"},
    "low": {"a": "low_a.jpg", "b": "low_b.jpg"},
    "none": {"a": "none_a.jpg", "b": "none_b.jpg"},
}


def save_png(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, format="PNG", optimize=True, compress_level=9)


def luma_arr(rgb: np.ndarray) -> np.ndarray:
    return 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]


def segment_sheet(im: Image.Image) -> tuple[np.ndarray, np.ndarray, list[np.ndarray]]:
    """Return (rgb, foreground mask, list of per-figure bool masks, left to right)."""
    rgb = np.asarray(im.convert("RGB"), dtype=np.float32)
    h, w, _ = rgb.shape
    border = np.concatenate(
        [
            rgb[:6].reshape(-1, 3),
            rgb[-6:].reshape(-1, 3),
            rgb[:, :6].reshape(-1, 3),
            rgb[:, -6:].reshape(-1, 3),
        ]
    )
    bg = np.median(border, axis=0)
    dist = np.sqrt(((rgb - bg) ** 2).sum(-1))
    y = luma_arr(rgb)
    # Definite background is close to the sampled sheet colour AND darker
    # than the ink outline (luma ~24), so the flood does not eat cloaks.
    definite = ((dist < 14) & (y < 20)) | ((dist < 18) & (y < 16))
    structure = np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], dtype=bool)
    seed = np.zeros((h, w), dtype=bool)
    seed[0, :] = definite[0, :]
    seed[-1, :] = definite[-1, :]
    seed[:, 0] = definite[:, 0]
    seed[:, -1] = definite[:, -1]
    bg_mask = ndimage.binary_propagation(seed, mask=definite, structure=structure)
    # Two halo passes for JPEG ringing around the silhouette.
    for _ in range(2):
        touch = ndimage.binary_dilation(bg_mask, structure=structure) & ~bg_mask
        halo = (dist < 24) & (y < 22) & touch
        bg_mask = bg_mask | halo
    fg = ndimage.binary_closing(~bg_mask, structure=np.ones((3, 3), dtype=bool))
    labeled, nlab = ndimage.label(fg, structure=structure)
    if nlab == 0:
        return rgb, fg, []
    sizes = ndimage.sum(fg, labeled, list(range(1, nlab + 1)))
    keep = np.zeros(nlab + 1, dtype=bool)
    for i, size in enumerate(sizes, start=1):
        if size >= 400:
            keep[i] = True
    fg = keep[labeled]
    labeled, nlab = ndimage.label(fg, structure=structure)
    slices = ndimage.find_objects(labeled)
    comps: list[tuple[int, np.ndarray]] = []
    for i, sl in enumerate(slices, start=1):
        comps.append((sl[1].start, labeled == i))
    comps.sort(key=lambda t: t[0])
    return rgb, fg, [mask for _, mask in comps]


def extract_rgba(rgb: np.ndarray, mask: np.ndarray) -> Image.Image:
    """Crop the figure tightly with a 2 px pad, transparent background."""
    ys, xs = np.where(mask)
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    pad = 2
    h, w, _ = rgb.shape
    y0p, y1p = max(0, y0 - pad), min(h, y1 + pad)
    x0p, x1p = max(0, x0 - pad), min(w, x1 + pad)
    crop = rgb[y0p:y1p, x0p:x1p]
    m = mask[y0p:y1p, x0p:x1p]
    rgba = np.zeros((crop.shape[0], crop.shape[1], 4), dtype=np.uint8)
    rgba[..., :3] = crop.astype(np.uint8)
    rgba[m, 3] = 255
    return Image.fromarray(rgba, "RGBA"), (x0, y0, x1, y1)


def figure_metrics(mask: np.ndarray) -> dict:
    ys, xs = np.where(mask)
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    widths = mask[y0:y1].sum(1)
    max_w = int(widths.max()) if len(widths) else 1
    # Body / helm top: skip a thin raised sword, keep the helm.
    width_gate = max(10, int(max_w * 0.14))
    top_off = next((i for i, ww in enumerate(widths) if ww >= width_gate), 0)
    body_top = y0 + int(top_off)
    body_h = y1 - body_top
    # Horizontal centre of the torso, not the sword.
    band0 = body_top + int(body_h * 0.18)
    band1 = body_top + int(body_h * 0.78)
    band = mask[band0:band1]
    if band.any():
        _, bxs = np.where(band)
        body_cx = float(bxs.mean())
    else:
        body_cx = (x0 + x1) / 2.0
    return {
        "x0": x0,
        "y0": y0,
        "x1": x1,
        "y1": y1,
        "w": x1 - x0,
        "h": y1 - y0,
        "body_top": body_top,
        "body_h": body_h,
        "body_cx": body_cx,
        "feet_y": y1,
    }


def place_in_cell(
    rgba: Image.Image,
    scale: float,
    body_cx_in_crop: float,
    feet_y_in_crop: float,
) -> Image.Image:
    """Scale with LANCZOS, feet on the shared baseline, body centred in x."""
    nw = max(1, int(round(rgba.width * scale)))
    nh = max(1, int(round(rgba.height * scale)))
    scaled = rgba.resize((nw, nh), Image.Resampling.LANCZOS)
    cx = body_cx_in_crop * scale
    feet = feet_y_in_crop * scale
    dest_x = int(round(CELL_W / 2.0 - cx))
    dest_y = int(round(BASELINE_Y - feet))
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    # Paste may hang off the top (shouldn't at 96×168) or sides; clip safely.
    cell.alpha_composite(scaled, (dest_x, dest_y))
    return cell


def snap_feet(im: Image.Image) -> Image.Image:
    """Shift vertically so the last opaque row sits at baseline - 1."""
    arr = np.asarray(im)
    fg = arr[..., 3] >= 128
    if not fg.any():
        return im
    bot = int(np.where(fg.any(1))[0].max())
    dy = (BASELINE_Y - 1) - bot
    if dy == 0:
        return im
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(im, (0, dy))
    return out


def drop_tiny(im: Image.Image, min_px: int = 3) -> Image.Image:
    arr = np.asarray(im)
    fg = arr[..., 3] >= 128
    structure = np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], dtype=bool)
    labeled, nlab = ndimage.label(fg, structure=structure)
    if nlab == 0:
        return im
    sizes = ndimage.sum(fg, labeled, list(range(1, nlab + 1)))
    keep = np.zeros(nlab + 1, dtype=bool)
    for i, size in enumerate(sizes, start=1):
        if size >= min_px:
            keep[i] = True
    out = arr.copy()
    out[~keep[labeled], 3] = 0
    # Fully clear RGB on transparent pixels so no halo colour lingers.
    out[out[..., 3] == 0] = 0
    return Image.fromarray(out, "RGBA")


def process_tier(
    tier: str, pal: list[tuple[int, int, int]]
) -> tuple[dict[str, Image.Image], dict]:
    info: dict = {"tier": tier, "poses": {}}
    figures: dict[str, Image.Image] = {}
    metrics: dict[str, dict] = {}
    crops: dict[str, Image.Image] = {}

    for group, poses in (("a", A_POSES), ("b", B_POSES)):
        path = SRC_DIR / SHEETS[tier][group]
        rgb, _fg, masks = segment_sheet(Image.open(path))
        if len(masks) != len(poses):
            raise RuntimeError(
                f"{path.name}: expected {len(poses)} figures, got {len(masks)}"
            )
        for pose, mask in zip(poses, masks):
            met = figure_metrics(mask)
            crop, _raw_bbox = extract_rgba(rgb, mask)
            crop_arr = np.asarray(crop)
            cmask = crop_arr[..., 3] >= 128
            cmet = figure_metrics(cmask)
            crops[pose] = crop
            metrics[pose] = {
                **met,
                "crop_w": crop.width,
                "crop_h": crop.height,
                "crop_body_cx": cmet["body_cx"],
                "crop_feet_y": cmet["feet_y"],
                "src": path.name,
            }

    ref_names = A_REF_POSES + B_REF_POSES
    # One scale per *sheet group*, then we still want the same output standing
    # height, so A and B each get a scale that maps their ref height to target.
    a_ref = float(np.median([metrics[p]["h"] for p in A_REF_POSES]))
    b_ref = float(np.median([metrics[p]["h"] for p in B_REF_POSES]))
    scale_a = TARGET_STANDING_H / a_ref
    scale_b = TARGET_STANDING_H / b_ref
    info["ref_height_a"] = a_ref
    info["ref_height_b"] = b_ref
    info["scale_a"] = scale_a
    info["scale_b"] = scale_b

    for pose, met in metrics.items():
        scale = scale_a if pose in A_POSES else scale_b
        # Death must fit the cell width at this scale; shrink only if needed.
        out_w = met["crop_w"] * scale
        if pose == "death" and out_w > CELL_W - 2:
            scale = (CELL_W - 2) / met["crop_w"]
        cell = place_in_cell(
            crops[pose],
            scale,
            met["crop_body_cx"],
            met["crop_feet_y"],
        )
        cell = quantize(cell, pal)
        cell = drop_tiny(cell, min_px=3)
        cell = ink_outline(cell.copy())
        cell = snap_feet(cell)
        figures[pose] = cell
        info["poses"][pose] = {
            "src": met["src"],
            "src_bbox": [met["x0"], met["y0"], met["x1"], met["y1"]],
            "src_size": [met["w"], met["h"]],
            "scale": scale,
        }
    return figures, info


def write_sheet(tier: str, figures: dict[str, Image.Image]) -> Image.Image:
    gap = 0
    w = CELL_W * len(FRAME_ORDER)
    sheet = Image.new("RGBA", (w, CELL_H), (0, 0, 0, 0))
    for i, pose in enumerate(FRAME_ORDER):
        sheet.alpha_composite(figures[pose], (i * CELL_W, 0))
    return sheet


def write_review_strip(tier: str, figures: dict[str, Image.Image], scale: int = 3) -> None:
    font = try_font(18)
    cells = [nn(figures[p], scale) for p in FRAME_ORDER]
    gap = 8
    label_h = 28
    width = 16 + sum(c.width + gap for c in cells) - gap + 16
    height = 48 + cells[0].height + label_h + 16
    sheet = Image.new("RGBA", (width, height), SHEET_BG)
    d = ImageDraw.Draw(sheet)
    d.text((16, 12), f"Warrior  —  {tier}  (3×)", font=font, fill=SHEET_LABEL)
    x = 16
    y = 48
    for pose, cell in zip(FRAME_ORDER, cells):
        card = Image.new("RGBA", (cell.width, cell.height), SHEET_PANEL)
        card.alpha_composite(cell, (0, 0))
        sheet.alpha_composite(card, (x, y))
        tw = d.textlength(pose, font=font)
        d.text((x + (cell.width - tw) / 2, y + cell.height + 4), pose, font=font, fill=SHEET_LABEL)
        x += cell.width + gap
    save_png(sheet, OUT4 / f"warrior_{tier}_strip.png")


def write_tier_comparison(all_figs: dict[str, dict[str, Image.Image]], scale: int = 3) -> None:
    font = try_font(18)
    font_sm = try_font(16)
    cell_s = CELL_W * scale
    row_h = CELL_H * scale
    col_gap, row_gap = 12, 10
    header = 56
    footer = 24
    cols = 3
    width = 24 + cols * cell_s + (cols - 1) * col_gap + 24
    height = header + len(FRAME_ORDER) * (row_h + footer + row_gap) + 16
    sheet = Image.new("RGBA", (width, height), SHEET_BG)
    d = ImageDraw.Draw(sheet)
    d.text((24, 14), "Warrior  —  none / low / high  (3×)", font=font, fill=SHEET_LABEL)
    labels = ("none", "low", "high")
    for i, lab in enumerate(labels):
        x = 24 + i * (cell_s + col_gap)
        tw = d.textlength(lab, font=font)
        d.text((x + (cell_s - tw) / 2, 36), lab, font=font_sm, fill=SHEET_LABEL)
    y = header
    for pose in FRAME_ORDER:
        x = 24
        for tier in labels:
            card = Image.new("RGBA", (cell_s, row_h), SHEET_PANEL)
            card.alpha_composite(nn(all_figs[tier][pose], scale), (0, 0))
            sheet.alpha_composite(card, (x, y))
            x += cell_s + col_gap
        tw = d.textlength(pose, font=font_sm)
        d.text(((width - tw) / 2, y + row_h + 2), pose, font=font_sm, fill=SHEET_LABEL)
        y += row_h + footer + row_gap
    save_png(sheet, OUT4 / "warrior_tier_comparison.png")


def write_vs_innkeeper(idle_by_tier: dict[str, Image.Image], scale: int = 3) -> None:
    """Feet-aligned 3× comparison at 1:1 art pixels (town folk are the same 96-wide art)."""
    font = try_font(20)
    font_sm = try_font(16)
    inn = load_rgba(INNKEEPER_IDLE)
    # Place innkeeper (96×112, baseline 108) and warrior (96×168, baseline 164)
    # onto a shared canvas with a common ground line.
    ground = 164  # use the warrior baseline in a 168-tall art canvas
    canvas_h = 168
    subjects = [("innkeeper", inn, 108)] + [
        (f"warrior {tier}", idle_by_tier[tier], BASELINE_Y) for tier in TIERS
    ]
    gap = 16
    art_w = 16 + len(subjects) * (CELL_W + gap) - gap + 16
    art = Image.new("RGBA", (art_w, canvas_h + 8), (0, 0, 0, 0))
    # Ground line sits just under the feet.
    d0 = ImageDraw.Draw(art)
    d0.line((8, ground, art_w - 8, ground), fill=(80, 60, 44, 255))
    x = 16
    for name, sprite, baseline in subjects:
        dest_y = ground - baseline
        art.alpha_composite(sprite, (x, dest_y))
        x += CELL_W + gap
    preview = nn(art, scale)
    footer = 36
    header = 48
    sheet = Image.new("RGBA", (preview.width + 32, preview.height + header + footer), SHEET_BG)
    sheet.alpha_composite(preview, (16, header))
    d = ImageDraw.Draw(sheet)
    d.text((16, 12), "Idle vs innkeeper  —  same art pixels, feet on one line  (3×)", font=font, fill=SHEET_LABEL)
    x = 16 + 16 * scale
    for name, _, _ in subjects:
        tw = d.textlength(name, font=font_sm)
        # label under each 96-wide column
        d.text((x + (CELL_W * scale - tw) / 2, header + preview.height + 6), name, font=font_sm, fill=SHEET_LABEL)
        x += (CELL_W + gap) * scale
    save_png(sheet, OUT4 / "warrior_idle_vs_innkeeper.png")


def main() -> None:
    OUT4.mkdir(parents=True, exist_ok=True)
    PROC_DIR.mkdir(parents=True, exist_ok=True)

    innkeeper = load_rgba(INNKEEPER_IDLE)
    # Gather raw extracts once to build a shared palette, then process for real.
    # First pass: segment all, collect crop images, build palette, then quantize.
    all_crops: list[Image.Image] = []
    for tier in TIERS:
        for group in ("a", "b"):
            rgb, _fg, masks = segment_sheet(Image.open(SRC_DIR / SHEETS[tier][group]))
            for mask in masks:
                crop, _ = extract_rgba(rgb, mask)
                all_crops.append(crop)
    pal = build_palette([innkeeper], all_crops, max_colors=88)
    print(f"palette {len(pal)} colours (ink first={pal[0] == INK_RGB})")

    all_figs: dict[str, dict[str, Image.Image]] = {}
    manifest: dict = {
        "cell": [CELL_W, CELL_H],
        "baseline_y": BASELINE_Y,
        "foot_pad": FOOT_PAD,
        "target_standing_h": TARGET_STANDING_H,
        "frame_order": list(FRAME_ORDER),
        "ink": list(INK_RGB),
        "palette_size": len(pal),
        "note": (
            "Cells are 96×168 so the B-sheet victory sword fits at a standing "
            "height of 100 px. High helm is an open nasal helm, kept as drawn. "
            "Not hooked into the live hero rig."
        ),
        "tiers": {},
        "sources": {
            "high_a.jpg": "24cd3d7101500339824cc0e10f123eb3d8da48d538a4ffc15be2e3aaddaa7490",
            "high_b.jpg": "14a9ab462c76e2166495a2060fb3a55616a4544ce9ba9454543b005409dde5aa",
            "low_a.jpg": "d05a1387a6714625c03d1cbb69eb807a7f40252d866dd8213fd436347a610360",
            "low_b.jpg": "1ab26ac60426f39590f035117623c2ef296ae39a8e9daa6c155e847bce5e9c75",
            "none_a.jpg": "7cd45bfc98e085d98dd027bbc2ff061353bd513f6c171f6eafa060706f69e4c6",
            "none_b.jpg": "d7cb965725cf4df26b6f8701db2d1a3be89e5945e1dead0054c9571cb1218d25",
        },
    }

    for tier in TIERS:
        figures, info = process_tier(tier, pal)
        all_figs[tier] = figures
        manifest["tiers"][tier] = info
        for pose, im in figures.items():
            save_png(im, PROC_DIR / "cells" / tier / f"{pose}.png")
        sheet = write_sheet(tier, figures)
        save_png(sheet, PROC_DIR / "sheets" / f"warrior_{tier}.png")
        write_review_strip(tier, figures, scale=3)
        print(
            f"  {tier:4} scale_a={info['scale_a']:.4f} scale_b={info['scale_b']:.4f} "
            f"ref_a={info['ref_height_a']:.1f} ref_b={info['ref_height_b']:.1f}"
        )

    write_tier_comparison(all_figs, scale=3)
    write_vs_innkeeper({t: all_figs[t]["idle"] for t in TIERS}, scale=3)

    (PROC_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print("wrote", PROC_DIR)
    print("reviews", OUT4)
    print("done")


if __name__ == "__main__":
    main()
