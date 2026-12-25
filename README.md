# Momo Express

Deliver momos across Kathmandu before they get cold. Save the family shop.

![Momo Express gameplay screenshot](docs/screenshot.jpg)

Momo Express is a browser game built with Three.js and Rapier. It is a warm, toon-shaded ride through a Kathmandu street at golden hour: steer a scooter, take the ramps, and try not to topple your tower of five momo steamers.

The current build is a single handcrafted street and a physics playground. Delivery missions, extra districts, character animation work and audio are not implemented yet.

## Controls

| Key | Action |
| --- | --- |
| `W` / `↑` | Throttle |
| `S` / `↓` | Brake / reverse |
| `A` `D` / `←` `→` | Steer |
| `Space` | Handbrake |
| `C` | Cycle camera: chase → close → top |
| `R` | Reset the ride and reload all 5 steamers |

Click the game page first if the keyboard does not respond. Wait for the loading message to disappear before riding; character and prop models are still loading until then.

## Run locally

Requires Node.js `^20.19.0` or `>=22.12.0` (needed by Vite 8) and npm.

```bash
npm install
npm run dev        # local dev server, usually http://localhost:5173
npm run build      # type-check and build the production site into dist/
npm run preview    # serve the production build locally
```

The game runs entirely in the browser with no backend, API keys or paid services. `npm install` needs network access to fetch packages; once installed, the game itself loads only local files.

## Edit with your agent

1. Clone the repo and enter the folder:

   ```bash
   git clone https://github.com/roshanwastaken/momo-express.git
   cd momo-express
   npm install
   ```

2. Open the folder in [OpenCode](https://opencode.ai) (run `opencode` in the folder) or another coding agent. The repo's [`AGENTS.md`](AGENTS.md) explains the code layout, tuning values, art rules, testing hooks and constraints. [`CONTRIBUTING.md`](CONTRIBUTING.md) covers the contribution workflow.

3. Paste one of these prompts to get started:

   **Add a building**

   > Read AGENTS.md, CONTRIBUTING.md and the code first. Add one more shop house to the left row in src/street.ts using a new HouseSpec, without changing the existing houses or gameplay. Use the shared palette, toon materials and procedural textures, make sure it gets a collider and batches into few draw calls, and verify it fades when it blocks the camera. Run npm run build, check it in the browser with a screenshot, and update PROGRESS.md.

   **Add a pedestrian**

   > Read AGENTS.md first. Add one pedestrian who idles or walks a short loop on the pavement using a local Quaternius GLB from public/assets. Style it through instantiate(), keep the animation/update lightweight, add its source and licence to CREDITS.md if it is a new file, and verify it in the browser at 60 FPS. Do not change scooter physics or the camera.

   **Add sound**

   > Read AGENTS.md and CREDITS.md first. Add lightweight sound effects for the scooter and the tea stall. There is no audio system yet, so create a small self-contained one, unlock audio on the first key press, and use only self-made or CC0/MIT-compatible local files. Record every sound's source and licence in CREDITS.md, then verify npm run build and a browser run.

   **Add a delivery loop**

   > Read AGENTS.md, PROGRESS.md and the code first. Add a minimal, spoiler-free delivery loop: one pickup marker, one drop-off marker, an on-screen prompt and a reset after completion. Keep the existing scooter physics, steamer stack and camera systems intact unless a real bug blocks the feature. Test the loop in the browser and update PROGRESS.md.

## Art direction

- Warm golden-hour Kathmandu palette, cel-shaded `MeshToonMaterial`, soft ink outlines and handcrafted procedural textures.
- A stepped toon ramp, warm low sun with cool sky fill, muted Himalayan ridges, and a light bloom/print grade finish.
- Keep the 60 FPS target in mind: batch static geometry, share cached materials and check `__momoPerf()` before and after a change.

## Project docs

- [`AGENTS.md`](AGENTS.md) — practical guide for AI coding agents and contributors.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — how to propose changes and what to verify.
- [`CREDITS.md`](CREDITS.md) — every asset, font, sound, library and reference skill with source and licence.
- [`PROGRESS.md`](PROGRESS.md) — what is built, what was verified and what comes next.
- [`LICENSE`](LICENSE) — MIT licence for the project code.

## Licence

Project code and original procedural art are released under the [MIT License](LICENSE). Third-party assets and libraries keep their own licences; see [`CREDITS.md`](CREDITS.md).
