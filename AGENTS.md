# AGENTS.md — working on Momo Express

Momo Express is a Vite + TypeScript + Three.js + Rapier browser game: a warm, cel-shaded Kathmandu scooter ride built around a tower of five momo steamers. The current build is one street with driving physics, camera collision/fading, toon art and ambient life. There are no delivery missions, districts or audio yet.

Read this file and `PROGRESS.md` before editing. Keep changes small and verify them; do not rewrite systems that already work.

## Commands

```bash
npm install        # install dependencies
npm run dev        # Vite dev server, normally http://localhost:5173
npm run build      # tsc --noEmit + vite build; must pass before a commit
npm run preview    # serve the production build in dist/
```

Node requirement: `^20.19.0` or `>=22.12.0` (Vite 8).

## Folder map

| Path | What lives there |
| --- | --- |
| `src/main.ts` | Boot, renderer, post pipeline, fixed 60 Hz loop, dev hooks |
| `src/game.ts` | Wires world, scooter, steamer stack, camera, input, HUD steps |
| `src/config.ts` | **All tuning numbers**: physics, world, ramps, scooter, stack, camera |
| `src/world.ts` | Scene setup, road/ramps/ground, colliders, camera sweep, building fade, ground raycast |
| `src/street.ts` | House specs, backdrop row, stupa court, gate, distant roofs, actor placement |
| `src/architecture.ts` | Newari windows, doors, balconies, shop fronts, `buildHouse`, roof helpers |
| `src/landmarks.ts` | Stupa and tiered pagoda temple |
| `src/props.ts` | Tea stall, chaitya, planters, power lines, flag poles, sidewalks |
| `src/textures.ts` | Procedural canvas textures and signboards; no image downloads |
| `src/palette.ts` | Shared palette, toon gradient/material cache, glow and ink-outline shaders |
| `src/atmosphere.ts` | Baked sky dome and layered mountain rings |
| `src/post.ts` | MSAA composer, bloom, tone mapping, print grade pass |
| `src/build.ts` | Mesh/box helpers, static batching, fixed collider helpers |
| `src/camera.ts` | Follow camera modes, collision clamp, speed FOV, turn roll |
| `src/scooter.ts` | Grounded arcade scooter physics and model |
| `src/stack.ts` | Five-steamer sway/tip simulation, free bodies, tray |
| `src/life.ts` | Prayer flags, steam sprites, birds, petals, GLB animation mixers |
| `src/assets.ts` | Cached GLB loading, toon conversion, height fitting, arm pose, clips |
| `src/input.ts` | Keyboard state and edge-triggered presses |
| `src/physics.ts` | Rapier init and world factory |
| `public/assets/` | Local CC0 Kenney/Quaternius models; see `MANIFEST.md`, `CREDITS.md` |
| `skills/` | Third-party reference docs for agents; not loaded by the game |
| `docs/` | README screenshot |

Tuning numbers are centralised in `src/config.ts`. Palette/ink/bloom values are in `src/palette.ts` and `src/post.ts`; street composition is in `src/street.ts`; sky, mountain and haze constants are in `src/atmosphere.ts`.

## How to extend

### Add a building

- Frontage houses are entries in `HOUSES` in `src/street.ts`. Use an existing `HouseSpec` as a template: name, `side` (`-1` left, `1` right), `z0`/`z1`, `floors`, `wall`, `wallColor`, seed, windows, optional `shop`, `balconyFloor`, `flowerWindow`, roof colours.
- `buildHouse()` in `src/architecture.ts` builds the geometry, adds a fixed Rapier cuboid for the whole volume, and calls `batchStatic()` to merge meshes per material/outline. Keep the `house_*` naming prefix: `GameWorld.collectFadeTargets()` automatically picks up roots named `house_*`, `backdrop_*`, `stupa`, `pagoda_temple`, `street_gate`, `tea_stall` and `parked_van` for camera occlusion fading.
- Keep houses inside the street bounds (`FACADE_X = 6.65`, `SIDEWALK_HALF = 4.55`). If you add a landmark or prop that blocks the camera, register it in `collectFadeTargets()` or name it with one of the prefixes above. Props with geometry need their own fixed collider (`addFixedCuboid` / `addFixedCylinder`).
- Batching is only for static assemblies; never pass animated objects (flags, actors, steamers) to `batchStatic()`.

### Add a character or animal

- Put local `.glb` files under `public/assets/quaternius/` (or another licensed folder) and record the source/licence in `CREDITS.md`.
- Add an async job in `Street.loadActors()` in `src/street.ts`. The existing helpers show the pattern: `loadGltf()` → `instantiate()` (converts materials to the shared toon ramp) → `lowerArms()` (arms down; passes `reverse = true` for women's rigs) → `fitToHeight()` → `placeActor()`.
- To animate, call `playClip(root, gltf, 'Idle', { timeScale })` and add the returned mixer with `life.addMixer()`. Check the GLB's real clip names; never invent asset or clip names. Existing humans are static/idle placements; the dog and cow use idle clips.
- Keep per-frame work light and avoid adding skinned outlines (see art rules). Add a static collider only if the character should block the scooter.

### Add sound

- There is **no audio system and no sound files yet**. Create a small module (for example `src/audio.ts`) and own it from `Game`; call it from the fixed-step or render paths as appropriate, and unlock/resume Web Audio on the first key press because browsers block autoplay.
- Use only self-made or clearly licensed local audio files; do not add paid APIs or remote asset hosts. Record each file's source and licence in `CREDITS.md`. Keep volume low by default and make sure it can be muted. Three.js `AudioListener` / `PositionalAudio` or plain Web Audio both work; keep it self-contained.

### Add a mission or delivery loop

- No mission system exists yet: `Game` only owns the scooter, steamer stack, follow camera, input and the steamer-count HUD (`#steamers` in `index.html`). Add new state in a dedicated module (for example `src/missions.ts`) rather than growing physics code.
- Drive it from `Game.fixedUpdate()` for gameplay state and `Game.render()`/HUD updates for presentation. Useful existing readouts: `scooter.position`, `scooter.speed`, `stack.remaining`, `scooter.joltForward`, `scooter.landingImpact`.
- Keep test hooks working (`reset()` should reset mission state too) and keep prompts/HUD copy spoiler-free. Verify with `npm run build` and a browser run.

## Art style rules

- Warm golden-hour Kathmandu: terracotta/brick, ochre/rose/teal plaster, marigold, dark timber, patina roofs, dusty blue-violet mountains, warm haze. Prefer `PALETTE` and `toon()` / `texToon()` over new ad-hoc colours.
- Use cel-shaded `MeshToonMaterial` with the shared stepped `toonGradient`. Imported GLBs go through `instantiate()` so they use the same ramp.
- Ink outlines come from `addOutline()` / the `outline` option on build helpers; they are inverted-hull shader meshes and are local-space. Do not add outlines to scaled GLB actors/animals (scale artifacts); code-built props/houses use them.
- Textures are procedural canvases in `src/textures.ts` (brick, plaster, roof tiles, asphalt, paving, wood, awnings, Devanagari/English signboards, Buddha eyes, steam, petals). Don't pull in external texture URLs or generated image files for the existing street.
- Lighting/post stays as tuned: hemisphere + ambient + one shadow-casting warm sun (shadow box follows the scooter) + tea-stall point light; MSAA composer → UnrealBloom → OutputPass → warm/cool print grade. Emissive windows/shop panels provide the glow; avoid adding many real lights.
- Check changes from more than one camera distance; look at rendered frames rather than assuming numbers are right.

## Commits

Use [Conventional Commits](https://www.conventionalcommits.org/): `type(scope): summary`, for example `fix(camera): stop clipping through walls`. Common types are `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `build`, `ci` and `chore`; use a short lowercase scope such as `camera`, `scooter`, `stack`, `street`, `art`, `audio`, `docs`, `repo` or `ci`. Keep summaries imperative and under 72 characters, make one logical change per commit, and explain why in the body if it is not obvious. No emojis or vague subjects. Run `npm run build` before committing.

## Performance target

Hold **60 FPS** in a desktop browser at 1080p. Current builds measure roughly **1,900–2,000 draw calls / 215k–221k triangles** (`__momoPerf()`, depending on view/loading state); treat that as the budget to watch, not a licence to add draw calls freely. Prefer instancing/merging static geometry, shared cached materials, pooled objects and cheap shader tricks. Measure before/after. Note: an FPS reading from `__momoStats()` is unreliable in background/throttled tabs — use draw calls and triangles for budgets and check real FPS in a focused tab.

## Testing

- Always run `npm run build` (type-check + production bundle). Fix warnings you introduce; the Three.js chunk-size warning is pre-existing.
- Run `npm run dev`, open the page in a desktop browser, wait for "Steaming the momos…" to disappear and look at the result. Check the browser console for errors and failed asset requests.
- Manual smoke test: accelerate (`W`/`↑`), brake/reverse, steer both ways, handbrake (`Space`), cycle camera (`C`), reset (`R`); ride the ramps; hit a wall and confirm the camera does not end inside geometry; confirm HUD steamer count drops when the stack topples and `R` restores 5.
- Dev-only console hooks (stripped from production builds) are defined in `src/main.ts`: `__momo`, `await __momoReady`, `__momoView(pos, look, fov)` (returns a PNG data URL), `__momoStats()`, `__momoPerf()`, `__momoCam()`, `__momoPointBlocked(x,y,z,r)`. `__momo.reset()` also exists on the game instance; `__momoPointBlocked` defaults to radius `0.05`.
- For visual changes, capture before/after frames from the same `__momoView()` camera and actually inspect them. For camera changes, check `__momoCam()` fields (`insideWall`, `faded`, `fov`, `mode`). For collision changes, check `__momoPointBlocked()` along the path.
- There is no automated gameplay test suite; say what you verified and what you did not.

## Don't

- **Don't commit secrets**: no API keys, tokens, passwords, `.env` files, personal paths or private data. Never publish `private/` notes or story spoilers in code, comments, filenames, commits, README, metadata or build output.
- **Don't add paid APIs, remote runtime services, analytics or telemetry.** The game must build and run locally with its checked-in assets.
- **Don't rewrite working systems** (fixed-step loop, scooter physics, steamer stack, camera collision/fade, colliders, batching) unless fixing a real bug or the task requires it. Make the smallest safe change and preserve existing behaviour.
- **Don't change gameplay tuning** during art/docs/refactor work, and don't silently change controls or the meaning of existing keys.
- **Don't commit unlicensed assets or code.** Every new model, texture, font, sound or library needs a source and licence in `CREDITS.md`. Do not add Quaternius packs under the newer QAL licence; the included packs are CC0. Do not invent asset names or URLs.
- **Don't commit `node_modules/`, `dist/`, local agent settings, logs or machine-specific files.** Don't enable production source maps (`vite.config.ts` keeps `sourcemap: false`).
- **Don't skip verification** or claim a visual/gameplay result you did not check.
