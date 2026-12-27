import * as THREE from 'three';
import { CONFIG } from './config';
import { RAPIER } from './physics';
import type { Scooter } from './scooter';

const AXIS_X = new THREE.Vector3(1, 0, 0);
const AXIS_Z = new THREE.Vector3(0, 0, 1);

export interface DetachedSteamer {
  index: number;
  position: THREE.Vector3;
  quaternion: THREE.Quaternion;
  body: RAPIER.RigidBody;
}

// Steamer geometry and materials are shared by every rider's stack.
let sharedAssets: {
  basketGeo: THREE.BufferGeometry;
  lidGeo: THREE.BufferGeometry;
  basketMat: THREE.MeshStandardMaterial;
  lidMat: THREE.MeshStandardMaterial;
} | null = null;

const sharedAssetSet = new Set<THREE.BufferGeometry>();

function getSharedAssets() {
  if (sharedAssets) return sharedAssets;
  const S = CONFIG.stack;
  const r = S.radius;
  const h = S.height;
  const basketGeo = new THREE.CylinderGeometry(r * 0.97, r * 0.97, h * 0.72, 14);
  const lidGeo = new THREE.CylinderGeometry(r * 0.82, r * 0.9, h * 0.28, 14);
  sharedAssetSet.add(basketGeo);
  sharedAssetSet.add(lidGeo);
  sharedAssets = {
    basketGeo,
    lidGeo,
    basketMat: new THREE.MeshStandardMaterial({ color: S.colors.basket, roughness: 0.85, flatShading: true }),
    lidMat: new THREE.MeshStandardMaterial({ color: S.colors.lid, roughness: 0.85, flatShading: true }),
  };
  return sharedAssets;
}

export function isSharedSteamerGeometry(geo: THREE.BufferGeometry): boolean {
  return sharedAssetSet.has(geo);
}

// Steamers ride as a leaning tower on the tray. The lean is a spring-damper
// driven by the tray's acceleration (precise, tunable wobble); whichever
// steamer tips past the detach angle becomes a free Rapier body and tumbles.
export class SteamerStack {
  readonly total: number;

  private attached: number;
  private tx = 0; // lean toward local +X (rad)
  private tz = 0; // lean toward local +Z (rad)
  private vx = 0;
  private vz = 0;
  private restoredPulse = 0;

  private readonly groups: THREE.Group[] = [];
  private readonly bodies: RAPIER.RigidBody[] = [];
  private readonly hidden: boolean[] = [];
  private disposed = false;

  private readonly invQuat = new THREE.Quaternion();
  private readonly qLean = new THREE.Quaternion();
  private readonly qPitch = new THREE.Quaternion();
  private readonly qRoll = new THREE.Quaternion();
  private readonly gLocal = new THREE.Vector3();
  private readonly pivotLocal = new THREE.Vector3();
  private readonly localOffset = new THREE.Vector3();
  private readonly localPos = new THREE.Vector3();
  private readonly worldPos = new THREE.Vector3();
  private readonly worldQuat = new THREE.Quaternion();
  private readonly worldVel = new THREE.Vector3();
  private readonly worldOmega = new THREE.Vector3();
  private readonly r = new THREE.Vector3();
  private readonly tmp = new THREE.Vector3();

  constructor(physics: RAPIER.World, scene: THREE.Scene, private scooter: Scooter, count = CONFIG.stack.count) {
    const S = CONFIG.stack;
    const r = S.radius;
    const h = S.height;
    this.total = count;
    const { basketGeo, lidGeo, basketMat, lidMat } = getSharedAssets();

    for (let i = 0; i < this.total; i++) {
      const group = new THREE.Group();
      const basket = new THREE.Mesh(basketGeo, basketMat);
      basket.position.y = -h * 0.14;
      const lid = new THREE.Mesh(lidGeo, lidMat);
      lid.position.y = h * 0.36;
      for (const part of [basket, lid]) {
        part.castShadow = true;
        part.receiveShadow = true;
        group.add(part);
      }
      scene.add(group);
      this.groups.push(group);

      // Free-flight body, parked (disabled) until this steamer tips off.
      const desc = RAPIER.RigidBodyDesc.dynamic()
        .setLinearDamping(S.linearDamping)
        .setAngularDamping(S.angularDamping)
        .setCcdEnabled(true)
        .setEnabled(false);
      const body = physics.createRigidBody(desc);
      const collider = RAPIER.ColliderDesc.cylinder(h / 2, r)
        .setDensity(S.density)
        .setFriction(S.friction)
        .setRestitution(S.restitution);
      physics.createCollider(collider, body);
      this.bodies.push(body);
      this.hidden.push(false);
    }

    this.attached = this.total;
    this.reset();
  }

  get remaining(): number {
    return this.attached;
  }

  get max(): number {
    return this.total;
  }

  get leanAngle(): number {
    return Math.hypot(this.tx, this.tz);
  }

  reset(): void {
    this.attached = this.total;
    this.tx = this.tz = this.vx = this.vz = 0;
    this.restoredPulse = 0;
    for (let i = 0; i < this.total; i++) {
      this.bodies[i].setEnabled(false);
      this.hidden[i] = false;
      this.groups[i].visible = true;
    }
  }

  // Restore up to `n` steamers on the tray (restock at the central shop or
  // fresh spawn). Consumed slots are reused first; tipped-off/free bodies can
  // be reclaimed when `isReclaimable` allows it. Returns how many were added.
  add(n: number, isReclaimable?: (body: RAPIER.RigidBody) => boolean): number {
    let added = 0;
    while (added < n && this.attached < this.total) {
      const slot = this.attached;
      let pick = -1;
      // Prefer already-consumed slots, then (optionally) reclaimed free ones.
      for (let j = slot; j < this.total; j++) {
        if (this.hidden[j]) {
          pick = j;
          break;
        }
      }
      if (pick < 0 && isReclaimable) {
        for (let j = slot; j < this.total; j++) {
          if (isReclaimable(this.bodies[j])) {
            pick = j;
            break;
          }
        }
      }
      if (pick < 0) break;
      if (pick !== slot) {
        const b = this.bodies[slot];
        this.bodies[slot] = this.bodies[pick];
        this.bodies[pick] = b;
        const g = this.groups[slot];
        this.groups[slot] = this.groups[pick];
        this.groups[pick] = g;
        const h = this.hidden[slot];
        this.hidden[slot] = this.hidden[pick];
        this.hidden[pick] = h;
      }
      this.bodies[slot].setEnabled(false);
      this.hidden[slot] = false;
      this.groups[slot].visible = true;
      this.attached++;
      added++;
    }
    if (added > 0) {
      this.restoredPulse = 1;
      this.vx *= 0.4;
      this.vz *= 0.4;
    }
    return added;
  }

  // Remove the top steamer from the tray as a delivered/handed-over momo:
  // it disappears instead of tumbling. Returns true if one was consumed.
  consumeTop(): boolean {
    if (this.attached <= 0) return false;
    const i = this.attached - 1;
    this.attached = i;
    this.bodies[i].setEnabled(false);
    this.hidden[i] = true;
    this.groups[i].visible = false;
    return true;
  }

  // Retire a detached body (thrown projectile hit / expired) so it can be
  // restocked later. Returns true if the body belonged to this stack.
  retire(body: RAPIER.RigidBody): boolean {
    const idx = this.bodies.indexOf(body);
    if (idx < 0 || idx < this.attached) return false;
    body.setEnabled(false);
    this.hidden[idx] = true;
    this.groups[idx].visible = false;
    return true;
  }

  // Instantly reclaim every free body back onto the tray (mode reset).
  refillAll(): void {
    this.attached = 0;
    for (let i = 0; i < this.total; i++) {
      this.hidden[i] = true;
      this.bodies[i].setEnabled(false);
      this.groups[i].visible = false;
    }
    this.tx = this.tz = this.vx = this.vz = 0;
    this.restoredPulse = 0;
    this.add(this.total);
  }

  isFree(index: number): boolean {
    return index >= this.attached && index < this.total;
  }

  bodyAt(index: number): RAPIER.RigidBody | null {
    return this.bodies[index] ?? null;
  }

  // Find which stack slot currently owns a detached body.
  slotOf(body: RAPIER.RigidBody): number {
    return this.bodies.indexOf(body);
  }

  // Add an angular kick to the tower (hits, landings, bragging rights).
  jolt(ax: number, az: number): void {
    this.vx += ax;
    this.vz += az;
  }

  // Knock the top steamer off with normal scooter momentum (kick / crash).
  loseTop(): DetachedSteamer | null {
    if (this.attached <= 0) return null;
    const i = this.attached - 1;
    const result = this.detachAt(i);
    this.tx *= CONFIG.stack.sway.detachDamp;
    this.tz *= CONFIG.stack.sway.detachDamp;
    this.vx = this.vx * CONFIG.stack.sway.detachDamp + 1.4;
    this.vz = this.vz * CONFIG.stack.sway.detachDamp;
    return result;
  }

  // Launch the top steamer forward as a thrown projectile. Throwing the last
  // steamer is allowed (the rider just ends up empty-handed).
  throwTop(forwardX: number, forwardZ: number, speed: number, lift: number, inherit = 0): DetachedSteamer | null {
    if (this.attached <= 0) return null;
    const i = this.attached - 1;
    const sc = this.scooter;
    const axis = new THREE.Vector3(0, 1, 0);
    const vel = new THREE.Vector3(
      forwardX * speed + sc.velocity.x * inherit,
      lift,
      forwardZ * speed + sc.velocity.z * inherit,
    );
    const omega = new THREE.Vector3(5.5, 1.2, -4.2).applyAxisAngle(axis, Math.atan2(forwardX, forwardZ));
    const result = this.detachAt(i, vel, omega);
    this.tx *= 0.6;
    this.tz *= 0.6;
    return result;
  }

  // Fixed-step update, call right after the physics step.
  update(dt: number): void {
    if (this.attached === 0) {
      this.tx = this.tz = this.vx = this.vz = 0;
      return;
    }

    const SW = CONFIG.stack.sway;
    const sc = this.scooter;

    // Pseudo-acceleration felt in the tray frame = local gravity - scooter accel.
    this.invQuat.copy(sc.orientation).invert();
    this.gLocal.set(0, -CONFIG.physics.gravity, 0).applyQuaternion(this.invQuat);
    const clamp = (v: number) => Math.min(SW.accelClamp, Math.max(-SW.accelClamp, v));
    const driveX = clamp(this.gLocal.x - sc.latAccel) * SW.tiltGain;
    const driveZ = clamp(this.gLocal.z - sc.longAccel) * SW.tiltGain;

    const r2 = this.tx * this.tx + this.tz * this.tz;
    const factor = SW.stiffness * (1 - r2 / (SW.thetaCrit * SW.thetaCrit));
    this.vx += (-factor * this.tx - SW.damping * this.vx + driveX) * dt;
    this.vz += (-factor * this.tz - SW.damping * this.vz + driveZ) * dt;
    // Crashes and landings kick the lean.
    this.vz += sc.joltForward * SW.joltGain + sc.landingImpact * SW.landingJoltGain;
    if (this.restoredPulse > 0) {
      this.restoredPulse = Math.max(0, this.restoredPulse - dt * 3);
      this.vx += Math.sin(this.restoredPulse * 18) * 0.6 * dt;
    }
    this.tx += this.vx * dt;
    this.tz += this.vz * dt;

    const detachAngle = SW.detachAngle;
    let guard = 0;
    while (Math.hypot(this.tx, this.tz) > detachAngle && this.attached > 0 && guard++ < 3) {
      this.loseTop();
    }
    if (this.attached === 0) this.tx = this.tz = this.vx = this.vz = 0;
  }

  // Per rendered frame: attached steamers follow the leaning tower, detached
  // ones follow their Rapier bodies.
  render(): void {
    if (this.disposed) return;
    const sc = this.scooter;
    for (let i = 0; i < this.total; i++) {
      const group = this.groups[i];
      if (this.hidden[i]) {
        group.visible = false;
        continue;
      }
      group.visible = true;
      if (i < this.attached) {
        this.computeLocalPose(i);
        group.position.copy(this.localPos).applyQuaternion(sc.orientation).add(sc.position);
        group.quaternion.copy(sc.orientation).multiply(this.qLean);
      } else {
        const t = this.bodies[i].translation();
        const q = this.bodies[i].rotation();
        group.position.set(t.x, t.y, t.z);
        group.quaternion.set(q.x, q.y, q.z, q.w);
      }
    }
  }

  dispose(physics: RAPIER.World): void {
    if (this.disposed) return;
    this.disposed = true;
    for (const group of this.groups) group.removeFromParent();
    for (const body of this.bodies) physics.removeRigidBody(body);
    this.groups.length = 0;
    this.bodies.length = 0;
  }

  // Lean rotation (tray-local) for the current tilt state.
  private updateLeanQuat(): void {
    this.qRoll.setFromAxisAngle(AXIS_Z, -this.tx);
    this.qPitch.setFromAxisAngle(AXIS_X, this.tz);
    this.qLean.copy(this.qPitch).multiply(this.qRoll);
  }

  // Tray-local centre of attached steamer i, plus this.qLean.
  private computeLocalPose(i: number): void {
    const tray = CONFIG.scooter.tray;
    const S = CONFIG.stack;
    this.updateLeanQuat();
    const tilt = Math.hypot(this.tx, this.tz);
    // As the tower rolls onto its rim, its base rises a little.
    const lift = S.radius * Math.sin(Math.min(tilt, Math.PI / 2));
    this.pivotLocal.set(0, tray.floorTopY + lift, tray.centerZ);
    const dy = S.height / 2 + S.gap + i * (S.height + S.gap);
    this.localOffset.set(0, dy, 0).applyQuaternion(this.qLean);
    this.localPos.copy(this.pivotLocal).add(this.localOffset);
  }

  private detachAt(
    i: number,
    velocityOverride?: THREE.Vector3,
    omegaOverride?: THREE.Vector3,
  ): DetachedSteamer {
    const sc = this.scooter;
    this.computeLocalPose(i);

    this.worldPos.copy(this.localPos).applyQuaternion(sc.orientation).add(sc.position);
    this.worldQuat.copy(sc.orientation).multiply(this.qLean);

    if (velocityOverride) {
      this.worldVel.copy(velocityOverride);
      this.worldOmega.copy(omegaOverride ?? this.worldOmega.set(0, 0, 0));
    } else {
      // Velocity at the steamer's centre: scooter translation + scooter yaw spin
      // + the leaning tower's own angular velocity.
      this.r.copy(this.localOffset).applyQuaternion(sc.orientation); // world sway arm
      this.worldOmega.set(this.vz, 0, -this.vx).applyQuaternion(sc.orientation);
      this.tmp.crossVectors(this.worldOmega, this.r);
      this.worldVel.copy(sc.velocity).add(this.tmp);

      this.r.copy(this.worldPos).sub(sc.position);
      this.worldVel.x += sc.yawRate * this.r.z;
      this.worldVel.z -= sc.yawRate * this.r.x;
      this.worldOmega.y += sc.yawRate;
    }

    const body = this.bodies[i];
    body.setEnabled(true);
    body.setTranslation(this.worldPos, true);
    body.setRotation(this.worldQuat, true);
    body.setLinvel(this.worldVel, true);
    body.setAngvel(this.worldOmega, true);
    body.wakeUp();

    this.attached = i;
    return {
      index: i,
      position: this.worldPos.clone(),
      quaternion: this.worldQuat.clone(),
      body,
    };
  }
}
