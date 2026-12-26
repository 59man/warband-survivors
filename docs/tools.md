# Asset tools

Tools for sound, voices, music and crowd animation, installed 2026-11-14 for phase 1 (a handful of sounds) and
phase 10 (look and sound). Everything heavy lives outside the repo in `~/.local/share/warband-tools/` (about 21 GB,
plus the Chatterbox weights in `~/.cache/huggingface`; CachyOS desktop only, not synced). Generated and downloaded raw audio goes to `~/.local/share/warband-tools/audio_raw/`;
only the clips picked for the game are copied into the project, each with its source and licence written down
(design section 12.5).

All local generators run on the CPU (set up while the desktop had an integrated GPU only; since 2026-12-21 it has a Radeon RX 9060 XT 16 GB, so they may move to the GPU); ACE-Step also uses Vulkan.

| Need | Tool | Command | Speed measured | Licence |
|---|---|---|---|---|
| Sound effects from text | Sony Woosh-DFlow | `~/.local/share/warband-tools/bin/woosh-sfx "steel sword on wooden shield" out/prefix 4` | 4 variants of 5 s in about 30 s (model load included) | Code MIT + Apache-2.0, weights trained on public data; check `Woosh/LICENSE.*` before shipping |
| Sound effects from text (second model) | Stable Audio 3 Small-SFX (Stability AI) | `~/.local/share/warband-tools/bin/sa3-sfx "steel sword hitting wooden shield" out/prefix 4 3` (variants, seconds; max 120 s) | 4 variants of 3 s in about 19 s (model load included) | Stability AI Community License (free under $1M yearly revenue) plus Gemma Terms of Use for its text encoder; trained on licensed and CC audio |
| Voices, shouted orders | Chatterbox (Resemble AI) | `~/.local/share/warband-tools/bin/chatterbox-say "Hold the line!" out.wav 1.2 [voice_sample.wav]` | One short line in about 22 s | MIT. Adds an inaudible Perth watermark |
| Music from text | ACE-Step 1.5 (`acestep.cpp`, Vulkan build) | see "ACE-Step" below | 30 s of music in about 90 s on the old integrated GPU (Vulkan; faster on the RX 9060 XT, not re-measured) | MIT (project claims royalty-free training data) |
| Music written as notes | `midi-render` (mido + sfizz + Sonatina Symphonic Orchestra) | `~/.local/share/warband-tools/bin/midi-render song.mid out.wav` | 30 s piece, 5 parts, in 2 s | SSO: CC Sampling Plus 1.0. VSCO-2-CE samples: CC0 |
| Search real recordings | Freesound MCP server (`freesound`) | Claude tool `search_sounds`, results show each sound's licence | – | Per sound; use CC0 or CC-BY only and record it |
| Paid effects, voices, music | ElevenLabs MCP server (`elevenlabs`) | Claude tools `text_to_sound_effects` (0.5 to 5 s), `text_to_speech`, `compose_music` | – | Paid credits (free tier 10k per month); output files land in `audio_raw/` |
| Crowd animation baked to textures | OpenVAT Blender extension | enabled in Blender 5.2 as `bl_ext.blender_org.openvat` | – | GPL (Blender extension); the Godot side will be our own shader, no addon |

## Keys and libraries

- **API keys** in `~/.local/share/warband-tools/keys.env` (set 2026-11-14, both tested with real calls). The
  ElevenLabs key **expires about 2027-02-12** (90-day key); free tier, 10k credits per month. New key: same file,
  then restart Claude Code.
- **Freesound search** matches every word, so use one or two words ("sword" finds 2164 sounds, "sword clash shield"
  finds none). Results give preview MP3s. Originals (WAV/FLAC): `~/.local/share/warband-tools/bin/freesound-get <id> ...`
  saves each to `audio_raw/freesound/` with a `.txt` licence note. Needs `FREESOUND_CLIENT_ID` and `FREESOUND_REDIRECT_URI`
  (the credential's registered redirect URL, exactly) in `keys.env`, and uses PKCE (Freesound requires it for
  credentials made from November 2026). One-time `freesound-get --login` (open the URL, approve) then `freesound-get --code <code>` within 10 minutes; the
  token refreshes itself.
- **Sonniss GDC 2026 bundle** (7.5 GB, 347 WAV) in `~/.local/share/warband-tools/samples/sonniss/2026/`, a reflink copy
  of `~/Downloads/Sonniss.com-GDC2026-GameAudioBundle` (no extra disk space on btrfs). Licence: `License - GDC Game
  Audio.pdf` in that folder; royalty-free, no attribution, no redistributing raw files, no AI training. Packs for
  this game: Historical Weapons Vol. 2, Melee Weapons 2, Cinematic Fight, crowds and walla, campfire, wind, rain.
  Older years: the site is behind a Cloudflare check, so download by hand into `sonniss/<year>/`.

## ACE-Step

Two steps, a language model then the synthesiser. Write a request file:

```json
{"caption": "Orchestral film score for a dark medieval battle, played by a live symphony orchestra. Low strings play a tense ostinato, horns carry a grim theme.",
 "lyrics": "[Instrumental]", "duration": 30, "output_format": "wav16"}
```

```sh
A=~/.local/share/warband-tools/acestep.cpp
$A/build/ace-lm --models $A/models --request battle.json      # writes battle0.json
$A/build/ace-synth --models $A/models --request battle0.json  # writes battle00.wav
# Past about 60 s add `--vae-chunk 256` (the default tile loses the Vulkan device on the RX 9060 XT; 150 s takes about 12 s).
# Or the one command for a game track (four takes, keeps the best, cuts out its silences, sets loudness, prints gaps):
# tools/make_music.sh <key> <seconds> "<caption>" [--loop]
$A/build/ace-understand --models $A/models --src-audio x.wav --vae-chunk 256 -o x.json  # a description in words of a 48 kHz WAV, 35 s
```

**Graphics memory: everything that fills the card runs through `tools/gpu_guard.sh <need_mb> <command>`** (`make_music.sh` does it itself). On 2026-12-26 at 01:43 `ace-lm` with
six takes in one go (`lm_batch_size` 6) used up the 16 GB; the kernel logged `amdgpu: Not enough memory for command submission!`, Cinnamon and then Xorg crashed, and every program of the
session was closed with them. It looked like a restart of the computer and was none. The guard runs one such job at a time, starts it only with enough free memory, and kills it before less than 2.5 GB are left for the desktop.
Always `lm_batch_size` 1. One take of 150 s peaks at 7.4 GB in `ace-lm` and 3.8 GB in `ace-synth`. With a model loaded in `llama-server`, or a game open, it refuses to start.

How to word the order, and what each listening tool can be trusted with: the skill `game-music`. `tools/listen_music.py` scores a track with the
CLAP model `laion/larger_clap_music_and_speech` (Apache 2.0, 0.8 GB, in `/mnt/nvme_storage/llm/clap_music_speech`), run by the Python of
`stable-audio-3`. The MCP server `audio-analyzer` (audio-analyzer-rs 1.0.0, MIT, `~/.local/share/warband-tools/audio-analyzer/`, added for this
user with `claude mcp add`) measures loudness, tempo, key and sections.

Full request reference: `$A/docs/ARCHITECTURE.md`. A browser UI: `$A/build/ace-server --models $A/models`.

## midi-render

Each MIDI track's name picks its instrument, as an `.sfz` path relative to
`~/.local/share/warband-tools/samples/sso/Sonatina Symphonic Orchestra/` (for example
`Strings - Performance/Celli Sustain`, `Brass - Performance/Horns Sustain`, `Chorus - Performance/Large Chorus`,
`Percussion/Timpani`) or an absolute `.sfz` path. Write the MIDI with `mido` from
`~/.local/share/warband-tools/music/.venv/bin/python`. VSCO-2-CE (release 1.1.0, 75 `.sfz` files, CC0) is in
`~/.local/share/warband-tools/samples/VSCO-2-CE/`; use it with an absolute track name such as
`/home/_59man/.local/share/warband-tools/samples/VSCO-2-CE/Timpani.sfz` (also `TubaSus`, `TromboneSus` and more).

## Permissions

The project `.claude/settings.json` lets the Freesound search and the read-only ElevenLabs tools run without asking,
and blocks the ElevenLabs tools that have nothing to do with the game (phone calls, AI agents, voice cloning).
Generating with ElevenLabs still asks first, because it spends credits.

## How it was built (to rebuild on another machine)

- Woosh: `git clone SonyResearch/Woosh`, `uv sync --extra cpu`, weights from its GitHub release v1.0.0
  (Woosh-AE, Woosh-CLAP, TextConditionerA, Woosh-DFlow) unzipped into `checkpoints/`.
- Chatterbox: `uv venv --python 3.12`, `uv pip install --torch-backend cpu chatterbox-tts "setuptools<81"`
  (the watermark library needs `pkg_resources`; without it every call fails with `'NoneType' object is not callable`).
- acestep.cpp: no sudo here, so cmake comes from `uv tool install cmake` and the Vulkan and SPIR-V headers from
  their Khronos git repos beside it; `cmake .. -DGGML_VULKAN=ON -DVulkan_INCLUDE_DIR=<Vulkan-Headers>/include
  -DCMAKE_CXX_FLAGS=-I<SPIRV-Headers>/include`; models with its `./models.sh` (Q8_0, about 7.6 GB).
- sfizz: built from source with `-DSFIZZ_JACK=OFF -DSFIZZ_RENDER=ON -DSFIZZ_SHARED=OFF`.
- Stable Audio 3: `git clone --depth 1 Stability-AI/stable-audio-3`, `uv venv`, `uv sync --inexact --no-install-package torch
  --no-install-package torchaudio`, then `uv pip install torch==2.7.1 torchaudio==2.7.1 --index-url
  https://download.pytorch.org/whl/cpu` (a plain `uv sync` pulls CUDA torch and removes the CPU one). Weights are gated:
  `hf auth login` and accept the licence on `stabilityai/stable-audio-3-small-sfx` (done 2026-11-14, 3.5 GB in
  `~/.cache/huggingface`). The `flash_attn not installed` messages are normal on the CPU.
- MCP servers: wrappers in `~/.local/share/warband-tools/bin/mcp-*` read `keys.env`; listed in the project `.mcp.json`.
- OpenVAT: `blender -b --online-mode --command extension install --enable openvat`.
- Blender MCP server (Blender Lab, official, GPL, 1.0.2) in `~/.local/share/warband-tools/blender_mcp`, add-on `mcp` 1.0.0 in Blender 5.3, registered in `.mcp.json`. It runs code in Blender
  without protection; it listens on localhost only, and only while Blender runs with `--online-mode`. Update: `git -C ~/.local/share/warband-tools/blender_mcp pull`, build and install the add-on again.
- Blender on the graphics card: Cycles needs the package `hip-runtime-amd` (`sudo pacman -S hip-runtime-amd`); `tools/blender/cycles_gpu.py` then picks the RX 9060 XT for every script of ours, without the
  package the processor. A whole town at 2560 x 1440 with 64 samples: 11 s instead of 80 s (2026-12-24). HIP-RT stays off, its start costs 20 s for each run. `BLENDER_DEVICE=CPU` forces the processor.
  Long runs can die with "Memory access fault by GPU" (exit 134): three of five whole towns did, each after 70 to 84 pictures in one run of Blender, one of them while no other town was being drawn (other agents may have used the card); the cause is not known.
  Check the exit code, draw the missing pictures again with `--only`, and delete the 2.4 GB `gpucore.*.gpu` it leaves in the folder.
- Blender skills for Claude Code: plugin `blender-agent-skills` (EL4CTEO/blender-skills, MIT, 2.1.2), for this project. Update: `claude plugin update blender-agent-skills@blender-agent-skills --scope project`.
- Godot skills for Claude Code in `.claude/skills/` (gamedev-skills/awesome-gamedev-agent-skills, Apache-2.0, copied 2026-12-25): `godot-3d-essentials` (sun, sky, tone mapping, renderers) and `godot-shaders` for note 70, `game-feel` (weight of blows) for later. The two Godot ones are written for 4.8 and the game runs on 4.7: `docs/engine-reference/godot/` wins where they differ. `game-feel` shows hit-stop through `Engine.time_scale` and camera shake: check both against the battle's own speed control and the rule that only the player moves the camera. The check script `check_3d_scene.gd` is no use on `game/battle.tscn`: it reports no camera and no light, because the code makes both; take a screenshot instead.
