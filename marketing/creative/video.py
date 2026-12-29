#!/usr/bin/env python3
"""Makes the App Store's search results video: the scene in creative.html, moving, as a seamless loop.

    python3 marketing/creative/video.py            # the search results video
    python3 marketing/creative/video.py header     # the product page header as a video too

Writes build/marketing/creative/search.mp4 (and header.mp4): 30 fps, 6 seconds, H.264 High, with a silent
audio track. The App Store plays these muted, on repeat. creative.html repeats exactly every LOOP seconds, so
one loop is drawn frame by frame in headless Chrome and played three times.

Sizes are within Apple's "Creative assets specifications". Search results takes 1920 × 1280 to 3840 × 2560;
its video is 2880 × 1920, because H.264 stops at 36,864 macroblocks a frame (level 5.2) and 3840 × 2560 needs
38,400. The header is a fixed 3840 × 1646, which fits.
"""
import argparse
import concurrent.futures
import pathlib
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "build/marketing/creative"
PAGE = (ROOT / "marketing/creative/creative.html").as_uri()
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
FPS, LOOP, PLAYS = 30, 2, 3
SIZES = {"search": (2880, 1920), "header": (3840, 1646)}


def run(*args):
    subprocess.run([str(a) for a in args], check=True, stderr=subprocess.DEVNULL)


def frame(asset, size, index, folder):
    """Draws one frame of the loop with its own Chrome profile, so several can draw at once."""
    with tempfile.TemporaryDirectory() as profile:
        run(CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
            f"--user-data-dir={profile}", "--virtual-time-budget=1000", f"--window-size={size[0]},{size[1]}",
            f"--screenshot={folder / f'{index:03d}.png'}", f"{PAGE}?asset={asset}&t={index / FPS}")


def make(asset):
    size, count = SIZES[asset], LOOP * FPS
    with tempfile.TemporaryDirectory() as frames:
        folder = pathlib.Path(frames)
        with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
            for job in [pool.submit(frame, asset, size, i, folder) for i in range(count)]:
                job.result()
        out = OUT / f"{asset}.mp4"
        run("ffmpeg", "-v", "error", "-y", "-framerate", FPS, "-i", folder / "%03d.png",
            "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
            "-vf", f"loop=loop={PLAYS - 1}:size={count}:start=0", "-t", LOOP * PLAYS,
            "-r", FPS, "-c:v", "libx264", "-profile:v", "high", "-level", "5.1", "-preset", "slow", "-crf", "14",
            "-maxrate", "25M", "-bufsize", "50M", "-pix_fmt", "yuv420p",
            "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", out)
    print(f"  {out.relative_to(ROOT)} {size[0]}x{size[1]}, {LOOP * PLAYS} s")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("assets", nargs="*", metavar="asset", help="search or header (default: search)")
    args = parser.parse_args()
    if unknown := set(args.assets) - set(SIZES):
        parser.error(f"no such asset: {', '.join(sorted(unknown))}")
    OUT.mkdir(parents=True, exist_ok=True)
    for asset in args.assets or ["search"]:
        make(asset)


if __name__ == "__main__":
    main()
