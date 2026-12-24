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
`Space` handbrake · `R` reset ride.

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
__momo.reset()              // restart ride
```

## Known limits / notes
- Phase 1 is one street only; the wider city, districts, traffic and cutscenes are
  intentionally not started.
- FPS shown by `__momoStats()` depends on `requestAnimationFrame`; in throttled
  background tabs it reports ~1 and should be ignored.
- `addOutline` thickness is local-space; GLB actors and animals have no ink outline
  to avoid scale artifacts.
- No git repository was initialised or committed in this phase (per the earlier
  "do it locally first, git later" note). Everything is saved in the working tree
  ready for a first commit when you want it.

## Next phases (not started)
- Phase 2+: more streets / city districts, reuse of the Phase 1 kit (houses,
  landmarks, props, batching), traffic and pedestrian systems, cutscenes/missions.
