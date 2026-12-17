#!/usr/bin/env python3
"""Pipe Mac main-display frames (BGRA raw) to stdout for ffmpeg.
Uses Quartz CGDisplayCreateImage - works over SSH once Python has
Screen Recording permission (ffmpeg/AVFoundation produced no frames)."""
import sys, time
import Quartz
FPS = float(sys.argv[1]) if len(sys.argv) > 1 else 15
disp = Quartz.CGMainDisplayID()
w, h = Quartz.CGDisplayPixelsWide(disp), Quartz.CGDisplayPixelsHigh(disp)
sys.stderr.write(f"capture {w}x{h} @{FPS}fps\n"); sys.stderr.flush()
out = sys.stdout.buffer
interval = 1.0 / FPS
while True:
    t0 = time.time()
    img = Quartz.CGDisplayCreateImage(disp)
    if img:
        prov = Quartz.CGImageGetDataProvider(img)
        data = Quartz.CGDataProviderCopyData(prov)
        bpr = Quartz.CGImageGetBytesPerRow(img)
        raw = bytes(data)
        if bpr == w * 4:
            out.write(raw)
        else:
            for y in range(h):
                out.write(raw[y*bpr:y*bpr + w*4])
        out.flush()
    dt = time.time() - t0
    if dt < interval: time.sleep(interval - dt)
