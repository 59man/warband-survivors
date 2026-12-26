---
name: game-music
description: Use when making, replacing or judging music for this game (menu, campaign, battle, victory and defeat tracks, a new faction's playlists), and before calling a track good or ready to hear. Not for sound effects or voices (docs/tools.md).
---

# Making and judging the game's music

Claude cannot hear. A spectrogram shows noise and gaps, not style: in December 2026 a whole playlist passed that check and sounded like
electronic music. So every track is measured, and the owner's ears decide.

## Order of work

1. **Write the order** (the caption) by the rules below.
2. **Make it:** `OUT=build/music tools/make_music.sh <key> <seconds> "<caption>" [--loop]`. It makes four takes (`TAKES=8` for more), scores
   them and keeps the best. Playlist tracks are 150 s, end scenes 60 s.
3. **Judge it:** keep a track at `fits` 0.70 or more and `worst` 0.30 or more, `gaps=0`, and above the track it replaces. Else change the
   wording, not only the dice. Always look at a spectrogram: noise, but also a drone. On 2026-12-26 two takes scored 0.85 and 0.86 and were one held chord (flat, unbroken
   stripes from start to end); a real piece shows notes that change.
4. **Put it in** `assets/sounds/`, change its line in `SOURCES.txt` (caption, date, score, "not yet heard by the owner"), run `--import`.
5. **Tell the owner** which tracks are new, with one command to hear them. Say plainly that nobody has listened yet.

## Writing the order

Tried on 2026-12-25 with 24 takes of 30 s for the same battle (`fits`, mean of the takes):

| Order | fits |
|---|---|
| a list of words with commas ("relentless undead army battle music, heavy marching drums, ...") | 0.00 |
| whole sentences that name the players and what each one plays | 0.46 to 0.62 |
| the same with sections in the lyrics field, tempo and key | 0.12 |
| the same with `use_cot_caption` off (the planner may not reword it) | 0.13 |

- First sentence: what it is and who plays it, "Orchestral film score for ..., played by a live symphony orchestra."
- Then what each group plays: low strings, brass, violins, choir. Three or four groups, each with a verb.
- Drums last and only as accents: "concert timpani strike the accents". Words such as pounding drums, beat, relentless or driving rhythm
  bring a modern drum kit.
- Close with "Acoustic instruments only, recorded in a large hall." No names of real composers, works or games.
- Lyrics stay `[Instrumental]`; no tempo or key.

## Listening tools

| Tool | Good for | Not for |
|---|---|---|
| `tools/listen_music.py <files>` | does it fit the setting, the same number each time (checked on 80 labelled recordings) | the exact style's name; drums alone and choirs were not tested |
| `tools/listen_music.py <files> --ask "..." --ask "..."` | which of two or more descriptions is nearer | yes or no about one thing |
| `ace-understand` (`docs/tools.md`) | a description in words | proof: it called one track a rock band and, from another part of it, a sad orchestra |
| MCP server `audio-analyzer` | loudness, tempo, key, sections | style |

## The owner's corrections: ask each one

None yet. Each one becomes a line here at once, in the commit that queues his note.
