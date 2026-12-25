# Contributing to Momo Express

Thanks for helping improve Momo Express. The project is small on purpose: one street, a clear look and a fixed 60 Hz simulation. Focused, verified changes are much more useful than large rewrites.

## Before you start

- Read [`AGENTS.md`](AGENTS.md) for the code map, tuning locations, art rules and hard constraints.
- Check [`PROGRESS.md`](PROGRESS.md) to see what is already built and what was verified.
- For anything larger than a small fix, open an issue first so we can agree on scope.
- By contributing, you agree that your code and original art contributions are licensed under the project's [MIT License](LICENSE). Do not contribute material you do not have the right to redistribute.

## Development setup

Requires Node.js `^20.19.0` or `>=22.12.0` and npm.

```bash
npm install
npm run dev      # usually http://localhost:5173
npm run build    # must pass: tsc --noEmit && vite build
```

## Making a change

1. Fork the repo and create a short branch from `master` (for example `feat/camera-braking`).
2. Make the smallest change that solves the problem. Keep gameplay, tuning and existing systems untouched unless the change is about them.
3. Follow the existing art and code style: shared palette and toon materials, procedural textures, cached materials, batched static geometry, TypeScript strict mode.
4. New assets must be local and clearly licensed. Add the file, its source and its licence to [`CREDITS.md`](CREDITS.md), and keep any required licence file next to the asset. Paid APIs, remote runtime services and unlicensed assets are not accepted.
5. Run `npm run build` and test in a browser. For visual work, inspect before/after frames; for camera/collision work, check the dev hooks described in `AGENTS.md`; for physics/gameplay changes, describe what you drove or tested. There is no automated gameplay suite, so state clearly what you verified and what you could not.
6. Update `PROGRESS.md` when you complete a task (what changed, how it was verified, and any known limits).
7. Write commit messages in [Conventional Commits](https://www.conventionalcommits.org/) style: `type(scope): summary`, for example `fix(camera): stop clipping through walls` or `feat(mission): add pickup marker`. Common types are `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `build`, `ci` and `chore`; use a short lowercase scope such as `camera`, `scooter`, `stack`, `street`, `art`, `audio`, `docs`, `repo` or `ci`. Keep the summary imperative and under 72 characters. Make one logical change per commit, and explain why in the body if it is not obvious. No emojis or vague subjects like "various improvements". Run `npm run build` before committing.

## Pull requests

Include in the PR description:

- what changed and why;
- how it was tested (commands, browser, devices, FPS/draw-call numbers if relevant);
- screenshots or short clips for visual changes;
- any asset/licence updates made in `CREDITS.md`;
- anything you could not verify.

Please do not:

- commit secrets, API keys, `.env` files, personal paths, private notes or story spoilers;
- change gameplay or add dependencies without explaining why;
- commit `node_modules/`, `dist/`, logs, local agent configuration or production source maps;
- reformat unrelated files in the same PR.

## Reporting issues

Open a GitHub issue with what you expected, what happened, the browser/OS and steps to reproduce. For visual bugs, a screenshot or the dev camera position helps a lot.
