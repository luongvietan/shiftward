#!/usr/bin/env python3
"""
SHIFTWARD Media Production Pipeline:
1. Generates Steam Small Capsule readability test (231x87px) from shot_04_overclock_explosion.png
2. Mixes synchronized procedural SFX + Act 1 BGM audio track for the 10-second clutch sequence
3. Renders media/shiftward_3s_hook.gif (< 8 MB, 2-pass palettegen/paletteuse)
4. Renders media/shiftward_10s_clutch.mp4 (H.264 + AAC 44.1kHz stereo, 1280x720 24fps)
5. Cleans up intermediate PNG frame folder after verification
"""
import os
import shutil
import subprocess
import wave
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "media")
FRAMES = os.path.join(MEDIA, "frames")
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
BGM_PATH = os.path.join(ROOT, "assets", "audio", "bgm", "bgm_act1.wav")
FFMPEG = r"C:\Users\admin\.raea\bin\ffmpeg.exe"
SR = 44100


def read_wav_mono(path: str) -> np.ndarray:
    with wave.open(path, "rb") as wf:
        ch = wf.getnchannels()
        raw = wf.readframes(wf.getnframes())
    arr = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    if ch == 2:
        arr = arr.reshape(-1, 2).mean(axis=1)
    return arr


def save_wav_mono(path: str, arr: np.ndarray) -> None:
    arr = np.clip(arr, -0.96, 0.96)
    pcm = (arr * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def mix_at(dst: np.ndarray, src: np.ndarray, time_sec: float, gain: float = 1.0) -> None:
    i0 = int(time_sec * SR)
    if i0 >= len(dst):
        return
    m = min(len(src), len(dst) - i0)
    if m > 0:
        dst[i0:i0 + m] += src[:m] * gain


def build_capsule_test() -> None:
    src = os.path.join(ROOT, "assets", "art", "bg", "key_art_title.png")
    if not os.path.exists(src):
        src = os.path.join(MEDIA, "shot_04_overclock_explosion.png")
    im = Image.open(src).convert("RGB")
    # Crop tightly around the dramatic left-of-center Overclock Citadel focal burst (16:9 -> Steam Main 616x353 & Small 231x87!)
    # 1. Steam Main Capsule (616x353, aspect 1.745)
    cap_main = im.resize((616, 353), Image.Resampling.LANCZOS)
    dst_main = os.path.join(MEDIA, "capsule_616x353_keyart.png")
    cap_main.save(dst_main, "PNG", optimize=True)
    # 2. Steam Small Capsule readability test (231x87, aspect 2.655) cropped on the Overclock citadel action band
    cropped = im.crop((0, 96, 1280, 578))
    cap_small = cropped.resize((231, 87), Image.Resampling.LANCZOS)
    dst_small = os.path.join(MEDIA, "capsule_231x87_test.png")
    cap_small.save(dst_small, "PNG", optimize=True)
    print(f"[OK] Saved Steam Main Capsule (616x353): {dst_main} ({os.path.getsize(dst_main)} bytes)")
    print(f"[OK] Saved Steam Small Capsule (231x87): {dst_small} ({os.path.getsize(dst_small)} bytes)")


def build_audio_track(wav_out: str) -> None:
    dur = 10.0
    mix = np.zeros(int(SR * dur), dtype=np.float32)

    # Background BGM (with ducking during slow-mo 1.5s..3.58s)
    bgm = read_wav_mono(BGM_PATH)[:len(mix)]
    env = np.ones(len(mix), dtype=np.float32) * 0.34
    env[int(1.5 * SR):int(3.58 * SR)] = 0.16  # tactile slow-mo ducking!
    mix += bgm * env

    # Key synced SFX timestamps matching 24fps capture timeline:
    # f=0..35 (0.0..1.5s): Combat fire
    # f=36 (1.50s): Slow-mo drag onto Rail 4 Left -> card_morph_shift
    # f=86 (3.58s): Release Shift -> slab_slide_heavy + slab_lock_clunk + OVERCLOCK x3.0 chime + pulse boom!
    # f=160 (6.67s): Build 2nd tower (Arc Pylon) -> tower_drop_slam
    events = [
        (0.30, "fire_pyro", 0.45),
        (0.75, "fire_volt", 0.40),
        (1.10, "fire_cryo", 0.40),
        (1.50, "card_morph_shift", 0.78),
        (3.56, "slab_slide_heavy", 0.90),
        (3.74, "slab_lock_clunk", 0.85),
        (3.78, "overclock_chime", 0.95),
        (3.80, "overclock_pulse_boom", 0.92),
        (4.10, "enemy_shatter", 0.65),
        (4.32, "fire_volt", 0.55),
        (4.55, "fire_pyro", 0.55),
        (4.78, "enemy_shatter", 0.65),
        (5.20, "fire_cryo", 0.48),
        (5.55, "enemy_shatter", 0.60),
        (6.67, "tower_drop_slam", 0.88),
        (7.15, "fire_volt", 0.50),
        (7.65, "fire_pyro", 0.50),
        (8.10, "enemy_shatter", 0.60),
        (8.90, "fire_volt", 0.45),
    ]
    for ts, name, g in events:
        p = os.path.join(SFX_DIR, f"{name}.wav")
        if os.path.exists(p):
            mix_at(mix, read_wav_mono(p), ts, g)

    # Soft peak normalize
    peak = float(np.max(np.abs(mix)))
    if peak > 0.92:
        mix = mix / peak * 0.92
    save_wav_mono(wav_out, mix)
    print(f"[OK] Mixed synchronized 10s clutch audio track: {wav_out}")


def render_gif_and_mp4(wav_track: str) -> None:
    pattern = os.path.join(FRAMES, "frame_%04d.png")
    gif_out = os.path.join(MEDIA, "shiftward_3s_hook.gif")
    mp4_out = os.path.join(MEDIA, "shiftward_10s_clutch.mp4")

    # 1. 3.8-second GIF hook (frames 46..138 -> Slow-Mo Ghost Path -> Release -> OVERCLOCK x3.0 BOOM!)
    # Scaled to 768x432 @ 18fps with custom palettegen so it stays razor-sharp AND well under 8 MB!
    cmd_gif = [
        FFMPEG, "-y",
        "-framerate", "24",
        "-start_number", "46",
        "-i", pattern,
        "-frames:v", "92",
        "-vf", "fps=18,scale=768:432:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=192:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3",
        "-loop", "0",
        gif_out,
    ]
    subprocess.run(cmd_gif, check=True)
    gif_mb = os.path.getsize(gif_out) / (1024 * 1024)
    print(f"[OK] Rendered 3.8s Hook GIF: {gif_out} ({gif_mb:.2f} MB)")
    if gif_mb >= 8.0:
        raise RuntimeError(f"GIF exceeded 8MB cap: {gif_mb:.2f} MB")

    # 2. 10.0-second Full Clutch MP4 (1280x720 @ 24fps H.264 MediaFoundation + AAC audio)
    cmd_mp4 = [
        FFMPEG, "-y",
        "-framerate", "24",
        "-i", pattern,
        "-i", wav_track,
        "-c:v", "h264_mf",
        "-b:v", "4500k",
        "-pix_fmt", "nv12",
        "-c:a", "aac",
        "-b:a", "160k",
        "-shortest",
        "-movflags", "+faststart",
        mp4_out,
    ]
    subprocess.run(cmd_mp4, check=True)
    mp4_mb = os.path.getsize(mp4_out) / (1024 * 1024)
    print(f"[OK] Rendered 10.0s Clutch MP4: {mp4_out} ({mp4_mb:.2f} MB)")


def main() -> None:
    build_capsule_test()
    wav_tmp = os.path.join(MEDIA, "_tmp_clutch_audio.wav")
    build_audio_track(wav_tmp)
    render_gif_and_mp4(wav_tmp)
    if os.path.exists(wav_tmp):
        os.remove(wav_tmp)
    if os.path.isdir(FRAMES):
        shutil.rmtree(FRAMES)
    print("[DONE] All SHIFTWARD visual showcase assets generated cleanly!")


if __name__ == "__main__":
    main()
