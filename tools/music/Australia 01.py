import os
import random
import struct

TICKS_PER_QUARTER = 480
TIME_SIG_NUMERATOR = 4
TIME_SIG_DENOMINATOR_POWER = 2
BEATS_PER_BAR = 4.0
TICKS_PER_BAR = int(round(BEATS_PER_BAR * TICKS_PER_QUARTER))
LEGATO_PROGRAMS = {40, 41, 42, 48, 49, 60, 68, 73, 75, 77}

SEED_VALUE = 30101
TEMPO_BPM = 44
TARGET_SECONDS = 264
ROOT_NOTE_CLASS = 2
SCALE_INTERVALS = [0, 2, 4, 7, 9]
DRONE_PROGRAM = 58
BED_PROGRAM = 89
PLUCK_PROGRAM = 24
LEAD_PROGRAM = 75
USE_PITCH_BEND = True
USE_GRACE_NOTES = False

MOTIF_PRIMARY = [
    (0, 2.0), (2, 1.0), (3, 1.0), (4, 3.0),
    (3, 1.0), (2, 2.0), (1, 1.0), (0, 3.0),
]
MOTIF_ANSWER = [
    (4, 1.5), (5, 0.5), (4, 2.0), (2, 1.5),
    (3, 0.5), (1, 2.0), (2, 1.0), (0, 3.0),
]


def clamp_value(value, minimum, maximum):
    return max(minimum, min(maximum, value))


def encode_variable_length(value):
    if value <= 0:
        return b"\x00"
    chunks = []
    remaining = value
    while remaining > 0:
        chunks.append(remaining & 0x7F)
        remaining >>= 7
    chunks.reverse()
    encoded = bytearray()
    for ii in range(len(chunks) - 1):
        encoded.append(chunks[ii] | 0x80)
    encoded.append(chunks[-1])
    return bytes(encoded)


def build_scale_pitches(root_class, intervals, low_pitch, high_pitch):
    pitches = []
    for pitch in range(low_pitch, high_pitch + 1):
        if (pitch - root_class) % 12 in intervals:
            pitches.append(pitch)
    return pitches


def build_chord_voicing(scale_pitches, degree_index, low_pitch, high_pitch):
    usable = [pitch for pitch in scale_pitches if low_pitch <= pitch <= high_pitch]
    if len(usable) < 3:
        return [low_pitch, low_pitch + 4, low_pitch + 7]
    base_index = degree_index % len(usable)
    first_note = usable[base_index]
    second_note = usable[(base_index + 2) % len(usable)]
    if second_note <= first_note:
        second_note += 12
    third_note = usable[(base_index + 4) % len(usable)]
    while third_note <= second_note:
        third_note += 12
    voicing = sorted(list({
        clamp_value(first_note, low_pitch, high_pitch),
        clamp_value(second_note, low_pitch, high_pitch),
        clamp_value(third_note, low_pitch, high_pitch),
    }))
    if len(voicing) == 3:
        return voicing
    return [
        clamp_value(first_note, low_pitch, high_pitch),
        clamp_value(first_note + 5, low_pitch, high_pitch),
        clamp_value(first_note + 7, low_pitch, high_pitch),
    ]


def add_note_event(events, channel, pitch, velocity, start_tick, end_tick):
    safe_pitch = clamp_value(pitch, 0, 127)
    safe_velocity = clamp_value(velocity, 44, 76)
    safe_start = max(0, start_tick)
    if end_tick <= safe_start:
        return
    events.append((safe_start, 2, bytes([0x90 | channel, safe_pitch, safe_velocity])))
    events.append((end_tick, 1, bytes([0x80 | channel, safe_pitch, 0])))


def add_pitch_bend(events, channel, bend_value, tick):
    clamped_bend = clamp_value(bend_value, 0, 16383)
    events.append((max(0, tick), 0, bytes([0xE0 | channel, clamped_bend & 0x7F, (clamped_bend >> 7) & 0x7F])))


def add_modulation_ramp(events, channel, start_tick, end_tick, peak_mod):
    duration = end_tick - start_tick
    if duration <= 0:
        return
    hold_end = start_tick + int(round(duration * 0.35))
    ramp_end = start_tick + int(round(duration * 0.85))
    events.append((start_tick, 0, bytes([0xB0 | channel, 1, 0])))
    events.append((hold_end, 0, bytes([0xB0 | channel, 1, 0])))
    steps = 5
    for ii in range(1, steps + 1):
        mod_val = int(round(peak_mod * (ii / float(steps))))
        tick = hold_end + int(round((ramp_end - hold_end) * (ii / float(steps))))
        events.append((tick, 0, bytes([0xB0 | channel, 1, clamp_value(mod_val, 0, 127)])))
    events.append((end_tick, 0, bytes([0xB0 | channel, 1, 0])))


def add_expression_curve(events, channel, start_tick, end_tick, low_value=50, peak_value=90):
    if end_tick <= start_tick:
        return
    span = end_tick - start_tick
    for tick in range(start_tick, end_tick, 24):
        progress = (tick - start_tick) / float(span)
        swell = 1.0 - abs(2.0 * progress - 1.0)
        expression_value = int(round(low_value + (peak_value - low_value) * swell))
        events.append((tick, 0, bytes([0xB0 | channel, 11, clamp_value(expression_value, 40, 110)])))
    events.append((end_tick, 0, bytes([0xB0 | channel, 11, clamp_value(low_value, 40, 110)])))


def add_channel_setup(events, channel, program_number, volume, pan, expression):
    events.append((0, 0, bytes([0xC0 | channel, clamp_value(program_number, 0, 127)])))
    events.append((0, 0, bytes([0xB0 | channel, 1, 0])))
    events.append((0, 0, bytes([0xB0 | channel, 7, clamp_value(volume, 0, 127)])))
    events.append((0, 0, bytes([0xB0 | channel, 10, clamp_value(pan, 0, 127)])))
    events.append((0, 0, bytes([0xB0 | channel, 11, clamp_value(expression, 0, 127)])))
    events.append((0, 0, bytes([0xB0 | channel, 91, 0])))


def encode_track(events):
    sorted_events = sorted(events, key=lambda item: (item[0], item[1]))
    track_bytes = bytearray()
    previous_tick = 0
    for tick, priority, payload in sorted_events:
        delta = max(0, tick - previous_tick)
        track_bytes.extend(encode_variable_length(delta))
        track_bytes.extend(payload)
        previous_tick = tick
    track_bytes.extend(b"\x00\xFF\x2F\x00")
    return b"MTrk" + struct.pack(">L", len(track_bytes)) + bytes(track_bytes)


def compute_arc_velocities(motif_list, center_index, transpose_steps, lead_scale, rng):
    note_count = len(motif_list)
    peak_index = 0
    best_score = -1.0
    for ii in range(note_count):
        degree_offset, duration_beats = motif_list[ii]
        note_index = clamp_value(center_index + degree_offset + transpose_steps, 0, len(lead_scale) - 1)
        score = lead_scale[note_index] + duration_beats * 4.0
        if score > best_score:
            best_score = score
            peak_index = ii
    peak_index = clamp_value(peak_index, 1, max(1, note_count - 2))
    entry_vel = rng.randint(46, 52)
    peak_vel = rng.randint(68, 76)
    cadence_vel = rng.randint(44, 50)
    velocities = []
    for ii in range(note_count):
        if ii <= peak_index:
            ratio = ii / float(peak_index)
            velocities.append(int(round(entry_vel + (peak_vel - entry_vel) * ratio)))
        else:
            ratio = (ii - peak_index) / float(max(1, note_count - 1 - peak_index))
            velocities.append(int(round(peak_vel + (cadence_vel - peak_vel) * ratio)))
    return velocities


def emit_melody_phrases(events, lead_scale, total_ticks, rng):
    center_index = len(lead_scale) // 2 - 1
    phrase_sequence = [
        (MOTIF_PRIMARY, 0, 2.5),
        (MOTIF_ANSWER, 0, 3.5),
        (MOTIF_PRIMARY, 2, 2.5),
        (MOTIF_ANSWER, -1, 4.0),
    ]
    cursor_tick = TICKS_PER_BAR
    phrase_step = 0
    is_legato = LEAD_PROGRAM in LEGATO_PROGRAMS
    while cursor_tick < total_ticks - TICKS_PER_BAR:
        motif_list, transpose_steps, rest_beats = phrase_sequence[phrase_step % len(phrase_sequence)]
        phrase_start = cursor_tick
        velocities = compute_arc_velocities(motif_list, center_index, transpose_steps, lead_scale, rng)
        note_count = len(motif_list)
        for ii in range(note_count):
            degree_offset, duration_beats = motif_list[ii]
            duration_ticks = int(round(duration_beats * TICKS_PER_QUARTER))
            if cursor_tick + duration_ticks > total_ticks:
                break
            note_index = clamp_value(center_index + degree_offset + transpose_steps, 0, len(lead_scale) - 1)
            pitch = lead_scale[note_index]
            jitter = rng.randint(-14, 14)
            note_start = max(0, cursor_tick + jitter)
            next_start = cursor_tick + duration_ticks
            if is_legato and ii < note_count - 1:
                note_end = min(total_ticks, next_start + rng.randint(20, 35))
            else:
                note_end = min(total_ticks, next_start - 20)
            note_end = max(note_start + 100, note_end)
            vel = velocities[ii]
            if USE_GRACE_NOTES and duration_beats >= 1.5 and rng.random() < 0.45:
                grace_index = clamp_value(note_index - 1, 0, len(lead_scale) - 1)
                grace_ticks = 85
                add_note_event(events, 3, lead_scale[grace_index], clamp_value(vel - 8, 44, 62), note_start, note_start + grace_ticks)
                add_note_event(events, 3, pitch, vel, note_start + grace_ticks, note_end)
            else:
                add_note_event(events, 3, pitch, vel, note_start, note_end)
            if duration_beats >= 1.5:
                add_modulation_ramp(events, 3, note_start, note_end, rng.randint(38, 54))
            if USE_PITCH_BEND and duration_beats >= 2.0:
                add_pitch_bend(events, 3, 7600, note_start)
                add_pitch_bend(events, 3, 8192, note_start + int(duration_ticks * 0.25))
                add_pitch_bend(events, 3, 8320, note_start + int(duration_ticks * 0.6))
                add_pitch_bend(events, 3, 8192, note_end)
            cursor_tick = next_start
        add_expression_curve(events, 3, phrase_start, min(total_ticks, cursor_tick), 50, 90)
        cursor_tick += int(round(rest_beats * TICKS_PER_QUARTER))
        phrase_step += 1


def generate_midi(output_path):
    rng = random.Random(SEED_VALUE)
    seconds_per_bar = BEATS_PER_BAR * 60.0 / TEMPO_BPM
    total_bars = max(24, int(round(TARGET_SECONDS / seconds_per_bar)))
    total_ticks = total_bars * TICKS_PER_BAR

    bed_scale = build_scale_pitches(ROOT_NOTE_CLASS, SCALE_INTERVALS, 52, 69)
    pluck_scale = build_scale_pitches(ROOT_NOTE_CLASS, SCALE_INTERVALS, 55, 74)
    lead_scale = build_scale_pitches(ROOT_NOTE_CLASS, SCALE_INTERVALS, 60, 81)

    drone_root = 36 + (ROOT_NOTE_CLASS % 12)
    drone_fifth = clamp_value(drone_root + 7, 36, 48)

    tempo_events = []
    microseconds_per_quarter = int(round(60000000 / TEMPO_BPM))
    tempo_events.append((0, 0, b"\xFF\x51\x03" + struct.pack(">I", microseconds_per_quarter)[1:]))
    tempo_events.append((0, 0, bytes([0xFF, 0x58, 0x04, TIME_SIG_NUMERATOR, TIME_SIG_DENOMINATOR_POWER, 24, 8])))

    drone_events = []
    bed_events = []
    pluck_events = []
    lead_events = []

    add_channel_setup(drone_events, 0, DRONE_PROGRAM, 88, 64, 70)
    add_channel_setup(bed_events, 1, BED_PROGRAM, 80, 46, 68)
    add_channel_setup(pluck_events, 2, PLUCK_PROGRAM, 86, 84, 82)
    add_channel_setup(lead_events, 3, LEAD_PROGRAM, 100, 58, 84)

    progression = [0, 3, 4, 2, 0, 2, 3, 0]

    for bar_index in range(total_bars):
        bar_start = bar_index * TICKS_PER_BAR
        if bar_index % 4 == 0:
            phrase_end = min(total_ticks, bar_start + 4 * TICKS_PER_BAR + 120)
            drone_pitch = drone_root if (bar_index // 4) % 4 != 2 else drone_fifth
            drone_start = max(0, bar_start + rng.randint(-14, 14))
            add_note_event(drone_events, 0, drone_pitch, rng.randint(48, 56), drone_start, phrase_end)
            add_expression_curve(drone_events, 0, bar_start, min(total_ticks, bar_start + 4 * TICKS_PER_BAR), 50, 90)

        if bar_index % 2 == 0:
            chord_degree = progression[(bar_index // 2) % len(progression)]
            voicing = build_chord_voicing(bed_scale, chord_degree, 52, 69)
            chord_end = min(total_ticks, bar_start + 2 * TICKS_PER_BAR + 80)
            roll_step = rng.randint(18, 36)
            for jj in range(len(voicing)):
                voice_start = max(0, bar_start + jj * roll_step + rng.randint(-10, 10))
                add_note_event(bed_events, 1, voicing[jj], rng.randint(44, 52), voice_start, chord_end)
            add_expression_curve(bed_events, 1, bar_start, min(total_ticks, bar_start + 2 * TICKS_PER_BAR), 50, 90)

    pluck_tick = TICKS_PER_QUARTER
    pluck_step = 0
    while pluck_tick < total_ticks - TICKS_PER_QUARTER:
        chord_degree = progression[(pluck_tick // (2 * TICKS_PER_BAR)) % len(progression)]
        pluck_degree = (chord_degree + (pluck_step * 2) % 5) % len(pluck_scale)
        note_start = max(0, pluck_tick + rng.randint(-14, 14))
        note_end = min(total_ticks, pluck_tick + TICKS_PER_QUARTER * 2)
        add_note_event(pluck_events, 2, pluck_scale[pluck_degree], rng.randint(46, 58), note_start, note_end)
        pluck_tick += rng.choice([3, 4, 5, 6]) * TICKS_PER_QUARTER
        pluck_step += 1
    for bar_index in range(0, total_bars, 4):
        seg_start = bar_index * TICKS_PER_BAR
        seg_end = min(total_ticks, seg_start + 4 * TICKS_PER_BAR)
        add_expression_curve(pluck_events, 2, seg_start, seg_end, 50, 90)

    emit_melody_phrases(lead_events, lead_scale, total_ticks, rng)

    header_chunk = b"MThd" + struct.pack(">LHHH", 6, 1, 5, TICKS_PER_QUARTER)
    midi_bytes = (
        header_chunk
        + encode_track(tempo_events)
        + encode_track(drone_events)
        + encode_track(bed_events)
        + encode_track(pluck_events)
        + encode_track(lead_events)
    )

    output_directory = os.path.dirname(output_path)
    if output_directory:
        os.makedirs(output_directory, exist_ok=True)
    with open(output_path, "wb") as output_file:
        output_file.write(midi_bytes)


def main():
    output_path = os.environ.get("OUTPUT_MID", "out.mid")
    generate_midi(output_path)


if __name__ == "__main__":
    main()
