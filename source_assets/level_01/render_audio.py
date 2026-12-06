"""Render Bayside dialogue, ambience, and recording effects."""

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
    "ricky": ("iP95p4xoKVk53GoZ742B", 1.02),  # Chris
    "cal": ("bIHbv24MWmeRgasZH58o", 0.97),  # Will
    "tariq": ("CwhRBWXzGAHq8TQ4Fs17", 0.98),  # Roger
    "mara": ("hpp4J3VqNfWAUOO0d1Us", 1.02),  # Bella
    "leila": ("FGY2WhTYpPnrIDTdsKH5", 1.04),  # Laura
    "guard": ("nPczCjzI2devNBz1zQrb", 0.94),  # Brian
    "officer": ("onwK4e9ZLuTAKqWW03F9", 0.98),  # Daniel
    "shopper_male": ("CwhRBWXzGAHq8TQ4Fs17", 1.00),
    "shopper_female": ("XB0fDUnXU5powFXDhCwa", 1.00),  # Charlotte
}
SHOPPER_VOICES = (
    "marcos", "renee", "owen", "lena", "nina", "clerk", "manager",
    "cal", "tariq", "mara", "leila", "guard", "shopper_male", "shopper_female",
)
CART_VOICES = {"roger": "marcos", "sarah": "renee", "will": "cal", "bella": "mara", "adam": "owen"}
DIRECTION = {
    "call": "[calling out]",
    "casual": "[casually]",
    "presenter": "[enthusiastically] [projecting]",
    "quiet": "[quietly, to a friend]",
    "nervous": "[hesitates] [uncertain]",
    "plain": "",
    "polite": "[politely]",
    "confused": "[puzzled]",
    "alert": "[startled]",
    "blunt": "[matter-of-fact]",
    "irritated": "[annoyed]",
    "raised": "[raises voice]",
    "defensive": "[defensive]",
    "amused": "[stifling a laugh]",
    "deadpan": "[evenly, completely serious]",
    "offended": "[indignant, holding back]",
    "firm": "[calm but firm]",
    "friendly": "[relaxing, smiling]",
    "weary": "[weary]",
}
EFFECTS = {
    "cart_roll": (4.0, True, "Dry close shopping cart rolling at a steady walking pace over smooth "
                 "supermarket tile, four small rubber casters with light high metallic wire rattle. "
                 "Steady movement, no collision, no voices, no music."),
    "cart_bump": (0.7, False, "Single realistic small wire supermarket shopping cart handle clank, "
                  "a hand jolts a lightweight metal basket. Short hollow metallic chatter, dry."),
    "door": (0.9, False, "Soft electric motor and short rail slide of an automatic glass "
             "supermarket sliding door. Realistic, dry, no bell or voices."),
    "step_tile": (0.6, False, "One close distinct rubber sneaker heel-to-toe step on supermarket tile, "
                  "dull heel contact and a tiny sole flex. Isolated dry game foley, no other sounds."),
    "step_tile_alt": (0.6, False, "One close flat sneaker footfall on smooth hard grocery store tile, "
                      "a rounded heel knock and a little sole grip, no squeak or second step."),
    "step_plaza": (0.6, False, "One close sneaker step on flat concrete plaza paving, dry firm heel "
                   "and soft rubber toe. Isolated game foley with no other sounds."),
    "step_plaza_alt": (0.6, False, "One close sneaker footstep on brushed concrete. Firm short thud "
                       "followed by a small dry toe scrape. One step only, no air or voices."),
    "step_asphalt": (0.6, False, "One running shoe footfall on dense dry street asphalt, small "
                     "gritty heel thump and soft toe brush. Close dry foley, one step, no traffic."),
    "store_bed": (22.0, True, "Seamless ordinary suburban supermarket floor ambience. Refrigeration "
                  "fans and soft air vents behind a gentle indistinct wash of adults shopping in "
                  "the distance. Occasional soft shuffling and packaging. No foreground dialogue, "
                  "no distinct checkout beeps, no music. Consistent active daytime room tone."),
    "radio_cue": (0.65, False, "Single soft walkie-talkie push to talk chirp and a short puff of "
                  "portable radio static at low volume. Tiny store staff radio, no speech or music."),
    "plaza_bed": (20.0, True, "Seamless gentle outdoor wind in leafy planters at an open suburban "
                  "shopping plaza. Soft broad air and intermittent small leaf rustles, barely audible "
                  "distant road wash. No hard gusts or microphone rumble, no close cars, birds or voices."),
    "checkout_scan": (0.6, False, "One short clear real grocery checkout barcode scanner confirmation "
                      "beep with a tiny package tap just before it. A dry sharp high-pitch retail beep, "
                      "then silence. One scan only, no melody, register opening, or voices."),
    "plaza_birds": (3.5, False, "Brief natural daytime sparrow chatter from a small leafy tree, two "
                     "or three short calls with gaps. Clean isolated single-source field recording "
                     "without wind, music, people, or traffic."),
    "plaza_birds_alt": (3.0, False, "Two spaced clear soft songbird chirps from one tree on a bright "
                         "suburban morning, natural and brief, isolated field recording with no other noise."),
    "plaza_car": (8.0, True, "Seamless stable exterior sound of one compact car rolling at slow "
                  "parking-lot speed, soft low engine and steady rubber tires on pavement. Same "
                  "perspective throughout, dry mono, no gear change, brakes, horn, or pass-by pan."),
    "cart_roll_plaza": (6.0, True, "Seamless close shopping trolley rolling at walking pace on "
                        "outdoor concrete square paving. Small caster ticks at tile joints and a "
                        "light wire basket tremble. Steady motion, no footsteps, voices or impacts."),
    "conflict_thud": (0.50, False, "Short stylized cartoon game body impact, low dull thump "
                      "with a little jacket rustle. A single dry effect, no voice or music."),
    "conflict_whack": (0.50, False, "A single stylized arcade whack, quick air swish into "
                       "a hollow wooden clack and short bass thump. Isolated game sound."),
    "conflict_cut": (0.55, False, "Stylized cartoon game-camera cut cue, a quick metallic "
                     "swish and clipped digital breakup. Clean, isolated, no voice or music."),
    "conflict_report": (0.65, False, "Single exaggerated cartoon action-game bang with a "
                        "short hollow echo, stylized and game-like. No voices or music."),
    "conflict_cuffs": (0.64, False, "Two close dry metal ratchet clicks and a brief jingle. "
                       "Isolated game prop sound, no footsteps, voice or music."),
}
EDIT_CUTS = {
    # Start, end, and tail fade in seconds in the supplied 100+ Meme Sound Effects MP3.
    "edit_bass": (221.211, 222.013, 0.370),  # Vine Boom
    "edit_bonk": (190.928, 191.421, 0.090),  # Pan Hit
    "edit_block": (130.140, 130.452, 0.065),  # Kick
    "edit_ping": (58.009, 58.277, 0.050),  # Discord Ping
    "edit_static": (167.797, 168.103, 0.100),  # Lost Connection
    "edit_scare": (213.724, 214.281, 0.210),  # BONG
    "edit_brake": (0.503, 0.892, 0.050),  # Boo-womp
    "edit_pop": (195.886, 196.131, 0.035),  # Pop
}
BACKGROUND_EXCHANGES = {
    "chatter_aisles": [
        ("marcos", "They moved the oatmeal again."),
        ("lena", "It's still down there. By the end of the shelf."),
    ],
    "chatter_checkout": [
        ("renee", "Do you want a bag for this?"),
        ("james", "I'm good, thanks. I've got one in the cart."),
    ],
    "chatter_plaza": [
        ("leila", "Let me grab the keys."),
        ("clerk", "Yeah, I'll meet you by the car."),
    ],
}
EFFECT_LEVELS = {
    "store_bed": -23.0,
    "plaza_bed": -24.0,
    "step_tile": -24.0,
    "step_tile_alt": -24.0,
    "step_plaza": -25.0,
    "step_plaza_alt": -25.0,
    "step_asphalt": -25.0,
    "checkout_scan": -25.0,
    "plaza_birds": -25.0,
    "plaza_birds_alt": -25.0,
    "plaza_car": -24.0,
    "cart_roll_plaza": -26.0,
    "edit_bass": -14.0,
    "edit_bonk": -17.0,
    "edit_block": -17.0,
    "edit_ping": -20.0,
    "edit_static": -20.0,
    "edit_scare": -17.0,
    "edit_brake": -18.0,
    "edit_pop": -20.0,
}
MUSIC = (
    "An original bright, relaxed radio pop song playing in a sunny suburban supermarket. "
    "Around 108 bpm, regular pop drum backbeat, a warm electric bass, clean syncopated rhythm "
    "guitar, light synth pads and a clear melodic chorus. Verse then chorus, sung by a mellow "
    "adult lead with soft harmony. Clean everyday lyrics about taking the long way home and "
    "having time for a brighter day. Conversational singing and a steady unhurried groove. "
    "No spoken intro, big drop, dramatic ending, sound effects, applause, or artist imitation."
)


def run(*args, data=None):
    return subprocess.run(args, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          timeout=150, check=True).stdout


def pcm(mp3, extra_filter="highpass=f=75"):
    decoded = run("ffmpeg", "-v", "error", "-i", "pipe:0", "-vn", "-af", extra_filter,
                  "-ac", "1", "-ar", str(RATE), "-f", "s16le", "pipe:1", data=mp3)
    return array("h", decoded)


def encode(folder, name, samples, rate=RATE, channels=1, quality="3"):
    output = run("ffmpeg", "-v", "error", "-f", "s16le", "-ar", str(rate), "-ac", str(channels),
                 "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", quality, "-f", "ogg", "pipe:1",
                 data=samples.tobytes())
    (folder / f"{name}.ogg").write_bytes(output)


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


def render_voice(cli, line, folder):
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
    encode(folder, name, samples)
    return mouth_track(samples, timing)


def level_effect(samples, target_db):
    rms = math.sqrt(sum(sample * sample for sample in samples) / len(samples))
    peak = max(abs(sample) for sample in samples)
    target = 32767 * 10 ** (target_db / 20.0)
    gain = min(target / max(rms, 1), 22000 / max(peak, 1))
    return array("h", (round(sample * gain) for sample in samples))


def render_edit(source, name, folder):
    start, end, fade = EDIT_CUTS[name]
    duration = end - start
    # Decode the preceding MP3 frames so the first transient survives the cut.
    filters = (
        f"atrim=start={start}:end={end},asetpts=PTS-STARTPTS,"
        "pan=mono|c0=0.5*c0+0.5*c1,volume=0.65,highpass=f=25,afade=t=in:d=0.004,"
        f"afade=t=out:st={duration - fade:.3f}:d={fade:.3f}"
    )
    raw = run(
        "ffmpeg", "-v", "error", "-i", str(source),
        "-t", f"{duration:.3f}", "-vn", "-af", filters, "-ar", str(RATE),
        "-f", "s16le", "pipe:1",
    )
    samples = array("h", raw)
    if len(samples) < round(RATE * duration) - 1 or not any(samples):
        raise ValueError(f"Incomplete sound effect {name} at {start:.3f}s")
    encode(folder, name, level_effect(samples, EFFECT_LEVELS[name]))


def render_bed(cli, name, folder):
    with tempfile.TemporaryDirectory(prefix="bayside-audio-") as temporary:
        path = Path(temporary) / "take.mp3"
        if name == "store_music":
            request = {"prompt": MUSIC, "music_length_ms": 68000, "model_id": "music_v2"}
            run(cli, "music", "compose", "--json", "-", "--output", str(path),
                data=json.dumps(request).encode())
            data = path.read_bytes()
            output = run("ffmpeg", "-v", "error", "-i", "pipe:0",
                         "-filter_complex", "[0:a]asplit[a][b];[a]atrim=start=0:end=1.4,"
                         "asetpts=PTS-STARTPTS[head];[b]atrim=start=1.4,asetpts=PTS-STARTPTS[tail];"
                         "[tail][head]acrossfade=d=1.4,highpass=f=155,lowpass=f=4450,"
                         "loudnorm=I=-19:TP=-3:LRA=10", "-ar", "48000",
                         "-c:a", "libvorbis", "-q:a", "4",
                         "-f", "ogg", "pipe:1", data=data)
            (folder / f"{name}.ogg").write_bytes(output)
        elif name in BACKGROUND_EXCHANGES:
            inputs = [{"voice_id": VOICES[speaker][0], "text": text}
                      for speaker, text in BACKGROUND_EXCHANGES[name]]
            run(cli, "text-to-dialogue", "convert", "--inputs", json.dumps(inputs),
                "--model-id", "eleven_v3", "--output", str(path))
            samples = pcm(path.read_bytes(), "highpass=f=260,lowpass=f=2900")
            encode(folder, name, level_effect(samples, -23.0))
        else:
            length, loop, prompt = EFFECTS[name]
            run(cli, "text-to-sound-effects", "convert", "--text", prompt,
                "--model-id", "eleven_text_to_sound_v3", "--duration-seconds", str(length),
                "--loop", str(loop).lower(), "--output", str(path))
            samples = pcm(path.read_bytes())
            if name in EFFECT_LEVELS:
                samples = level_effect(samples, EFFECT_LEVELS[name])
            encode(folder, name, samples)


def dialogue_recordings(scenes):
    lines = {}
    for scene in scenes.values():
        for row in scene:
            if "id" not in row:
                continue
            name = row["id"]
            voice = row.get("voice", row["speaker"])
            if voice == "shopper":
                profiles = dict.fromkeys((*SHOPPER_VOICES, *row.get("voice_text", {})))
                for profile in profiles:
                    variant = f"{name}_{profile}"
                    text = row.get("voice_text", {}).get(profile, row["text"])
                    lines[variant] = {**row, "id": variant, "speaker": profile, "text": text}
            else:
                lines[name] = {**row, "speaker": voice}
    return lines


def cart_recordings(library):
    lines = {}
    profiles = library["profile_voices"]
    for scene in library["scenes"].values():
        for row in scene["lines"]:
            role = row["speaker"]
            if role == "owner":
                variants = dict.fromkeys(profiles[profile] for profile in scene["temperaments"] or profiles)
            elif role == "witness":
                variants = ("roger", "sarah")
            else:
                lines[row["id"]] = row
                continue
            for voice in variants:
                name = f'{row["id"]}_{voice}'
                lines[name] = {**row, "id": name, "speaker": CART_VOICES[voice]}
    return lines


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", default="elevenlabs", help="Path to an authenticated ElevenLabs CLI")
    parser.add_argument("--only", nargs="+", help="Render selected clip IDs")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--take", choices=("first_day", "on_your_side", "authority", "cart_encounters", "police_call"),
                        default="first_day")
    parser.add_argument("--edit-source", type=Path, help="Cut both takes' edit cues from the meme MP3")
    args = parser.parse_args()
    if args.edit_source:
        names = dict.fromkeys(args.only or EDIT_CUTS)
        for name in names:
            if name not in EDIT_CUTS:
                parser.error(f"Unknown edit cue {name}")
        with tempfile.TemporaryDirectory(prefix="bayside-edits-", dir=OUT) as temporary:
            folder = Path(temporary)
            for name in names:
                render_edit(args.edit_source, name, folder)
            for name in names:
                (folder / f"{name}.ogg").replace(OUT / f"{name}.ogg")
                print(name, flush=True)
        return
    folder = OUT if args.take == "first_day" else OUT / args.take
    folder.mkdir(parents=True, exist_ok=True)
    if args.take == "cart_encounters":
        lines = cart_recordings(json.loads((DATA / "cart_encounters.json").read_text()))
    else:
        script = json.loads((DATA / f"{args.take}_dialogue.json").read_text())
        lines = dialogue_recordings(script)
    track_file = DATA / f"{args.take}_mouth.json"
    tracks = json.loads(track_file.read_text()) if track_file.exists() else {}
    ambience = []
    if args.take == "first_day":
        ambience = [name for name in EFFECTS if name != "radio_cue"]
        ambience += list(BACKGROUND_EXCHANGES) + ["store_music"]
    elif args.take == "on_your_side":
        ambience = ["radio_cue"]
    names = args.only or ambience + list(lines)
    failures = []
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        tasks = []
        for name in names:
            if (name not in lines and name not in EFFECTS and name not in BACKGROUND_EXCHANGES
                    and name != "store_music"):
                parser.error(f"Unknown clip {name}")
            if not args.only and (folder / f"{name}.ogg").exists() and (name in tracks or name not in lines):
                continue
            future = (pool.submit(render_voice, args.cli, lines[name], folder) if name in lines
                      else pool.submit(render_bed, args.cli, name, folder))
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
