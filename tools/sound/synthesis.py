import math
import os
import wave
import numpy as np
from scipy import signal

SAMPLE_RATE = 44100


def ensure_dir(path):
    os.makedirs(path, exist_ok=True)
    return path


def time_axis(duration):
    count = max(1, int(round(duration * SAMPLE_RATE)))
    return np.arange(count, dtype=np.float64) / SAMPLE_RATE


def soft_saturate(samples, drive=1.05):
    return np.tanh(samples * drive) / math.tanh(drive)


def butter_lowpass(samples, cutoff_hz, order=2):
    nyquist = SAMPLE_RATE * 0.5
    norm_cutoff = min(0.98, max(0.001, cutoff_hz / nyquist))
    sos = signal.butter(order, norm_cutoff, btype="low", output="sos")
    return signal.sosfilt(sos, samples)


def butter_bandpass(samples, low_hz, high_hz, order=2):
    nyquist = SAMPLE_RATE * 0.5
    low_norm = min(0.95, max(0.001, low_hz / nyquist))
    high_norm = min(0.98, max(low_norm + 0.01, high_hz / nyquist))
    sos = signal.butter(order, [low_norm, high_norm], btype="band", output="sos")
    return signal.sosfilt(sos, samples)


def apply_edge_fades(samples, fade_in_sec=0.008, fade_out_sec=0.03):
    out = samples.copy()
    fade_in_count = min(len(out), int(fade_in_sec * SAMPLE_RATE))
    fade_out_count = min(len(out), int(fade_out_sec * SAMPLE_RATE))
    if fade_in_count > 0:
        out[:fade_in_count] *= np.linspace(0.0, 1.0, fade_in_count)
    if fade_out_count > 0:
        out[-fade_out_count:] *= np.linspace(1.0, 0.0, fade_out_count)
    return out


def add_room_tail(samples, mix=0.18):
    taps = [
        (0.018, 0.44),
        (0.034, 0.30),
        (0.055, 0.20),
        (0.082, 0.12),
    ]
    wet = np.zeros_like(samples)
    for delay_sec, gain in taps:
        offset = int(delay_sec * SAMPLE_RATE)
        if offset < len(samples):
            wet[offset:] += samples[:-offset] * gain
    wet = butter_lowpass(wet, 1900.0, order=2)
    return samples * (1.0 - mix * 0.3) + wet * mix


def warm_rhodes_tone(freq, duration, mod_index=0.35, decay=5.2, warmth=0.18, attack_sec=0.010):
    tt = time_axis(duration)
    attack = np.minimum(1.0, tt / max(0.002, attack_sec))
    mod_env = np.exp(-tt * (decay * 2.2))
    carrier_env = np.exp(-tt * decay) * attack
    modulator = np.sin(2.0 * np.pi * (freq * 2.0) * tt) * mod_index * mod_env
    fundamental = np.sin(2.0 * np.pi * freq * tt + modulator)
    harmonic_two = np.sin(2.0 * np.pi * (freq * 2.0) * tt) * warmth * np.exp(-tt * (decay * 1.8))
    return butter_lowpass((fundamental + harmonic_two) * carrier_env, 2600.0, order=2)


def soft_tactile_thump(duration=0.055, center_hz=1100.0, thump_start_hz=145.0, thump_end_hz=55.0, seed=42):
    rng = np.random.default_rng(seed)
    tt = time_axis(duration)
    noise = rng.standard_normal(len(tt))
    filtered_noise = butter_bandpass(noise, max(200.0, center_hz * 0.5), min(3200.0, center_hz * 1.4), order=2)
    noise_env = np.exp(-tt * 75.0) * np.minimum(1.0, tt / 0.004)
    freq_curve = thump_end_hz + (thump_start_hz - thump_end_hz) * np.exp(-tt * 85.0)
    phase = 2.0 * np.pi * np.cumsum(freq_curve) / SAMPLE_RATE
    thump = np.sin(phase) * np.exp(-tt * 55.0) * np.minimum(1.0, tt / 0.004)
    return filtered_noise * noise_env * 0.28 + thump * 0.72


def place_event(buffer, event_samples, start_sec, gain=1.0):
    start_idx = int(round(start_sec * SAMPLE_RATE))
    if start_idx >= len(buffer):
        return
    end_idx = min(len(buffer), start_idx + len(event_samples))
    count = end_idx - start_idx
    if count > 0:
        buffer[start_idx:end_idx] += event_samples[:count] * gain


def normalize_to_db(samples, target_db):
    peak = np.max(np.abs(samples))
    if peak < 1e-9:
        return samples
    target_amp = 10.0 ** (target_db / 20.0)
    return samples * (target_amp / peak)


def write_wav_mono(path, samples):
    clipped = np.clip(samples, -0.99, 0.99)
    pcm = (clipped * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SAMPLE_RATE)
        handle.writeframes(pcm.tobytes())
