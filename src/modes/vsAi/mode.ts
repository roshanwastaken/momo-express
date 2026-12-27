import * as THREE from 'three';
import { CONFIG } from '../../config';
import { RAPIER } from '../../physics';
import type { QualityProfile } from '../../quality';
import type { MapStage } from '../../stage';
import type { RiderInput } from '../../riderInput';
import { FollowCamera } from '../../camera';
import { audio, RaceAudio } from '../../audio';
import { getMeme } from '../../memes';
import { Rider } from './rider';
import { AiDriver, type AiDifficulty } from './ai';

export interface MatchHudState {
  timeLeft: number;
  playerScore: number;
  rivalScore: number;
  playerSteamers: number;
  rivalSteamers: number;
  maxSteamers: number;
  deliveryLabel: string;
  deliveryLabelNp: string;
  deliveryX: number;
  deliveryZ: number;
  playerX: number;
  playerZ: number;
  playerYaw: number;
  rivalX: number;
  rivalZ: number;
  rivalYaw: number;
  elapsed: number;
  prompt: string;
  restockProgress: number;
  deliveryProgress: number;
  cooldownKick: number;
  cooldownThrow: number;
  cooldownHorn: number;
  inShop: boolean;
  inDelivery: boolean;
  aiState: string;
}

export interface MatchStats {
  score: number;
  deliveries: number;
  kicks: number;
  throws: number;
  momoHits: number;
  steamersLost: number;
}

export interface MatchResult {
  outcome: 'win' | 'lose' | 'draw';
  playerScore: number;
  rivalScore: number;
  timeLeft: number;
  player: MatchStats;
  rival: MatchStats;
  playerSteamers: number;
  rivalSteamers: number;
}

export interface MatchCallbacks {
  onHud: (state: MatchHudState) => void;
  onToast: (text: string) => void;
  onResult: (result: MatchResult) => void;
}

export interface VsAiMatchOptions {
  physics: RAPIER.World;
  stage: MapStage;
  camera: THREE.PerspectiveCamera;
  difficulty: AiDifficulty;
  playerInput: RiderInput;
  callbacks: MatchCallbacks;
}

interface Projectile {
  owner: Rider;
  victim: Rider;
  body: RAPIER.RigidBody;
  ownerStack: Rider['stack'];
  life: number;
  grace: number;
  marker: THREE.Mesh;
}

interface DroppedBody {
  rider: Rider;
  body: RAPIER.RigidBody;
  life: number;
}

interface ImpactFx {
  mesh: THREE.Mesh;
  material: THREE.MeshBasicMaterial;
  life: number;
  max: number;
}

const DELIVERY_ROTATE_SECONDS = 14;
const HUD_INTERVAL = 0.08;

function makeStats(): MatchStats {
  return { score: 0, deliveries: 0, kicks: 0, throws: 0, momoHits: 0, steamersLost: 0 };
}

// The full Vs AI match: two Riders, the AI driver, shared shop/delivery loop,
// kick/throw/horn combat, hit-stop/slow-mo/camera shake and the match clock.
export class VsAiMatch {
  readonly stage: MapStage;
  readonly player: Rider;
  readonly rival: Rider;
  readonly ai: AiDriver;
  readonly follow: FollowCamera;
  readonly difficulty: AiDifficulty;

  private readonly physics: RAPIER.World;
  private readonly callbacks: MatchCallbacks;
  private readonly raceAudio = new RaceAudio();
  private readonly stats: { player: MatchStats; rival: MatchStats } = {
    player: makeStats(),
    rival: makeStats(),
  };

  private readonly projectiles: Projectile[] = [];
  private readonly dropped: DroppedBody[] = [];
  private readonly impacts: ImpactFx[] = [];
  private readonly impactGeo = new THREE.RingGeometry(0.35, 0.62, 20);
  private readonly markerGeo = new THREE.OctahedronGeometry(0.27, 0);
  private readonly markerMat = new THREE.MeshBasicMaterial({
    color: 0xffd34d,
    transparent: true,
    opacity: 0.9,
    depthWrite: false,
  });
  private readonly beacon = new THREE.Group();
  private readonly beaconBeamMat = new THREE.MeshBasicMaterial({
    color: 0xffb000,
    transparent: true,
    opacity: 0.16,
    side: THREE.DoubleSide,
    depthWrite: false,
  });
  private readonly beaconRingMat = new THREE.MeshBasicMaterial({
    color: 0x2ee0d8,
    transparent: true,
    opacity: 0.85,
    side: THREE.DoubleSide,
    depthWrite: false,
  });
  private readonly beaconGemMat = new THREE.MeshBasicMaterial({
    color: 0xffb000,
    transparent: true,
    opacity: 0.95,
    depthWrite: false,
  });
  private beaconGem: THREE.Mesh | null = null;
  private beaconRing: THREE.Mesh | null = null;
  private readonly deliveryPoints: MapStage['deliveryPoints'];
  private deliveryIndex = 0;
  private deliveryTimer = DELIVERY_ROTATE_SECONDS;

  private timeLeft: number;
  private elapsed = 0;
  private simTime = 0;
  private hitStop = 0;
  private slowMo = 0;
  private hudTimer = 0;
  private toastCooldown = 0;
  private finished = false;
  private disposed = false;
  private inputEnabled = false;

  private restockProgress: { player: number; rival: number } = { player: 0, rival: 0 };
  private deliveryProgress: { player: number; rival: number } = { player: 0, rival: 0 };
  private lastSteamers: { player: number; rival: number } = { player: 0, rival: 0 };
  private wasInShop = { player: false, rival: false };
  private lastHud: MatchHudState;

  constructor(opts: VsAiMatchOptions) {
    this.physics = opts.physics;
    this.stage = opts.stage;
    this.difficulty = opts.difficulty;
    this.callbacks = opts.callbacks;
    this.timeLeft = CONFIG.vsAi.duration;

    const difficultyCfg = CONFIG.vsAi.ai[opts.difficulty];
    this.player = new Rider({
      id: 'player',
      name: 'Timi',
      physics: opts.physics,
      stage: opts.stage,
      spawn: opts.stage.spawns.player,
      bounds: opts.stage.bounds,
      input: opts.playerInput,
      maxSteamers: CONFIG.vsAi.maxSteamers,
      maxSpeedScale: 1,
    });
    this.ai = new AiDriver(opts.difficulty);
    this.rival = new Rider({
      id: 'rival',
      name: 'Dai',
      physics: opts.physics,
      stage: opts.stage,
      spawn: opts.stage.spawns.rival,
      bounds: opts.stage.bounds,
      colors: {
        body: 0x0f8f93,
        deck: 0x2c3d48,
        seat: 0x271f1b,
        tray: 0x7d5837,
        hub: 0xd8d2c4,
      },
      input: this.ai,
      maxSteamers: CONFIG.vsAi.maxSteamers,
      maxSpeedScale: difficultyCfg.speedScale,
    });

    this.follow = new FollowCamera(opts.camera, this.player.scooter, opts.stage);
    this.deliveryPoints = opts.stage.deliveryPoints;
    if (this.deliveryPoints.length === 0) throw new Error('Map has no delivery points');
    this.deliveryIndex = Math.floor(Math.random() * this.deliveryPoints.length);
    this.deliveryTimer = DELIVERY_ROTATE_SECONDS;

    this.raceAudio.start();
    this.buildBeacon();
    this.buildImpactPool();
    this.updateBeacon();
    this.lastSteamers.player = this.player.steamers;
    this.lastSteamers.rival = this.rival.steamers;
    this.lastHud = this.buildHud();
  }

  get currentDelivery() {
    return this.deliveryPoints[this.deliveryIndex];
  }

  get hudState(): MatchHudState {
    return this.lastHud;
  }

  get remainingTime(): number {
    return this.timeLeft;
  }

  get scores(): { player: number; rival: number } {
    return { player: this.stats.player.score, rival: this.stats.rival.score };
  }

  setInputEnabled(enabled: boolean): void {
    this.inputEnabled = enabled;
    if (!enabled) {
      this.player.input.endStep();
      this.ai.actions.clear();
    }
  }

  applyQuality(_profile: QualityProfile): void {
    // Quality for the map is applied by the caller (stage.applyQuality); the
    // match itself has no additional quality knobs yet.
  }

  cycleCamera(): void {
    this.follow.cycleMode();
  }

  reset(): void {
    if (this.finished) {
      this.finished = false;
    }
    for (const p of this.projectiles) {
      p.ownerStack.retire(p.body);
      p.marker.removeFromParent();
    }
    this.projectiles.length = 0;
    this.dropped.length = 0;
    for (const fx of this.impacts) {
      fx.life = 0;
      fx.mesh.visible = false;
      fx.material.opacity = 0;
    }
    this.player.reset();
    this.rival.reset();
    this.rival.setSpeedScale(CONFIG.vsAi.ai[this.difficulty].speedScale);
    this.ai.reset();
    this.stats.player = makeStats();
    this.stats.rival = makeStats();
    this.timeLeft = CONFIG.vsAi.duration;
    this.elapsed = 0;
    this.simTime = 0;
    this.hitStop = 0;
    this.slowMo = 0;
    this.hudTimer = 0;
    this.toastCooldown = 0;
    this.restockProgress = { player: 0, rival: 0 };
    this.deliveryProgress = { player: 0, rival: 0 };
    this.wasInShop = { player: false, rival: false };
    this.lastSteamers = { player: this.player.steamers, rival: this.rival.steamers };
    this.deliveryIndex = Math.floor(Math.random() * this.deliveryPoints.length);
    this.deliveryTimer = DELIVERY_ROTATE_SECONDS;
    this.updateBeacon();
    this.follow.snap();
    this.lastHud = this.buildHud();
    this.callbacks.onHud(this.lastHud);
  }

  // One fixed 60 Hz tick from the main loop (real time).
  fixedUpdate(dt: number): void {
    if (this.disposed || this.finished) return;
    this.elapsed += dt;
    this.toastCooldown = Math.max(0, this.toastCooldown - dt);
    if (!this.inputEnabled) {
      this.player.input.endStep();
      this.ai.endStep();
      return;
    }

    if (this.hitStop > 0) {
      this.hitStop = Math.max(0, this.hitStop - dt);
      this.player.input.endStep();
      this.ai.endStep();
      this.tickHud(dt);
      return;
    }

    const timeScale = this.slowMo > 0 ? CONFIG.vsAi.combat.feel.slowMoScale : 1;
    if (this.slowMo > 0) this.slowMo = Math.max(0, this.slowMo - dt);
    const simDt = dt * timeScale;
    this.simTime += simDt;
    this.timeLeft = Math.max(0, this.timeLeft - dt);

    // AI decides against the current delivery target.
    this.ai.think({
      self: this.rival,
      opponent: this.player,
      waypoints: this.stage.waypoints,
      shop: this.stage.shop,
      delivery: this.currentDelivery,
      deliveryRadius: CONFIG.vsAi.delivery.radius,
      dt: simDt,
    });

    // Consume edge-triggered actions before the scooter moves.
    this.handleActions(this.player, this.rival, simDt);
    this.handleActions(this.rival, this.player, simDt);

    this.player.tick(simDt);
    this.rival.tick(simDt);
    this.player.stepScooter(simDt);
    this.rival.stepScooter(simDt);

    // Let Rapier advance thrown steamers (and disabled bodies) at the sim step.
    this.physics.timestep = simDt;
    this.physics.step();

    this.player.afterPhysics(simDt);
    this.rival.afterPhysics(simDt);

    // Dropped-stack events from normal sway/crashes and combat.
    this.trackNaturalLoss(this.player, simDt);
    this.trackNaturalLoss(this.rival, simDt);
    this.trackDropped(this.player, simDt);
    this.trackDropped(this.rival, simDt);

    this.updateProjectiles(simDt);
    this.updateRestock(this.player, 'player', simDt);
    this.updateRestock(this.rival, 'rival', simDt);
    this.updateDelivery(this.player, 'player', simDt);
    this.updateDelivery(this.rival, 'rival', simDt);

    this.deliveryTimer -= simDt;
    if (this.deliveryTimer <= 0) this.rotateDelivery();

    this.player.input.endStep();
    this.ai.endStep();
    this.tickHud(dt);

    if (this.timeLeft <= 0) this.finish();
  }

  // Per rendered frame: stack visuals, world life, camera, engine audio, FX.
  render(dt: number): void {
    if (this.disposed) return;
    this.player.render();
    this.rival.render();
    this.updateImpacts(dt);
    this.updateMarkers(dt);
    this.stage.update(this.player.position, dt, this.elapsed);
    this.follow.update(dt);

    const S = CONFIG.scooter;
    const speedRatio = Math.min(1, Math.abs(this.player.speed) / (S.maxSpeed * this.player.scooter.maxSpeedScale));
    this.raceAudio.update(speedRatio, this.player.input.throttle, dt);
  }

  /** Snap the camera after an external pause/resume. */
  onResume(): void {
    this.follow.snap();
  }

  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    for (const p of this.projectiles) {
      p.ownerStack.retire(p.body);
      p.marker.removeFromParent();
    }
    this.projectiles.length = 0;
    this.dropped.length = 0;
    this.player.dispose();
    this.rival.dispose();
    this.raceAudio.dispose();
    for (const fx of this.impacts) {
      fx.mesh.removeFromParent();
      fx.material.dispose();
    }
    this.impacts.length = 0;
    this.impactGeo.dispose();
    this.markerGeo.dispose();
    this.markerMat.dispose();
    this.beacon.removeFromParent();
    this.beacon.traverse((obj) => {
      const mesh = obj as THREE.Mesh;
      if (mesh.isMesh) mesh.geometry.dispose();
    });
    this.beaconBeamMat.dispose();
    this.beaconRingMat.dispose();
    this.beaconGemMat.dispose();
  }

  // ---------- Combat ----------

  private handleActions(attacker: Rider, victim: Rider, dt: number): void {
    const C = CONFIG.vsAi.combat;
    const scoreKey = attacker.id;

    const kickLeft = attacker.input.consume('kickLeft');
    const kickRight = attacker.input.consume('kickRight');
    if (kickLeft || kickRight) {
      if (attacker.canUse('kickLeft')) {
        attacker.startCooldown('kickLeft', C.kick.cooldown);
        this.resolveKick(attacker, victim, kickLeft ? 'kickLeft' : 'kickRight');
      }
    }

    if (attacker.input.consume('throwMomo')) {
      if (attacker.canUse('throwMomo')) {
        attacker.startCooldown('throwMomo', C.throw.cooldown);
        this.throwMomo(attacker, victim);
      }
    }

    if (attacker.input.consume('horn')) {
      if (attacker.canUse('horn')) {
        attacker.startCooldown('horn', C.horn.cooldown);
        audio.horn();
        this.toast(getMeme('horn'));
      }
    }
    void dt;
    void scoreKey;
  }

  private resolveKick(attacker: Rider, victim: Rider, action: 'kickLeft' | 'kickRight'): void {
    const C = CONFIG.vsAi.combat;
    const dx = victim.position.x - attacker.position.x;
    const dz = victim.position.z - attacker.position.z;
    const dist = Math.hypot(dx, dz);
    if (dist < 0.001) return;
    const ux = dx / dist;
    const uz = dz / dist;
    const fx = attacker.forwardX();
    const fz = attacker.forwardZ();
    const lx = Math.cos(attacker.yaw);
    const lz = -Math.sin(attacker.yaw);
    const leftDot = ux * lx + uz * lz;
    const sideDot = action === 'kickLeft' ? leftDot : -leftDot;
    const forward = dx * fx + dz * fz;

    const landed =
      dist <= C.kick.range &&
      sideDot >= C.kick.sideDot &&
      forward <= C.kick.forwardReach &&
      forward >= -0.45;
    if (!landed) {
      audio.kick();
      return;
    }
    audio.kick();
    // Kick the victim away from the attacker plus a little of the attacker's
    // forward momentum.
    const nx = ux * 0.78 + fx * 0.22;
    const nz = uz * 0.78 + fz * 0.22;
    this.applyHit(attacker, victim, nx, nz, C.kick.knockSpeed, 'kick');
    this.spawnImpact(victim.position.x + ux * 0.4, victim.position.y + 1.15, victim.position.z + uz * 0.4, 0xffb000);
  }

  private throwMomo(attacker: Rider, victim: Rider): void {
    const T = CONFIG.vsAi.combat.throw;
    if (attacker.steamers <= 0) return;
    const detached = attacker.stack.throwTop(attacker.forwardX(), attacker.forwardZ(), T.speed, T.lift, T.inherit);
    if (!detached) return;
    this.lastSteamers[attacker.id] = attacker.steamers;
    this.stats[attacker.id].throws++;
    const marker = new THREE.Mesh(this.markerGeo, this.markerMat);
    marker.position.copy(detached.position);
    marker.renderOrder = 4;
    this.stage.scene.add(marker);
    this.projectiles.push({
      owner: attacker,
      victim,
      body: detached.body,
      ownerStack: attacker.stack,
      life: T.life,
      grace: 0.16,
      marker,
    });
    audio.throwMomo();
    this.toast(getMeme('momoThrow'));
    this.callbacks.onHud(this.buildHud());
  }

  private updateProjectiles(dt: number): void {
    const T = CONFIG.vsAi.combat.throw;
    for (let i = this.projectiles.length - 1; i >= 0; i--) {
      const p = this.projectiles[i];
      p.life -= dt;
      p.grace = Math.max(0, p.grace - dt);
      const pos = p.body.translation();
      let remove = p.life <= 0;
      if (!remove && p.grace <= 0) {
        const victim = p.victim;
        const dx = pos.x - victim.position.x;
        const dz = pos.z - victim.position.z;
        const horizontal = Math.hypot(dx, dz);
        const dy = pos.y - victim.position.y;
        if (horizontal <= T.hitRadius && dy >= -0.5 && dy <= T.hitHeight) {
          const lv = p.body.linvel();
          const len = Math.hypot(lv.x, lv.z) || 1;
          const nx = dx / (horizontal || 1) * 0.65 + (lv.x / len) * 0.35;
          const nz = dz / (horizontal || 1) * 0.65 + (lv.z / len) * 0.35;
          this.applyHit(p.owner, victim, nx, nz, T.hitRadius * 5.6, 'throw');
          this.spawnImpact(pos.x, pos.y, pos.z, 0xffe08a);
          remove = true;
        }
      }
      if (remove) {
        p.ownerStack.retire(p.body);
        p.marker.removeFromParent();
        this.projectiles.splice(i, 1);
      }
    }
  }

  private applyHit(
    attacker: Rider,
    victim: Rider,
    nx: number,
    nz: number,
    knockSpeed: number,
    kind: 'kick' | 'throw',
  ): void {
    const cfg = CONFIG.vsAi;
    const Feel = cfg.combat.feel;
    const safe = victim.invulnerable <= 0;
    victim.scooter.applyKnock(nx, nz, knockSpeed);
    victim.stack.jolt(0.55, -0.4);
    audio.hit();

    if (!safe) return;
    victim.invulnerable = 0.6;
    victim.lastHitBy = attacker.id;

    if (kind === 'kick') {
      this.stats[attacker.id].kicks++;
      this.stats[attacker.id].score += cfg.scoring.kick;
    } else {
      this.stats[attacker.id].momoHits++;
      this.stats[attacker.id].score += cfg.scoring.momoHit;
    }
    if (victim.steamers > 0) {
      const lost = kind === 'kick' ? cfg.combat.kick.steamersLost : cfg.combat.throw.steamersLost;
      for (let i = 0; i < lost && victim.steamers > 0; i++) {
        if (victim.stack.loseTop()) this.stats[victim.id].steamersLost++;
      }
    }
    this.lastSteamers[victim.id] = victim.steamers;

    // Fight feel: hit-stop, slow-mo on the big hits, camera shake.
    const big = kind === 'throw' || victim === this.player || victim.steamers === 0;
    this.hitStop = Math.max(this.hitStop, Feel.hitStop * (big ? 1.15 : 0.85));
    if (big) this.slowMo = Math.max(this.slowMo, Feel.slowMoDuration);
    this.follow.addShake(Feel.shake * (big ? 1.15 : 0.7));
    this.toast(getMeme(kind === 'kick' ? 'kick' : 'hit', { rival: victim.name }));
    this.callbacks.onHud(this.buildHud());
  }

  // ---------- Restock / deliveries ----------

  private updateRestock(rider: Rider, key: 'player' | 'rival', dt: number): void {
    const R = CONFIG.vsAi.restock;
    const shop = this.stage.shop;
    const d = Math.hypot(rider.position.x - shop.x, rider.position.z - shop.z);
    const inShop = d >= shop.innerRadius && d <= shop.outerRadius;
    const slow = Math.abs(rider.speed) <= R.maxSpeed;
    const canStock = inShop && slow && rider.steamers < rider.maxSteamers;

    if (inShop && slow && rider.steamers >= rider.maxSteamers) {
      this.restockProgress[key] = 0;
    }

    if (canStock) {
      this.restockProgress[key] += dt;
      if (!this.wasInShop[key]) audio.restock();
      while (this.restockProgress[key] >= R.interval && rider.steamers < rider.maxSteamers) {
        this.restockProgress[key] -= R.interval;
        const added = rider.stack.add(1, (body) => !this.isProjectileBody(body));
        if (added > 0) {
          if (rider === this.player && rider.steamers === rider.maxSteamers) {
            this.toast(getMeme('restock'));
          }
        } else {
          this.restockProgress[key] = 0;
          break;
        }
      }
      if (rider.steamers >= rider.maxSteamers) this.restockProgress[key] = 0;
      this.lastSteamers[key] = rider.steamers;
    } else {
      this.restockProgress[key] = Math.max(0, this.restockProgress[key] - dt * 2);
    }
    this.wasInShop[key] = inShop && slow;
  }

  private updateDelivery(rider: Rider, key: 'player' | 'rival', dt: number): void {
    const D = CONFIG.vsAi.delivery;
    const target = this.currentDelivery;
    const d = Math.hypot(rider.position.x - target.x, rider.position.z - target.z);
    if (d <= D.radius && rider.steamers > 0) {
      this.deliveryProgress[key] += dt;
      if (this.deliveryProgress[key] >= D.interval) {
        this.deliveryProgress[key] -= D.interval;
        if (rider.stack.consumeTop()) {
          this.lastSteamers[rider.id] = rider.steamers;
          this.stats[rider.id].deliveries++;
          this.stats[rider.id].score += D.score;
          audio.delivery();
          if (rider === this.player) {
            this.toast(getMeme('deliver', { points: D.score }));
            this.follow.addShake(0.12);
          }
          // Shared drop point: one handover and the drop moves on.
          this.rotateDelivery();
        }
      }
    } else {
      this.deliveryProgress[key] = 0;
    }
  }

  private rotateDelivery(): void {
    const n = this.deliveryPoints.length;
    if (n > 1) {
      let next = this.deliveryIndex;
      while (next === this.deliveryIndex) next = Math.floor(Math.random() * n);
      this.deliveryIndex = next;
    }
    this.deliveryTimer = DELIVERY_ROTATE_SECONDS;
    this.deliveryProgress = { player: 0, rival: 0 };
    this.updateBeacon();
    this.callbacks.onHud(this.buildHud());
  }

  private trackNaturalLoss(rider: Rider, _dt: number): void {
    const before = this.lastSteamers[rider.id];
    const now = rider.steamers;
    if (now < before) {
      // Intentional losses (kicks, throws, deliveries) update lastSteamers in
      // place; only sway/crash tips fall through to here.
      this.stats[rider.id].steamersLost += before - now;
      if (rider === this.player && this.toastCooldown <= 0) {
        this.toast(getMeme('fall', { time: Math.max(0, Math.ceil(this.timeLeft)) }));
        this.toastCooldown = 1.2;
      }
    }
    this.lastSteamers[rider.id] = now;
  }

  // Free bodies from kicks/crashes tumble for a moment, then are retired into
  // hidden slots so the shop can restock them.
  private trackDropped(rider: Rider, dt: number): void {
    for (let i = this.dropped.length - 1; i >= 0; i--) {
      const d = this.dropped[i];
      if (d.rider !== rider) continue;
      d.life -= dt;
      if (d.life <= 0) {
        rider.stack.retire(d.body);
        this.dropped.splice(i, 1);
      }
    }
    for (let slot = rider.steamers; slot < rider.maxSteamers; slot++) {
      const body = rider.stack.bodyAt(slot);
      if (!body || !body.isEnabled()) continue;
      if (this.isProjectileBody(body)) continue;
      if (this.dropped.some((d) => d.body === body)) continue;
      this.dropped.push({ rider, body, life: 1.5 });
    }
  }

  private isProjectileBody(body: RAPIER.RigidBody): boolean {
    for (const p of this.projectiles) if (p.body === body) return true;
    return false;
  }

  get activeProjectiles(): number {
    return this.projectiles.length;
  }

  // ---------- Match flow ----------

  private tickHud(dt: number): void {
    this.hudTimer -= dt;
    if (this.hudTimer > 0) return;
    this.hudTimer = HUD_INTERVAL;
    this.lastHud = this.buildHud();
    this.callbacks.onHud(this.lastHud);
  }

  private buildHud(): MatchHudState {
    const dp = this.currentDelivery;
    const shop = this.stage.shop;
    const pd = Math.hypot(this.player.position.x - shop.x, this.player.position.z - shop.z);
    const inShop = pd >= shop.innerRadius && pd <= shop.outerRadius;
    const dd = Math.hypot(this.player.position.x - dp.x, this.player.position.z - dp.z);
    const inDelivery = dd <= CONFIG.vsAi.delivery.radius;
    let prompt: string;
    if (this.player.steamers >= this.player.maxSteamers) {
      prompt = inDelivery ? 'Handing over hot momos…' : `Deliver to ${dp.label}`;
    } else if (inShop) {
      prompt =
        Math.abs(this.player.speed) <= CONFIG.vsAi.restock.maxSpeed
          ? 'Restocking at Momo Mahal…'
          : 'Slow down to load fresh steamers';
    } else if (this.player.steamers === 0) {
      prompt = 'Empty tray — restock at Momo Mahal';
    } else if (inDelivery) {
      prompt = 'Handing over hot momos…';
    } else {
      prompt = `Deliver to ${dp.label} · restock at Momo Mahal (${this.stage.shop.x}, ${this.stage.shop.z})`;
    }
    void shop;
    return {
      timeLeft: Math.max(0, Math.ceil(this.timeLeft)),
      playerScore: this.stats.player.score,
      rivalScore: this.stats.rival.score,
      playerSteamers: this.player.steamers,
      rivalSteamers: this.rival.steamers,
      maxSteamers: this.player.maxSteamers,
      deliveryLabel: dp.label,
      deliveryLabelNp: dp.labelNp ?? '',
      deliveryX: dp.x,
      deliveryZ: dp.z,
      playerX: this.player.position.x,
      playerZ: this.player.position.z,
      playerYaw: this.player.yaw,
      rivalX: this.rival.position.x,
      rivalZ: this.rival.position.z,
      rivalYaw: this.rival.yaw,
      elapsed: this.elapsed,
      prompt,
      restockProgress: this.restockProgress.player / CONFIG.vsAi.restock.interval,
      deliveryProgress: this.deliveryProgress.player / CONFIG.vsAi.delivery.interval,
      cooldownKick: this.player.cooldowns.kick / CONFIG.vsAi.combat.kick.cooldown,
      cooldownThrow: this.player.cooldowns.throw / CONFIG.vsAi.combat.throw.cooldown,
      cooldownHorn: this.player.cooldowns.horn / CONFIG.vsAi.combat.horn.cooldown,
      inShop,
      inDelivery,
      aiState: this.ai.currentState,
    };
  }

  private finish(): void {
    if (this.finished) return;
    this.finished = true;
    this.simTime = 0;
    const p = this.stats.player.score;
    const r = this.stats.rival.score;
    const outcome = p > r ? 'win' : p < r ? 'lose' : 'draw';
    audio.finish();
    this.callbacks.onResult({
      outcome,
      playerScore: p,
      rivalScore: r,
      timeLeft: this.timeLeft,
      player: { ...this.stats.player },
      rival: { ...this.stats.rival },
      playerSteamers: this.player.steamers,
      rivalSteamers: this.rival.steamers,
    });
  }

  // Test hook: jump the clock forward without waiting two real minutes.
  debugAdvanceClock(seconds: number): void {
    this.timeLeft = Math.max(0, this.timeLeft - seconds);
  }

  private toast(text: string): void {
    if (!text) return;
    this.callbacks.onToast(text);
  }

  // ---------- Delivery beacon / projectile markers ----------

  private buildBeacon(): void {
    const beam = new THREE.Mesh(new THREE.CylinderGeometry(0.78, 1.35, 6.4, 18, 1, true), this.beaconBeamMat);
    beam.position.y = 3.2;
    beam.renderOrder = 2;
    const ring = new THREE.Mesh(new THREE.RingGeometry(2.1, 2.35, 36), this.beaconRingMat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.07;
    ring.renderOrder = 2;
    const gem = new THREE.Mesh(new THREE.OctahedronGeometry(0.46, 0), this.beaconGemMat);
    gem.position.y = 4.5;
    gem.renderOrder = 3;
    this.beacon.add(beam, ring, gem);
    this.beaconGem = gem;
    this.beaconRing = ring;
    this.stage.scene.add(this.beacon);
  }

  private updateBeacon(): void {
    const dp = this.currentDelivery;
    this.beacon.position.set(dp.x, 0, dp.z);
  }

  private updateMarkers(dt: number): void {
    const pulseSpeed = CONFIG.vsAi.projectileMarker.pulseSpeed;
    const pulse = 1 + Math.sin(this.elapsed * pulseSpeed * 2.4) * 0.22;
    this.markerMat.opacity = 0.72 + Math.sin(this.elapsed * pulseSpeed * 2.4 + 0.6) * 0.2;
    for (const p of this.projectiles) {
      const t = p.body.translation();
      p.marker.position.set(t.x, t.y + 0.42, t.z);
      p.marker.rotation.y += dt * 4.2;
      p.marker.rotation.x += dt * 2.4;
      p.marker.scale.setScalar(pulse);
    }
    if (this.beaconGem) {
      this.beaconGem.rotation.y += dt * 2.1;
      this.beaconGem.position.y = 4.4 + Math.sin(this.elapsed * 2.7) * 0.22;
    }
    if (this.beaconRing) {
      const rp = 1 + Math.sin(this.elapsed * 3.1) * 0.06;
      this.beaconRing.scale.setScalar(rp);
    }
    this.beaconBeamMat.opacity = 0.13 + Math.sin(this.elapsed * 3.1) * 0.05;
  }

  // ---------- Impact FX pool ----------

  private buildImpactPool(): void {
    for (let i = 0; i < 6; i++) {
      const material = new THREE.MeshBasicMaterial({
        color: 0xffb000,
        transparent: true,
        opacity: 0,
        side: THREE.DoubleSide,
        depthWrite: false,
      });
      const mesh = new THREE.Mesh(this.impactGeo, material);
      mesh.rotation.x = -Math.PI / 2;
      mesh.visible = false;
      mesh.renderOrder = 3;
      this.stage.scene.add(mesh);
      this.impacts.push({ mesh, material, life: 0, max: 0.3 });
    }
  }

  private spawnImpact(x: number, y: number, z: number, color: number): void {
    let fx = this.impacts.find((i) => i.life <= 0) ?? this.impacts[(Math.random() * this.impacts.length) | 0];
    fx.mesh.position.set(x, y, z);
    fx.mesh.rotation.set(-Math.PI / 2, 0, Math.random() * Math.PI);
    fx.material.color.setHex(color);
    fx.material.opacity = 0.9;
    fx.mesh.visible = true;
    fx.mesh.scale.setScalar(0.4);
    fx.life = fx.max;
  }

  private updateImpacts(dt: number): void {
    for (const fx of this.impacts) {
      if (fx.life <= 0) continue;
      fx.life = Math.max(0, fx.life - dt);
      const t = 1 - fx.life / fx.max;
      fx.mesh.scale.setScalar(0.5 + t * 2.6);
      fx.material.opacity = (1 - t) * 0.9;
      if (fx.life <= 0) fx.mesh.visible = false;
    }
  }
}

export function createVsAiMatch(opts: VsAiMatchOptions): VsAiMatch {
  return new VsAiMatch(opts);
}

