#!/usr/bin/env python3
"""Synthesises the swish of a golf club through the air (swish_1..4.ogg in
game/assets/sounds/).

On a tee or in a TV broadcast you hear the club before the ball: a rising
rush of air as the head comes down, loudest just before impact, then a
softer tail through the finish. Without it the strike arrives from silence
and the swing feels canned. Clean recordings of only the swish (no strike,
no speech) are rare under a free licence, so it is built from noise the way
a sound designer would, from how the sound is made:

  * Aerodynamic noise from the head and shaft is broadband and its pitch
    follows the speed: the band centre is set by the club's speed (about
    250 Hz slow to 1.3 kHz at a tour driver's 50 m/s).
  * Its loudness goes as about the cube of the speed (a dipole source), so
    the swish is short and peaks hard just before the ball.
  * The shaft sheds vortices: a faint whistle near 0.2 * v / d (d about
    1 cm), a few hundred hertz to about 1 kHz.
  * The club passes the listener behind the golfer on its way to the ball,
    so the pitch rises a little into impact and drops after (Doppler).

Each take is 0.62 s long with impact at IMPACT_S (0.34 s); the game starts it
that long before the strike so the two line up (FreeSoundBank.SWISH_LEAD_S).

    python3 tools/audio/synth_swing.py

Needs numpy and ffmpeg (with libvorbis). Deterministic (fixed seeds).
"""
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "game", "assets", "sounds")
SR = 32000
LENGTH_S = 0.62
IMPACT_S = 0.34


def speed_curve(t, down_s, follow_s):
    """Club speed, 0 to 1 at impact (t = 0): the downswing accelerates
    hardest near the bottom; the follow-through slows over follow_s."""
    v = np.zeros_like(t)
    a = (t >= -down_s) & (t <= 0)
    x = (t[a] + down_s) / down_s
    v[a] = x ** 2.2
    b = t > 0
    v[b] = np.exp(-t[b] / follow_s) * (1.0 - 0.15 * np.minimum(t[b] / follow_s, 1.0))
    return v


def swish(seed, down_s=0.27, follow_s=0.07, top_hz=1300.0, whistle=0.12, doppler=0.06):
    rng = np.random.default_rng(seed)
    n = int(LENGTH_S * SR)
    t = np.arange(n) / SR - IMPACT_S
    v = speed_curve(t, down_s, follow_s)
    # Pitch rises as the club comes towards the listener and falls after.
    shift = 1.0 + doppler * np.tanh(-t / 0.05)
    centre = (220.0 + (top_hz - 220.0) * v) * shift
    # Time-varying band-pass: overlap-added frames of white noise, each
    # shaped round that frame's centre.
    hop = 128
    win = 512
    w = np.hanning(win)
    out = np.zeros(n + win)
    f = np.fft.rfftfreq(win, 1.0 / SR)
    for start in range(0, n, hop):
        mid = min(start + win // 2, n - 1)
        fc = centre[mid]
        bw = 0.9 * fc + 150.0
        g = np.exp(-0.5 * ((f - fc) / bw) ** 2) + 0.25 * np.exp(-0.5 * ((f - 2.2 * fc) / (1.6 * bw)) ** 2)
        g[f < 80.0] = 0.0
        spec = np.fft.rfft(rng.standard_normal(win) * w) * g
        out[start:start + win] += np.fft.irfft(spec, win) * w
    noise = out[:n]
    # The shaft's whistle: a narrow tone gliding with the speed.
    st_hz = (180.0 + 820.0 * v) * shift
    phase = 2.0 * np.pi * np.cumsum(st_hz) / SR
    tone = np.sin(phase + rng.uniform(0, 6.28)) * (1.0 + 0.3 * rng.standard_normal(n).cumsum() / np.sqrt(n))
    sound = noise / (np.abs(noise).max() + 1e-9) + whistle * tone
    # Loudness about the cube of the speed, with a soft floor so the start
    # of the downswing is just audible.
    env = np.maximum(v, 0.0) ** 3 + 0.02 * np.maximum(v, 0.0)
    sound *= env
    # A few milliseconds of fade at each end.
    fade = int(0.004 * SR)
    sound[:fade] *= np.linspace(0, 1, fade)
    sound[-fade:] *= np.linspace(1, 0, fade)
    return sound / (np.abs(sound).max() + 1e-9) * 10 ** (-3.0 / 20)


def encode(x, name):
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "4", path], input=x.astype(np.float32).tobytes(), check=True)
    print("wrote", path)


def main():
    # Four takes: a long full swing, a quicker one, a fuller, deeper one,
    # and a sharper, higher one, so repeats don't sound the same.
    encode(swish(11), "swish_1")
    encode(swish(23, down_s=0.24, follow_s=0.06, top_hz=1450.0), "swish_2")
    encode(swish(37, down_s=0.3, follow_s=0.08, top_hz=1150.0, whistle=0.08), "swish_3")
    encode(swish(41, down_s=0.25, follow_s=0.065, top_hz=1380.0, whistle=0.16, doppler=0.08), "swish_4")


if __name__ == "__main__":
    sys.exit(main())
