import numpy as np

from .synthesis import (
    SAMPLE_RATE,
    add_room_tail,
    apply_edge_fades,
    butter_lowpass,
    normalize_to_db,
    place_event,
    soft_saturate,
    soft_tactile_thump,
    time_axis,
    warm_rhodes_tone,
)


def synth_ui_hover():
    buf = np.zeros(int(0.055 * SAMPLE_RATE), dtype=np.float64)
    pip = warm_rhodes_tone(739.99, 0.045, mod_index=0.15, decay=55.0, warmth=0.05, attack_sec=0.005)
    place_event(buf, pip, 0.0, 0.5)
    return normalize_to_db(apply_edge_fades(buf, 0.005, 0.015), -24.0)


def synth_ui_click():
    buf = np.zeros(int(0.095 * SAMPLE_RATE), dtype=np.float64)
    click = soft_tactile_thump(duration=0.042, center_hz=1150.0, thump_start_hz=175.0, thump_end_hz=72.0, seed=12)
    pip = warm_rhodes_tone(440.00, 0.075, mod_index=0.25, decay=28.0, warmth=0.12, attack_sec=0.004)
    place_event(buf, click, 0.0, 0.75)
    place_event(buf, pip, 0.003, 0.45)
    out = add_room_tail(buf, mix=0.10)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.003, 0.020), -18.0)


def synth_action_invalid():
    buf = np.zeros(int(0.36 * SAMPLE_RATE), dtype=np.float64)
    for idx, (freq_a, freq_b, start_sec) in enumerate([(164.81, 123.47, 0.0), (146.83, 110.00, 0.13)]):
        tt = time_axis(0.18)
        env = np.minimum(1.0, tt / 0.012) * np.exp(-tt * 11.5)
        tone = np.sin(2.0 * np.pi * freq_a * tt) * 0.55 + np.sin(2.0 * np.pi * freq_b * tt) * 0.45
        tone += np.sin(2.0 * np.pi * (freq_a * 2.0) * tt) * 0.15
        warm = butter_lowpass(tone * env, 520.0, order=2)
        thud = soft_tactile_thump(duration=0.045, center_hz=700.0, thump_start_hz=120.0, thump_end_hz=48.0, seed=20 + idx)
        place_event(buf, warm, start_sec, 0.85)
        place_event(buf, thud, start_sec, 0.35)
    out = add_room_tail(buf, mix=0.12)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.06), 0.008, 0.035), -16.0)


def synth_turn_alert():
    buf = np.zeros(int(0.58 * SAMPLE_RATE), dtype=np.float64)
    for freq, start_sec, gain in [(493.88, 0.01, 0.68), (587.33, 0.14, 0.80)]:
        tone = warm_rhodes_tone(freq, 0.36, mod_index=0.30, decay=7.0, warmth=0.14, attack_sec=0.010)
        place_event(buf, tone, start_sec, gain)
    out = add_room_tail(buf, mix=0.20)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.008, 0.050), -15.5)
