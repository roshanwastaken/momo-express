# Credits & Licences

All third-party assets used by Momo Express are CC0, MIT or SIL OFL. The 3D
assets were copied from the earlier Momo Express web prototype (already bundled
with this project); the Kalam fonts were downloaded from Fontsource / Google
Fonts. No paid or unclear-licence assets are used.

## Fonts (SIL Open Font License 1.1)

| Asset | Author | Licence | Source |
| --- | --- | --- | --- |
| Baloo 2 (Bold/ExtraBold) | Ek Type | SIL OFL 1.1 (`assets/fonts/OFL-Baloo2.txt`) | https://fonts.google.com/specimen/Baloo+2 |
| Mukta (Regular/Medium/SemiBold/Bold) | Ek Type | SIL OFL 1.1 (`assets/fonts/OFL-Mukta.txt`) | https://fonts.google.com/specimen/Mukta |
| Kalam (Regular/Bold, Latin subset) | Indian Type Foundry | SIL OFL 1.1 (`assets/fonts/OFL-Kalam.txt`) | https://fonts.google.com/specimen/Kalam |

## Kenney assets (CC0 1.0 Universal)

Downloaded from https://kenney.nl/assets (no login needed). Licence files are kept next
to the models.

| Pack | Files used in project | Link |
| --- | --- | --- |
| Car Kit | `van.glb`, `taxi.glb`, `delivery.glb`, `suv.glb` (parked street vehicles) | https://kenney.nl/assets/car-kit |
| City Kit (Suburban) | `tree-large.glb`, `tree-small.glb`, `planter.glb` (plaza dressing) | https://kenney.nl/assets/city-kit-suburban |
| City Kit (Roads) | `construction-cone.glb`, `dumpster.glb` (ramp + street clutter) | https://kenney.nl/assets/city-kit-roads |
| City Kit (Commercial) | `detail-parasol-a.glb`, `detail-parasol-b.glb` (chowk parasol) | https://kenney.nl/assets/city-kit-commercial |

## Audio (CC0 1.0 Universal)

Two external sounds are used alongside the runtime-synthesized SFX in
`scripts/sfx.gd`. Both were downloaded from Freesound as preview MP3s and edited
(trimmed, looped or faded, filtered, converted to mono Ogg Vorbis / 44.1 kHz WAV).

| File | Original | Author | Licence | Source |
| --- | --- | --- | --- | --- |
| `assets/audio/skid_loop.ogg` | Tires Squeaking.aif | RutgerMuller | CC0 1.0 | https://freesound.org/people/RutgerMuller/sounds/104026/ |
| `assets/audio/drift_boost.wav` | Boost.wav | CogFireStudios | CC0 1.0 | https://freesound.org/people/CogFireStudios/sounds/420998/ |

## Quaternius assets (CC0 1.0 Universal)

From https://quaternius.com/ (licence notes in `assets/third_party/quaternius/LICENSES.md`).
Bundled for AI riders and street life.

| Pack | Files | Link |
| --- | --- | --- |
| Ultimate Modular Men | `characters/men/*.glb` | https://quaternius.com/packs/ultimatemodularmen.html |
| Ultimate Modular Women | `characters/women/*.glb` | https://quaternius.com/packs/ultimatemodularwomen.html |
| Ultimate Animated Animals (subset) | `animals/Cow.glb`, `Bull.glb`, `ShibaInu.glb` | https://quaternius.com/packs/ultimateanimatedanimals.html |

## Original / procedural content

- Every building, temple, stupa, Momo Mahal, bazaar stall, chautara, gate, ramp, lamp,
  prayer-flag string, tree, prop, scooter, rider, steamer, projectile, 3D UI marker and
  all sound effects other than the two audio files listed above are generated at
  runtime by GDScript in `scripts/`.
- Momo-counter UI art (`assets/ui/*.png`: paper slips, tape, painted tin signboard,
  plaster wall, wooden counter, steamer stack, momo plate, clock face, steamer icons,
  momo icon, brush arrow, rubber stamps) is original hand-drawn-style art generated for
  this project by `tools/gen_ui_art.py` (Pillow). No external textures were used.
- Game design, map layout ("Momo Chowk") and string data are original to this project.
- `tests/` and `tools/` scripts are original project tooling.
