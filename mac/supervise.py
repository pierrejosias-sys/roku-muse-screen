#!/usr/bin/env python3
"""Launch streamer under Python so TCC Screen Recording (granted to Python)
applies to capture.py. Starting via zsh/sshd makes that binary the TCC
responsible process and capture returns wallpaper only. Start with:
  launchctl submit -l muse.roku.stream -- /usr/bin/python3 ~/roku-muse-screen/mac/supervise.py
"""
import os, shutil, subprocess, sys, time
from pathlib import Path
import Quartz

HERE = Path(__file__).parent
STREAM = HERE / "stream"
FPS = os.environ.get("FPS", "15")
shutil.rmtree(STREAM, ignore_errors=True)
STREAM.mkdir(parents=True)
print("preflight", Quartz.CGPreflightScreenCaptureAccess(), flush=True)
server = subprocess.Popen(["/usr/bin/python3", str(HERE / "hls-server.py"),
                           "--dir", str(STREAM), "--port", "8917", "--lan"])
disp = Quartz.CGMainDisplayID()
w, h = Quartz.CGDisplayPixelsWide(disp), Quartz.CGDisplayPixelsHigh(disp)
enc = ["-vf", f"scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,fps={FPS},format=yuv420p",
       "-c:v", "libx264", "-preset", "veryfast", "-tune", "zerolatency",
       "-profile:v", "high", "-level", "4.1", "-b:v", "3000k", "-maxrate", "3000k",
       "-bufsize", "6000k", "-g", str(int(FPS) * 2), "-keyint_min", str(int(FPS) * 2),
       "-sc_threshold", "0", "-c:a", "aac", "-b:a", "96k", "-ar", "48000", "-ac", "2",
       "-f", "hls", "-hls_time", "2", "-hls_list_size", "6",
       "-hls_flags", "delete_segments+independent_segments+omit_endlist",
       "-hls_segment_filename", str(STREAM / "seg%05d.ts"), str(STREAM / "live.m3u8")]
cap = subprocess.Popen(["/usr/bin/python3", str(HERE / "capture.py"), FPS],
                       stdout=subprocess.PIPE)
ff = subprocess.Popen(["/opt/homebrew/bin/ffmpeg", "-hide_banner", "-loglevel", "warning",
                       "-f", "rawvideo", "-pix_fmt", "bgra", "-s", f"{w}x{h}",
                       "-r", FPS, "-i", "-", "-f", "lavfi",
                       "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
                       "-map", "0:v", "-map", "1:a"] + enc, stdin=cap.stdout)
cap.stdout.close()
try:
    while True:
        if ff.poll() is not None or server.poll() is not None:
            break
        time.sleep(2)
finally:
    for p in (cap, ff, server):
        try: p.terminate()
        except Exception: pass
