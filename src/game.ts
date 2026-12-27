import * as THREE from 'three';
import { CONFIG } from './config';
import { createPhysicsWorld, RAPIER } from './physics';
import { GameWorld } from './world';
import { Scooter } from './scooter';
import { SteamerStack } from './stack';
import { FollowCamera } from './camera';
import { Input } from './input';

export class Game {
  readonly scene: THREE.Scene;

  private readonly physics: RAPIER.World;
  private readonly stage: GameWorld;
  private readonly scooter: Scooter;
  private readonly stack: SteamerStack;
  private readonly follow: FollowCamera;
  private readonly input = new Input();
  private readonly hud: HTMLElement;
  private lastRemaining = -1;
  private elapsed = 0;

  constructor(camera: THREE.PerspectiveCamera) {
    this.physics = createPhysicsWorld(CONFIG.physics.fixedDt, CONFIG.physics.gravity);
    this.stage = new GameWorld(this.physics);
    this.scene = this.stage.scene;
    this.scooter = new Scooter(this.physics, this.stage);
    this.stack = new SteamerStack(this.physics, this.scene, this.scooter);
    this.follow = new FollowCamera(camera, this.scooter, this.stage);
    this.hud = document.getElementById('steamers') as HTMLElement;
    this.updateHud(true);
  }

  get ready(): Promise<void> {
    return this.stage.ready;
  }

  setInputEnabled(enabled: boolean): void {
    this.input.setEnabled(enabled);
  }

  clearInput(): void {
    this.input.clear();
  }

  // Advance street life without stepping gameplay (debug camera snapshots).
  stageTick(dt: number): void {
    this.elapsed += dt;
    this.stack.render();
    this.stage.update(this.scooter.position, dt, this.elapsed);
  }

  // One fixed 60 Hz simulation step.
  fixedUpdate(dt: number): void {
    if (this.input.consumePressed('KeyR')) this.reset();
    if (this.input.consumePressed('KeyC')) this.follow.cycleMode();

    this.scooter.update(dt, this.input.throttle, this.input.steer, this.input.brake);
    this.physics.step();
    this.stack.update(dt);
    this.input.endStep();
    this.updateHud(false);
  }

  // Per rendered frame: visuals, lights, camera.
  render(dt: number): void {
    this.elapsed += dt;
    this.stack.render();
    this.stage.update(this.scooter.position, dt, this.elapsed);
    this.follow.update(dt);
  }

  dispose(): void {
    this.input.setEnabled(false);
    this.stack.dispose(this.physics);
    this.scooter.dispose();
    this.stage.dispose();
    this.physics.free();
  }

  reset(): void {
    this.scooter.reset();
    this.stack.reset();
    this.follow.snap();
    this.updateHud(true);
  }

  private updateHud(force: boolean): void {
    const n = this.stack.remaining;
    if (!force && n === this.lastRemaining) return;
    this.lastRemaining = n;
    this.hud.innerHTML = `<span>${n}</span> / ${this.stack.total} <small>steamers</small>`;
  }
}
