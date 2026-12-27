import * as THREE from 'three';
import { CONFIG } from './config';
import type { Scooter } from './scooter';
import type { CameraStage } from './stage';

export type CameraMode = 'chase' | 'close' | 'top';
const MODES: CameraMode[] = ['chase', 'close', 'top'];

export class FollowCamera {
  private readonly pos = new THREE.Vector3();
  private readonly look = new THREE.Vector3();
  private readonly desiredPos = new THREE.Vector3();
  private readonly desiredLook = new THREE.Vector3();
  private readonly anchor = new THREE.Vector3();
  private readonly dir = new THREE.Vector3();
  private mode: CameraMode = 'chase';
  private fov: number;
  private roll = 0;
  private shakeAmount = 0;
  private shakeTime = 0;
  private readonly shakeOffset = new THREE.Vector3();

  constructor(
    private camera: THREE.PerspectiveCamera,
    private scooter: Scooter,
    private stage: CameraStage,
  ) {
    this.fov = CONFIG.camera.modes.chase.fov;
    camera.fov = this.fov;
    camera.updateProjectionMatrix();
    this.snap();
  }

  get viewMode(): CameraMode {
    return this.mode;
  }

  // C key: chase -> close -> top -> chase.
  cycleMode(): CameraMode {
    this.mode = MODES[(MODES.indexOf(this.mode) + 1) % MODES.length];
    return this.mode;
  }

  // Kick the camera on hits, landings and big deliveries.
  addShake(amount: number): void {
    this.shakeAmount = Math.min(1.4, this.shakeAmount + amount);
  }

  // Jump straight to the current view at its resting angle (spawn / reset).
  snap(): void {
    const P = CONFIG.camera.modes[this.mode];
    this.computeDesired();
    this.pos.copy(this.desiredPos);
    this.look.copy(this.desiredLook);
    this.collide(this.pos);
    this.fov = P.fov;
    this.roll = 0;
    this.shakeAmount = 0;
    this.apply();
    this.stage.updateFades(this.anchor, this.pos, 0);
  }

  update(dt: number): void {
    const C = CONFIG.camera;
    const P = C.modes[this.mode];
    this.computeDesired();

    // Follow with a little lag, then hard-clamp against walls so the camera
    // can never end a frame inside geometry; the clamp releases smoothly as
    // the lagged position eases back out toward desiredPos.
    this.pos.lerp(this.desiredPos, 1 - Math.exp(-C.positionSmooth * dt));
    this.look.lerp(this.desiredLook, 1 - Math.exp(-C.targetSmooth * dt));
    this.collide(this.pos);

    // Speed-based FOV: widen with forward speed, settle back at rest.
    const maxSpeed = CONFIG.scooter.maxSpeed * this.scooter.maxSpeedScale;
    const speedN = Math.min(Math.abs(this.scooter.speed) / maxSpeed, 1);
    const targetFov = P.fov + C.fovSpeedGain * P.fovKick * speedN;
    this.fov += (targetFov - this.fov) * (1 - Math.exp(-C.fovSmooth * dt));

    // Lean into turns from lateral acceleration.
    const targetRoll =
      THREE.MathUtils.clamp(this.scooter.latAccel * C.rollGain, -C.rollMax, C.rollMax) * P.rollScale;
    this.roll += (targetRoll - this.roll) * (1 - Math.exp(-C.rollSmooth * dt));

    this.shakeTime += dt;
    this.shakeAmount *= Math.exp(-7.5 * dt);
    if (this.shakeAmount < 0.002) this.shakeAmount = 0;

    this.apply();
    this.stage.updateFades(this.anchor, this.pos, dt);
  }

  private computeDesired(): void {
    const P = CONFIG.camera.modes[this.mode];
    const s = this.scooter;
    const fx = Math.sin(s.yaw);
    const fz = Math.cos(s.yaw);
    this.desiredPos.set(
      s.position.x - fx * P.distance,
      s.position.y + P.height,
      s.position.z - fz * P.distance,
    );
    this.desiredLook.set(
      s.position.x + fx * P.lookAhead,
      s.position.y + P.lookHeight,
      s.position.z + fz * P.lookAhead,
    );
    // Eye-height pivot used for the wall sweep and the view-blocking test.
    this.anchor.set(
      s.position.x,
      s.position.y + Math.max(P.lookHeight, 1.1) + 0.15,
      s.position.z,
    );
  }

  // Ball-sweep from the scooter's head to the camera against fixed colliders
  // only (houses, landmarks, props); the scooter and cargo are excluded.
  private collide(pos: THREE.Vector3): void {
    const C = CONFIG.camera;
    this.dir.subVectors(pos, this.anchor);
    const len = this.dir.length();
    if (len < 1e-4) return;
    this.dir.multiplyScalar(1 / len);
    const cast = this.stage.castCamera(this.anchor, pos, C.collisionRadius);
    if (!cast.hit) return;
    const allowed = Math.max(0, cast.distance - C.collisionMargin);
    if (allowed < len) pos.copy(this.anchor).addScaledVector(this.dir, allowed);
  }

  private apply(): void {
    this.camera.position.copy(this.pos);
    this.camera.up.set(0, 1, 0);
    if (this.shakeAmount > 0) {
      const s = this.shakeAmount;
      const t = this.shakeTime * 47;
      this.shakeOffset.set(Math.sin(t * 1.3), Math.sin(t * 1.9 + 1.2) * 0.7, Math.cos(t * 1.5));
      this.camera.position.addScaledVector(this.shakeOffset, s);
    }
    this.camera.lookAt(this.look);
    if (this.shakeAmount > 0) this.camera.rotateZ(Math.sin(this.shakeTime * 53) * this.shakeAmount * 0.05);
    if (Math.abs(this.roll) > 1e-5) this.camera.rotateZ(this.roll);
    if (Math.abs(this.camera.fov - this.fov) > 0.001) {
      this.camera.fov = this.fov;
      this.camera.updateProjectionMatrix();
    }
  }
}
