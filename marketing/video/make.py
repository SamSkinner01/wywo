#!/usr/bin/env python3
"""Builds the App Store preview and the social video from footage of the DEBUG sample launches.

    python3 marketing/video/make.py --record   # record the footage first (the app must be on the booted
                                              # simulator: marketing/screenshots/capture.sh puts it there)
    python3 marketing/video/make.py            # build the videos from footage already recorded

Writes, under build/marketing/video/ (nothing here is committed):
    app-preview.mp4   886 × 1920, 30 fps, H.264 about 11 Mbps, silent stereo AAC: what App Store Connect takes
                      for an iPhone 6.3" or 6.9" App Preview (15 to 30 seconds)
    social.mp4        1080 × 1920, the same story with a caption over each part, for Reels, TikTok and Shorts
    poster.png        a still from the preview, for the launch page

The simulator draws the Dynamic Island into its recordings, so each frame gets a strip of the status bar's own
background pasted over it. The app takes a different time to launch on each take, so the cuts are found in the
footage: see demo_cuts(). Seed 5 sends Walt on both takes, to the place of the day the footage is recorded.
"""
import argparse
import pathlib
import signal
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "build/marketing/video"
RAW, NORM, PARTS = OUT / "raw", OUT / "norm", OUT / "parts"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
BUNDLE = "app.whileyouwereout"
FPS = 30
FADE = 0.25

# What each recording launches, and how long to record it.
TAKES = {
    "out": (6, ["-sample", "out", "-sampleSeed", "5"]),
    "demo": (22, ["-sample", "return", "-samplePage", "demo", "-sampleSeed", "5", "-sampleScroll", "0.6"]),
}

# What happens in the demo take, in order: each makes the picture jump. The demo plays them by itself
# (SampleData.playsReturnByItself).
DEMO_EVENTS = ["launch", "turn over", "turn back", "stamp page", "stamp", "passport"]

# Where the footage sits on a social background (cards.html uses the same numbers).
HOLE = dict(x=212, y=420, w=656, h=1421, r=82)


def run(*args, **kwargs):
    return subprocess.run([str(a) for a in args], check=True, **kwargs)


def ffmpeg(*args):
    run("ffmpeg", "-v", "error", "-y", *args)


def record():
    """Records each take on the booted simulator, then scales it to 886 × 1920 at a steady 30 fps."""
    RAW.mkdir(parents=True, exist_ok=True)
    NORM.mkdir(parents=True, exist_ok=True)
    run("xcrun", "simctl", "status_bar", "booted", "override", "--time", "9:41", "--batteryLevel", "100",
        "--batteryState", "charged", "--cellularBars", "4", "--wifiBars", "3")
    # Paste two copies of the blank status bar left of the island over it, then scale.
    cover = ("split=2[a][b];[b]crop=150:122:305:36,split[p1][p2];[a][p1]overlay=455:36[c];[c][p2]overlay=605:36,"
             f"fps={FPS},scale=886:1926:flags=lanczos,crop=886:1920:0:3,format=yuv420p")
    for name, (seconds, launch) in TAKES.items():
        movie = RAW / f"{name}.mov"
        subprocess.run(["xcrun", "simctl", "terminate", "booted", BUNDLE], capture_output=True)
        time.sleep(1)
        recorder = subprocess.Popen(["xcrun", "simctl", "io", "booted", "recordVideo", "--codec=h264",
                                     "--mask=ignored", "--force", str(movie)],
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(1.5)
        run("xcrun", "simctl", "launch", "booted", BUNDLE, *launch, stdout=subprocess.DEVNULL)
        time.sleep(seconds)
        recorder.send_signal(signal.SIGINT)
        recorder.wait()
        ffmpeg("-i", movie, "-filter_complex", cover, "-c:v", "libx264", "-crf", "12", "-preset", "slow", "-an",
               NORM / f"{name}.mp4")
        print(f"  recorded {name}")


def demo_cuts():
    """Finds when each of DEMO_EVENTS happens in norm/demo.mp4, from how much each frame differs from the last."""
    clip = NORM / "demo.mp4"
    result = subprocess.run(["ffmpeg", "-i", str(clip), "-vf", "select='gte(scene,0)',metadata=print", "-f", "null",
                             "-"], capture_output=True, text=True)
    times, jumps = [], []
    for line in result.stderr.splitlines():
        if "pts_time:" in line:
            times.append(float(line.split("pts_time:")[1].split()[0]))
        elif "lavfi.scene_score=" in line and float(line.split("=")[1]) > 0.08:
            jumps.append(times[-1])
    # A turn lasts a few frames: jumps less than a second apart are one event.
    events = [t for i, t in enumerate(jumps) if i == 0 or t - jumps[i - 1] > 0.8]
    if len(events) != len(DEMO_EVENTS):
        sys.exit(f"Expected {len(DEMO_EVENTS)} events in {clip.name} ({', '.join(DEMO_EVENTS)}), found "
                 f"{len(events)} at {', '.join(f'{t:.2f}' for t in events)} s. Watch the take and record again.")
    at = dict(zip(DEMO_EVENTS, events))
    return {
        "letter": at["launch"] + 0.2,           # the letter is up
        "turns": at["turn over"] - 0.05,        # just before it turns over
        "front": at["turn back"] + 0.7,         # turned back to the front; the rest of the letter is skipped
        "before stamp page": at["stamp page"] - 0.3,
        "stamp page": at["stamp page"] + 0.2,   # the stamp page has slid in
        "before passport": at["passport"] - 0.05,
        "end": length(clip),
    }


def render_cards():
    """Draws every card in cards.html with headless Chrome."""
    cards = {"phone-down": (886, 1920), "letter": (886, 1920), "end": (886, 1920),
             "s-out": (1080, 1920), "s-letter": (1080, 1920), "s-stamp": (1080, 1920),
             "s-passport": (1080, 1920), "s-end": (1080, 1920)}
    page = (ROOT / "marketing/video/cards.html").as_uri()
    with tempfile.TemporaryDirectory() as profile:
        for name, (width, height) in cards.items():
            png = PARTS / f"card-{name}.png"
            run(CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                "--allow-file-access-from-files", f"--user-data-dir={profile}", "--virtual-time-budget=3000",
                f"--window-size={width},{height}", f"--screenshot={png}", f"{page}?card={name}",
                stderr=subprocess.DEVNULL)


def encode(*args, out):
    ffmpeg(*args, "-r", FPS, "-c:v", "libx264", "-crf", "10", "-preset", "medium", "-pix_fmt", "yuv420p", "-an", out)
    return out


def length(path):
    result = run("ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path,
                 capture_output=True, text=True)
    return float(result.stdout)


def card(name, seconds):
    png = PARTS / f"card-{name}.png"
    return encode("-loop", 1, "-framerate", FPS, "-t", seconds, "-i", png, "-vf", "format=yuv420p",
                  out=PARTS / f"{name}.mp4")


def out_still():
    """The Out screen once it has settled, held, with a slow push in."""
    png = PARTS / "out-still.png"
    ffmpeg("-sseof", "-0.05", "-i", NORM / "out.mp4", "-frames:v", 1, "-update", 1, png)
    return png


def push_in(png, seconds, size, out):
    frames = int(seconds * FPS)
    width, height = size
    return encode("-loop", 1, "-framerate", FPS, "-t", seconds, "-i", png, "-vf",
                  f"scale={width * 2}:{height * 2},zoompan=z='1+0.035*on/{frames}':x='iw/2-iw/zoom/2':"
                  f"y='ih/2-ih/zoom/2':d=1:s={width}x{height}:fps={FPS}", out=out)


def cut(pieces, out):
    """Joins parts of norm/demo.mp4: each piece is (from, to, seconds to hold the last frame)."""
    chains, labels = [], []
    for i, (start, end, hold) in enumerate(pieces):
        pad = f",tpad=stop_mode=clone:stop_duration={hold}" if hold else ""
        chains.append(f"[0:v]trim={start}:{end},setpts=PTS-STARTPTS{pad}[p{i}]")
        labels.append(f"[p{i}]")
    graph = ";".join(chains) + f";{''.join(labels)}concat=n={len(pieces)}:v=1[v]"
    return encode("-i", NORM / "demo.mp4", "-filter_complex", graph, "-map", "[v]", out=out)


def framed(clip, background, out):
    """Puts 886 × 1920 footage, scaled and with rounded corners, into the hole on a social background."""
    mask = PARTS / "mask.png"
    if not mask.exists():
        run("magick", "-size", f"{HOLE['w']}x{HOLE['h']}", "xc:black", "-fill", "white", "-draw",
            f"roundrectangle 0,0 {HOLE['w'] - 1},{HOLE['h'] - 1} {HOLE['r']},{HOLE['r']}", mask)
    graph = (f"[0:v]scale={HOLE['w']}:{HOLE['h'] + 1}:flags=lanczos,crop={HOLE['w']}:{HOLE['h']}:0:0,format=rgba[c];"
             f"[2:v]format=gray[m];[c][m]alphamerge[f];[1:v][f]overlay={HOLE['x']}:{HOLE['y']}:shortest=1[v]")
    seconds = length(clip)
    return encode("-i", clip, "-loop", 1, "-framerate", FPS, "-t", seconds, "-i", PARTS / f"card-{background}.png",
                  "-loop", 1, "-framerate", FPS, "-t", seconds, "-i", mask,
                  "-filter_complex", graph, "-map", "[v]", out=out)


def join(parts, out, bitrate):
    """Crossfades the parts, adds a silent stereo track, and encodes the result."""
    inputs, graph, offset, last = [], [], 0.0, "[0:v]"
    for part in parts:
        inputs += ["-i", part]
    for i in range(1, len(parts)):
        offset += length(parts[i - 1]) - FADE
        label = f"[x{i}]"
        graph.append(f"{last}[{i}:v]xfade=transition=fade:duration={FADE}:offset={offset:.3f}{label}")
        last = label
    graph.append(f"{last}format=yuv420p[v]")
    ffmpeg(*inputs, "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
           "-filter_complex", ";".join(graph), "-map", "[v]", "-map", f"{len(parts)}:a", "-shortest",
           "-r", FPS, "-c:v", "libx264", "-profile:v", "high", "-level", "4.0", "-preset", "slow",
           "-b:v", bitrate, "-minrate", bitrate, "-maxrate", bitrate, "-bufsize", bitrate,
           "-x264-params", "nal-hrd=cbr", "-pix_fmt", "yuv420p",
           "-c:a", "aac", "-b:a", "256k", "-ar", 48000, "-movflags", "+faststart", out)
    print(f"  {out.relative_to(ROOT)}  {length(out):.1f} s")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--record", action="store_true", help="record the footage on the booted simulator first")
    args = parser.parse_args()
    PARTS.mkdir(parents=True, exist_ok=True)
    if args.record:
        record()
    if not (NORM / "demo.mp4").exists():
        sys.exit("No footage yet: run with --record.")
    render_cards()

    # App Preview: title, Out screen, title, the return as it plays, end card.
    still = out_still()
    at = demo_cuts()
    letter_hold = (at["letter"], at["turns"], 1.3)
    preview = [
        card("phone-down", 1.6),
        push_in(still, 2.8, (886, 1920), PARTS / "out.mp4"),
        card("letter", 1.6),
        cut([letter_hold, (at["turns"], at["front"], 0), (at["before stamp page"], at["end"], 0)],
            PARTS / "return.mp4"),
        card("end", 2.6),
    ]
    join(preview, OUT / "app-preview.mp4", "11M")
    ffmpeg("-ss", 9, "-i", OUT / "app-preview.mp4", "-frames:v", 1, OUT / "poster.png")

    # Social: the same footage framed, a caption over each part.
    social = [
        framed(PARTS / "out.mp4", "s-out", PARTS / "s-out.mp4"),
        framed(cut([letter_hold, (at["turns"], at["front"], 0.6)], PARTS / "letter-part.mp4"), "s-letter",
               PARTS / "s-letter.mp4"),
        framed(cut([(at["stamp page"], at["before passport"], 0)], PARTS / "stamp-part.mp4"), "s-stamp",
               PARTS / "s-stamp.mp4"),
        framed(cut([(at["before passport"], at["end"], 0.8)], PARTS / "passport-part.mp4"), "s-passport",
               PARTS / "s-passport.mp4"),
        card("s-end", 2.8),
    ]
    join(social, OUT / "social.mp4", "8M")


if __name__ == "__main__":
    main()
