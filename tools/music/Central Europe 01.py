import os
import random
import struct


TICKS_PER_QUARTER = 480
LEGATO_PROGRAMS = {40, 41, 42, 48, 49, 60, 68, 73, 75, 77}
SEED_VALUE = 30501
TEMPO_BPM = 46
TARGET_SECONDS = 264
TIME_SIG_NUMERATOR = 3
TIME_SIG_DENOMINATOR_POWER = 2
BEATS_PER_BAR = 3.0
ROOT_NOTE_CLASS = 9
SCALE_INTERVALS = [0, 2, 3, 5, 7, 9, 11]
DRONE_PROGRAM = 42
BED_PROGRAM = 48
PLUCK_PROGRAM = 46
LEAD_PROGRAM = 41
USE_PITCH_BEND = False
USE_GRACE_NOTES = False

MOTIF_PRIMARY = (
    (0, 1.5),
    (2, 0.75),
    (3, 0.75),
    (4, 1.5),
    (3, 0.75),
    (2, 0.75),
    (1, 1.5),
    (0, 1.5),
    (-1, 1.5),
    (0, 1.5),
)

MOTIF_ANSWER = (
    (2, 1.5),
    (4, 0.75),
    (5, 0.75),
    (4, 1.5),
    (3, 0.75),
    (2, 0.75),
    (1, 1.5),
    (2, 0.75),
    (0, 0.75),
    (0, 1.5),
)

CHORD_PROGRESSION = (0, 3, 4, 0, 5, 2, 4, 0)


def clamp_value(value, minimum, maximum):
    if value < minimum:
        return minimum
    if value > maximum:
        return maximum
    return value


def encode_variable_length(value):
    buffer_bytes = [value & 0x7F]
    remaining = value >> 7
    while remaining > 0:
        buffer_bytes.append((remaining & 0x7F) | 0x80)
        remaining >>= 7
    buffer_bytes.reverse()
    return bytes(buffer_bytes)


def build_scale_pitches(root_class, intervals, low_pitch, high_pitch):
    pitches = []
    for octave in range(-1, 10):
        base_pitch = (octave + 1) * 12 + root_class
        for interval in intervals:
            candidate = base_pitch + interval
            if low_pitch <= candidate <= high_pitch:
                pitches.append(candidate)
    return sorted(set(pitches))


def build_chord_voicing(scale_pitches, degree_index, low_pitch, high_pitch):
    if not scale_pitches:
        return [60, 64, 67]
    scale_length = len(scale_pitches)
    anchor_index = scale_length // 2
    target_degree = anchor_index + degree_index
    chord_notes = []
    for step_offset in (0, 2, 4, 6):
        candidate_index = clamp_value(target_degree + step_offset, 0, scale_length - 1)
        pitch = scale_pitches[candidate_index]
        while pitch < low_pitch:
            pitch += 12
        while pitch > high_pitch:
            pitch -= 12
        if pitch not in chord_notes:
            chord_notes.append(pitch)
    return sorted(chord_notes)


def add_note_event(events, channel, pitch, velocity, start_tick, end_tick):
    safe_start = max(0, int(start_tick))
    safe_end = max(safe_start + 24, int(end_tick))
    safe_pitch = clamp_value(int(pitch), 24, 108)
    safe_velocity = clamp_value(int(velocity), 44, 76)
    events.append((safe_start, 3, bytes([0x90 | channel, safe_pitch, safe_velocity])))
    events.append((safe_end, 1, bytes([0x80 | channel, safe_pitch, 0])))


def add_control_change(events, channel, controller, value, tick):
    safe_tick = max(0, int(tick))
    safe_value = clamp_value(int(value), 0, 127)
    events.append((safe_tick, 2, bytes([0xB0 | channel, controller, safe_value])))


def add_pitch_bend(events, channel, bend_value, tick):
    safe_tick = max(0, int(tick))
    clamped_bend = clamp_value(int(bend_value), 0, 16383)
    least_byte = clamped_bend & 0x7F
    most_byte = (clamped_bend >> 7) & 0x7F
    events.append((safe_tick, 2, bytes([0xE0 | channel, least_byte, most_byte])))


def add_modulation_ramp(events, channel, start_tick, end_tick, peak_mod):
    duration = end_tick - start_tick
    if duration < int(TICKS_PER_QUARTER * 1.5):
        return
    delay_tick = start_tick + int(duration * 0.35)
    peak_tick = start_tick + int(duration * 0.85)
    add_control_change(events, channel, 1, 0, start_tick)
    steps = 5
    for step_index in range(1, steps + 1):
        fraction = step_index / float(steps)
        step_tick = delay_tick + int((peak_tick - delay_tick) * fraction)
        mod_value = int(peak_mod * fraction)
        add_control_change(events, channel, 1, mod_value, step_tick)
    add_control_change(events, channel, 1, 0, end_tick)


def add_expression_curve(events, channel, start_tick, end_tick, low_value=50, peak_value=90):
    span = max(24, int(end_tick - start_tick))
    step_ticks = 24
    current_tick = max(0, int(start_tick))
    while current_tick <= end_tick:
        progress = (current_tick - start_tick) / float(span)
        if progress <= 0.5:
            curve = progress * 2.0
        else:
            curve = (1.0 - progress) * 2.0
        expression_value = int(low_value + (peak_value - low_value) * curve)
        add_control_change(events, channel, 11, expression_value, current_tick)
        current_tick += step_ticks


def add_channel_setup(events, channel, program_number, volume, pan, expression):
    events.append((0, 0, bytes([0xC0 | channel, clamp_value(program_number, 0, 127)])))
    add_control_change(events, channel, 7, volume, 0)
    add_control_change(events, channel, 10, pan, 0)
    add_control_change(events, channel, 11, expression, 0)
    add_control_change(events, channel, 1, 0, 0)
    add_control_change(events, channel, 91, 0, 0)


def encode_track(events):
    sorted_events = sorted(events, key=lambda item: (item[0], item[1]))
    track_bytes = bytearray()
    last_tick = 0
    for event_tick, _, payload in sorted_events:
        delta = max(0, event_tick - last_tick)
        track_bytes.extend(encode_variable_length(delta))
        track_bytes.extend(payload)
        last_tick = event_tick
    track_bytes.extend(b"\x00\xFF\x2F\x00")
    return b"MTrk" + struct.pack(">I", len(track_bytes)) + bytes(track_bytes)


def compute_arc_velocities(motif_list, center_index, transpose_steps, lead_scale, rng):
    pitches = []
    for step_offset, _ in motif_list:
        scale_index = clamp_value(center_index + transpose_steps + step_offset, 0, len(lead_scale) - 1)
        pitches.append(lead_scale[scale_index])
    high_pitch = max(pitches)
    low_pitch = min(pitches)
    pitch_span = max(1, high_pitch - low_pitch)
    note_count = len(motif_list)
    velocities = []
    for note_index, pitch in enumerate(pitches):
        position_fraction = note_index / float(max(1, note_count - 1))
        pitch_fraction = (pitch - low_pitch) / float(pitch_span)
        if position_fraction < 0.25:
            base_velocity = rng.randint(46, 52)
        elif position_fraction < 0.7:
            base_velocity = 60 + int(14 * pitch_fraction) + rng.randint(-2, 2)
            base_velocity = clamp_value(base_velocity, 68, 76)
        else:
            base_velocity = rng.randint(44, 50)
        velocities.append(base_velocity)
    return pitches, velocities


def emit_chamber_accompaniment(events, scale_pitches, total_ticks, rng):
    bar_ticks = int(BEATS_PER_BAR * TICKS_PER_QUARTER)
    bar_index = 0
    current_tick = 0
    while current_tick < total_ticks:
        degree = CHORD_PROGRESSION[bar_index % len(CHORD_PROGRESSION)]
        bass_notes = build_chord_voicing(scale_pitches, degree, 36, 52)
        bed_notes = build_chord_voicing(scale_pitches, degree, 48, 67)
        counter_notes = build_chord_voicing(scale_pitches, degree, 55, 76)
        phrase_bars = 2
        if bar_index % phrase_bars == 0:
            phrase_end = min(total_ticks, current_tick + bar_ticks * phrase_bars)
            add_expression_curve(events, 0, current_tick, phrase_end, 50, 86)
            add_expression_curve(events, 1, current_tick, phrase_end, 50, 90)
            add_expression_curve(events, 2, current_tick, phrase_end, 50, 84)
        drone_start = current_tick + rng.randint(-12, 12)
        drone_end = min(total_ticks, current_tick + bar_ticks - 18)
        add_note_event(events, 0, bass_notes[0], rng.randint(44, 52), drone_start, drone_end)
        roll_offset = 0
        for voice_index, pitch in enumerate(bed_notes[:3]):
            voice_start = current_tick + roll_offset + rng.randint(-10, 10)
            voice_end = min(total_ticks, current_tick + bar_ticks - 12)
            add_note_event(events, 1, pitch, rng.randint(45, 54) + voice_index, voice_start, voice_end)
            roll_offset += rng.randint(18, 34)
        beat_step = TICKS_PER_QUARTER
        for beat_index in range(int(BEATS_PER_BAR)):
            if beat_index == 0 and bar_index % 2 == 1:
                continue
            note_pitch = counter_notes[(bar_index + beat_index) % len(counter_notes)]
            note_start = current_tick + beat_index * beat_step + rng.randint(-14, 14)
            note_end = note_start + int(beat_step * 0.9)
            add_note_event(events, 2, note_pitch, rng.randint(46, 56), note_start, note_end)
        current_tick += bar_ticks
        bar_index += 1


def emit_melody_phrases(events, lead_scale, total_ticks, rng):
    bar_ticks = int(BEATS_PER_BAR * TICKS_PER_QUARTER)
    center_index = len(lead_scale) // 2
    current_tick = bar_ticks
    phrase_index = 0
    is_legato = LEAD_PROGRAM in LEGATO_PROGRAMS
    while current_tick < total_ticks - bar_ticks * 2:
        motif_list = MOTIF_PRIMARY if phrase_index % 2 == 0 else MOTIF_ANSWER
        transpose_steps = (phrase_index % 3) - 1
        pitches, velocities = compute_arc_velocities(motif_list, center_index, transpose_steps, lead_scale, rng)
        phrase_cursor = current_tick
        note_positions = []
        for note_index, (_, duration_beats) in enumerate(motif_list):
            duration_ticks = int(duration_beats * TICKS_PER_QUARTER)
            if phrase_cursor + duration_ticks >= total_ticks - bar_ticks:
                break
            jitter = rng.randint(-14, 14)
            note_start = max(0, phrase_cursor + jitter)
            note_positions.append((note_start, duration_ticks, pitches[note_index], velocities[note_index]))
            phrase_cursor += duration_ticks
        if note_positions:
            phrase_end = note_positions[-1][0] + note_positions[-1][1]
            add_expression_curve(events, 3, note_positions[0][0], phrase_end, 50, 90)
        for note_index, (note_start, duration_ticks, pitch, velocity) in enumerate(note_positions):
            is_last_note = note_index == len(note_positions) - 1
            if is_legato and not is_last_note:
                next_start = note_positions[note_index + 1][0]
                note_end = max(note_start + int(duration_ticks * 0.85), next_start + rng.randint(20, 35))
            else:
                note_end = note_start + int(duration_ticks * 0.92)
            if USE_GRACE_NOTES and note_index == 2 and duration_ticks >= TICKS_PER_QUARTER:
                grace_pitch = clamp_value(pitch - 2, 48, 88)
                add_note_event(events, 3, grace_pitch, rng.randint(44, 50), max(0, note_start - 70), note_start)
            if USE_PITCH_BEND and note_index in (1, 4):
                add_pitch_bend(events, 3, 7400, note_start)
                add_pitch_bend(events, 3, 8192, note_start + int(duration_ticks * 0.35))
            add_note_event(events, 3, pitch, velocity, note_start, note_end)
            if duration_ticks >= int(TICKS_PER_QUARTER * 1.5):
                add_modulation_ramp(events, 3, note_start, note_end, rng.randint(38, 54))
        rest_bars = 2 if phrase_index % 2 == 1 else 1
        current_tick = phrase_cursor + bar_ticks * rest_bars
        phrase_index += 1


def build_midi_file(output_path):
    rng = random.Random(SEED_VALUE)
    microseconds_per_beat = int(60_000_000 / TEMPO_BPM)
    total_beats = TEMPO_BPM * (TARGET_SECONDS / 60.0)
    total_ticks = int(total_beats * TICKS_PER_QUARTER)

    meta_events = [
        (0, 0, b"\xFF\x51\x03" + microseconds_per_beat.to_bytes(3, "big")),
        (0, 0, bytes([0xFF, 0x58, 0x04, TIME_SIG_NUMERATOR, TIME_SIG_DENOMINATOR_POWER, 24, 8])),
    ]

    drone_events = []
    bed_events = []
    counter_events = []
    lead_events = []

    add_channel_setup(drone_events, 0, DRONE_PROGRAM, 74, 52, 78)
    add_channel_setup(bed_events, 1, BED_PROGRAM, 72, 74, 76)
    add_channel_setup(counter_events, 2, PLUCK_PROGRAM, 76, 44, 80)
    add_channel_setup(lead_events, 3, LEAD_PROGRAM, 88, 66, 86)

    scale_pitches = build_scale_pitches(ROOT_NOTE_CLASS, SCALE_INTERVALS, 36, 84)
    lead_scale = build_scale_pitches(ROOT_NOTE_CLASS, SCALE_INTERVALS, 52, 79)

    shared_accompaniment = []
    emit_chamber_accompaniment(shared_accompaniment, scale_pitches, total_ticks, rng)
    for event_tick, priority, payload in shared_accompaniment:
        channel = payload[0] & 0x0F
        if channel == 0:
            drone_events.append((event_tick, priority, payload))
        elif channel == 1:
            bed_events.append((event_tick, priority, payload))
        else:
            counter_events.append((event_tick, priority, payload))

    emit_melody_phrases(lead_events, lead_scale, total_ticks, rng)

    tracks = [
        encode_track(meta_events),
        encode_track(drone_events),
        encode_track(bed_events),
        encode_track(counter_events),
        encode_track(lead_events),
    ]

    header = b"MThd" + struct.pack(">IHHH", 6, 1, len(tracks), TICKS_PER_QUARTER)
    midi_bytes = header + b"".join(tracks)

    parent_directory = os.path.dirname(os.path.abspath(output_path))
    if parent_directory and not os.path.exists(parent_directory):
        os.makedirs(parent_directory, exist_ok=True)
    with open(output_path, "wb") as output_file:
        output_file.write(midi_bytes)


if __name__ == "__main__":
    output_midi_path = os.environ.get("OUTPUT_MID", "out.mid")
    build_midi_file(output_midi_path)
