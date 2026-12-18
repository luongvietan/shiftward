#!/usr/bin/env python3
"""
SHIFTWARD — Procedural Tactile Audio Synthesizer (Zero-AI-Disclosure Steam Compliant).
Generates 18 clean, crisp, copyright-free 16-bit 44.1kHz WAV SFX + 1 ambient dark-obsidian Act 1 BGM loop
using pure DSP synthesis (filtered stone noise, FM brass bells, resonant wood/obsidian impacts,
sub-bass sweeps, chord harmonics).
"""
import math
import os
import wave
import numpy as np

SR = 44100
OUT_SFX = os.path.join(os.path.dirname(os.path.dirname(__file__)), "assets", "audio", "sfx")
OUT_BGM = os.path.join(os.path.dirname(os.path.dirname(__file__)), "assets", "audio", "bgm")
os.makedirs(OUT_SFX, exist_ok=True)
os.makedirs(OUT_BGM, exist_ok=True)

RNG = np.random.default_rng(20261218)


def save_wav(path: str, samples: np.ndarray, stereo: bool = False) -> None:
    arr = np.clip(samples, -0.98, 0.98)
    pcm = (arr * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2 if stereo else 1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def normalize_db(sig: np.ndarray, target_db: float = -3.0) -> np.ndarray:
    peak = float(np.max(np.abs(sig)))
    if peak < 1e-6:
        return sig
    target_amp = 10.0 ** (target_db / 20.0)
    return sig * (target_amp / peak)


def fade_edges(sig: np.ndarray, fade_in_s: float = 0.004, fade_out_s: float = 0.012) -> np.ndarray:
    out = sig.copy()
    n = len(out)
    fi = min(n // 2, max(1, int(fade_in_s * SR)))
    fo = min(n // 2, max(1, int(fade_out_s * SR)))
    if fi > 1:
        out[:fi] *= 0.5 - 0.5 * np.cos(np.linspace(0.0, math.pi, fi))
    if fo > 1:
        out[-fo:] *= 0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, fo))
    return out


def fft_bandpass(x: np.ndarray, low_hz: float, high_hz: float) -> np.ndarray:
    n = len(x)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    spec = np.fft.rfft(x)
    lo = max(10.0, low_hz)
    hi = min(SR * 0.49, high_hz)
    gain = np.ones_like(freqs)
    if lo > 10.0:
        gain *= np.clip((freqs - lo * 0.5) / max(1.0, lo * 0.5), 0.0, 1.0)
    if hi < SR * 0.49:
        gain *= np.clip((hi * 1.4 - freqs) / max(1.0, hi * 0.4), 0.0, 1.0)
    return np.fft.irfft(spec * gain, n=n)


def wrap_add(buf: np.ndarray, start_idx: int, clip: np.ndarray) -> None:
    """Adds clip into circular buffer buf modulo len(buf) so loops wrap seamlessly."""
    n = len(buf)
    m = len(clip)
    s = start_idx % n
    end = s + m
    if end <= n:
        buf[s:end] += clip
    else:
        first = n - s
        buf[s:n] += clip[:first]
        rem = m - first
        buf[:rem] += clip[first:first + min(rem, n)]


def one_pole_lp(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    rc = 1.0 / (2.0 * math.pi * max(20.0, cutoff_hz))
    dt = 1.0 / SR
    a = dt / (rc + dt)
    y = np.zeros_like(x)
    prev = 0.0
    for i in range(len(x)):
        prev = prev + a * (x[i] - prev)
        y[i] = prev
    return y


def one_pole_hp(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    return x - one_pole_lp(x, cutoff_hz)


def env_ad(n: int, attack_s: float, decay_pow: float = 2.0) -> np.ndarray:
    t = np.linspace(0.0, 1.0, n, endpoint=False)
    a_samples = max(1, int(attack_s * SR))
    env = np.power(1.0 - t, decay_pow)
    if a_samples < n:
        env[:a_samples] *= np.linspace(0.0, 1.0, a_samples)
    return env


def synth_slab_slide_heavy() -> np.ndarray:
    """Deep tectonic basalt stone scrape + hydraulic mechanical slide (0.34s)."""
    dur = 0.34
    n = int(SR * dur)
    t = np.arange(n) / SR
    noise = RNG.uniform(-1.0, 1.0, n)
    grit = one_pole_lp(one_pole_hp(noise, 140.0), 920.0)
    rumble = one_pole_lp(noise, 160.0) * 1.4
    sub_sweep = np.sin(2.0 * math.pi * (78.0 - 26.0 * (t / dur)) * t) * 0.45
    # Mechanical gear teeth flutter
    teeth = 0.72 + 0.28 * np.sin(2.0 * math.pi * 24.0 * t)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.65
    sig = (grit * 0.55 + rumble * 0.50 + sub_sweep) * teeth * env
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.85


def synth_slab_lock_clunk() -> np.ndarray:
    """Heavy magnetic obsidian lock thump + crisp metallic bolt click (0.20s)."""
    dur = 0.20
    n = int(SR * dur)
    t = np.arange(n) / SR
    thump = np.sin(2.0 * math.pi * (125.0 * np.exp(-t * 16.0) + 46.0) * t) * np.exp(-t * 18.0)
    bolt = (np.sin(2.0 * math.pi * 1180.0 * t) + 0.5 * np.sin(2.0 * math.pi * 1860.0 * t)) * np.exp(-t * 58.0)
    click = one_pole_hp(RNG.uniform(-1.0, 1.0, n), 1800.0) * np.exp(-t * 95.0)
    sig = thump * 0.85 + bolt * 0.32 + click * 0.28
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.90


def synth_slab_pivot_gear() -> np.ndarray:
    """Precision clockwork brass gear 90-degree ratchet + lock (0.28s)."""
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    # 3 crisp brass ticks then heavy lock
    for idx, t0 in enumerate([0.0, 0.055, 0.11, 0.175]):
        i0 = int(t0 * SR)
        m = n - i0
        if m <= 0:
            continue
        lt = np.arange(m) / SR
        f0 = 720.0 + idx * 140.0 if idx < 3 else 140.0
        amp = 0.45 if idx < 3 else 0.85
        dec = 55.0 if idx < 3 else 22.0
        sig[i0:] += (np.sin(2.0 * math.pi * f0 * lt) + 0.4 * np.sin(2.0 * math.pi * f0 * 2.13 * lt)) * np.exp(-lt * dec) * amp
    grit = one_pole_lp(RNG.uniform(-1.0, 1.0, n), 700.0) * np.sin(math.pi * t / dur) * 0.22
    sig += grit
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.85


def synth_slab_invalid_thud() -> np.ndarray:
    """Muted double-dissonant low wooden/stone rejection thud (0.22s)."""
    dur = 0.22
    n = int(SR * dur)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for t0, f1, f2 in [(0.0, 118.0, 127.0), (0.085, 92.0, 99.0)]:
        i0 = int(t0 * SR)
        lt = np.arange(n - i0) / SR
        sig[i0:] += (np.sin(2.0 * math.pi * f1 * lt) + np.sin(2.0 * math.pi * f2 * lt)) * np.exp(-lt * 28.0)
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.78


def synth_overclock_chime() -> np.ndarray:
    """Crystalline Balatro-inspired harmonic brass-bell triad shimmer (0.68s) — pitch-scaled +1 semitone in Godot."""
    dur = 0.68
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Luminous D5 + A5 + D6 + F#6 FM-bell arpeggio micro-strum
    notes = [(0.0, 587.33, 0.55), (0.032, 880.00, 0.45), (0.064, 1174.66, 0.40), (0.095, 1479.98, 0.35)]
    sig = np.zeros(n)
    for t0, freq, amp in notes:
        i0 = int(t0 * SR)
        lt = np.arange(n - i0) / SR
        mod = np.sin(2.0 * math.pi * (freq * 2.0) * lt) * 1.3 * np.exp(-lt * 10.0)
        carrier = np.sin(2.0 * math.pi * freq * lt + mod)
        overtone = 0.3 * np.sin(2.0 * math.pi * freq * 3.0 * lt) * np.exp(-lt * 14.0)
        sig[i0:] += (carrier + overtone) * np.exp(-lt * 4.5) * amp
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.90


def synth_overclock_pulse_boom() -> np.ndarray:
    """Satisfying resonant seismic energy discharge boom (0.48s)."""
    dur = 0.48
    n = int(SR * dur)
    t = np.arange(n) / SR
    sub = np.sin(2.0 * math.pi * (165.0 * np.exp(-t * 9.0) + 42.0) * t) * np.exp(-t * 6.5)
    whoosh = one_pole_lp(RNG.uniform(-1.0, 1.0, n), 1400.0) * np.exp(-t * 10.0) * 0.45
    sparkle = np.sin(2.0 * math.pi * (420.0 + 900.0 * np.exp(-t * 14.0)) * t) * np.exp(-t * 12.0) * 0.30
    sig = sub * 0.90 + whoosh + sparkle
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.92


def synth_tower_drop_slam() -> np.ndarray:
    """Weighty chess-piece marble/stone placement slam (0.19s)."""
    dur = 0.19
    n = int(SR * dur)
    t = np.arange(n) / SR
    body = np.sin(2.0 * math.pi * (155.0 * np.exp(-t * 22.0) + 58.0) * t) * np.exp(-t * 20.0)
    tap = one_pole_lp(one_pole_hp(RNG.uniform(-1.0, 1.0, n), 600.0), 3200.0) * np.exp(-t * 65.0)
    ring = np.sin(2.0 * math.pi * 640.0 * t) * np.exp(-t * 36.0) * 0.25
    sig = body * 0.85 + tap * 0.42 + ring
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.88


def synth_tower_merge_fanfare() -> np.ndarray:
    """Ascending forge-anvil harmonic upgrade chime (0.42s)."""
    dur = 0.42
    n = int(SR * dur)
    sig = np.zeros(n)
    for t0, f in [(0.0, 440.0), (0.06, 554.37), (0.12, 659.25), (0.18, 880.0)]:
        i0 = int(t0 * SR)
        lt = np.arange(n - i0) / SR
        sig[i0:] += (np.sin(2.0 * math.pi * f * lt) + 0.35 * np.sin(2.0 * math.pi * f * 2.0 * lt)) * np.exp(-lt * 9.0)
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.88


def synth_fire_pyro() -> np.ndarray:
    """Crisp flaming ballista snap + ember crackle (0.16s)."""
    dur = 0.16
    n = int(SR * dur)
    t = np.arange(n) / SR
    twang = np.sin(2.0 * math.pi * (290.0 * np.exp(-t * 16.0) + 110.0) * t) * np.exp(-t * 24.0)
    flame = one_pole_lp(one_pole_hp(RNG.uniform(-1.0, 1.0, n), 500.0), 2800.0) * np.exp(-t * 22.0) * 0.55
    sig = twang * 0.65 + flame
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.72


def synth_fire_volt() -> np.ndarray:
    """Sharp electric arc zap (0.14s)."""
    dur = 0.14
    n = int(SR * dur)
    t = np.arange(n) / SR
    freq = 1600.0 * np.exp(-t * 24.0) + 280.0
    zap = np.sign(np.sin(2.0 * math.pi * freq * t)) * 0.45 * np.exp(-t * 28.0)
    crackle = one_pole_hp(RNG.uniform(-1.0, 1.0, n), 2400.0) * np.exp(-t * 35.0) * 0.55
    sig = one_pole_lp(zap + crackle, 6500.0)
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.68


def synth_fire_cryo() -> np.ndarray:
    """Glassy crystalline ice shard shimmer (0.17s)."""
    dur = 0.17
    n = int(SR * dur)
    t = np.arange(n) / SR
    bell = (
        np.sin(2.0 * math.pi * 1920.0 * t) * 0.5
        + np.sin(2.0 * math.pi * 2840.0 * t) * 0.35
        + np.sin(2.0 * math.pi * 4120.0 * t) * 0.20
    ) * np.exp(-t * 24.0)
    frost = one_pole_hp(RNG.uniform(-1.0, 1.0, n), 3500.0) * np.exp(-t * 32.0) * 0.25
    sig = bell + frost
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.65


def synth_fire_kinetic() -> np.ndarray:
    """Heavy trebuchet boulder thump + stone crunch (0.22s)."""
    dur = 0.22
    n = int(SR * dur)
    t = np.arange(n) / SR
    boom = np.sin(2.0 * math.pi * (110.0 * np.exp(-t * 14.0) + 45.0) * t) * np.exp(-t * 14.0)
    gravel = one_pole_lp(RNG.uniform(-1.0, 1.0, n), 950.0) * np.exp(-t * 19.0) * 0.55
    sig = boom * 0.85 + gravel
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.78


def synth_enemy_shatter() -> np.ndarray:
    """Tactile obsidian-ceramic pop & crystal dust burst (0.18s)."""
    dur = 0.18
    n = int(SR * dur)
    t = np.arange(n) / SR
    pop = np.sin(2.0 * math.pi * (520.0 * np.exp(-t * 30.0) + 140.0) * t) * np.exp(-t * 30.0)
    shards = one_pole_hp(RNG.uniform(-1.0, 1.0, n), 1900.0) * np.exp(-t * 26.0) * 0.45
    tinkle = np.sin(2.0 * math.pi * 2450.0 * t) * np.exp(-t * 42.0) * 0.22
    sig = pop * 0.6 + shards + tinkle
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.75


def synth_card_draw() -> np.ndarray:
    """Crisp thick-cardstock slide snap (0.09s)."""
    dur = 0.09
    n = int(SR * dur)
    t = np.arange(n) / SR
    swish = one_pole_lp(one_pole_hp(RNG.uniform(-1.0, 1.0, n), 1100.0), 5200.0)
    env = np.sin(math.pi * t / dur) * np.exp(-t * 14.0)
    sig = swish * env
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.60


def synth_card_morph_shift() -> np.ndarray:
    """Sleek mechanical teal magnetic click when dragging card over a Rail/Pivot handle (0.11s)."""
    dur = 0.11
    n = int(SR * dur)
    t = np.arange(n) / SR
    sweep = np.sin(2.0 * math.pi * (420.0 + 680.0 * (t / dur)) * t) * np.exp(-t * 28.0)
    tick = np.sin(2.0 * math.pi * 1650.0 * t) * np.exp(-t * 62.0) * 0.45
    sig = sweep * 0.65 + tick
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.68


def synth_wave_start_drum() -> np.ndarray:
    """Deep ceremonial taiko/war-horn pulse signaling wave onset (0.52s)."""
    dur = 0.52
    n = int(SR * dur)
    t = np.arange(n) / SR
    drum = np.sin(2.0 * math.pi * (115.0 * np.exp(-t * 8.0) + 52.0) * t) * np.exp(-t * 5.2)
    horn = (np.sin(2.0 * math.pi * 146.83 * t) + 0.5 * np.sin(2.0 * math.pi * 220.0 * t)) * np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) * 0.35
    sig = drum * 0.85 + horn
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.88


def synth_core_hit_gong() -> np.ndarray:
    """Heavy warning bronze gong when an enemy leaks into the Core (0.65s)."""
    dur = 0.65
    n = int(SR * dur)
    t = np.arange(n) / SR
    partials = [(110.0, 0.8), (154.0, 0.55), (218.0, 0.4), (311.0, 0.3)]
    sig = np.zeros(n)
    for f, a in partials:
        sig += np.sin(2.0 * math.pi * f * t) * np.exp(-t * 4.2) * a
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.90


def synth_victory_chord() -> np.ndarray:
    """Warm triumphant Obsidian–Amber brass & bell resolution chord (1.20s)."""
    dur = 1.20
    n = int(SR * dur)
    sig = np.zeros(n)
    chord = [(0.0, 293.66), (0.06, 440.0), (0.12, 587.33), (0.18, 739.99), (0.24, 880.0)]
    for t0, f in chord:
        i0 = int(t0 * SR)
        lt = np.arange(n - i0) / SR
        sig[i0:] += (np.sin(2.0 * math.pi * f * lt) + 0.3 * np.sin(2.0 * math.pi * f * 2.0 * lt)) * np.exp(-lt * 2.2) * (1.0 - np.exp(-lt * 45.0))
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.88


def synth_bgm_act1() -> np.ndarray:
    """
    Seamless 16.0-second dark minimalist tectonic ambient pulse (D Dorian, 90 BPM).
    Zero harsh highs so SFX & Overclock chimes sit cleanly on top.
    """
    dur = 16.0
    n = int(SR * dur)
    t = np.arange(n) / SR

    # Seamless phase-locked frequencies (multiples of 1/16 Hz -> exact zero loop click!)
    def lock(f: float) -> float:
        return round(f * dur) / dur

    # Warm sub-pad drone on D2 + A2
    pad = (
        0.34 * np.sin(2.0 * math.pi * lock(73.42) * t)
        + 0.22 * np.sin(2.0 * math.pi * lock(110.00) * t)
        + 0.14 * np.sin(2.0 * math.pi * lock(146.83) * t) * (0.7 + 0.3 * np.sin(2.0 * math.pi * (1.0 / 8.0) * t))
        + 0.08 * np.sin(2.0 * math.pi * lock(174.61) * t) * (0.5 + 0.5 * np.sin(2.0 * math.pi * (1.0 / 16.0) * t))
    )

    # Subtle 90 BPM muted stone marimba pulse (24 beats over 16s)
    beat_notes = [293.66, 329.63, 349.23, 440.00, 392.00, 349.23, 329.63, 293.66]
    pulse = np.zeros(n)
    step_s = 0.5  # 32 eighth-notes over 16s
    for k in range(32):
        if k % 2 == 0 or k in (3, 7, 11, 15, 19, 23, 27, 31):
            i0 = int(k * step_s * SR)
            m = min(int(0.45 * SR), n - i0)
            lt = np.arange(m) / SR
            f = beat_notes[(k // 2) % len(beat_notes)] * (0.5 if k % 4 == 0 else 1.0)
            amp = 0.22 if k % 4 == 0 else 0.11
            pulse[i0:i0 + m] += np.sin(2.0 * math.pi * f * lt) * np.exp(-lt * 9.5) * amp

    # Soft low-passed pulse kick every 2 seconds
    kick = np.zeros(n)
    for k in range(8):
        i0 = int(k * 2.0 * SR)
        m = min(int(0.28 * SR), n - i0)
        lt = np.arange(m) / SR
        kick[i0:i0 + m] += np.sin(2.0 * math.pi * (95.0 * np.exp(-lt * 14.0) + 44.0) * lt) * np.exp(-lt * 11.0) * 0.32

    sig = pad * 0.55 + pulse + kick
    return sig / max(1e-5, np.max(np.abs(sig))) * 0.55


# ==============================================================================
# ITERATION 4: 6-ELEMENT COMBAT SFX, TACTILE/CEREMONY SFX & 2-LAYER HIGHLAND BGM
# ==============================================================================

def synth_sfx_elem_pyro() -> np.ndarray:
    """Warm blazing whoosh + crackling ember burst (0.24s, -3 dB)."""
    dur = 0.24
    n = int(SR * dur)
    t = np.arange(n) / SR
    noise = RNG.uniform(-1.0, 1.0, n)
    whoosh_lo = fft_bandpass(noise, 140.0, 950.0) * np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.7
    whoosh_hi = fft_bandpass(noise, 1100.0, 4200.0) * np.exp(-t * 14.0)
    ignite = np.sin(2.0 * math.pi * (240.0 * np.exp(-t * 12.0) + 78.0) * t) * np.exp(-t * 18.0)
    crackle = np.zeros(n)
    for t0, f, a in [(0.025, 2900.0, 0.45), (0.068, 3600.0, 0.35), (0.115, 2400.0, 0.28), (0.165, 4100.0, 0.20)]:
        i0 = int(t0 * SR)
        m = min(int(0.018 * SR), n - i0)
        lt = np.arange(m) / SR
        crackle[i0:i0 + m] += np.sin(2.0 * math.pi * f * lt) * np.exp(-lt * 220.0) * a
    sig = whoosh_lo * 0.70 + whoosh_hi * 0.48 + ignite * 0.55 + crackle * 0.35
    return normalize_db(fade_edges(sig, 0.004, 0.024), -3.0)


def synth_sfx_elem_volt() -> np.ndarray:
    """Crisp electric snap + high-voltage arc shimmer (0.18s, -3 dB)."""
    dur = 0.18
    n = int(SR * dur)
    t = np.arange(n) / SR
    f_arc = 2100.0 * np.exp(-t * 20.0) + 340.0
    fm = np.sin(2.0 * math.pi * 190.0 * t) * 4.2 * np.exp(-t * 14.0)
    arc = np.sin(2.0 * math.pi * f_arc * t + fm) * np.exp(-t * 21.0)
    snap = fft_bandpass(RNG.uniform(-1.0, 1.0, n), 2200.0, 9500.0) * np.exp(-t * 48.0)
    shimmer = (np.sin(2.0 * math.pi * 3420.0 * t) + 0.6 * np.sin(2.0 * math.pi * 4890.0 * t)) * np.exp(-t * 26.0)
    sig = arc * 0.68 + snap * 0.72 + shimmer * 0.28
    return normalize_db(fade_edges(sig, 0.002, 0.018), -3.0)


def synth_sfx_elem_cryo() -> np.ndarray:
    """Crystalline ice bell chime + frost sparkle (0.28s, -3 dB)."""
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n) / SR
    partials = [(1760.0, 0.50, 11.0), (2637.0, 0.36, 15.0), (3951.0, 0.25, 20.0), (5274.0, 0.16, 26.0)]
    chime = np.zeros(n)
    for f, a, dec in partials:
        chime += np.sin(2.0 * math.pi * f * t) * np.exp(-t * dec) * a
    frost = fft_bandpass(RNG.uniform(-1.0, 1.0, n), 3800.0, 10500.0) * np.exp(-t * 22.0) * 0.35
    twinkle = np.zeros(n)
    for t0, f in [(0.04, 4186.0), (0.095, 5587.8), (0.14, 6271.9)]:
        i0 = int(t0 * SR)
        m = min(int(0.08 * SR), n - i0)
        lt = np.arange(m) / SR
        twinkle[i0:i0 + m] += np.sin(2.0 * math.pi * f * lt) * np.exp(-lt * 40.0) * 0.22
    sig = chime + frost + twinkle
    return normalize_db(fade_edges(sig, 0.002, 0.030), -3.0)


def synth_sfx_elem_kinetic() -> np.ndarray:
    """Deep stone-brass impact thud + harmonic bronze clang (0.26s, -3 dB)."""
    dur = 0.26
    n = int(SR * dur)
    t = np.arange(n) / SR
    thud = np.sin(2.0 * math.pi * (138.0 * np.exp(-t * 16.0) + 46.0) * t) * np.exp(-t * 13.0)
    clang = (
        np.sin(2.0 * math.pi * 440.0 * t) * 0.35
        + np.sin(2.0 * math.pi * 668.0 * t) * 0.24
        + np.sin(2.0 * math.pi * 1192.0 * t) * 0.16
    ) * np.exp(-t * 22.0)
    grit = fft_bandpass(RNG.uniform(-1.0, 1.0, n), 180.0, 1500.0) * np.exp(-t * 26.0) * 0.45
    sig = thud * 0.85 + clang * 0.55 + grit
    return normalize_db(fade_edges(sig, 0.002, 0.025), -3.0)


def synth_sfx_elem_corrode() -> np.ndarray:
    """Alchemical acid sizzle + bubbling resonant pops (0.25s, -3 dB)."""
    dur = 0.25
    n = int(SR * dur)
    t = np.arange(n) / SR
    sizzle = fft_bandpass(RNG.uniform(-1.0, 1.0, n), 1400.0, 7200.0) * np.exp(-t * 11.0) * (0.75 + 0.25 * np.sin(2.0 * math.pi * 38.0 * t))
    bubbles = np.zeros(n)
    for t0, f0, f1 in [(0.015, 360.0, 920.0), (0.068, 520.0, 1280.0), (0.122, 420.0, 1080.0), (0.175, 640.0, 1480.0)]:
        i0 = int(t0 * SR)
        m = min(int(0.045 * SR), n - i0)
        lt = np.arange(m) / SR
        fp = f0 + (f1 - f0) * (lt / max(1e-5, m / SR))
        bubbles[i0:i0 + m] += np.sin(2.0 * math.pi * np.cumsum(fp) / SR) * np.sin(math.pi * lt / (m / SR)) * 0.55
    sig = sizzle * 0.65 + bubbles * 0.65
    return normalize_db(fade_edges(sig, 0.004, 0.026), -3.0)


def synth_sfx_elem_aether() -> np.ndarray:
    """Dark obsidian resonant chord + shimmering void halo (0.34s, -3 dB)."""
    dur = 0.34
    n = int(SR * dur)
    t = np.arange(n) / SR
    # D3 + A3 + Eb4->F4 mystical obsidian void shimmer
    chord = (
        0.42 * np.sin(2.0 * math.pi * 146.83 * t)
        + 0.34 * np.sin(2.0 * math.pi * 220.00 * t)
        + 0.28 * np.sin(2.0 * math.pi * 311.13 * t + 0.8 * np.sin(2.0 * math.pi * 6.0 * t))
        + 0.22 * np.sin(2.0 * math.pi * 587.33 * t)
        + 0.16 * np.sin(2.0 * math.pi * 880.00 * t)
    ) * np.exp(-t * 6.8) * (1.0 - np.exp(-t * 60.0))
    veil = fft_bandpass(RNG.uniform(-1.0, 1.0, n), 900.0, 3800.0) * np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) * 0.26
    sig = chord + veil
    return normalize_db(fade_edges(sig, 0.006, 0.038), -3.0)


def synth_sfx_card_hover() -> np.ndarray:
    """Ultra-soft cardstock tick (~45ms, -3 dB normalized)."""
    dur = 0.045
    n = int(SR * dur)
    t = np.arange(n) / SR
    brush = fft_bandpass(RNG.uniform(-1.0, 1.0, n), 1300.0, 4400.0) * np.sin(math.pi * t / dur)
    tap = np.sin(2.0 * math.pi * 820.0 * t) * np.exp(-t * 140.0) * 0.25
    sig = brush * 0.80 + tap
    return normalize_db(fade_edges(sig, 0.003, 0.010), -3.0)


def synth_sfx_booster_rip() -> np.ndarray:
    """Foil pack tear noise sweep + bright ascending arpeggio (0.58s, -3 dB)."""
    dur = 0.58
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Foil crinkle rip 0..0.24s
    rip_n = int(0.26 * SR)
    rt = np.arange(rip_n) / SR
    raw_rip = RNG.uniform(-1.0, 1.0, rip_n)
    crinkle = 0.55 + 0.45 * np.sin(2.0 * math.pi * (42.0 + 35.0 * rt / 0.26) * rt)
    rip = np.zeros(n)
    rip[:rip_n] = (
        fft_bandpass(raw_rip, 1800.0, 9200.0) * crinkle
        * np.sin(math.pi * np.clip(rt / 0.26, 0.0, 1.0)) ** 0.55
    ) * 0.85
    # Bright ascending pentatonic harp/bell shimmer
    arp = np.zeros(n)
    notes = [(0.16, 587.33), (0.21, 739.99), (0.26, 880.00), (0.31, 1174.66), (0.36, 1479.98)]
    for t0, f in notes:
        i0 = int(t0 * SR)
        m = n - i0
        lt = np.arange(m) / SR
        mod = np.sin(2.0 * math.pi * f * 2.0 * lt) * 0.7 * np.exp(-lt * 14.0)
        arp[i0:] += np.sin(2.0 * math.pi * f * lt + mod) * np.exp(-lt * 7.5) * 0.42
    sig = rip + arp
    return normalize_db(fade_edges(sig, 0.004, 0.040), -3.0)


def synth_sfx_ssr_reveal() -> np.ndarray:
    """Shimmering golden crystalline D major-9th arpeggio (0.95s, -3 dB)."""
    dur = 0.95
    n = int(SR * dur)
    sig = np.zeros(n)
    notes = [
        (0.00, 587.33, 0.46),   # D5
        (0.055, 739.99, 0.44),  # F#5
        (0.11, 880.00, 0.42),   # A5
        (0.165, 1108.73, 0.40), # C#6
        (0.22, 1318.51, 0.38),  # E6
        (0.285, 1760.00, 0.34), # A6
    ]
    for t0, f, amp in notes:
        i0 = int(t0 * SR)
        m = n - i0
        lt = np.arange(m) / SR
        mod = np.sin(2.0 * math.pi * f * 2.0 * lt) * 1.15 * np.exp(-lt * 8.0)
        voice = (
            np.sin(2.0 * math.pi * f * lt + mod)
            + 0.32 * np.sin(2.0 * math.pi * (f * 1.003) * lt)
            + 0.18 * np.sin(2.0 * math.pi * (f * 3.0) * lt) * np.exp(-lt * 14.0)
        )
        sig[i0:] += voice * np.exp(-lt * 3.6) * (1.0 - np.exp(-lt * 120.0)) * amp
    return normalize_db(fade_edges(sig, 0.004, 0.060), -3.0)


def synth_sfx_awaken_fanfare() -> np.ndarray:
    """Radiant harmonic power-up brass-bell chord (0.72s, -3 dB)."""
    dur = 0.72
    n = int(SR * dur)
    sig = np.zeros(n)
    notes = [(0.00, 293.66, 0.48), (0.06, 440.00, 0.44), (0.12, 587.33, 0.46), (0.18, 739.99, 0.42), (0.23, 880.00, 0.40)]
    for t0, f, amp in notes:
        i0 = int(t0 * SR)
        m = n - i0
        lt = np.arange(m) / SR
        tone = (
            np.sin(2.0 * math.pi * f * lt)
            + 0.45 * np.sin(2.0 * math.pi * f * 2.0 * lt) * np.exp(-lt * 5.0)
            + 0.22 * np.sin(2.0 * math.pi * f * 3.0 * lt) * np.exp(-lt * 8.5)
        )
        sig[i0:] += tone * np.exp(-lt * 4.2) * (1.0 - np.exp(-lt * 80.0)) * amp
    return normalize_db(fade_edges(sig, 0.004, 0.050), -3.0)


def synth_sfx_boss_horn() -> np.ndarray:
    """Deep resonant tectonic brass warning horn (1.15s, -3 dB)."""
    dur = 1.15
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.clip(t / 0.14, 0.0, 1.0) ** 0.8 * np.exp(-np.maximum(0.0, t - 0.18) * 1.9)
    brass = np.zeros(n)
    for f0, gain in [(73.42, 0.55), (110.00, 0.36), (146.83, 0.32)]:
        for h in range(1, 7):
            h_amp = (1.0 / (h ** 1.15)) * (0.4 + 0.6 * np.clip(t / 0.22, 0.0, 1.0))
            vibrato = 0.003 * np.sin(2.0 * math.pi * 4.6 * t)
            brass += np.sin(2.0 * math.pi * f0 * h * (1.0 + vibrato) * t) * h_amp * gain
    sub = np.sin(2.0 * math.pi * (55.0 - 8.0 * t / dur) * t) * 0.45
    sig = (brass + sub) * env
    return normalize_db(fade_edges(sig, 0.010, 0.090), -3.0)


def synth_sfx_phase_blink() -> np.ndarray:
    """Quick violet void phase swoosh (0.22s, -3 dB)."""
    dur = 0.22
    n = int(SR * dur)
    t = np.arange(n) / SR
    f_sweep = 1400.0 * np.exp(-t * 14.0) + 220.0 + 480.0 * (t / dur) ** 2
    tone = np.sin(2.0 * math.pi * np.cumsum(f_sweep) / SR) * np.sin(math.pi * t / dur)
    air = fft_bandpass(RNG.uniform(-1.0, 1.0, n), 700.0, 5200.0) * np.sin(math.pi * t / dur) ** 1.2
    sig = tone * 0.48 + air * 0.72
    return normalize_db(fade_edges(sig, 0.004, 0.022), -3.0)


def synth_sfx_victory_chord() -> np.ndarray:
    """Noble warm highland victory chord (1.45s, -3 dB)."""
    dur = 1.45
    n = int(SR * dur)
    sig = np.zeros(n)
    chord = [
        (0.00, 146.83, 0.42), # D3
        (0.04, 220.00, 0.36), # A3
        (0.08, 293.66, 0.40), # D4
        (0.13, 369.99, 0.36), # F#4
        (0.18, 440.00, 0.34), # A4
        (0.24, 587.33, 0.34), # D5
        (0.30, 659.25, 0.24), # E5 (warm add9)
    ]
    for t0, f, amp in chord:
        i0 = int(t0 * SR)
        m = n - i0
        lt = np.arange(m) / SR
        warm = (
            np.sin(2.0 * math.pi * f * lt)
            + 0.35 * np.sin(2.0 * math.pi * f * 2.0 * lt) * np.exp(-lt * 2.5)
            + 0.14 * np.sin(2.0 * math.pi * f * 3.0 * lt) * np.exp(-lt * 5.0)
        )
        sig[i0:] += warm * np.exp(-lt * 1.9) * (1.0 - np.exp(-lt * 55.0)) * amp
    return normalize_db(fade_edges(sig, 0.006, 0.120), -3.0)


def _pluck_harp(freq: float, dur_s: float, brightness: float = 0.35) -> np.ndarray:
    m = int(dur_s * SR)
    lt = np.arange(m) / SR
    sig = (
        np.sin(2.0 * math.pi * freq * lt)
        + brightness * np.sin(2.0 * math.pi * freq * 2.0 * lt) * np.exp(-lt * 5.5)
        + (brightness * 0.42) * np.sin(2.0 * math.pi * freq * 3.0 * lt) * np.exp(-lt * 9.0)
    )
    return sig * np.exp(-lt * 3.4) * (1.0 - np.exp(-lt * 260.0))


def _bgm_shared_params():
    """Exact integer sample count: 8 bars * 4 beats @ 112 BPM = 120/7 s = 756,000 samples @ 44.1 kHz!"""
    bpm = 112.0
    beats = 32
    beat_s = 60.0 / bpm
    dur = beats * beat_s
    n = int(round(SR * dur))  # Exactly 756000
    return bpm, beats, beat_s, dur, n


def synth_bgm_highland_prep() -> np.ndarray:
    """Warm atmospheric Celtic/highland modal harp + soft low drone pad (8 bars @ 112 BPM, exact 756,000 samples)."""
    _bpm, beats, beat_s, dur, n = _bgm_shared_params()
    t = np.arange(n) / SR

    def lock(f: float) -> float:
        return round(f * dur) / dur

    # Soft open-fifth highland drone pad (D2 + A2 + breathing D3)
    pad = (
        0.34 * np.sin(2.0 * math.pi * lock(73.42) * t)
        + 0.22 * np.sin(2.0 * math.pi * lock(110.00) * t)
        + 0.14 * np.sin(2.0 * math.pi * lock(146.83) * t) * (0.72 + 0.28 * np.sin(2.0 * math.pi * (2.0 / dur) * t))
        + 0.08 * np.sin(2.0 * math.pi * lock(220.00) * t) * (0.65 + 0.35 * np.cos(2.0 * math.pi * (1.0 / dur) * t))
    )

    # 8-bar D Dorian progression: Dm | C | G | Dm | Dm | F | C | Asus4
    bar_arps = [
        [146.83, 220.00, 293.66, 349.23, 440.00, 349.23, 293.66, 220.00], # Dm
        [130.81, 196.00, 261.63, 329.63, 392.00, 329.63, 261.63, 196.00], # C
        [196.00, 246.94, 293.66, 392.00, 493.88, 392.00, 293.66, 246.94], # G (Dorian B natural)
        [146.83, 220.00, 293.66, 349.23, 523.25, 440.00, 349.23, 220.00], # Dm7
        [146.83, 220.00, 293.66, 349.23, 440.00, 349.23, 293.66, 220.00], # Dm
        [174.61, 220.00, 261.63, 349.23, 440.00, 349.23, 261.63, 220.00], # F
        [130.81, 196.00, 261.63, 329.63, 392.00, 329.63, 261.63, 196.00], # C
        [110.00, 164.81, 220.00, 293.66, 329.63, 293.66, 220.00, 164.81], # Asus4
    ]
    harp = np.zeros(n)
    eighth_s = beat_s * 0.5
    for bar_i, notes in enumerate(bar_arps):
        for step_i, freq in enumerate(notes):
            # Subtle airy breathing: play 6 of 8 eighths or softer on off-beats
            amp = 0.24 if step_i % 4 == 0 else (0.16 if step_i % 2 == 0 else 0.11)
            clip = _pluck_harp(lock(freq), 1.45, brightness=0.28) * amp
            wrap_add(harp, int((bar_i * 4.0 + step_i * 0.5) * beat_s * SR), clip)

    # Gentle high whistle-like harmonic shimmer on alternating bars
    flute = np.zeros(n)
    melody = [
        (0.0, 587.33, 2.0), (2.0, 523.25, 2.0),
        (4.0, 440.00, 4.0),
        (8.0, 493.88, 2.0), (10.0, 587.33, 2.0),
        (12.0, 523.25, 4.0),
        (16.0, 587.33, 2.0), (18.0, 659.25, 2.0),
        (20.0, 698.46, 3.0), (23.0, 659.25, 1.0),
        (24.0, 587.33, 2.0), (26.0, 523.25, 2.0),
        (28.0, 440.00, 4.0),
    ]
    for beat_t, f, dur_beats in melody:
        m = int(dur_beats * beat_s * SR)
        lt = np.arange(m) / SR
        env = np.sin(math.pi * np.clip(lt / (dur_beats * beat_s), 0.0, 1.0)) ** 0.7
        vib = 0.003 * np.sin(2.0 * math.pi * 5.0 * lt)
        clip = np.sin(2.0 * math.pi * lock(f) * (1.0 + vib) * lt) * env * 0.075
        wrap_add(flute, int(beat_t * beat_s * SR), clip)

    sig = pad * 0.56 + harp * 0.90 + flute
    return normalize_db(sig, -3.0)


def synth_bgm_highland_combat() -> np.ndarray:
    """
    Synchronized combat layer matching bgm_highland_prep.wav sample-for-sample (756,000 samples @ 112 BPM).
    Adds rhythmic bodhran/timpani drums + driving low-string ostinato + heroic counter-melody!
    """
    _bpm, beats, beat_s, dur, n = _bgm_shared_params()

    def lock(f: float) -> float:
        return round(f * dur) / dur

    # 1. Bodhran frame drum & timpani percussion (32 beats = 8 bars)
    drums = np.zeros(n)
    bodhran_low = int(0.32 * SR)
    bl_t = np.arange(bodhran_low) / SR
    kick_clip = (
        np.sin(2.0 * math.pi * (128.0 * np.exp(-bl_t * 15.0) + 52.0) * bl_t) * np.exp(-bl_t * 9.5)
        + 0.25 * fft_bandpass(RNG.uniform(-1.0, 1.0, bodhran_low), 80.0, 320.0) * np.exp(-bl_t * 22.0)
    )
    rim_len = int(0.09 * SR)
    rm_t = np.arange(rim_len) / SR
    rim_clip = (
        fft_bandpass(RNG.uniform(-1.0, 1.0, rim_len), 900.0, 3800.0) * np.exp(-rm_t * 46.0) * 0.55
        + np.sin(2.0 * math.pi * 410.0 * rm_t) * np.exp(-rm_t * 58.0) * 0.30
    )

    for b in range(beats):
        pos = int(b * beat_s * SR)
        if b % 4 == 0:
            wrap_add(drums, pos, kick_clip * 0.78)
        elif b % 4 == 2:
            wrap_add(drums, pos, kick_clip * 0.58)
            wrap_add(drums, pos + int(0.5 * beat_s * SR), kick_clip * 0.32)
        else:
            wrap_add(drums, pos, rim_clip * 0.44)
        # Subtle bodhran triplet-ish push on end of every 2nd bar
        if b % 4 == 3:
            wrap_add(drums, pos + int(0.5 * beat_s * SR), rim_clip * 0.38)
        if b % 8 == 7:
            wrap_add(drums, pos + int(0.75 * beat_s * SR), kick_clip * 0.48)

    # 2. Driving staccato low-string / cello ostinato locked to the EXACT same 8-bar D Dorian chords
    bar_roots = [146.83, 130.81, 196.00, 146.83, 146.83, 174.61, 130.81, 110.00]
    ostinato = np.zeros(n)
    eighth_s = beat_s * 0.5
    for bar_i, root in enumerate(bar_roots):
        base_f = lock(root * 0.5)
        for st in range(8):
            f_note = base_f * (1.5 if st == 6 else (1.0 if st % 2 == 0 else 1.0))
            m = int(0.22 * SR)
            lt = np.arange(m) / SR
            bow = (
                np.sin(2.0 * math.pi * f_note * lt) * 0.62
                + np.sin(2.0 * math.pi * f_note * 2.0 * lt) * 0.34
                + np.sin(2.0 * math.pi * f_note * 3.0 * lt) * 0.16
            ) * np.exp(-lt * 11.5) * (1.0 - np.exp(-lt * 140.0))
            accent = 0.40 if st in (0, 3, 6) else 0.25
            wrap_add(ostinato, int((bar_i * 4.0 + st * 0.5) * beat_s * SR), bow * accent)

    # 3. Heroic highland counter-melody (warm horn-pipe upper line harmonizing over prep flute)
    hero = np.zeros(n)
    c_notes = [
        (0.0, 293.66, 1.5), (1.5, 349.23, 0.5), (2.0, 440.00, 2.0),
        (4.0, 392.00, 1.5), (5.5, 329.63, 0.5), (6.0, 261.63, 2.0),
        (8.0, 293.66, 1.5), (9.5, 392.00, 0.5), (10.0, 493.88, 2.0),
        (12.0, 440.00, 3.0), (15.0, 349.23, 1.0),
        (16.0, 440.00, 1.5), (17.5, 523.25, 0.5), (18.0, 587.33, 2.0),
        (20.0, 523.25, 1.5), (21.5, 440.00, 0.5), (22.0, 349.23, 2.0),
        (24.0, 392.00, 1.5), (25.5, 440.00, 0.5), (26.0, 523.25, 2.0),
        (28.0, 440.00, 2.0), (30.0, 329.63, 2.0),
    ]
    for beat_t, f, dur_beats in c_notes:
        m = int(dur_beats * beat_s * SR)
        lt = np.arange(m) / SR
        env = np.clip(lt / 0.035, 0.0, 1.0) * np.exp(-lt * 1.4) * np.clip((dur_beats * beat_s - lt) / 0.06, 0.0, 1.0)
        lf = lock(f)
        tone = (
            np.sin(2.0 * math.pi * lf * lt) * 0.60
            + np.sin(2.0 * math.pi * lf * 2.0 * lt) * 0.28
            + np.sin(2.0 * math.pi * lf * 3.0 * lt) * 0.14
        )
        wrap_add(hero, int(beat_t * beat_s * SR), tone * env * 0.24)

    sig = drums * 0.85 + ostinato * 0.72 + hero * 0.82
    return normalize_db(sig, -3.0)


def main() -> None:
    generators = {
        "slab_slide_heavy": synth_slab_slide_heavy,
        "slab_lock_clunk": synth_slab_lock_clunk,
        "slab_pivot_gear": synth_slab_pivot_gear,
        "slab_invalid_thud": synth_slab_invalid_thud,
        "overclock_chime": synth_overclock_chime,
        "overclock_pulse_boom": synth_overclock_pulse_boom,
        "tower_drop_slam": synth_tower_drop_slam,
        "tower_merge_fanfare": synth_tower_merge_fanfare,
        "fire_pyro": synth_fire_pyro,
        "fire_volt": synth_fire_volt,
        "fire_cryo": synth_fire_cryo,
        "fire_kinetic": synth_fire_kinetic,
        "enemy_shatter": synth_enemy_shatter,
        "card_draw": synth_card_draw,
        "card_morph_shift": synth_card_morph_shift,
        "wave_start_drum": synth_wave_start_drum,
        "core_hit_gong": synth_core_hit_gong,
        "victory_chord": synth_victory_chord,
        # Iteration 4 — 6 Elemental Combat SFX
        "sfx_elem_pyro": synth_sfx_elem_pyro,
        "sfx_elem_volt": synth_sfx_elem_volt,
        "sfx_elem_cryo": synth_sfx_elem_cryo,
        "sfx_elem_kinetic": synth_sfx_elem_kinetic,
        "sfx_elem_corrode": synth_sfx_elem_corrode,
        "sfx_elem_aether": synth_sfx_elem_aether,
        # Iteration 4 — Tactile & Ceremony SFX
        "sfx_card_hover": synth_sfx_card_hover,
        "sfx_booster_rip": synth_sfx_booster_rip,
        "sfx_ssr_reveal": synth_sfx_ssr_reveal,
        "sfx_awaken_fanfare": synth_sfx_awaken_fanfare,
        "sfx_boss_horn": synth_sfx_boss_horn,
        "sfx_phase_blink": synth_sfx_phase_blink,
        "sfx_victory_chord": synth_sfx_victory_chord,
    }
    for name, fn in generators.items():
        out_path = os.path.join(OUT_SFX, f"{name}.wav")
        save_wav(out_path, fn())
        print(f"  [OK] {out_path}")

    bgm_path = os.path.join(OUT_BGM, "bgm_act1.wav")
    save_wav(bgm_path, synth_bgm_act1())
    print(f"  [OK] {bgm_path}")

    prep_bgm = synth_bgm_highland_prep()
    combat_bgm = synth_bgm_highland_combat()
    assert len(prep_bgm) == len(combat_bgm), f"BGM mismatch: {len(prep_bgm)} != {len(combat_bgm)}"
    prep_path = os.path.join(OUT_BGM, "bgm_highland_prep.wav")
    combat_path = os.path.join(OUT_BGM, "bgm_highland_combat.wav")
    save_wav(prep_path, prep_bgm)
    save_wav(combat_path, combat_bgm)
    print(f"  [OK] {prep_path} ({len(prep_bgm)} samples, {len(prep_bgm)/SR:.3f}s)")
    print(f"  [OK] {combat_path} ({len(combat_bgm)} samples, {len(combat_bgm)/SR:.3f}s)")
    print(f"Generated {len(generators)} SFX + 3 BGM loops cleanly.")


if __name__ == "__main__":
    main()
