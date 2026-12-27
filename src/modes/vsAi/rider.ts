import type * as THREE from 'three';
import type { RAPIER } from '../../physics';
import type { BoundsRect, MapStage, SpawnPoint } from '../../stage';
import type { RiderAction, RiderInput } from '../../riderInput';
import { Scooter, type ScooterColors } from '../../scooter';
import { SteamerStack } from '../../stack';

export type RiderId = 'player' | 'rival';

export interface CooldownState {
  kick: number;
  throw: number;
  horn: number;
}

export interface RiderOptions {
  id: RiderId;
  name: string;
  physics: RAPIER.World;
  stage: MapStage;
  spawn: SpawnPoint;
  bounds: BoundsRect[];
  colors?: Partial<ScooterColors>;
  input: RiderInput;
  maxSteamers: number;
  maxSpeedScale?: number;
}

// One racer on the street: scooter + steamer tower + input adapter + shared
// action cooldowns. Both the player and the AI rival are the exact same class.
export class Rider {
  readonly id: RiderId;
  readonly name: string;
  readonly scooter: Scooter;
  readonly stack: SteamerStack;
  readonly input: RiderInput;
  readonly cooldowns: CooldownState = { kick: 0, throw: 0, horn: 0 };

  // Short grace window after being hit so one kick cannot drain a whole stack.
  invulnerable = 0;
  lastHitBy: RiderId | null = null;

  private readonly physics: RAPIER.World;
  private readonly baseSpeedScale: number;

  constructor(opts: RiderOptions) {
    this.id = opts.id;
    this.name = opts.name;
    this.physics = opts.physics;
    this.input = opts.input;
    this.baseSpeedScale = opts.maxSpeedScale ?? 1;
    this.scooter = new Scooter(opts.physics, opts.stage, {
      spawn: opts.spawn,
      bounds: opts.bounds,
      colors: opts.colors,
      maxSpeedScale: this.baseSpeedScale,
    });
    this.stack = new SteamerStack(opts.physics, opts.stage.scene, this.scooter, opts.maxSteamers);
  }

  get position(): THREE.Vector3 {
    return this.scooter.position;
  }

  get yaw(): number {
    return this.scooter.yaw;
  }

  get speed(): number {
    return this.scooter.speed;
  }

  get steamers(): number {
    return this.stack.remaining;
  }

  get maxSteamers(): number {
    return this.stack.total;
  }

  forwardX(): number {
    return Math.sin(this.scooter.yaw);
  }

  forwardZ(): number {
    return Math.cos(this.scooter.yaw);
  }

  setSpeedScale(scale: number): void {
    this.scooter.maxSpeedScale = scale;
  }

  resetSpeedScale(): void {
    this.scooter.maxSpeedScale = this.baseSpeedScale;
  }

  canUse(action: RiderAction): boolean {
    if (action === 'kickLeft' || action === 'kickRight') return this.cooldowns.kick <= 0;
    if (action === 'throwMomo') return this.cooldowns.throw <= 0;
    return this.cooldowns.horn <= 0;
  }

  startCooldown(action: RiderAction, duration: number): void {
    if (action === 'kickLeft' || action === 'kickRight') this.cooldowns.kick = duration;
    else if (action === 'throwMomo') this.cooldowns.throw = duration;
    else this.cooldowns.horn = duration;
  }

  tick(dt: number): void {
    this.cooldowns.kick = Math.max(0, this.cooldowns.kick - dt);
    this.cooldowns.throw = Math.max(0, this.cooldowns.throw - dt);
    this.cooldowns.horn = Math.max(0, this.cooldowns.horn - dt);
    this.invulnerable = Math.max(0, this.invulnerable - dt);
  }

  stepScooter(dt: number): void {
    this.scooter.update(dt, this.input.throttle, this.input.steer, this.input.brake);
  }

  afterPhysics(dt: number): void {
    this.stack.update(dt);
  }

  render(): void {
    this.stack.render();
  }

  reset(): void {
    this.scooter.reset();
    this.stack.reset();
    this.cooldowns.kick = 0;
    this.cooldowns.throw = 0;
    this.cooldowns.horn = 0;
    this.invulnerable = 0;
    this.lastHitBy = null;
  }

  // Teleport a stuck AI rider back onto a waypoint without wiping its cargo.
  teleportTo(x: number, z: number, yaw: number): void {
    this.scooter.teleport(x, z, yaw);
  }

  dispose(): void {
    this.stack.dispose(this.physics);
    this.scooter.dispose();
  }
}
