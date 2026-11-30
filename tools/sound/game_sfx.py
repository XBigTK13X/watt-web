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


def synth_bid_placed():
    buf = np.zeros(int(0.28 * SAMPLE_RATE), dtype=np.float64)
    chip = soft_tactile_thump(duration=0.042, center_hz=1350.0, thump_start_hz=170.0, thump_end_hz=78.0, seed=31)
    note_a = warm_rhodes_tone(369.99, 0.15, mod_index=0.30, decay=13.0, warmth=0.14, attack_sec=0.006)
    note_b = warm_rhodes_tone(493.88, 0.20, mod_index=0.35, decay=10.0, warmth=0.16, attack_sec=0.006)
    place_event(buf, chip, 0.0, 0.60)
    place_event(buf, note_a, 0.006, 0.65)
    place_event(buf, note_b, 0.080, 0.80)
    out = add_room_tail(buf, mix=0.16)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.005, 0.035), -16.0)


def synth_auction_won():
    buf = np.zeros(int(0.85 * SAMPLE_RATE), dtype=np.float64)
    gavel = soft_tactile_thump(duration=0.065, center_hz=950.0, thump_start_hz=145.0, thump_end_hz=48.0, seed=41)
    place_event(buf, gavel, 0.0, 0.70)
    arp_notes = [(369.99, 0.02), (440.00, 0.13), (587.33, 0.24), (739.99, 0.35)]
    for freq, start_sec in arp_notes:
        tone = warm_rhodes_tone(freq, 0.45, mod_index=0.38, decay=5.5, warmth=0.18, attack_sec=0.008)
        place_event(buf, tone, start_sec, 0.65)
    out = add_room_tail(buf, mix=0.22)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.006, 0.060), -14.0)


def synth_resource_bought():
    buf = np.zeros(int(0.42 * SAMPLE_RATE), dtype=np.float64)
    clack_one = soft_tactile_thump(duration=0.045, center_hz=1100.0, thump_start_hz=150.0, thump_end_hz=64.0, seed=51)
    clack_two = soft_tactile_thump(duration=0.042, center_hz=1400.0, thump_start_hz=175.0, thump_end_hz=76.0, seed=52)
    place_event(buf, clack_one, 0.0, 0.65)
    place_event(buf, clack_two, 0.085, 0.55)
    for freq, start_sec in [(329.63, 0.02), (392.00, 0.105), (493.88, 0.19)]:
        tone = warm_rhodes_tone(freq, 0.20, mod_index=0.30, decay=10.5, warmth=0.15, attack_sec=0.006)
        place_event(buf, tone, start_sec, 0.62)
    out = add_room_tail(buf, mix=0.16)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.005, 0.040), -15.5)


def synth_city_built():
    buf = np.zeros(int(0.72 * SAMPLE_RATE), dtype=np.float64)
    impact = soft_tactile_thump(duration=0.085, center_hz=850.0, thump_start_hz=135.0, thump_end_hz=42.0, seed=61)
    place_event(buf, impact, 0.0, 0.80)
    chord_freqs = [(220.00, 0.02), (293.66, 0.07), (369.99, 0.12), (440.00, 0.17)]
    for freq, start_sec in chord_freqs:
        tone = warm_rhodes_tone(freq, 0.52, mod_index=0.35, decay=5.0, warmth=0.20, attack_sec=0.010)
        place_event(buf, tone, start_sec, 0.58)
    out = add_room_tail(buf, mix=0.22)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.006, 0.060), -14.0)


def synth_phase_change():
    buf = np.zeros(int(0.70 * SAMPLE_RATE), dtype=np.float64)
    tone_one = warm_rhodes_tone(329.63, 0.34, mod_index=0.28, decay=6.5, warmth=0.18, attack_sec=0.014)
    tone_two = warm_rhodes_tone(440.00, 0.48, mod_index=0.32, decay=4.8, warmth=0.20, attack_sec=0.014)
    place_event(buf, tone_one, 0.01, 0.65)
    place_event(buf, tone_two, 0.18, 0.80)
    out = add_room_tail(buf, mix=0.22)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.010, 0.060), -15.5)


def synth_step_transition():
    buf = np.zeros(int(1.15 * SAMPLE_RATE), dtype=np.float64)
    notes = [(220.00, 0.02), (293.66, 0.16), (369.99, 0.30), (440.00, 0.44), (587.33, 0.58)]
    for idx, (freq, start_sec) in enumerate(notes):
        dur = 0.55 if idx == len(notes) - 1 else 0.34
        decay = 4.2 if idx == len(notes) - 1 else 6.8
        tone = warm_rhodes_tone(freq, dur, mod_index=0.34, decay=decay, warmth=0.18, attack_sec=0.014)
        place_event(buf, tone, start_sec, 0.62)
    out = add_room_tail(buf, mix=0.24)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.010, 0.075), -14.0)


def synth_power_up():
    buf = np.zeros(int(1.05 * SAMPLE_RATE), dtype=np.float64)
    charge_dur = 0.46
    tt = time_axis(charge_dur)
    charge_freq = 98.0 * (2.5 ** (tt / charge_dur))
    charge_phase = 2.0 * np.pi * np.cumsum(charge_freq) / SAMPLE_RATE
    hum = np.sin(charge_phase) * 0.7 + np.sin(2.0 * charge_phase) * 0.2
    hum_env = np.minimum(1.0, tt / 0.06) * (tt / charge_dur) * np.minimum(1.0, (charge_dur - tt) / 0.05)
    place_event(buf, butter_lowpass(hum * hum_env, 900.0, order=2), 0.0, 0.55)
    snap = soft_tactile_thump(duration=0.065, center_hz=1100.0, thump_start_hz=150.0, thump_end_hz=52.0, seed=91)
    place_event(buf, snap, 0.42, 0.65)
    chord = [(220.00, 0.52), (293.66, 0.56), (440.00, 0.60), (587.33, 0.52), (739.99, 0.38)]
    for freq, gain in chord:
        tone = warm_rhodes_tone(freq, 0.62, mod_index=0.35, decay=4.2, warmth=0.22, attack_sec=0.016)
        place_event(buf, tone, 0.43, gain)
    out = add_room_tail(buf, mix=0.24)
    return normalize_to_db(apply_edge_fades(soft_saturate(out, 1.05), 0.010, 0.075), -14.0)
