"""Generates the original background music loop for Dicedoku (cozy tavern adventure).

Run: python3 tools/make_music.py [--wav-only]
  - writes <tmp>/dicedoku_music/tavern_loop.wav (16-bit stereo, 32000 Hz) and, if ffmpeg is on PATH,
    encodes godot/assets/music/tavern_loop.ogg (Vorbis VBR q4, ~80 kbps).
Pure Python + numpy, deterministic (fixed seed).

Music: D major, 96 BPM, 4/4, 24 bars = exactly 60 s.
  Section A (bars 1-8):   I-V-vi-IV | I-V-IV-V, main 8-bar melody on a lute-like pluck.
  Section B (bars 9-16):  IV-V-iii-vi | IV-V-I-V, answering melody, shaker joins.
  Section A' (17-24):     main melody again, doubled an octave up by a soft harp/bell.
Instruments: additive "lute" and "harp" plucks, warm detuned pad, plucked bass,
soft frame drum and shaker; FFT reverb.
Seamless loop: every note, tail and the reverb are summed circularly (index mod N), so
whatever rings past the end of bar 24 continues at the start of bar 1; no crossfade needed.
"""
import os, sys, wave, shutil, subprocess, tempfile
import numpy as np

SR = 32000
BPM = 96
BEAT = 60.0 / BPM            # 0.625 s
BAR = 4 * BEAT               # 2.5 s
BARS = 24
N = int(round(BARS * BAR * SR))  # 1,920,000 samples = 60 s
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
WAV = os.path.join(tempfile.gettempdir(), "dicedoku_music", "tavern_loop.wav")  # intermediate, not committed
OGG = os.path.join(ROOT, "godot", "assets", "music", "tavern_loop.ogg")
PEAK_DBFS = -6.0
rng = np.random.default_rng(20261222)

L = np.zeros(N); R = np.zeros(N)


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def add(sig, t0, pan=0.0, gain=1.0):
    """Add a mono signal at time t0 (s) with constant-power pan (-1 left .. 1 right), circularly."""
    start = int(round(t0 * SR)) % N
    idx = (start + np.arange(len(sig))) % N
    a = (pan + 1) * np.pi / 4
    np.add.at(L, idx, sig * gain * np.cos(a))
    np.add.at(R, idx, sig * gain * np.sin(a))


def pluck(m, dur=2.4, bright=1.0, decay=1.4, pos=0.18, maxf=4500.0):
    """Additive plucked string: harmonics with plucking-position weights, upper ones die faster."""
    f0 = midi_hz(m)
    n = int(dur * SR); t = np.arange(n) / SR
    out = np.zeros(n)
    k = 1
    while k * f0 < maxf and k <= 14:
        amp = abs(np.sin(np.pi * k * pos)) / k ** (1.25 / bright)
        tau = decay / (1 + 0.55 * (k - 1))
        det = 1 + 0.0004 * (k - 1)            # a hint of string stiffness
        out += amp * np.exp(-t / tau) * np.sin(2 * np.pi * f0 * k * det * t + rng.uniform(0, 0.3))
        k += 1
    att = np.minimum(1.0, t / 0.004)
    rel = np.minimum(1.0, (n - np.arange(n)) / (0.05 * SR))   # fade the tail to zero
    return out * att * rel / 2.2


def pad_chord(notes, dur):
    """Warm pad: 3 soft harmonics per note, slightly detuned pair, slow swell in and out."""
    n = int(dur * SR); t = np.arange(n) / SR
    outl = np.zeros(n); outr = np.zeros(n)
    for m in notes:
        f = midi_hz(m)
        for d, side in ((-0.12, 0), (0.12, 1)):
            ff = f * 2 ** (d / 12)
            s = (np.sin(2 * np.pi * ff * t) + 0.25 * np.sin(4 * np.pi * ff * t) + 0.08 * np.sin(6 * np.pi * ff * t))
            if side == 0: outl += s
            else: outr += s
    a, r = 0.6, 0.9
    env = np.minimum(1.0, t / a) * np.minimum(1.0, (dur - t) / r)
    env = np.clip(env, 0, 1) ** 1.5
    lfo = 1 + 0.08 * np.sin(2 * np.pi * 0.2 * t)
    return outl * env * lfo, outr * env * lfo


def frame_drum(vel=1.0):
    n = int(0.45 * SR); t = np.arange(n) / SR
    f = 70 + 50 * np.exp(-t / 0.03)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.16)
    nz = rng.standard_normal(n) * np.exp(-t / 0.012)
    nz = np.convolve(nz, np.ones(6) / 6, mode="same")       # soften the skin noise
    return vel * (0.9 * body + 0.18 * nz) * np.minimum(1, t / 0.002)


def shaker(vel=1.0):
    n = int(0.09 * SR); t = np.arange(n) / SR
    nz = rng.standard_normal(n)
    nz = nz - np.convolve(nz, np.ones(4) / 4, mode="same")  # crude high-pass
    nz = np.convolve(nz, np.ones(3) / 3, mode="same")       # tame the very top
    env = np.minimum(1, t / 0.012) * np.exp(-t / 0.025)
    return vel * nz * env


# ---- harmony -------------------------------------------------------------------------
# chord: (bass root midi, triad midi notes for pad/arp)
CH = {
    "D":  (38, [50, 54, 57]),
    "A":  (45, [49, 52, 57]),
    "Bm": (47, [50, 54, 59]),
    "G":  (43, [50, 55, 59]),
    "F#m": (42, [49, 54, 57]),
}
PROG_A = ["D", "A", "Bm", "G", "D", "A", "G", "A"]
PROG_B = ["G", "A", "F#m", "Bm", "G", "A", "D", "A"]
PROG = PROG_A + PROG_B + PROG_A

# ---- melodies (midi, beats); None = rest ---------------------------------------------
D4, E4, Fs4, G4, A4, B4 = 62, 64, 66, 67, 69, 71
Cs5, D5, E5, Fs5, G5, A5 = 73, 74, 76, 78, 79, 81
MEL_A = [
    (A4, 1), (Fs4, .5), (A4, .5), (D5, 1.5), (Cs5, .5),
    (B4, 1), (A4, 1), (E4, 2),
    (Fs4, 1), (B4, .5), (Cs5, .5), (D5, 1), (Fs5, 1),
    (E5, 1.5), (D5, .5), (B4, 2),
    (A4, 1), (Fs4, .5), (A4, .5), (D5, 1), (E5, 1),
    (Fs5, 1.5), (E5, .5), (Cs5, 1), (A4, 1),
    (B4, 1), (D5, 1), (E5, .5), (D5, .5), (B4, 1),
    (Cs5, 1.5), (B4, .5), (A4, 2),
]
MEL_B = [
    (B4, 1.5), (D5, .5), (G5, 1), (Fs5, 1),
    (E5, 1.5), (Cs5, .5), (A4, 2),
    (Cs5, 1), (Fs5, 1), (E5, .5), (D5, .5), (Cs5, 1),
    (D5, 1.5), (Cs5, .5), (B4, 2),
    (B4, 1), (D5, 1), (G5, 1.5), (Fs5, .5),
    (E5, 1), (A5, 1), (G5, .5), (Fs5, .5), (E5, 1),
    (Fs5, 1.5), (E5, .5), (D5, 1), (A4, 1),
    (E5, 1), (Cs5, 1), (A4, 2),
]
assert abs(sum(b for _, b in MEL_A) - 32) < 1e-9 and abs(sum(b for _, b in MEL_B) - 32) < 1e-9


def play_melody(mel, bar0, octave=0, inst="lute", gain=1.0, pan=-0.15):
    t = bar0 * BAR
    for m, b in mel:
        if m is not None:
            jit = rng.normal(0, 0.006)
            vel = gain * rng.uniform(0.85, 1.0)
            if inst == "lute":
                s = pluck(m + 12 * octave, dur=max(1.2, b * BEAT + 0.9), decay=0.9 + 0.25 * b, pos=0.17)
            else:  # harp/bell: purer, longer
                s = pluck(m + 12 * octave, dur=2.6, decay=1.6, pos=0.45, bright=0.7, maxf=3500)
            add(s, t + jit, pan=pan, gain=vel)
        t += b * BEAT


def main():
    # melody
    play_melody(MEL_A, 0, gain=0.55)
    play_melody(MEL_B, 8, gain=0.55)
    play_melody(MEL_A, 16, gain=0.55)
    play_melody(MEL_A, 16, octave=1, inst="harp", gain=0.22, pan=0.35)
    # countermelody whispers in section B: long harp notes on chord thirds
    for i, c in enumerate(PROG_B):
        third = CH[c][1][1] + 12
        add(pluck(third, dur=2.6, decay=1.5, pos=0.45, bright=0.7, maxf=3000), (8 + i) * BAR + 2 * BEAT, pan=0.45, gain=0.12)

    for bar, c in enumerate(PROG):
        root, tri = CH[c]
        t0 = bar * BAR
        # pad (overlaps into the next bar for smooth chord changes)
        pl, pr = pad_chord(tri, BAR + 0.8)
        add(pl, t0 - 0.2, pan=-0.7, gain=0.035)
        add(pr, t0 - 0.2, pan=0.7, gain=0.035)
        # bass: root on 1, fifth/root on 3
        add(pluck(root, dur=2.0, decay=1.1, pos=0.3, maxf=1200), t0, gain=0.45)
        add(pluck(root + (7 if bar % 2 else 12), dur=1.4, decay=0.8, pos=0.3, maxf=1200), t0 + 2 * BEAT, gain=0.32)
        # harp arpeggio in eighths: 1 5 8 3' 5' 3' 8 5
        arp = [tri[0], tri[2], tri[0] + 12, tri[1] + 12, tri[2] + 12, tri[1] + 12, tri[0] + 12, tri[2]]
        for j, m in enumerate(arp):
            vel = (0.20 if j % 2 == 0 else 0.15) * rng.uniform(0.85, 1.0)
            add(pluck(m, dur=1.6, decay=0.9, pos=0.4, bright=0.8, maxf=3200), t0 + j * BEAT / 2 + rng.normal(0, 0.004), pan=0.4, gain=vel)
        # percussion
        add(frame_drum(), t0, gain=0.30)
        add(frame_drum(), t0 + 2.5 * BEAT, gain=0.16)
        add(frame_drum(), t0 + 3 * BEAT, gain=0.20 if bar % 4 == 3 else 0.12)
        if bar >= 8:
            for j in range(8):
                add(shaker(), t0 + j * BEAT / 2 + rng.normal(0, 0.003), pan=0.5, gain=0.05 if j % 2 else 0.028)

    # circular FFT reverb (decaying, darkened noise IR; different per channel for width)
    left, right = L.copy(), R.copy()
    freqs = np.fft.rfftfreq(N, 1 / SR)
    for ch, seed in ((left, 1), (right, 2)):
        g = np.random.default_rng(seed)
        ir_n = int(2.2 * SR); t = np.arange(ir_n) / SR
        ir = g.standard_normal(ir_n) * np.exp(-t / 0.45) * np.minimum(1, t / 0.02)
        ir_full = np.zeros(N); ir_full[int(0.018 * SR):int(0.018 * SR) + ir_n] = ir
        IR = np.fft.rfft(ir_full) / (1 + (freqs / 3000) ** 2)       # darker reverb
        wet = np.fft.irfft(np.fft.rfft(ch) * IR, n=N)
        wet *= 0.22 * np.sqrt(np.mean(ch ** 2)) / max(1e-12, np.sqrt(np.mean(wet ** 2)))
        ch += wet
    # master EQ (circular): cut rumble < 45 Hz, gentle roll-off above 6 kHz, soft dip at 2.5-4 kHz
    eq = (1 / np.sqrt(1 + (45 / np.maximum(freqs, 1)) ** 4)) / np.sqrt(1 + (freqs / 6000) ** 4)
    eq *= 1 - 0.25 * np.exp(-((freqs - 3200) / 900) ** 2)
    left = np.fft.irfft(np.fft.rfft(left) * eq, n=N)
    right = np.fft.irfft(np.fft.rfft(right) * eq, n=N)

    peak = max(np.abs(left).max(), np.abs(right).max())
    k = 10 ** (PEAK_DBFS / 20) / peak
    st = np.stack([left * k, right * k], axis=1)
    pcm = np.round(np.clip(st, -1, 1) * 32767).astype("<i2")

    os.makedirs(os.path.dirname(WAV), exist_ok=True)
    with wave.open(WAV, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wav:", WAV, f"{N / SR:.2f} s")

    if "--wav-only" in sys.argv or not shutil.which("ffmpeg"):
        return
    os.makedirs(os.path.dirname(OGG), exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", WAV, "-c:a", "libvorbis", "-q:a", "4",
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", OGG], check=True)
    print("ogg:", OGG, os.path.getsize(OGG), "bytes")


if __name__ == "__main__":
    main()
