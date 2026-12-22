"""Cuts recorded sounds out of Steve's shared library into short game-ready
.ogg files in assets/audio, which scripts/audio/sfx.gd loads over the
synthesised versions.

The source is the Sonniss #GameAudioGDC bundle in F:/Dev/shared-assets/audio/sfx
(royalty-free, commercial use without attribution; see its Readme.txt and
License pdf). Each entry names the source file, which part of it to use, and
whether it loops. Loops take the steadiest stretch of the source and are
crossfaded end into start so they join without a click.

Run:  uv run --no-project --with numpy --with imageio-ffmpeg python tools/audio/import_sfx.py
"""

import os
import subprocess
import sys
import tempfile
import wave

import imageio_ffmpeg
import numpy as np

SRC = "F:/Dev/shared-assets/audio/sfx"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
RATE = 44100
FF = imageio_ffmpeg.get_ffmpeg_exe()

# name: (pack/file, start s or None for steadiest stretch, length s, loop, peak)
SOUNDS = {
    "fire_loop": ("Epic Stock Media - Synthesized Nature Loops and Sounds/FIREBurn_Loop Elements Fire Crackling Crunchy Flame Burn 03_ESM_SNLS.wav", 0.0, 12.0, True, 0.7),
    "machine_loop": ("Jake Fielding - Fridge Hums Vol.2/MACHAppl_Rhythmic Electric Fridge Hum, Buzz, Static,_Jake Fielding_Fridge Hums Pt2.wav", None, 8.0, True, 0.6),
    "rig_loop": ("Victor Ermakov - Industrial Ambiences - Ship Repair Factory/MACHInd_Crane Onboard Ride Squeaks Motors_CW.wav", None, 10.0, True, 0.7),
    "wind_loop": ("Epic Stock Media - Synthesized Nature Loops and Sounds/WINDInt_Loop Weather Wind Whipping Constricted Flow Turbulent 01_ESM_SNLS.wav", 0.0, 7.5, True, 0.7),
    "storm_loop": ("344 Audio - Extreme Winds Vol. 1/WINDDsgn_EXT, Eye Of The Storm_344 Audio_Extreme Winds Vol 1.wav", None, 20.0, True, 0.8),
    "thunder": ("Jake Fielding - Interior Wind Rain and Storms/THUN_Interior Thunder Rumble_JF_INT Storm_01.wav", 0.0, 9.0, False, 0.95),
    "quake": ("The Noisery - Moaning Metal/DSGNTonl_Metal Scrape Low Tonal LFE 4_The Noisery_Moaning Metal.wav", 0.0, 6.7, False, 0.9),
    "impact": ("Federico Soler - Effective Trailer Booms Vol. 2/EffectiveTrailer_Booms_Vol2_011.wav", 0.0, 6.0, False, 0.95),
    "launch": ("344 Audio - Air Designed/AEROJet_Blast Off Clean_344 Audio_Air Designed.wav", 0.0, 8.7, False, 0.95),
    "place": ("Epic Stock Media - HD Lock And Mechanism Sound Design Kit/MECHLtch_Click Deep Mechanism Latch Button Nearfield Thunk 02_ESM_HDLM.wav", 0.0, 0.38, False, 0.9),
    "land": ("The Noisery - Moaning Metal/DSGNImpt_Metal Hit Thud Thump Low Ring Geofon 1_The Noisery_Moaning Metal.wav", 0.0, 3.0, False, 0.9),
    "print": ("Epic Stock Media - Tower Defense Game/ROBTMvmt_Tower Deploy Hitech Robot Motor Dark Thump Servo Whine 04_ESM_TDG.wav", 0.0, 1.04, False, 0.7),
    "deny": ("Cinematic Sound Design - UI Interaction Elements/Deny Muted.wav", 0.0, 0.8, False, 0.6),
    "arc": ("InMotionAudio - Arc/ELECArc_ArcDesign15_InMotionAudio_Arc.wav", 0.0, 1.04, False, 0.8),
}


def decode(path: str, start: float, length: float) -> np.ndarray:
    """Mono float samples at RATE."""
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "a.wav")
        cmd = [FF, "-y", "-loglevel", "error", "-ss", str(start), "-t", str(length), "-i", path,
               "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le", out]
        subprocess.run(cmd, check=True)
        with wave.open(out) as w:
            return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0


def duration(path: str) -> float:
    r = subprocess.run([FF, "-i", path], capture_output=True, text=True)
    for line in r.stderr.splitlines():
        if "Duration:" in line:
            h, m, s = line.split("Duration:")[1].split(",")[0].strip().split(":")
            return int(h) * 3600 + int(m) * 60 + float(s)
    return 0.0


def steadiest(path: str, length: float) -> float:
    """Start time of the stretch whose loudness changes least."""
    whole = decode(path, 0.0, duration(path))
    win = RATE // 2
    rms = np.array([np.sqrt(np.mean(whole[i:i + win] ** 2)) for i in range(0, len(whole) - win, win)])
    n = int(length * 2) + 1
    best, best_i = 1e9, 0
    for i in range(1, len(rms) - n - 1):  # skip the very start, often a fade-in
        seg = rms[i:i + n]
        if seg.mean() < 0.01:
            continue
        score = seg.std() / seg.mean()
        if score < best:
            best, best_i = score, i
    return best_i * 0.5


def loop(a: np.ndarray, fade: float) -> np.ndarray:
    n = int(fade * RATE)
    body = a[:len(a) - n].copy()
    w = np.linspace(0.0, 1.0, n, dtype=np.float32)
    body[:n] = a[:n] * w + a[len(a) - n:] * (1.0 - w)
    return body


def trim_tail(a: np.ndarray) -> np.ndarray:
    loud = np.nonzero(np.abs(a) > 0.003)[0]
    end = min(len(a), (loud[-1] if len(loud) else len(a)) + int(0.05 * RATE))
    a = a[:end].copy()
    # A short fade-out so a trimmed tail never clicks.
    f = min(len(a), int(0.03 * RATE))
    a[len(a) - f:] *= np.linspace(1.0, 0.0, f, dtype=np.float32)
    return a


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    for name, (rel, start, length, looped, peak) in SOUNDS.items():
        if only and name not in only:
            continue
        path = os.path.join(SRC, rel)
        if start is None:
            start = steadiest(path, length + 1.0)
        fade = min(1.0, length * 0.15)
        a = decode(path, start, length + (fade if looped else 0.0))
        a = a - a.mean()
        a = loop(a, fade) if looped else trim_tail(a)
        a *= peak / max(1e-6, np.abs(a).max())
        with tempfile.TemporaryDirectory() as tmp:
            raw = os.path.join(tmp, "a.wav")
            with wave.open(raw, "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(RATE)
                w.writeframes((np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes())
            dst = os.path.join(OUT, name + ".ogg")
            subprocess.run([FF, "-y", "-loglevel", "error", "-i", raw, "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
        print(f"{name:13s} from {start:6.1f}s  {len(a) / RATE:5.2f}s  {'loop' if looped else ''}")


if __name__ == "__main__":
    main()
