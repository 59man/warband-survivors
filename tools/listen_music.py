"""Does a track sound like music for a medieval war game? Scored by a listening model (CLAP), so wrong tracks are found without ears:
~/.local/share/warband-tools/stable-audio-3/.venv/bin/python tools/listen_music.py <file> ... [--ask "a sad song" --ask "a happy song"]
One LISTEN line per file, lowest first: `fits`, the share of the FITTING kinds against the OTHER kinds, as the mean over windows of
10 s across the track; `worst`, its lowest window. The same file always gives the same numbers. With --ask: the shares of those texts.
Checked on 80 labelled recordings (GTZAN, 2026-12-25): all 8 classical ones 1.00, none of 72 pop, rock, jazz ... over 0.42. The nearest
kinds it names are a hint only (right in 56 of 80). Drums alone and choirs were not in that test: judge those by ear."""
import subprocess, sys
import numpy as np, torch
from transformers import ClapModel, ClapProcessor

MODEL = "/mnt/nvme_storage/llm/clap_music_speech"  # laion/larger_clap_music_and_speech; larger_clap_music answers the same to everything
RATE = 48000
WINDOW = 10  # seconds the model hears at once
WINDOWS = 6  # at most, spread evenly
TEXT = "This is a %s song."  # other wordings told the kinds apart less well
FITTING = ["orchestral", "classical", "choir", "cinematic film score", "medieval folk", "tribal drums"]
OTHER = ["electronic", "rock", "metal", "hip hop", "pop", "jazz", "disco", "reggae", "country", "blues"]


def windows(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32)
    n = RATE * WINDOW
    if len(x) <= n:
        return [x]
    count = min(WINDOWS, len(x) // n)
    return [x[int(s) : int(s) + n] for s in np.linspace(0, len(x) - n, count)]


def main():
    args, asked = sys.argv[1:], []
    while "--ask" in args:
        i = args.index("--ask")
        asked.append(args[i + 1])
        del args[i : i + 2]
    kinds = asked or FITTING + OTHER
    texts = asked or [TEXT % k for k in kinds]
    model, proc = ClapModel.from_pretrained(MODEL).eval(), ClapProcessor.from_pretrained(MODEL)
    lines = []
    with torch.no_grad():
        for path in args:
            got = proc(text=texts, audio=windows(path), sampling_rate=RATE, return_tensors="pt", padding=True)
            share = model(**got).logits_per_audio.softmax(1).numpy()  # windows x kinds
            near = ", ".join(f"{kinds[i]} {share[:, i].mean():.0%}" for i in share.mean(0).argsort()[::-1][:3])
            fit = share[:, : len(FITTING)].sum(1)
            head = "" if asked else f"fits={fit.mean():.2f} worst={fit.min():.2f} "
            lines.append((0.0 if asked else fit.mean(), f"LISTEN {path.split('/')[-1]} {head}| {near}"))
    print("\n".join(l for _, l in sorted(lines, key=lambda l: l[0])))


main()
