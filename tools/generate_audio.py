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
    }
    for name, fn in generators.items():
        out_path = os.path.join(OUT_SFX, f"{name}.wav")
        save_wav(out_path, fn())
        print(f"  [OK] {out_path}")

    bgm_path = os.path.join(OUT_BGM, "bgm_act1.wav")
    save_wav(bgm_path, synth_bgm_act1())
    print(f"  [OK] {bgm_path}")
    print(f"Generated {len(generators)} SFX + 1 BGM loop cleanly.")


if __name__ == "__main__":
    main()
