#!/usr/bin/env python3
import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
import os
import shutil
import subprocess
import sys
import tempfile
import wave


def parse_args():
    parser = argparse.ArgumentParser(
        description="Run algorithmic MIDI scripts, render via FluidSynth SoundFont, and encode to Ogg Vorbis."
    )
    parser.add_argument(
        "input_path",
        help="Path to a .py composition script or a directory containing .py scripts",
    )
    parser.add_argument(
        "output_dir",
        help="Destination directory for the generated .ogg audio files",
    )
    parser.add_argument(
        "--soundfont",
        default="/usr/share/soundfonts/MS Basic.sf3",
        help="Path to .sf2/.sf3 SoundFont file (default: /usr/share/soundfonts/MS Basic.sf3)",
    )
    parser.add_argument(
        "--ogg-quality",
        type=float,
        default=6.0,
        help="Ogg Vorbis quality level passed to ffmpeg -q:a (default: 6.0)",
    )
    parser.add_argument(
        "--fade-seconds",
        type=float,
        default=3.0,
        help="Fade-in and fade-out duration in seconds (default: 3.0)",
    )
    parser.add_argument(
        "--jobs",
        type=int,
        default=12,
        help="Number of parallel worker processes (default: 12)",
    )
    return parser.parse_args()


def collect_script_files(input_abs_path):
    if os.path.isfile(input_abs_path):
        return [input_abs_path]
    if os.path.isdir(input_abs_path):
        return [
            os.path.join(input_abs_path, fname)
            for fname in sorted(os.listdir(input_abs_path))
            if fname.lower().endswith(".py")
            and os.path.isfile(os.path.join(input_abs_path, fname))
        ]
    return []


def get_wav_duration(wav_path):
    with wave.open(wav_path, "rb") as wav_file:
        frames = wav_file.getnframes()
        rate = wav_file.getframerate()
        if rate <= 0:
            return 0.0
        return frames / float(rate)


def convert_to_ogg(source_wav_path, target_ogg_path, quality, fade_seconds):
    filters = [
        "lowpass=f=11500",
        "aecho=0.8:0.88:42|68|95:0.22|0.16|0.11",
        "loudnorm=I=-16:TP=-1.5:LRA=8",
    ]
    if fade_seconds > 0:
        duration = get_wav_duration(source_wav_path)
        fade_out_start = max(0.0, duration - fade_seconds)
        filters.extend(
            [
                f"afade=t=in:st=0:d={fade_seconds}",
                f"afade=t=out:st={fade_out_start:.3f}:d={fade_seconds}",
            ]
        )

    cmd = [
        "ffmpeg",
        "-y",
        "-hide_banner",
        "-loglevel",
        "error",
        "-i",
        source_wav_path,
        "-vn",
        "-af",
        ",".join(filters),
        "-c:a",
        "libvorbis",
        "-q:a",
        str(quality),
        target_ogg_path,
    ]
    process = subprocess.run(cmd)
    if process.returncode != 0:
        raise RuntimeError(f"ffmpeg failed with exit code {process.returncode}")


def render_single_script(
    script_abs_path, output_dir_abs, soundfont_path, ogg_quality, fade_seconds
):
    base_name, _ = os.path.splitext(os.path.basename(script_abs_path))
    staging_root = tempfile.mkdtemp(prefix=f"fluidsynth_{base_name}_")

    try:
        temp_mid_path = os.path.join(staging_root, f"{base_name}.mid")
        temp_wav_path = os.path.join(staging_root, f"{base_name}.wav")

        env = os.environ.copy()
        env["OUTPUT_MID"] = temp_mid_path

        gen_process = subprocess.run([sys.executable, script_abs_path], env=env)
        if gen_process.returncode != 0:
            raise RuntimeError(
                f"Composition script failed with code {gen_process.returncode} on {script_abs_path}"
            )

        if not os.path.exists(temp_mid_path) or os.path.getsize(temp_mid_path) == 0:
            raise RuntimeError(f"No MIDI file produced for {script_abs_path}")

        synth_cmd = [
            "fluidsynth",
            "-ni",
            "-g",
            "0.85",
            "-r",
            "48000",
            "-R",
            "0",
            "-C",
            "0",
            "-F",
            temp_wav_path,
            soundfont_path,
            temp_mid_path,
        ]
        synth_process = subprocess.run(
            synth_cmd,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if synth_process.returncode != 0:
            raise RuntimeError(
                f"fluidsynth exited with code {synth_process.returncode} on {temp_mid_path}"
            )

        if not os.path.exists(temp_wav_path) or os.path.getsize(temp_wav_path) == 0:
            raise RuntimeError(f"No WAV file produced for {script_abs_path}")

        final_ogg_path = os.path.join(output_dir_abs, f"{base_name}.ogg")
        convert_to_ogg(temp_wav_path, final_ogg_path, ogg_quality, fade_seconds)
        return final_ogg_path
    finally:
        shutil.rmtree(staging_root, ignore_errors=True)


def main():
    args = parse_args()

    if not shutil.which("fluidsynth"):
        print(
            "Error: fluidsynth not found in PATH. Install with: sudo dnf install fluidsynth musescore-soundfont",
            file=sys.stderr,
        )
        sys.exit(1)

    if not os.path.exists(args.soundfont):
        print(f"Error: SoundFont not found at: {args.soundfont}", file=sys.stderr)
        sys.exit(1)

    if not shutil.which("ffmpeg"):
        print("Error: ffmpeg not found in PATH.", file=sys.stderr)
        sys.exit(1)

    input_abs_path = os.path.abspath(args.input_path)
    output_dir_abs = os.path.abspath(args.output_dir)

    script_files = collect_script_files(input_abs_path)
    if not script_files:
        print(f"Error: No .py files found at: {input_abs_path}", file=sys.stderr)
        sys.exit(1)

    if not os.path.exists(output_dir_abs):
        os.makedirs(output_dir_abs, exist_ok=True)

    total_files = len(script_files)
    worker_count = min(max(1, args.jobs), total_files)
    completed = 0

    with ProcessPoolExecutor(max_workers=worker_count) as executor:
        future_map = {
            executor.submit(
                render_single_script,
                script_path,
                output_dir_abs,
                args.soundfont,
                args.ogg_quality,
                args.fade_seconds,
            ): script_path
            for script_path in script_files
        }

        for future in as_completed(future_map):
            script_path = future_map[future]
            try:
                final_ogg_path = future.result()
                completed += 1
                print(f"{completed}/{total_files} Saved: {final_ogg_path}")
            except Exception as err:
                print(f"Error rendering {script_path}: {err}", file=sys.stderr)
                executor.shutdown(wait=False, cancel_futures=True)
                sys.exit(1)


if __name__ == "__main__":
    main()
