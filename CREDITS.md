# Credits and licences

Momo Express code, documentation and original procedural art are licensed under the [MIT License](LICENSE), copyright © 2026 roshanwastaken.

This file lists every third-party asset, font, sound, library and reference skill included in the repository, with its source and licence. Full copies of the main third-party licence texts are in [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).

**Redistribution flags:** none of the items below are known to prohibit redistribution or modification. Everything is CC0-1.0, MIT, ISC, BSD-3-Clause, Apache-2.0, OFL-1.1 or MPL-2.0. Two notes for future contributors:

- Quaternius now publishes some newer packs under the non-redistributable QAL. The three packs included here are listed as **CC0** on their pack pages (checked 2026-12-25); do not add QAL packs to this repo.
- `lightningcss` (MPL-2.0) is build tooling only; its source is not bundled into the game. If you modify MPL-licensed files, follow the MPL's source-disclosure terms.

## 3D models and textures

Everything under `public/assets/` is a local file; the game loads no remote assets at runtime. The complete file inventory is in [`public/assets/MANIFEST.md`](public/assets/MANIFEST.md).

### Kenney (CC0-1.0)

All kits are by **Kenney** ([kenney.nl](https://kenney.nl)) and are released under **Creative Commons Zero 1.0 Universal (CC0-1.0)**. Each kit folder contains its own `License.txt` and `Textures/colormap.png`; attribution is not required but is gladly given here. The kits are included whole, including models not currently placed in the street.

| Folder | Kit (version listed in `License.txt`) | Contents | Source page |
| --- | --- | --- | --- |
| `public/assets/kenney/car-kit/` | Car Kit 3.1 | 50 `.glb` models, `Textures/colormap.png`, `License.txt` | https://kenney.nl/assets/car-kit |
| `public/assets/kenney/city-kit-commercial/` | City Kit Commercial 2.1 | 41 `.glb` models, `Textures/colormap.png`, `License.txt` | https://kenney.nl/assets/city-kit-commercial |
| `public/assets/kenney/city-kit-industrial/` | City Kit Industrial 2.0 | 37 `.glb` models, `Textures/colormap.png`, `License.txt` | https://kenney.nl/assets/city-kit-industrial |
| `public/assets/kenney/city-kit-roads/` | City Kit Roads 2.2 | 95 `.glb` models, `Textures/colormap.png`, `License.txt` | https://kenney.nl/assets/city-kit-roads |
| `public/assets/kenney/city-kit-suburban/` | City Kit Suburban 2.0 | 40 `.glb` models, `Textures/colormap.png`, `License.txt` | https://kenney.nl/assets/city-kit-suburban |

Currently loaded by the game: `public/assets/kenney/car-kit/van.glb` (parked van in `src/street.ts`). The remaining Kenney models are available for future street/set dressing.

### Quaternius (CC0-1.0)

All models are by **Quaternius** ([quaternius.com](https://quaternius.com)) and are released under **CC0 1.0 Universal (CC0-1.0)**. Pack-level details are recorded in [`public/assets/quaternius/LICENSES.md`](public/assets/quaternius/LICENSES.md).

| Folder | Files | Source pack |
| --- | --- | --- |
| `public/assets/quaternius/animals/` | `ShibaInu.glb`, `Cow.glb`, `Bull.glb` | Ultimate Animated Animal Pack — https://quaternius.com/packs/ultimateanimatedanimals.html |
| `public/assets/quaternius/characters/men/` | `Adventurer.glb`, `Casual2.glb`, `Farmer.glb`, `Worker.glb` | Ultimate Modular Men Pack — https://quaternius.com/packs/ultimatemodularcharacters.html |
| `public/assets/quaternius/characters/women/` | `Adventurer.glb`, `Casual.glb`, `Worker.glb` | Ultimate Modular Women Pack — https://quaternius.com/packs/ultimatemodularwomen.html |

Currently loaded by the game (`src/street.ts`): `van.glb` above, `animals/ShibaInu.glb`, `animals/Cow.glb`, `characters/women/Worker.glb`, `characters/men/Farmer.glb`, `characters/women/Casual.glb`, `characters/men/Casual2.glb`, `characters/men/Adventurer.glb`. `Bull.glb`, `characters/men/Worker.glb` and `characters/women/Adventurer.glb` are included but not currently placed.

### Original procedural art and textures

- All code-built architecture, landmarks, props, scooter, steamers, sky, mountains and visual effects are original to this project and covered by its MIT License.
- `src/textures.ts` generates brick, plaster, roof tile, asphalt, paving, wood, striped awning, signboard, Buddha-eyes, steam and petal textures at runtime with Canvas 2D. No external image files are used for them.
- `docs/screenshot.jpg` is a screenshot of this project, captured from the current build.

## Fonts

Two open-licensed font families are self-hosted via `@fontsource` npm packages, so the game loads them offline from its own bundle with no Google Fonts or font CDN requests:

| Font | Weights bundled | Licence | Source |
| --- | --- | --- | --- |
| [Baloo 2](https://www.npmjs.com/package/@fontsource/baloo-2) (`@fontsource/baloo-2` 6.0.0) | 700, 800 (Latin + Devanagari) | SIL Open Font License 1.1 | https://github.com/EkType/Baloo2 — Copyright 2019 The Baloo 2 Project Authors |
| [Mukta](https://www.npmjs.com/package/@fontsource/mukta) (`@fontsource/mukta` 6.0.0) | 400, 500, 600, 700 (Latin + Devanagari) | SIL Open Font License 1.1 | https://github.com/EkType/Mukta — Copyright 2014 Girish Dalvi, Ek Type |

The OFL 1.1 text for both families is in `THIRD_PARTY_LICENSES.md`; the original licence files also ship inside each npm package. Signboards in `src/textures.ts` still request local system fonts by family name (`"Noto Sans"`, `"Noto Sans Devanagari"`, `Georgia`/`"Times New Roman"`, and system fallbacks).

## Sound

- **Synthesised gameplay audio (original):** `src/audio.ts` generates all scooter, delivery, hit, kick, throw, horn and result sounds locally with the Web Audio API (oscillators and filtered noise bursts). There are no sample files, paid services or remote audio hosts; the code is covered by this project's MIT licence.
- **Optional spoken race taunt:** the Vs AI mode checks for a local file at `public/audio/vsai-taunt.mp3` and stays silent when it is absent. When a final clip is supplied, record its performer/source and licence here before committing it. The caption line lives in `public/memes.json` and is original to this project.

## Libraries and tooling

### Runtime dependencies bundled in the game

| Library | Version | Licence | Source |
| --- | --- | --- | --- |
| [three](https://www.npmjs.com/package/three) | 0.188.0 | MIT | https://github.com/mrdoob/three.js — https://threejs.org |
| [@dimforge/rapier3d-compat](https://www.npmjs.com/package/@dimforge/rapier3d-compat) | 0.21.0 | Apache-2.0 | https://github.com/dimforge/rapier — https://rapier.rs |
| [@fontsource/baloo-2](https://www.npmjs.com/package/@fontsource/baloo-2) | 6.0.0 | OFL-1.1 | https://github.com/EkType/Baloo2 (fonts) — https://fontsource.org/fonts/baloo-2 |
| [@fontsource/mukta](https://www.npmjs.com/package/@fontsource/mukta) | 6.0.0 | OFL-1.1 | https://github.com/EkType/Mukta (fonts) — https://fontsource.org/fonts/mukta |

Three.js is also used for GLTF loading, `SkeletonUtils`, `EffectComposer`, `RenderPass`, `UnrealBloomPass`, `OutputPass`, `ShaderPass` and `BufferGeometryUtils` under the same MIT licence.

### Direct development dependencies

| Library | Version | Licence | Source |
| --- | --- | --- | --- |
| [vite](https://www.npmjs.com/package/vite) | 8.4.5 | MIT | https://github.com/vitejs/vite — https://vite.dev |
| [typescript](https://www.npmjs.com/package/typescript) | 7.1.2 | Apache-2.0 | https://github.com/microsoft/TypeScript — https://www.typescriptlang.org |
| [@types/three](https://www.npmjs.com/package/@types/three) | 0.188.0 | MIT | https://github.com/DefinitelyTyped/DefinitelyTyped/tree/master/types/three |

### Transitive packages pinned in `package-lock.json`

These are installed by npm from the public npm registry; exact tarball URLs and integrity hashes are pinned in `package-lock.json`. None are imported directly by the game source. Source pages follow the pattern `https://www.npmjs.com/package/<name>`.

| Licence | Packages (version) |
| --- | --- |
| MIT | `@oxc-project/types` 0.163.0; `@rolldown/binding-*` 1.5.1 (16 platform packages); `@rolldown/pluginutils` 1.1.2; `@tweenjs/tween.js` 23.1.3; `@types/stats.js` 0.17.4; `@types/three` 0.188.0; `@types/webxr` 0.5.24; `fdir` 6.5.0; `fflate` 0.8.4; `fsevents` 2.3.3; `meshoptimizer` 1.1.1; `nanoid` 3.3.20; `napi-windows-process-start-time` 0.1.0; `picomatch` 4.0.7; `postcss` 8.5.35; `rolldown` 1.5.1; `three` 0.188.0; `tinyglobby` 0.2.17; `vite` 8.4.5 |
| Apache-2.0 | `@dimforge/rapier3d-compat` 0.21.0; `@typescript/typescript-*` 7.1.2 (21 platform packages); `detect-libc` 2.1.2; `typescript` 7.1.2 |
| MPL-2.0 | `lightningcss` 1.33.0; `lightningcss-*` 1.33.0 (11 platform packages) |
| ISC | `picocolors` 1.1.1 |
| BSD-3-Clause | `source-map-js` 1.3.0 |

`@rolldown/binding-*`, `@typescript/typescript-*` and `lightningcss-*` are optional platform-specific binaries selected by npm for the build machine.

## Reference skills for AI coding agents

The `skills/` folder contains third-party instruction documents used as reference material while developing; they are **not imported or executed by the game**. Their upstream licence files are included alongside them.

| Folder | Source | Snapshot | Licence |
| --- | --- | --- | --- |
| `skills/threejs-cinematic-scenes/` | https://github.com/michaelheina/threejs-cinematic-skill-for-agents | commit `97cabb3a2703d4793ac7ae94aba950fd8318267a` | MIT — Copyright (c) 2026 Michael Heina; see `skills/threejs-cinematic-scenes/LICENSE` |
| `skills/threejs-procedural-buildings-and-cities/` | https://github.com/linegel/threejs-complete-set-of-skill | commit `e3c9563a070b214aa73b84d1ea6026c9ec4db6cb` | ISC — Copyright (c) 2026 Three.js WebGPU Skill Pack contributors; see `skills/threejs-procedural-buildings-and-cities/LICENSE` |

The reference docs mention other projects (for example gokayfem/glsl-studies, ez-tree) by name and licence; no code or assets from those projects are included in this repository.
