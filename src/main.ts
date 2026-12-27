import '@fontsource/baloo-2/latin-700.css';
import '@fontsource/baloo-2/latin-800.css';
import '@fontsource/baloo-2/devanagari-700.css';
import '@fontsource/baloo-2/devanagari-800.css';
import '@fontsource/mukta/latin-400.css';
import '@fontsource/mukta/latin-500.css';
import '@fontsource/mukta/latin-600.css';
import '@fontsource/mukta/latin-700.css';
import '@fontsource/mukta/devanagari-400.css';
import '@fontsource/mukta/devanagari-500.css';
import '@fontsource/mukta/devanagari-600.css';
import '@fontsource/mukta/devanagari-700.css';

import * as THREE from 'three';
import { CONFIG } from './config';
import { initPhysics, createPhysicsWorld, type RAPIER } from './physics';
import { Game } from './game';
import { PostPipeline } from './post';
import { Shell, type ResultView } from './shell';
import { Input } from './input';
import { PlayerRiderInput } from './riderInput';
import { TouchControls } from './touch';
import { QualityController, type QualityProfile } from './quality';
import { audio } from './audio';
import { getSettings } from './settings';
import { getMeme, getMemeFirst, loadMemes, TAUNT_FALLBACK } from './memes';
import type { MapMeta, MapStage } from './stage';
import type { VsAiMatch, MatchResult, MatchHudState } from './modes/vsAi/mode';

interface Engine {
  canvas: HTMLCanvasElement;
  renderer: THREE.WebGLRenderer;
  camera: THREE.PerspectiveCamera;
  post: PostPipeline;
  street: Game | null;
  match: VsAiMatch | null;
  matchStage: MapStage | null;
  matchPhysics: RAPIER.World | null;
  mapMeta: MapMeta | null;
  modeMeta: { id: string; name: string; subtitle: string; description: string } | null;
  lastResult: MatchResult | null;
  keyboard: Input;
  playerInput: PlayerRiderInput;
  touch: TouchControls;
  quality: QualityController;
  debugVisible: boolean;
  debugTimer: number;
  transitionId: number;
}

type Phase = 'boot' | 'menu' | 'taunt' | 'loading' | 'playing' | 'paused' | 'result';

let phase: Phase = 'boot';
let engine: Engine | null = null;
let loopStarted = false;
let last = 0;
let acc = 0;
let menuTime = 0;
let tauntToken = 0;
let skipTauntAction: (() => void) | null = null;

let fpsFrames = 0;
let fpsLast = 0;
let fpsValue = 0;
let lastFrameMs = 0;

let resolveBootReady: (() => void) | null = null;
const bootReady = new Promise<void>((resolve) => {
  resolveBootReady = resolve;
});

const TAUNT_TIMEOUT_MS = 2500;
const TAUNT_AUDIO_URL = `${import.meta.env.BASE_URL}audio/vsai-taunt.mp3`;

const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');

const shell = new Shell({
  onPlayVsAi: () => beginTaunt(),
  onSkipTaunt: () => skipTaunt(),
  onPause: () => pauseMatch(),
  onResume: () => resumeMatch(),
  onRestart: () => restartMatch(),
  onQuit: () => quitToMenu(),
});

// ---------- Shell guards & global keys ----------

function initShellGuards(): void {
  // Stop iOS pinch/double-tap zoom and page scroll around the game surface.
  document.addEventListener('gesturestart', (e) => e.preventDefault());
  document.addEventListener('dblclick', (e) => e.preventDefault(), { passive: false });
  document.addEventListener(
    'touchmove',
    (e) => {
      if (e.touches.length > 1) e.preventDefault();
    },
    { passive: false },
  );

  window.addEventListener('keydown', (e) => {
    if (e.repeat) return;
    if (phase === 'taunt') {
      if (e.code === 'Escape' || e.code === 'Enter' || e.code === 'Space') {
        e.preventDefault();
        skipTaunt();
        return;
      }
    }
    if (e.code === 'Backquote' || e.code === 'F3') {
      e.preventDefault();
      toggleDebug();
      return;
    }
    if (e.code !== 'Escape' && e.code !== 'KeyP') return;
    if (shell.closeModal()) {
      e.preventDefault();
      return;
    }
    if (phase === 'playing') {
      e.preventDefault();
      pauseMatch();
    } else if (phase === 'paused') {
      e.preventDefault();
      resumeMatch();
    }
  });

  document.addEventListener('visibilitychange', () => {
    if (document.hidden && phase === 'playing') pauseMatch();
  });
}

// ---------- Taunt flow ----------

function beginTaunt(): void {
  const e = engine;
  if (!e || phase !== 'menu') return;
  phase = 'taunt';
  shell.setStarting(true);
  shell.hideToast();
  const caption = getMemeFirst('taunt', TAUNT_FALLBACK);
  shell.showTaunt(caption);
  void audio.unlock();

  const token = ++tauntToken;
  let settled = false;
  let timeoutId = 0;
  const proceed = () => {
    if (settled || token !== tauntToken) return;
    settled = true;
    window.clearTimeout(timeoutId);
    audio.stopTaunt();
    shell.hideTaunt();
    skipTauntAction = null;
    if (phase !== 'taunt') return;
    void startMatch();
  };
  skipTauntAction = proceed;
  timeoutId = window.setTimeout(proceed, TAUNT_TIMEOUT_MS);
  void audio.playTaunt(TAUNT_AUDIO_URL).then((result) => {
    if (token !== tauntToken || settled) return;
    // Missing/blocked clips stay silent and let the 2.5 s cap advance the
    // flow; muted skips the wait, and a finished clip starts right away.
    if (result === 'ended' || result === 'muted') proceed();
  });
}

function skipTaunt(): void {
  if (phase !== 'taunt') return;
  skipTauntAction?.();
}

// ---------- Match lifecycle ----------

function disposeStreet(e: Engine): void {
  const street = e.street;
  if (!street) return;
  e.street = null;
  try {
    street.dispose();
  } catch (err) {
    console.warn('[momo] street backdrop dispose failed', err);
  }
}

function disposeMatch(e: Engine): void {
  const match = e.match;
  const stage = e.matchStage;
  const physics = e.matchPhysics;
  e.match = null;
  e.matchStage = null;
  e.matchPhysics = null;
  e.mapMeta = null;
  e.modeMeta = null;
  e.lastResult = null;
  if (match) {
    try {
      match.dispose();
    } catch (err) {
      console.warn('[momo] match dispose failed', err);
    }
  }
  if (stage) {
    try {
      stage.dispose();
    } catch (err) {
      console.warn('[momo] map stage dispose failed', err);
    }
  }
  if (physics) {
    try {
      physics.free();
    } catch (err) {
      console.warn('[momo] physics world free failed', err);
    }
  }
}

function buildResultView(result: MatchResult): ResultView {
  const fallback = {
    win: { kicker: 'Winner · Timi', title: 'Momo Express ko raja!' },
    lose: { kicker: 'Better luck next time', title: 'Aru le momo bechyo.' },
    draw: { kicker: 'Dead heat', title: 'Momo barabar, ladai barabar!' },
  }[result.outcome];
  const title = getMeme(result.outcome) || fallback.title;
  return {
    outcome: result.outcome,
    kicker: fallback.kicker,
    title,
    subtitle: `Timi ${result.playerScore} — ${result.rivalScore} Dai · ${result.player.deliveries} deliveries`,
    meme: '',
    stats: [
      { label: 'Final score', value: `${result.playerScore} – ${result.rivalScore}` },
      { label: 'Deliveries', value: String(result.player.deliveries) },
      { label: 'Kicks landed', value: String(result.player.kicks) },
      { label: 'Momo hits', value: String(result.player.momoHits) },
      { label: 'Momo thrown', value: String(result.player.throws) },
      { label: 'Steamers left', value: `${result.playerSteamers}/${CONFIG.vsAi.maxSteamers}` },
    ],
  };
}

function handleMatchResult(result: MatchResult): void {
  const e = engine;
  if (!e) return;
  e.lastResult = result;
  phase = 'result';
  acc = 0;
  e.lastResult = result;
  e.match?.setInputEnabled(false);
  e.keyboard.setEnabled(false);
  e.touch.setEnabled(false);
  shell.setStarting(false);
  shell.showResult(buildResultView(result));
}

async function startMatch(): Promise<void> {
  const e = engine;
  if (!e) return;
  phase = 'loading';
  const token = ++e.transitionId;
  shell.setStarting(true);
  shell.showLoading('Setting up Market Chowk…');
  let physics: RAPIER.World | null = null;
  let stage: MapStage | null = null;
  let match: VsAiMatch | null = null;
  try {
    const [mapMod, modeMod] = await Promise.all([import('./maps/marketChowk'), import('./modes/vsAi')]);
    if (token !== e.transitionId) return;

    disposeStreet(e);
    physics = createPhysicsWorld(CONFIG.physics.fixedDt, CONFIG.physics.gravity);
    const profile = e.quality.current;
    stage = mapMod.createStage(physics, profile);
    match = modeMod.createMatch({
      physics,
      stage,
      camera: e.camera,
      difficulty: getSettings().difficulty,
      playerInput: e.playerInput,
      callbacks: {
        onHud: (state: MatchHudState) => shell.updateMatchHud(state),
        onToast: (text: string) => shell.showToast(text),
        onResult: (result: MatchResult) => handleMatchResult(result),
      },
    });

    e.match = match;
    e.matchStage = stage;
    e.matchPhysics = physics;
    e.mapMeta = mapMod.meta;
    e.modeMeta = modeMod.meta;
    e.lastResult = null;
    e.post.setScene(stage.scene, e.camera);
    applyQuality(e.quality.current);
    shell.hideToast();
    shell.enterGame('vsAi');
    shell.updateMatchHud(match.hudState);
    shell.setStarting(false);
    phase = 'playing';
    acc = 0;
    last = performance.now();
    e.keyboard.setEnabled(true);
    e.touch.clear();
    e.touch.setEnabled(true);
    match.setInputEnabled(true);
  } catch (err) {
    console.error('[momo] failed to start Vs AI match', err);
    if (match) {
      try {
        match.dispose();
      } catch {
        // Ignore teardown failures while recovering.
      }
    }
    if (stage) {
      try {
        stage.dispose();
      } catch {
        // Ignore teardown failures while recovering.
      }
    }
    if (physics) {
      try {
        physics.free();
      } catch {
        // Ignore teardown failures while recovering.
      }
    }
    e.match = null;
    e.matchStage = null;
    e.matchPhysics = null;
    e.mapMeta = null;
    e.modeMeta = null;
    shell.setStarting(false);
    const message = err instanceof Error ? err.message : String(err);
    await restoreStreetBackdrop(`Could not start the race: ${message}`);
  }
}

async function restoreStreetBackdrop(status?: string): Promise<void> {
  const e = engine;
  if (!e) return;
  const token = ++e.transitionId;
  phase = 'loading';
  disposeStreet(e);
  shell.returnToMenu();
  shell.showLoading('Rolling back to the street…');
  try {
    const street = new Game(e.camera);
    e.street = street;
    e.post.setScene(street.scene, e.camera);
    applyQuality(e.quality.current);
    await street.ready.catch((err: unknown) => {
      console.warn('Some street actors failed to load', err);
    });
    if (token !== e.transitionId) return;
    phase = 'menu';
    menuTime = 0;
    acc = 0;
    last = performance.now();
    shell.revealMenu();
    if (status) shell.setMenuStatus(status);
  } catch (err) {
    console.error(err);
    phase = 'menu';
    const message = err instanceof Error ? err.message : String(err);
    shell.bootError(message);
  } finally {
    shell.setStarting(false);
    resolveBootReady?.();
  }
}

// ---------- Pause / reset / quit ----------

function pauseMatch(): void {
  const e = engine;
  if (phase !== 'playing' || !e || !e.match) return;
  phase = 'paused';
  acc = 0;
  e.match.setInputEnabled(false);
  e.keyboard.setEnabled(false);
  e.touch.setEnabled(false);
  shell.showPause();
}

function resumeMatch(): void {
  const e = engine;
  if (phase !== 'paused' || !e || !e.match) return;
  phase = 'playing';
  acc = 0;
  last = performance.now();
  e.match.setInputEnabled(true);
  e.keyboard.setEnabled(true);
  e.touch.clear();
  e.touch.setEnabled(true);
  e.match.onResume();
  shell.hidePause();
}

function restartMatch(): void {
  const e = engine;
  if (!e || !e.match) return;
  if (phase !== 'paused' && phase !== 'result' && phase !== 'playing') return;
  const fromResult = phase === 'result';
  phase = 'playing';
  e.lastResult = null;
  acc = 0;
  last = performance.now();
  shell.hideToast();
  e.match.reset();
  e.match.setInputEnabled(true);
  e.keyboard.setEnabled(true);
  e.touch.clear();
  e.touch.setEnabled(true);
  if (fromResult) {
    shell.enterGame('vsAi');
    shell.updateMatchHud(e.match.hudState);
  } else {
    shell.hidePause();
  }
  e.match.onResume();
}

async function quitToMenu(): Promise<void> {
  const e = engine;
  if (!e) return;
  if (phase !== 'paused' && phase !== 'result') return;
  const token = ++e.transitionId;
  phase = 'loading';
  acc = 0;
  e.keyboard.setEnabled(false);
  e.touch.setEnabled(false);
  shell.setStarting(false);
  disposeMatch(e);
  shell.returnToMenu();
  shell.showLoading('Rolling back to the street…');
  try {
    const street = new Game(e.camera);
    e.street = street;
    e.post.setScene(street.scene, e.camera);
    applyQuality(e.quality.current);
    await street.ready.catch((err: unknown) => {
      console.warn('Some street actors failed to load', err);
    });
    if (token !== e.transitionId) return;
    phase = 'menu';
    menuTime = 0;
    acc = 0;
    last = performance.now();
    shell.revealMenu();
  } catch (err) {
    console.error(err);
    const message = err instanceof Error ? err.message : String(err);
    shell.bootError(message);
  }
}

// ---------- Boot / rendering ----------

async function bootEngine(): Promise<void> {
  try {
    await Promise.all([initPhysics(), loadMemes()]);
    const canvas = document.getElementById('game') as HTMLCanvasElement;
    const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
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
    const street = new Game(camera);
    const post = new PostPipeline(renderer, street.scene, camera);
    const touch = new TouchControls();
    const keyboard = new Input();
    const playerInput = new PlayerRiderInput(keyboard, touch);
    const quality = new QualityController();
    const e: Engine = {
      canvas,
      renderer,
      camera,
      post,
      street,
      match: null,
      matchStage: null,
      matchPhysics: null,
      mapMeta: null,
      modeMeta: null,
      lastResult: null,
      keyboard,
      playerInput,
      touch,
      quality,
      debugVisible: false,
      debugTimer: 0,
      transitionId: 0,
    };
    engine = e;
    audio.bindUnlockListeners();
    quality.onChange((profile) => {
      applyQuality(profile);
      if (e.debugVisible) renderDebugOverlay(e, true);
    });
    applyQuality(quality.current);
    window.addEventListener('resize', onResize);
    if (import.meta.env.DEV) attachDevHooks(e);
    startLoop();
    await street.ready.catch((err: unknown) => {
      console.warn('Some street actors failed to load', err);
    });
    if (phase === 'boot') {
      phase = 'menu';
      menuTime = 0;
      shell.revealMenu();
      resolveBootReady?.();
    }
  } catch (err) {
    console.error(err);
    phase = 'menu';
    resolveBootReady?.();
    const message = err instanceof Error ? err.message : String(err);
    shell.bootError(message);
  }
}

function onResize(): void {
  const e = engine;
  if (!e) return;
  const width = window.innerWidth;
  const height = window.innerHeight;
  e.camera.aspect = width / height;
  e.camera.updateProjectionMatrix();
  const pr = Math.max(0.5, Math.min(window.devicePixelRatio || 1, e.quality.current.pixelRatio));
  e.renderer.setPixelRatio(pr);
  e.renderer.setSize(width, height);
  e.post.setPixelRatio(pr);
  e.post.setSize(width, height);
}

function applyQuality(profile: QualityProfile): void {
  const e = engine;
  if (!e) return;
  const width = window.innerWidth;
  const height = window.innerHeight;
  const pr = Math.max(0.5, Math.min(window.devicePixelRatio || 1, profile.pixelRatio));
  e.renderer.setPixelRatio(pr);
  e.renderer.setSize(width, height);
  e.post.setPixelRatio(pr);
  e.post.setSize(width, height);
  e.post.setBloom(profile.bloom);
  e.renderer.shadowMap.enabled = profile.shadows > 0;
  if (e.matchStage) e.matchStage.applyQuality(profile);
  if (e.match) e.match.applyQuality(profile);
}

const menuLook = new THREE.Vector3();

function renderMenuFrame(e: Engine, dt: number, t: number): void {
  if (!e.street) return;
  e.street.stageTick(dt);
  const drift = reduceMotion.matches ? 0 : Math.sin(t * 0.11);
  const drift2 = reduceMotion.matches ? 0 : Math.sin(t * 0.07 + 1.1);
  e.camera.position.set(2.4 + drift * 2.0, 6.4 + drift2 * 0.45, -20.2 + drift * 0.8);
  e.camera.up.set(0, 1, 0);
  menuLook.set(0.2 + drift * 0.6, 3.0, 7.5);
  e.camera.lookAt(menuLook);
  if (Math.abs(e.camera.fov - 52) > 0.01) {
    e.camera.fov = 52;
    e.camera.updateProjectionMatrix();
  }
}

function startLoop(): void {
  if (loopStarted) return;
  loopStarted = true;
  fpsLast = performance.now();
  last = fpsLast;
  requestAnimationFrame((now) => {
    last = now;
    frame(now);
  });
}

function frame(now: number): void {
  requestAnimationFrame(frame);
  const e = engine;
  if (!e) return;
  const frameDt = Math.min((now - last) / 1000, 0.1);
  last = now;
  lastFrameMs = frameDt * 1000;
  fpsFrames++;
  if (now - fpsLast >= 500) {
    const elapsed = now - fpsLast;
    if (elapsed > 0) fpsValue = Math.round((fpsFrames * 1000) / elapsed);
    fpsFrames = 0;
    fpsLast = now;
  }
  e.quality.reportFrame(frameDt, phase === 'playing');

  switch (phase) {
    case 'boot':
    case 'menu':
    case 'loading':
    case 'taunt':
      if (e.street) {
        menuTime += frameDt;
        renderMenuFrame(e, frameDt, menuTime);
        e.post.render(frameDt);
      }
      break;
    case 'playing': {
      const match = e.match;
      if (!match) break;
      acc += frameDt;
      const fixedDt = CONFIG.physics.fixedDt;
      let steps = 0;
      while (acc >= fixedDt && steps < 6) {
        acc -= fixedDt;
        steps++;
        if (e.keyboard.consumePressed('KeyR')) {
          match.reset();
          e.touch.clear();
          shell.hideToast();
        }
        if (e.keyboard.consumePressed('KeyC')) match.cycleCamera();
        match.fixedUpdate(fixedDt);
        if (phase !== 'playing') break;
      }
      if (acc > fixedDt) acc = fixedDt;
      if (e.match && phase === 'playing') {
        e.match.render(frameDt);
        e.post.render(frameDt);
      } else if (e.match) {
        e.post.render(frameDt);
      }
      break;
    }
    case 'paused':
    case 'result':
      if (e.match) e.post.render(frameDt);
      break;
  }
  if (e.debugVisible) {
    e.debugTimer -= frameDt;
    if (e.debugTimer <= 0) renderDebugOverlay(e, false);
  }
}

// ---------- Debug overlay ----------

function toggleDebug(): void {
  const e = engine;
  if (!e) return;
  e.debugVisible = !e.debugVisible;
  if (e.debugVisible) renderDebugOverlay(e, true);
  else shell.setDebugOverlay(false);
}

interface PerformanceMemory {
  usedJSHeapSize: number;
  totalJSHeapSize: number;
  jsHeapSizeLimit: number;
}

function buildDebugText(e: Engine): string {
  const info = e.renderer.info;
  const q = e.quality.current;
  const lines = [
    `phase ${phase}   fps ${fpsValue}   frame ${lastFrameMs.toFixed(1)}ms`,
    `quality ${q.tier} (${q.requested})   pr ${e.renderer.getPixelRatio().toFixed(2)}   bloom ${q.bloom ? 'on' : 'off'}   shadows ${q.shadows}`,
    `draw calls ${info.render.calls}   triangles ${info.render.triangles}`,
    `gpu geometries ${info.memory.geometries}   textures ${info.memory.textures}`,
  ];
  const memory = (performance as Performance & { memory?: PerformanceMemory }).memory;
  if (memory) {
    lines.push(
      `js heap ${(memory.usedJSHeapSize / 1048576).toFixed(1)} / ${(memory.jsHeapSizeLimit / 1048576).toFixed(1)} MB (total ${(memory.totalJSHeapSize / 1048576).toFixed(1)})`,
    );
  } else {
    const navMem = (navigator as Navigator & { deviceMemory?: number }).deviceMemory;
    lines.push(`js heap n/a${navMem ? `   deviceMemory ${navMem} GB` : ''}`);
  }
  if (e.match) {
    const h = e.match.hudState;
    const st = e.matchStage?.stats;
    lines.push(`map ${e.mapMeta?.id ?? '?'}   mode ${e.modeMeta?.id ?? '?'}   difficulty ${e.match.difficulty}`);
    if (st) {
      lines.push(
        `chunks ${st.chunksVisible}/${st.chunksTotal}   lod proxies ${st.lodProxies}   buildings ${st.buildings}`,
      );
    }
    lines.push(
      `score ${h.playerScore}-${h.rivalScore}   clock ${h.timeLeft}s   steamers ${h.playerSteamers}/${h.maxSteamers} vs ${h.rivalSteamers}`,
    );
    lines.push(
      `ai ${h.aiState}   projectiles ${e.match.activeProjectiles}   delivery ${h.deliveryLabel}`,
    );
    lines.push(
      `player (${h.playerX.toFixed(1)}, ${h.playerZ.toFixed(1)})   rival (${h.rivalX.toFixed(1)}, ${h.rivalZ.toFixed(1)})`,
    );
  } else if (e.street) {
    lines.push('backdrop street (menu)');
  }
  return lines.join('\n');
}

function renderDebugOverlay(e: Engine, force: boolean): void {
  e.debugTimer = 0.2;
  const text = buildDebugText(e);
  if (force) {
    shell.setDebugOverlay(true, text);
    e.debugTimer = 0;
  } else {
    shell.updateDebugOverlay(text);
  }
}

// ---------- Dev-only hooks ----------

interface FollowDebug {
  viewMode: string;
  fov: number;
  roll: number;
  pos: THREE.Vector3;
  look: THREE.Vector3;
  anchor: THREE.Vector3;
  desiredPos: THREE.Vector3;
}

interface StageDebug {
  pointInsideFixed(point: THREE.Vector3, radius?: number): boolean;
  fadeTargets?: Array<{ root: THREE.Object3D; opacity: number }>;
}

function activeRig(e: Engine): { follow: FollowDebug; stage: StageDebug } | null {
  if (e.match) {
    return {
      follow: e.match.follow as unknown as FollowDebug,
      stage: e.match.stage as unknown as StageDebug,
    };
  }
  if (e.street) {
    const g = e.street as unknown as { follow?: FollowDebug; stage?: StageDebug };
    if (g.follow && g.stage) return { follow: g.follow, stage: g.stage };
  }
  return null;
}

// Keep the screen reader / dev text predictable when callers inspect the HUD.
function matchHudSnapshot(e: Engine): MatchHudState | null {
  return e.match ? e.match.hudState : null;
}

function attachDevHooks(e: Engine): void {
  const dev = window as unknown as {
    __momo?: unknown;
    __momoReady?: Promise<void>;
    __momoView?: (pos: [number, number, number], look: [number, number, number], fov?: number) => string;
    __momoStats?: () => { calls: number; triangles: number; fps: number };
    __momoPerf?: () => { calls: number; triangles: number; geometries: number; textures: number };
    __momoCam?: () => {
      mode: string;
      fov: number;
      pos: number[];
      look: number[];
      anchor: number[];
      roll: number;
      insideWall: boolean;
      desiredDist: number;
      actualDist: number;
      faded: Array<{ name: string; opacity: number }>;
    };
    __momoPointBlocked?: (x: number, y: number, z: number, r?: number) => boolean;
    __momoPhase?: () => Phase;
    __momoPreviewResult?: (outcome?: 'win' | 'lose' | 'draw') => void;
    __momoMatch?: () => VsAiMatch | null;
    __momoResult?: () => MatchResult | null;
    __momoMapInfo?: () => unknown;
    __momoQuality?: () => QualityProfile;
    __momoDebug?: (visible?: boolean) => boolean;
    __momoSkipTaunt?: () => void;
    __momoStart?: () => void;
    __momoHud?: () => MatchHudState | null;
  };
  Object.defineProperty(dev, '__momo', {
    configurable: true,
    get: () => e.street ?? e.match,
  });
  dev.__momoReady = bootReady;
  dev.__momoView = (pos, look, fov) => {
    const oldFov = e.camera.fov;
    if (fov !== undefined) {
      e.camera.fov = fov;
      e.camera.updateProjectionMatrix();
    }
    e.camera.position.set(...pos);
    e.camera.up.set(0, 1, 0);
    e.camera.lookAt(...look);
    e.camera.updateMatrixWorld(true);
    if (e.match) {
      const m = e.match;
      m.player.render();
      m.rival.render();
      m.stage.update(m.player.position, 1 / 60, m.hudState.elapsed + 1 / 60);
    } else if (e.street) {
      e.street.stageTick(1 / 60);
    }
    e.post.render(1 / 60);
    e.camera.fov = oldFov;
    e.camera.updateProjectionMatrix();
    return e.canvas.toDataURL('image/png');
  };
  dev.__momoStats = () => ({
    calls: e.renderer.info.render.calls,
    triangles: e.renderer.info.render.triangles,
    fps: fpsValue,
  });
  dev.__momoPerf = () => {
    e.renderer.info.autoReset = false;
    e.renderer.info.reset();
    e.post.render(0);
    const r = {
      calls: e.renderer.info.render.calls,
      triangles: e.renderer.info.render.triangles,
      geometries: e.renderer.info.memory.geometries,
      textures: e.renderer.info.memory.textures,
    };
    e.renderer.info.autoReset = true;
    return r;
  };
  dev.__momoCam = () => {
    const rig = activeRig(e);
    if (!rig) throw new Error('No active camera rig');
    const f = rig.follow;
    return {
      mode: f.viewMode,
      fov: f.fov,
      pos: f.pos.toArray(),
      look: f.look.toArray(),
      anchor: f.anchor.toArray(),
      roll: f.roll,
      insideWall: rig.stage.pointInsideFixed(f.pos, 0.05),
      desiredDist: f.desiredPos.distanceTo(f.anchor),
      actualDist: f.pos.distanceTo(f.anchor),
      faded: (rig.stage.fadeTargets ?? [])
        .filter((t) => t.opacity < 0.995)
        .map((t) => ({ name: t.root.name, opacity: +t.opacity.toFixed(3) })),
    };
  };
  dev.__momoPointBlocked = (x, y, z, r = 0.05) => {
    const rig = activeRig(e);
    if (!rig) return false;
    return rig.stage.pointInsideFixed(new THREE.Vector3(x, y, z), r);
  };
  dev.__momoPhase = () => phase;
  dev.__momoMatch = () => e.match;
  dev.__momoResult = () => e.lastResult;
  dev.__momoHud = () => matchHudSnapshot(e);
  dev.__momoMapInfo = () => ({
    map: e.mapMeta,
    mode: e.modeMeta,
    stage: e.matchStage?.stats ?? null,
    quality: e.quality.current,
    phase,
  });
  dev.__momoQuality = () => e.quality.current;
  dev.__momoDebug = (visible?: boolean) => {
    if (visible === undefined) toggleDebug();
    else {
      e.debugVisible = visible;
      if (visible) renderDebugOverlay(e, true);
      else shell.setDebugOverlay(false);
    }
    return e.debugVisible;
  };
  dev.__momoSkipTaunt = () => skipTaunt();
  dev.__momoStart = () => beginTaunt();
  dev.__momoPreviewResult = (outcome = 'win') => {
    const copy = {
      win: {
        kicker: 'Winner',
        title: 'Momo Express ko raja!',
        subtitle: 'Chowk cleared, steamers delivered, prestige intact.',
        stats: [
          { label: 'Deliveries', value: '4' },
          { label: 'Kicks landed', value: '6' },
          { label: 'Steamers', value: '3' },
        ],
      },
      lose: {
        kicker: 'Better luck next time',
        title: 'Aru le momo bechyo.',
        subtitle: 'The chowk belongs to someone else tonight.',
        stats: [
          { label: 'Deliveries', value: '1' },
          { label: 'Kicks landed', value: '2' },
          { label: 'Steamers', value: '0' },
        ],
      },
      draw: {
        kicker: 'Dead heat',
        title: 'Momo barabar, ladai barabar!',
        subtitle: 'Neither rider could settle the score.',
        stats: [
          { label: 'Deliveries', value: '3' },
          { label: 'Kicks landed', value: '3' },
          { label: 'Steamers', value: '2' },
        ],
      },
    }[outcome];
    phase = 'result';
    e.match?.setInputEnabled(false);
    e.keyboard.setEnabled(false);
    e.touch.setEnabled(false);
    shell.showResult({ outcome, ...copy });
  };
}

initShellGuards();
void bootEngine();
