import * as THREE from 'three';
import { CONFIG } from './config';
import { RAPIER } from './physics';
import type { Scooter } from './scooter';

const AXIS_X = new THREE.Vector3(1, 0, 0);
const AXIS_Z = new THREE.Vector3(0, 0, 1);

// Steamers ride as a leaning tower on the tray. The lean is a spring-damper
// driven by the tray's acceleration (precise, tunable wobble); whichever
// steamer tips past the detach angle becomes a free Rapier body and tumbles.
export class SteamerStack {
  readonly total = CONFIG.stack.count;

  private attached: number;
  private tx = 0; // lean toward local +X (rad)
  private tz = 0; // lean toward local +Z (rad)
  private vx = 0;
  private vz = 0;

  private readonly groups: THREE.Group[] = [];
  private readonly bodies: RAPIER.RigidBody[] = [];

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

  constructor(physics: RAPIER.World, scene: THREE.Scene, private scooter: Scooter) {
    const S = CONFIG.stack;
    const r = S.radius;
    const h = S.height;

    const basketGeo = new THREE.CylinderGeometry(r * 0.97, r * 0.97, h * 0.72, 14);
    const lidGeo = new THREE.CylinderGeometry(r * 0.82, r * 0.9, h * 0.28, 14);
    const basketMat = new THREE.MeshStandardMaterial({ color: S.colors.basket, roughness: 0.85, flatShading: true });
    const lidMat = new THREE.MeshStandardMaterial({ color: S.colors.lid, roughness: 0.85, flatShading: true });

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
    }

    this.attached = this.total;
    this.reset();
  }

  get remaining(): number {
    return this.attached;
  }

  reset(): void {
    this.attached = this.total;
    this.tx = this.tz = this.vx = this.vz = 0;
    for (const body of this.bodies) body.setEnabled(false);
  }

  // Fixed-step update, call right after the physics step.
  update(dt: number): void {
    if (this.attached === 0) return;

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
    this.tx += this.vx * dt;
    this.tz += this.vz * dt;

    const detachAngle = SW.detachAngle;
    let guard = 0;
    while (Math.hypot(this.tx, this.tz) > detachAngle && this.attached > 0 && guard++ < 3) {
      this.detachTop();
      this.tx *= SW.detachDamp;
      this.tz *= SW.detachDamp;
      this.vx *= SW.detachDamp;
      this.vz *= SW.detachDamp;
    }
    if (this.attached === 0) this.tx = this.tz = this.vx = this.vz = 0;
  }

  // Per rendered frame: attached steamers follow the leaning tower, detached
  // ones follow their Rapier bodies.
  render(): void {
    const sc = this.scooter;
    for (let i = 0; i < this.total; i++) {
      const group = this.groups[i];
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

  private detachTop(): void {
    const i = this.attached - 1;
    const sc = this.scooter;
    this.computeLocalPose(i);

    this.worldPos.copy(this.localPos).applyQuaternion(sc.orientation).add(sc.position);
    this.worldQuat.copy(sc.orientation).multiply(this.qLean);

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

    const body = this.bodies[i];
    body.setEnabled(true);
    body.setTranslation(this.worldPos, true);
    body.setRotation(this.worldQuat, true);
    body.setLinvel(this.worldVel, true);
    body.setAngvel(this.worldOmega, true);
    body.wakeUp();

    this.attached = i;
  }
}
