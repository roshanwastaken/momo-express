# Momo Express — Progress

## Phase 1 (complete): one street, warm toon-shaded Kathmandu at golden hour

Scope for this phase was **only the art pass on the single gameplay street**. No city
districts, traffic systems, cutscenes or new game modes yet.

### Art direction
- Warm golden-hour palette shared across every object (`src/palette.ts`), cel-shaded
  `MeshToonMaterial` with a 3-step ramp, soft ink outlines (`addOutline`, pooled per
  thickness), baked warm gradient sky (`src/atmosphere.ts`) and layered Himalayan
  ridges with baked haze on the far/mid rings.
- Low sun ahead-left (`CONFIG.world.sunOffset`), cool sky fill + ambient, ACES
  tone mapping, warm fog (`fogNear`/`fogFar`), soft PCF shadow map that follows the
  scooter.
- Post chain in `src/post.ts`: MSAA half-float composer → `RenderPass` →
  `UnrealBloomPass` (0.30 strength / 0.62 radius / 0.86 threshold) → `OutputPass` →
  light print/split-tone grade. Bloom picks up window panes, stall bulbs, sign gold,
  headlights and the sun.
- Textures are all procedural (`src/textures.ts`): brick, Newari carved plaster,
  roof tiles, paving, wood, striped awnings, Devanagari/English shop signboards and
  the Buddha-eyes stupa panel.

### What is on the street
- 5 houses left + 5 right (incl. a set-back tall courtyard house), each with a
  distinct shopfront, awning, hanging shop sign, carved Newari windows (some lit /
  dim), timber balconies, flower boxes, hip tile roofs and eave rafters.
- Backdrop row of taller houses behind the frontage, a distant roofscape and a
  skyline chaitya dome.
- Stupa courtyard on the right with brick walls, iron gate, pillars, white dome,
  harmika with Buddha eyes and painted spire; prayer-flag lines from the spire to
  the corner poles.
- Tiered pagoda temple closing the far end of the street, with prayer flags strung
  to street poles.
- Hero tea stall (`buildTeaStall`): striped awning with marigold garlands, glowing
  bulbs, brass kettle, miniature momo steamer stack, tea glasses, Devanagari signs
  ("चिया पसल" / "गरम चिया"), point light, steam sprites from kettle spout and
  steamer top.
- Street dressing: brick sidewalks and curbs, terracotta planters with shrubs and
  marigolds, chaityas, utility poles with tangled wires and transformers, street
  lamp fixtures with warm bulbs, marigold-rail timber jump ramps, road dashes,
  zebra crossing, manhole covers, entry gate at the spawn side.
- Life: vendors, tea customer, momo regular, stupa pilgrim, temple visitor, a cow,
  a dog; looping birds overhead and drifting petals; animated prayer flags and
  steam. GLB actors use Quaternius idle clips; stair/arm pose fixes and scale
  normalization are in `src/assets.ts` / `src/street.ts`.

### Assets actually used (all present under `public/assets/`)
See `public/assets/MANIFEST.md` for the full 273-file inventory. Licences: Kenney
kits CC0 (per-kit `License.txt`), Quaternius packs CC0
(`public/assets/quaternius/LICENSES.md`).

| Asset | Use |
| --- | --- |
| `public/assets/kenney/car-kit/van.glb` (+ sibling `Textures/colormap.png`) | Parked delivery van |
| `public/assets/quaternius/characters/women/Worker.glb` | Chiya stall vendor |
| `public/assets/quaternius/characters/men/Farmer.glb` | Tea customer |
| `public/assets/quaternius/characters/women/Casual.glb` | Momo regular / stupa pilgrim |
| `public/assets/quaternius/characters/men/Casual2.glb` | Temple visitor |
| `public/assets/quaternius/characters/men/Adventurer.glb` | Additional street walker |
| `public/assets/quaternius/animals/ShibaInu.glb` | Street dog |
| `public/assets/quaternius/animals/Cow.glb` | Street cow |

Everything else (temples, stupa, houses, windows, doors, balconies, awnings,
signs, wires, flags, stall, planters, ramps, sky, mountains) is built from code
with low-poly primitives and procedural textures.

### Source layout
| File | Role |
| --- | --- |
| `src/config.ts` | All tuning: physics, scooter, steamer stack, camera, world lighting/colors/fog/shadow/ramps |
| `src/palette.ts` | Shared colour palette, cached toon materials, outline material, toon gradient |
| `src/textures.ts` | Procedural canvas textures (brick, plaster, roof, paving, wood, stripes, signs, Buddha eyes) |
| `src/build.ts` | Primitive mesh helpers, merged-box helper, `batchStatic` static-geometry batcher |
| `src/architecture.ts` | `addNewariWindow`, doors, balconies, flower boxes, hip roofs, shopfronts, `buildHouse` |
| `src/landmarks.ts` | `buildStupa`, `buildPagoda` |
| `src/props.ts` | Tea stall, sidewalks, power lines, flag poles, chaitya, planters, gate |
| `src/atmosphere.ts` | Gradient sky dome, mountain ridge rings, golden-hour lights helpers |
| `src/life.ts` | Animated flags, steam, birds, petals, actor mixers, walking actors |
| `src/assets.ts` | GLB loading/instantiation, arm posing, height fitting, animation clips |
| `src/street.ts` | `Street` class composing houses, landmarks, props, backdrop, actors, `ready` promise |
| `src/world.ts` | `GameWorld`: sky, mountains, lights, fog, ground/road, ramps, colliders, `Street` |
| `src/post.ts` | `PostPipeline` bloom + color grade composer |
| `src/main.ts` | Boot, resize, render loop, loading removal, dev hooks |
| `src/game.ts` | Fixed-step gameplay loop, HUD, `ready`, `reset`, render |
| `src/scooter.ts`, `stack.ts`, `camera.ts`, `input.ts`, `physics.ts` | Existing ride/steamer/camera/input/physics logic |
| `index.html` | Warm brass-steamer HUD, title plate, keycap controls hint, loading scrim |

### Performance work
- `batchStatic()` (`src/build.ts`) collapses each finished static assembly into one
  mesh per material/shadow state plus one merged ink-outline mesh per outline
  material. Applied to every house, backdrop house, distant skyline block, stupa,
  pagoda and the tea stall.
- Windows merge their frame/lintel/brackets and lattice bars into single meshes.
- Materials and outline materials are cached; most textures share a handful of
  repeats.
- Measured in-page (`window.__momoPerf()`): **~1,955 draw calls**, ~217k triangles,
  ~1,250 geometries at spawn — down from ~4,700 draw calls before batching.
- Target is 60 FPS on desktop. (Frame-rate readings in the build sandbox are
  unreliable because background tabs throttle `requestAnimationFrame`; draw-call
  and triangle counts above are the meaningful budget numbers.)

### Verified
- `npm run build` passes cleanly (tsc `--noEmit` + Vite production build). Only the
  expected large-chunk warning from Three.js.
- Screenshots reviewed for: chase view, entry gate, hero tea stall close-up, momo
  customer, stupa courtyard, pagoda temple, ramp approach, walkers. No missing
  textures, broken outlines or floating props observed.
- Gameplay smoke test via dev hook: holding throttle accelerates from 0 to ~8 m/s
  and keeps all 5 steamers stable; brake + steer sheds steamers (HUD updates to
  "2 / 5 steamers", then "1 / 5"); `reset` restores "5 / 5 steamers" at the spawn
  point.

## How to run / test
```bash
cd momo-express
npm install
npm run dev          # http://127.0.0.1:5173
npm run build        # typecheck + production bundle in dist/
npm run preview      # serve the production build
```
Open the page in a desktop browser. Wait for the "Steaming the momos…" scrim to
disappear (GLBs are still loading before that).

Controls: `W/↑` throttle · `S/↓` brake/reverse · `A/D` or `←/→` steer ·
`Space` handbrake · `C` cycle camera (chase / close / top) · `R` reset ride.

Things to look at while testing:
1. Chase camera at spawn: warm mountains over the pagoda, long shadows, brick and
   ochre houses, wires and flags, van and tea stall.
2. Ride forward and brake/steer hard to shed steamers; counter should tick down,
   `R` resets to 5.
3. Hit the marigold-rail ramp near mid-street (accelerate from spawn).
4. Look right toward the stupa courtyard around mid-street; look left at the tea
   stall and customer.
5. Check the pagoda close-up at the far end.

### Tuning
- Lighting, fog, shadow extents, golden-hour colours, ramps, scooter and steamer
  physics: `src/config.ts`.
- Palette and ink outline defaults: `src/palette.ts`.
- Bloom and print grade: `src/post.ts`.
- Mountain heights/haze colours and sky gradient: `src/atmosphere.ts`.
- Street composition, house specs, actor placements: `src/street.ts`.

### Dev hooks (browser console)
```js
__momo                      // Game instance
await __momoReady           // resolves when actors/props have loaded
__momoView(pos, look, fov)  // moves a temporary camera, renders, returns PNG data URL
__momoPerf()                // { calls, triangles, geometries, textures }
__momoCam()                 // camera mode, fov, roll, pos, insideWall, faded targets
__momoPointBlocked(x,y,z,r) // true if a point overlaps a fixed collider
__momo.reset()              // restart ride
```

## Phase 2 — improvement pass (in progress)

### Task 1 (complete): camera collision, fading, views, building colliders
- **Camera collision (`src/camera.ts`, `src/world.ts`)**: each render, a Rapier
  ball sweep (`castShape`, radius `0.34`) runs from an eye-height anchor on the
  scooter to the lagged camera position against fixed colliders only
  (`EXCLUDE_DYNAMIC | EXCLUDE_KINEMATIC`, so the scooter and cargo are ignored).
  The camera position is hard-clamped inside the sweep hit, then eases back out
  naturally through the position smoothing when the wall clears. Config in
  `CONFIG.camera` (`collisionRadius`, `collisionMargin`, smoothing).
- **Fade view-blocking buildings (`src/world.ts`)**: 23 named assemblies (10
  frontage houses, 8 backdrop houses, stupa, pagoda, gate, tea stall, parked van)
  are registered as fade targets after setup and again when async actors load.
  Segment-vs-AABB tests against the camera line of sight fade crossed targets to
  `0.14` opacity (cloned materials made transparent with `depthWrite: false`, ink
  outlines hidden), then restore them on clear. `C` cycles `chase` → `close` →
  `top` modes (also added to the keycap hint).
- **Speed FOV + lean**: FOV widens from 60° to ~70° at top speed and returns to
  base when stopped; lateral acceleration rolls the camera up to ~0.085 rad into
  turns (scaled down in top view).
- **Building colliders (`src/street.ts`)**: fixed the backdrop row placement bug
  (`side * xAbs` mirrored the left row onto the right side), added fixed cuboids
  for all 8 backdrop houses, all 13 distant roofscape blocks and the far stupa.
  Every building now has a static collider; frontage collider coverage along the
  full street sampled at 0.5 m intervals with zero gaps. Driving full throttle
  into the right-row wall stops at the collider face (x = 6.65).
- **Verified**: `npm run build` clean; headless checks show collision clamped
  camera from 7.74 m desired to 1.09 m with `insideWall: false`, eased out
  1.09 → 3.39 → 5.89 → 7.50 → 7.74 m, house faded to 0.14 and restored to
  opaque with outlines visible after reset; `__momoCam()` modes
  chase/close/top confirmed; FOV 60 → 69.95° at 13 m/s → 60° stopped; roll
  0.073 rad during a left turn. Screenshots reviewed for chase, close, top,
  occlusion fade and fade-before states. Perf: ~1,961 draw calls, ~221k tris.

### Task 2 (complete): light flicker root cause and fix
- **Root cause (z-fighting, not lighting/shadow/bloom)**: `addShopFront()` in
  `src/architecture.ts` placed the emissive shop back-panel (`w × h × 0.08` box at
  local `z = -0.04`) with its front face at exactly `z = 0`, the same plane as the
  house facade wall. Both surfaces were opaque and front-facing, so
  depth-testing produced diagonal brick/plaster hatching that swam over lit shop
  windows as the camera moved. A scene-wide triangle coplanar-overlap audit found
  exactly these 8 shop panels (material `PANE_LIT`, colour `ffc45c`) as the only
  visible cross-material coplanar overlap on the street.
- **Fix**: moved the glow panel forward so its front face sits at local
  `z = +0.012` (12 mm proud of the wall, still behind shelves/counter/goods);
  also raised zebra-crossing paint from `y = 0.023` to `0.026` so it no longer
  sits 1 mm above the centre-line dash it overlaps near the ramp.
- **Lights**: no extra real lights added. Scene has 4 light objects total:
  hemisphere fill, ambient, one shadow-casting directional sun, and one warm
  `PointLight` at the tea stall. All windows/shop panels use emissive toon
  materials (`PANE_LIT`, `PANE_LIT_DIM`, `PANE_DARK`); bulbs/flames use HDR
  unlit glow materials. Emissive intensity is static (no per-frame flicker).
- **Verified**: `npm run build` clean. Before/after screenshots from the same
  oblique and down-street cameras show the hatching completely gone. Drove
  full-throttle past the left-row shop (momo/handicrafts/books) and right-row
  pharmacy/tailors/shoes/snacks twice each in the real fixed-step loop (~13 m/s,
  5/5 steamers, camera outside walls); review frames are clean. Re-ran the
  coplanar audit: zero visible emissive plane conflicts remain (only hidden box
  undersides/back faces).

## Open-source preparation (docs/tooling only — no gameplay changes)
- **Licence and credits**: added MIT `LICENSE` (copyright `roshanwastaken`);
  added `CREDITS.md` covering every asset pack, font, sound, runtime/build
  library and reference skill with source and licence, plus
  `THIRD_PARTY_LICENSES.md`; added the upstream MIT `LICENSE` for the
  cinematic-scenes skill and corrected `public/assets/quaternius/LICENSES.md`
  to list only the CC0 packs actually included.
- **Contributor docs**: added `AGENTS.md` (commands, folder map, tuning
  locations, how to add buildings/characters/sound/missions, art rules, 60 FPS
  target, test hooks and don't rules), `CONTRIBUTING.md`, and a full `README.md`
  with screenshot, controls, setup and four example agent prompts. README uses
  only the public tagline and spoiler-free descriptions.
- **Repo hygiene**: expanded `.gitignore` for env files, local agent folders,
  logs, caches and private notes; added `.github/workflows/build.yml` running
  `npm ci` + `npm run build` on pushes and pull requests; added
  `docs/screenshot.jpg`; added `license` and Vite's Node `engines` range to
  `package.json`/lockfile.
- **Safety scan**: no API keys, tokens, `.env*` files or private story files
  were found in the working tree or git history. A local absolute path in
  `PROGRESS.md` was removed, and local git history was rewritten so it no
  longer appears in older commits. `private/` is ignored and untracked.
- **Verified from a fresh clone** (no `node_modules`, `dist` or `private/`):
  `npm install` (25 packages, 0 vulnerabilities), `npm run dev` (page reached
  ready state, no console errors, HUD showed 5/5 steamers; `__momoPerf()`
  reported 1,910 draw calls / 214,729 triangles, camera mode `chase`,
  `insideWall: false`), `npm run build` (clean; no `.map` files, no dev hooks
  in production bundle), and `npm ci` + `npm run build`. `npm run build` still
  shows the pre-existing >500 kB chunk-size warning for the Three.js bundle.
- **Not verified**: the GitHub Actions workflow has not yet executed on
  GitHub, and `npm run preview` was not separately exercised.

## Known limits / notes
- Phase 1 is one street only; the wider city, districts, traffic and cutscenes are
  intentionally not started (Phase 2 expands the map in Task 3).
- FPS shown by `__momoStats()` depends on `requestAnimationFrame`; in throttled
  background tabs it reports ~1 and should be ignored.
- `addOutline` thickness is local-space; GLB actors and animals have no ink outline
  to avoid scale artifacts.
- A local git repository was initialized after Phase 1 and the art pass was
  committed as the baseline. Phase 2 work is committed after each task.

## Next phases (not started)
- Phase 2+: more streets / city districts, reuse of the Phase 1 kit (houses,
  landmarks, props, batching), traffic and pedestrian systems, cutscenes/missions.
