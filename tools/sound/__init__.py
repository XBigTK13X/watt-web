import os

from .game_sfx import (
    synth_auction_won,
    synth_bid_placed,
    synth_city_built,
    synth_phase_change,
    synth_power_up,
    synth_resource_bought,
    synth_step_transition,
)
from .synthesis import ensure_dir, write_wav_mono
from .ui_sfx import (
    synth_action_invalid,
    synth_turn_alert,
    synth_ui_click,
    synth_ui_hover,
)


SOUND_GENERATORS = [
    ("ui_hover.wav", synth_ui_hover),
    ("ui_click.wav", synth_ui_click),
    ("action_invalid.wav", synth_action_invalid),
    ("bid_placed.wav", synth_bid_placed),
    ("auction_won.wav", synth_auction_won),
    ("resource_bought.wav", synth_resource_bought),
    ("city_built.wav", synth_city_built),
    ("phase_change.wav", synth_phase_change),
    ("turn_alert.wav", synth_turn_alert),
    ("step_transition.wav", synth_step_transition),
    ("power_up.wav", synth_power_up),
]


def generate_all_sounds(root_dir):
    sound_dir = ensure_dir(os.path.join(root_dir, "asset", "generated", "audio", "sound"))
    total = len(SOUND_GENERATORS)
    for step, (file_name, generator_fn) in enumerate(SOUND_GENERATORS, start=1):
        print(f"Generating audio {step}/{total}: {file_name}")
        samples = generator_fn()
        write_wav_mono(os.path.join(sound_dir, file_name), samples)
