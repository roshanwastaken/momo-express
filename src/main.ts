import * as THREE from 'three';
import { CONFIG } from './config';
import { initPhysics } from './physics';
import { Game } from './game';
import { PostPipeline } from './post';

async function boot(): Promise<void> {
  await initPhysics();

  const canvas = document.getElementById('game') as HTMLCanvasElement;
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;

  const camera = new THREE.PerspectiveCamera(
    CONFIG.camera.fov,
    window.innerWidth / window.innerHeight,
    0.1,
    400,
  );
  const game = new Game(camera);
  const post = new PostPipeline(renderer, game.scene, camera);

  if (import.meta.env.DEV) {
    // Local debugging handles for automated checks; stripped from production builds.
    const dev = window as unknown as {
      __momo?: Game;
      __momoReady?: Promise<void>;
      __momoView?: (pos: [number, number, number], look: [number, number, number], fov?: number) => string;
      __momoStats?: () => { calls: number; triangles: number; fps: number };
      __momoPerf?: () => { calls: number; triangles: number; geometries: number; textures: number };
    };
    dev.__momo = game;
    dev.__momoReady = game.ready;
    dev.__momoView = (pos, look, fov) => {
      // Let a couple of frames settle so animated life and shadows are live.
      const oldFov = camera.fov;
      if (fov !== undefined) {
        camera.fov = fov;
        camera.updateProjectionMatrix();
      }
      camera.position.set(...pos);
      camera.lookAt(...look);
      camera.updateMatrixWorld(true);
      game.stageTick(1 / 60);
      post.render(1 / 60);
      camera.fov = oldFov;
      camera.updateProjectionMatrix();
      return canvas.toDataURL('image/png');
    };
    let frames = 0;
    let fpsT = performance.now();
    let fps = 0;
    dev.__momoStats = () => ({
      calls: renderer.info.render.calls,
      triangles: renderer.info.render.triangles,
      fps,
    });
    dev.__momoPerf = () => {
      renderer.info.autoReset = false;
      renderer.info.reset();
      post.render(0);
      const r = {
        calls: renderer.info.render.calls,
        triangles: renderer.info.render.triangles,
        geometries: renderer.info.memory.geometries,
        textures: renderer.info.memory.textures,
      };
      renderer.info.autoReset = true;
      return r;
    };
    setInterval(() => {
      const now = performance.now();
      if (now > fpsT) fps = Math.round((frames * 1000) / (now - fpsT));
      frames = 0;
      fpsT = now;
    }, 500);
    // Count rendered frames for the stats probe.
    const origRender = post.render.bind(post);
    post.render = (dt: number) => {
      frames++;
      origRender(dt);
    };
  }

  window.addEventListener('resize', () => {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight);
    post.setSize(window.innerWidth, window.innerHeight);
  });

  // Hide the loading hint once the street's GLB actors are in.
  const hint = document.getElementById('hint');
  const loading = document.getElementById('loading');
  game.ready
    .then(() => {
      if (loading) loading.remove();
      document.body.classList.add('ready');
    })
    .catch((err: unknown) => {
      console.warn('Some street actors failed to load', err);
      if (loading) loading.remove();
      document.body.classList.add('ready');
    });
  void hint;

  const fixedDt = CONFIG.physics.fixedDt;
  let last = performance.now();
  let acc = 0;

  const frame = (now: number): void => {
    requestAnimationFrame(frame);
    const frameDt = Math.min((now - last) / 1000, 0.1);
    last = now;
    acc += frameDt;

    let steps = 0;
    while (acc >= fixedDt && steps < 6) {
      acc -= fixedDt;
      steps++;
      game.fixedUpdate(fixedDt);
    }
    if (acc > fixedDt) acc = fixedDt;

    game.render(frameDt);
    post.render(frameDt);
  };

  requestAnimationFrame((now) => {
    last = now;
    frame(now);
  });
}

boot().catch((err: unknown) => {
  console.error(err);
  const hint = document.getElementById('hint');
  if (hint) hint.textContent = 'Failed to start: ' + (err instanceof Error ? err.message : String(err));
});
