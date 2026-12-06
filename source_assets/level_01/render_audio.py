"""Render the authored take with the ElevenLabs CLI and FFmpeg."""

import argparse
import base64
from concurrent.futures import ThreadPoolExecutor
import json
import math
from pathlib import Path
import subprocess
import tempfile
from array import array


ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data/bayside"
OUT = ROOT / "assets/audio/bayside"
RATE = 24000
MOUTH_STEP = 0.04
VOICES = {
    "dex": ("TX3LPaxmHKxFdv7VOQHJ", 1.03),  # Liam
    "james": ("pqHfZKP75CvOlQylNhV4", 0.94),  # Bill
    "marcos": ("CwhRBWXzGAHq8TQ4Fs17", 0.94),  # Roger
    "renee": ("EXAVITQu4vr4xnSDxMaL", 0.99),  # Sarah
    "owen": ("pNInz6obpgDQGcFmaJgB", 1.05),  # Adam
    "lena": ("SAz9YHcvj6GT2YYXdXww", 0.96),  # River
    "nina": ("cgSgspJ2msm6clMCkdW9", 1.04),  # Jessica
    "clerk": ("cjVigY5qzO86Huf0OWal", 0.99),  # Eric
    "manager": ("XrExE9yKIg1WjnnlVkGX", 0.96),  # Matilda
    "pa": ("hpp4J3VqNfWAUOO0d1Us", 0.95),  # Bella
}
DIRECTION = {
    "call": "[calling out]",
    "casual": "[casually]",
    "presenter": "[enthusiastically] [projecting]",
    "quiet": "[quietly, to a friend]",
    "nervous": "[hesitates] [uncertain]",
    "plain": "",
    "polite": "[politely]",
    "confused": "[puzzled]",
    "blunt": "[matter-of-fact]",
    "irritated": "[annoyed]",
    "raised": "[raises voice]",
    "defensive": "[defensive]",
    "amused": "[stifling a laugh]",
}
EFFECTS = {
    "cart_roll": (4.0, True, "Dry close shopping cart rolling at a steady walking pace over smooth "
                 "supermarket tile, four small rubber casters with light high metallic wire rattle. "
                 "Steady movement, no collision, no voices, no music."),
    "cart_bump": (0.7, False, "Single realistic small wire supermarket shopping cart handle clank, "
                  "a hand jolts a lightweight metal basket. Short hollow metallic chatter, dry."),
    "door": (0.9, False, "Soft electric motor and short rail slide of an automatic glass "
             "supermarket sliding door. Realistic, dry, no bell or voices."),
    "step_tile": (0.52, False, "One isolated soft rubber sneaker footstep on supermarket linoleum, "
                  "close dry faint heel and toe, no squeak, no reverb, no other sounds."),
    "step_plaza": (0.52, False, "One isolated light rubber sneaker step on smooth outdoor concrete "
                   "paving. Dry, close, no other sounds."),
    "store_bed": (17.0, True, "Quiet ordinary supermarket room tone from the grocery aisle, gentle "
                  "air conditioning and refrigeration with very distant indistinct friendly adult "
                  "conversation and a rare mechanical checkout beep. No intelligible words, no music."),
    "plaza_bed": (15.0, True, "Calm sunny shopping plaza outdoors. Soft distant suburban tire hiss, "
                  "a little wind and a couple of very distant small birds. No music or clear speech."),
}
MUSIC = (
    "Instrumental background music playing through the ceiling of a quiet, sunny coastal "
    "supermarket. Friendly bossa nova around 104 bpm, brushed kit, soft electric piano, clean "
    "nylon guitar, understated upright bass. Easy continuous groove, consistent dynamics, no "
    "intro fanfare, no dramatic changes, no vocals, no big ending. All original."
)


def run(*args, data=None):
    return subprocess.run(args, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          timeout=150, check=True).stdout


def pcm(mp3, extra_filter="highpass=f=75"):
    decoded = run("ffmpeg", "-v", "error", "-i", "pipe:0", "-vn", "-af", extra_filter,
                  "-ac", "1", "-ar", str(RATE), "-f", "s16le", "pipe:1", data=mp3)
    return array("h", decoded)


def encode(name, samples, rate=RATE, channels=1, quality="3"):
    output = run("ffmpeg", "-v", "error", "-f", "s16le", "-ar", str(rate), "-ac", str(channels),
                 "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", quality, "-f", "ogg", "pipe:1",
                 data=samples.tobytes())
    (OUT / f"{name}.ogg").write_bytes(output)


def mouth_track(samples, timing):
    letters = timing["characters"]
    ends = timing["character_end_times_seconds"]
    starts = timing["character_start_times_seconds"]
    hop = round(MOUTH_STEP * RATE)
    track = []
    letter = 0
    in_tag = False
    for start in range(0, len(samples), hop):
        time = (start + hop * 0.5) / RATE
        while letter + 1 < len(ends) and ends[letter] <= time:
            if letters[letter] in "[]":
                in_tag = letters[letter] == "["
            letter += 1
        char = letters[letter].lower()
        mouth = 6
        if not in_tag and starts[letter] <= time <= ends[letter]:
            pair = "".join(letters[letter:letter + 2]).lower()
            for index, glyphs in enumerate(("a", "ey", "i", "o", "uw", "mbp", "fv")):
                if char in glyphs:
                    mouth = index
                    break
            if pair in ("oo", "ou"):
                mouth = 4
        window = samples[start:start + hop]
        rms = math.sqrt(sum(val * val for val in window) / len(window))
        weight = min(0.95, max(0.0, (rms - 140.0) / 2350.0) ** 0.54)
        if mouth == 6 and char not in "fv":
            mouth = 2
        track.extend((mouth, round(weight, 2)))
    return track


def render_voice(cli, line):
    voice, speed = VOICES[line["speaker"]]
    text = line.get("delivery") or f'{DIRECTION[line["tone"]]} {line["text"]}'.strip()
    response = json.loads(run(cli, "text-to-speech", "convert_with_timestamps",
                              "--voice-id", voice, "--text", text, "--model-id", "eleven_v3",
                              "--voice-settings.stability", "0.5",
                              "--voice-settings.speed", str(speed),
                              "--output-format", "mp3_44100_64", "--retries", "3",
                              "--format", "json"))
    extra_filter = "highpass=f=390,lowpass=f=3300" if line["speaker"] == "pa" else "highpass=f=75"
    samples = pcm(base64.b64decode(response["audio_base64"]), extra_filter)
    timing = response.get("normalized_alignment") or response["alignment"]
    peak = max(abs(val) for val in samples)
    gain = min(3.6, 24000 / max(peak, 1))
    samples = array("h", (int(val * gain) for val in samples))
    hop = round(0.02 * RATE)
    while len(samples) > RATE // 3 and max(abs(val) for val in samples[-hop:]) < 220:
        del samples[-hop:]
    samples.extend([0] * round(0.065 * RATE))
    name = line["id"]
    encode(name, samples)
    return mouth_track(samples, timing)


def render_bed(cli, name):
    with tempfile.TemporaryDirectory(prefix="bayside-audio-") as folder:
        path = Path(folder) / "take.mp3"
        if name == "store_music":
            request = {"prompt": MUSIC, "music_length_ms": 34000, "force_instrumental": True,
                       "model_id": "music_v1"}
            run(cli, "music", "compose", "--json", "-", "--output", str(path),
                data=json.dumps(request).encode())
            data = path.read_bytes()
            output = run("ffmpeg", "-v", "error", "-i", "pipe:0",
                         "-filter_complex", "[0:a]asplit[a][b];[a]atrim=start=0:end=1.4,"
                         "asetpts=PTS-STARTPTS[head];[b]atrim=start=1.4,asetpts=PTS-STARTPTS[tail];"
                         "[tail][head]acrossfade=d=1.4", "-c:a", "libvorbis", "-q:a", "4",
                         "-f", "ogg", "pipe:1", data=data)
            (OUT / f"{name}.ogg").write_bytes(output)
        else:
            length, loop, prompt = EFFECTS[name]
            run(cli, "text-to-sound-effects", "convert", "--text", prompt,
                "--model-id", "eleven_text_to_sound_v2", "--duration-seconds", str(length),
                "--loop", str(loop).lower(), "--output", str(path))
            encode(name, pcm(path.read_bytes()))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", default="elevenlabs", help="Path to an authenticated ElevenLabs CLI")
    parser.add_argument("--only", nargs="+", help="Render selected clip IDs")
    parser.add_argument("--jobs", type=int, default=2)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    script = json.loads((DATA / "first_day_dialogue.json").read_text())
    lines = {line["id"]: line for scene in script.values() for line in scene if "id" in line}
    track_file = DATA / "first_day_mouth.json"
    tracks = json.loads(track_file.read_text()) if track_file.exists() else {}
    names = args.only or list(EFFECTS) + ["store_music"] + list(lines)
    failures = []
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        tasks = []
        for name in names:
            if name not in lines and name not in EFFECTS and name != "store_music":
                parser.error(f"Unknown clip {name}")
            if not args.only and (OUT / f"{name}.ogg").exists() and (name in tracks or name not in lines):
                continue
            future = (pool.submit(render_voice, args.cli, lines[name]) if name in lines
                      else pool.submit(render_bed, args.cli, name))
            tasks.append((name, future))
        for name, task in tasks:
            try:
                track = task.result()
                if track is not None:
                    tracks[name] = track
                    track_file.write_text(json.dumps(tracks, separators=(",", ":")) + "\n")
                print(name, flush=True)
            except (subprocess.SubprocessError, ValueError, KeyError) as error:
                detail = str(error)
                if isinstance(error, subprocess.CalledProcessError):
                    detail = (error.stderr or error.stdout).decode(errors="replace")
                print(f"{name}: {detail[:550]}", flush=True)
                failures.append(name)
    if failures:
        raise SystemExit(f"Failed clips: {', '.join(failures)}")


if __name__ == "__main__":
    main()
