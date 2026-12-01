import hashlib
import numpy as np
from PIL import Image, ImageChops, ImageEnhance
from scipy.ndimage import gaussian_filter


def _seed_from_key(key_text):
    digest = hashlib.blake2b(key_text.encode("utf-8"), digest_size=4).digest()
    return int.from_bytes(digest, "big")


def _normalized_noise(height, width, sigma, seed_val):
    rng = np.random.default_rng(seed_val)
    raw = rng.standard_normal((height, width)).astype(np.float32)
    if sigma > 0.4:
        raw = gaussian_filter(raw, sigma=sigma, mode="reflect")
    std = float(np.std(raw))
    if std > 1e-6:
        raw = raw / std
    return raw


def apply_paper_grain(image, seed_key, strength=0.045, warm_tint=True):
    rgba = image.convert("RGBA")
    arr = np.asarray(rgba, dtype=np.float32)
    height, width = arr.shape[:2]
    seed_val = _seed_from_key(seed_key)

    fine = _normalized_noise(height, width, 0.7, seed_val)
    coarse = _normalized_noise(height, width, 4.5, seed_val + 17)

    rng = np.random.default_rng(seed_val + 31)
    horiz_fibers = gaussian_filter(rng.standard_normal((height, width)).astype(np.float32), sigma=(0.45, 5.5), mode="reflect")
    vert_fibers = gaussian_filter(rng.standard_normal((height, width)).astype(np.float32), sigma=(5.5, 0.45), mode="reflect")
    linen = (horiz_fibers + vert_fibers) * 0.5
    linen_std = float(np.std(linen))
    if linen_std > 1e-6:
        linen = linen / linen_std

    grain = fine * 0.45 + coarse * 0.30 + linen * 0.25
    delta = grain * (255.0 * strength)

    alpha_mask = arr[:, :, 3] > 8
    for channel in range(3):
        channel_scale = 1.0
        if warm_tint and channel == 2:
            channel_scale = 0.85
        updated = arr[:, :, channel] + delta * channel_scale
        arr[:, :, channel] = np.where(alpha_mask, np.clip(updated, 0.0, 255.0), arr[:, :, channel])

    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def apply_matte_grain(image, seed_key, strength=0.015):
    rgba = image.convert("RGBA")
    arr = np.asarray(rgba, dtype=np.float32)
    height, width = arr.shape[:2]
    seed_val = _seed_from_key(seed_key)

    micro = _normalized_noise(height, width, 0.55, seed_val + 9)
    delta = micro * (255.0 * strength)
    alpha_mask = arr[:, :, 3] > 8
    for channel in range(3):
        updated = arr[:, :, channel] + delta
        arr[:, :, channel] = np.where(alpha_mask, np.clip(updated, 0.0, 255.0), arr[:, :, channel])

    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def apply_soft_vignette(image, strength=0.14):
    rgba = image.convert("RGBA")
    arr = np.asarray(rgba, dtype=np.float32)
    height, width = arr.shape[:2]

    yy = np.linspace(-1.0, 1.0, height, dtype=np.float32)[:, None]
    xx = np.linspace(-1.0, 1.0, width, dtype=np.float32)[None, :]
    radial = np.clip(np.sqrt(xx * xx + yy * yy) / 1.35, 0.0, 1.0)
    factor = 1.0 - (radial ** 2.2) * strength

    alpha_mask = arr[:, :, 3] > 8
    for channel in range(3):
        shaded = arr[:, :, channel] * factor
        arr[:, :, channel] = np.where(alpha_mask, np.clip(shaded, 0.0, 255.0), arr[:, :, channel])

    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def postprocess_asset_image(image, relative_name):
    if relative_name.startswith("card/") or relative_name.startswith("ui/card_frame"):
        textured = apply_paper_grain(image, relative_name, strength=0.028, warm_tint=True)
        return apply_soft_vignette(textured, strength=0.06)
    if relative_name == "ui/menu_backdrop":
        textured = apply_paper_grain(image, relative_name, strength=0.032, warm_tint=True)
        return apply_soft_vignette(textured, strength=0.18)
    if relative_name.startswith("ui/panel_frame"):
        textured = apply_paper_grain(image, relative_name, strength=0.022, warm_tint=False)
        return apply_soft_vignette(textured, strength=0.08)
    if relative_name.startswith("ui/"):
        return image
    if relative_name.startswith("token/"):
        return apply_paper_grain(image, relative_name, strength=0.024, warm_tint=False)
    if relative_name.startswith("automa/"):
        textured = apply_paper_grain(image, relative_name, strength=0.028, warm_tint=True)
        return apply_soft_vignette(textured, strength=0.06)
    return image
