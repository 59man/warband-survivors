# Look pass — notes per task

What each task changed against `docs/plans/look-pass.md`, and what later tasks must know.

## Task 7: battlefield ground, light and haze

- New `view/ground.gdshader`: muddy earth with grass patches, ruts and darker wet patches, from world-space noise. The
  noise is one 256x256 seamless fractal texture (r broad, g medium, b fine) that `BattleView._get_ground_noise()` makes in
  about 26 ms at start-up, so there are no texture files and any arena size or generated map works. Uniforms `tint`
  (also multiplied by the mesh's vertex colour), `grass_cover`, `roughness`, `puddles`.
- One material helper, `BattleView._ground_material()`, gives every ground surface its look: the arena ground, the outer
  ground (tint 0.35 darker, little grass), the hill (pale dry grass, vertex colour still darkens the foot), the forest
  floor (dark leaf mould) and the marsh (black-green, glossy, `MARSH_ROUGHNESS`). `_vertex_coloured()` and the old flat
  colours are gone.
- Light: sun lower (pitch -33 instead of -52, longer shadows), colder (`#c2d0ea`) and stronger (1.35) to make up for the
  lower angle; sky a little darker and colder; fog denser (0.0018) and colder, so the far edges fade into haze.
- Units still stand out: the ground is mid-dark brown and olive, the blue and red units read against it in the
  screenshots (`build/shots/t7/`: `before_*.png`, `field.png`, `defence.png`, `field_hill.png`).
- A first version with the noise computed per pixel (about 12 value-noise lookups) cost about 18 % of the frame rate on
  the integrated GPU (size 1: 144 to 118 fps); the baked texture removed all of it. Do not move the noise back into the
  fragment shader.
- Frame rate, `gamescope --backend headless ... tools/perf_game.sh --seconds=30`, before then after, back to back on a
  loaded machine (other sessions running, so absolute numbers are lower than in `docs/decisions.md`):

      before size=1 units=1001 avg_fps=147.1 p99_ms=9.18 low1_fps=98.8   after avg_fps=148.7 p99_ms=9.09 low1_fps=101.0
      before size=2 units=2001 avg_fps=88.7  p99_ms=17.64 low1_fps=42.3  after avg_fps=85.2  p99_ms=25.00 low1_fps=36.8
      before size=3 units=3001 avg_fps=45.7  p99_ms=38.90 low1_fps=17.4  after avg_fps=43.3  p99_ms=43.76 low1_fps=18.3

  Size 1 and 2 average within 4 %. Three more A/B runs of size 1 alone: 150.6/152.7, 144.3/146.9, 147.9/147.6 fps
  (before/after). The size 2 low-1 % difference is within the run-to-run noise seen between repeated runs.
