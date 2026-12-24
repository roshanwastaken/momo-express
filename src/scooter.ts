import * as THREE from 'three';
import { CONFIG } from './config';
import { RAPIER } from './physics';
import { toon } from './palette';
import type { GameWorld } from './world';

const UP = new THREE.Vector3(0, 1, 0);

function moveToward(value: number, target: number, maxDelta: number): number {
  return value < target ? Math.min(value + maxDelta, target) : Math.max(value - maxDelta, target);
}

export class Scooter {
  readonly mesh = new THREE.Group();
  readonly position = new THREE.Vector3(); // ground-contact point
  readonly orientation = new THREE.Quaternion();
  readonly velocity = new THREE.Vector3(); // world velocity of the tray origin
  yaw = 0;
  speed = 0;
  grounded = true;

  // Per-step motion readouts consumed by the steamer stack.
  yawRate = 0;
  latAccel = 0;
  longAccel = 0;
  joltForward = 0; // m/s of sudden forward speed change (crash)
  landingImpact = 0; // m/s vertical landing speed this step (0 if none)

  private velY = 0;
  private readonly body: RAPIER.RigidBody;
  private readonly ray: RAPIER.Ray;
  private readonly forward0 = new THREE.Vector3();
  private readonly forwardWorld = new THREE.Vector3();
  private readonly basisX = new THREE.Vector3();
  private readonly basisY = new THREE.Vector3();
  private readonly basisZ = new THREE.Vector3();
  private readonly basis = new THREE.Matrix4();
  private readonly targetQuat = new THREE.Quaternion();

  constructor(private physics: RAPIER.World, private stage: GameWorld) {
    this.buildMesh();
    this.stage.scene.add(this.mesh);

    const spawn = CONFIG.scooter.spawn;
    this.body = physics.createRigidBody(
      RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(spawn.x, spawn.y, spawn.z),
    );
    this.addTrayColliders();

    this.ray = new RAPIER.Ray({ x: 0, y: 0, z: 0 }, { x: 0, y: -1, z: 0 });
    this.reset();
  }

  reset(): void {
    const spawn = CONFIG.scooter.spawn;
    this.position.set(spawn.x, spawn.y, spawn.z);
    this.yaw = spawn.yaw;
    this.speed = 0;
    this.velY = 0;
    this.grounded = true;
    this.yawRate = 0;
    this.latAccel = 0;
    this.longAccel = 0;
    this.joltForward = 0;
    this.landingImpact = 0;
    this.velocity.set(0, 0, 0);
    this.orientation.setFromAxisAngle(UP, this.yaw);

    this.body.setTranslation(this.position, true);
    this.body.setRotation(this.orientation, true);
    this.body.setNextKinematicTranslation(this.position);
    this.body.setNextKinematicRotation(this.orientation);

    this.mesh.position.copy(this.position);
    this.mesh.quaternion.copy(this.orientation);
  }

  update(dt: number, throttle: number, steer: number, brake: boolean): void {
    const S = CONFIG.scooter;
    const limit = CONFIG.world.yardHalf - S.chaseRadius;
    const speedBefore = this.speed;
    this.joltForward = 0;
    this.landingImpact = 0;

    // --- speed ---
    if (brake) {
      this.speed = moveToward(this.speed, 0, S.handbrakeDecel * dt);
    } else if (throttle > 0) {
      if (this.speed < 0) this.speed = moveToward(this.speed, 0, S.brakeDecel * dt);
      else this.speed = Math.min(S.maxSpeed, this.speed + S.accel * dt);
    } else if (throttle < 0) {
      if (this.speed > 0) this.speed = moveToward(this.speed, 0, S.brakeDecel * dt);
      else this.speed = Math.max(-S.reverseMaxSpeed, this.speed - S.reverseAccel * dt);
    } else {
      this.speed = moveToward(this.speed, 0, S.coastDecel * dt);
    }

    // --- steering: scaled by speed, softer at top speed, flipped in reverse ---
    const speedFactor = Math.min(Math.abs(this.speed) / S.steerFullSpeed, 1);
    const fastBlend = THREE.MathUtils.clamp(
      (Math.abs(this.speed) - S.highSpeedSteerStart) / (S.maxSpeed - S.highSpeedSteerStart),
      0,
      1,
    );
    const highFactor = 1 - (1 - S.highSpeedSteerFactor) * fastBlend;
    const yawRate = steer * S.steerRate * speedFactor * highFactor * Math.sign(this.speed);
    const newYaw = this.yaw + yawRate * dt;

    // --- slopes pull speed back (current facing already follows the ground) ---
    this.basisZ.set(0, 0, 1).applyQuaternion(this.orientation);
    if (this.grounded) this.speed -= S.airGravity * this.basisZ.y * S.slopeSlowdown * dt;

    // --- horizontal move + perimeter wall crash ---
    this.forward0.set(Math.sin(newYaw), 0, Math.cos(newYaw));
    let nx = this.position.x + this.forward0.x * this.speed * dt;
    let nz = this.position.z + this.forward0.z * this.speed * dt;

    let hitWall = false;
    if (nx > limit) { nx = limit; hitWall = true; } else if (nx < -limit) { nx = -limit; hitWall = true; }
    if (nz > limit) { nz = limit; hitWall = true; } else if (nz < -limit) { nz = -limit; hitWall = true; }
    if (hitWall) {
      const before = this.speed;
      this.speed = Math.abs(this.speed) < 0.6 ? 0 : -this.speed * S.wallBounce;
      this.joltForward = before - this.speed;
    }

    // --- ground probe ---
    this.ray.origin.x = nx;
    this.ray.origin.y = this.position.y + S.groundRayStart;
    this.ray.origin.z = nz;
    const hit = this.stage.castGround(this.ray, S.groundRayStart + S.groundScanDistance);

    let groundNormal: THREE.Vector3 | null = null;
    let blocked = false;
    let landedHard = false;

    if (this.grounded) {
      if (!hit) {
        this.grounded = false;
        this.velY = this.basisZ.y * this.speed - S.airGravity * dt;
        this.position.set(nx, this.position.y + this.velY * dt, nz);
      } else if (hit.y - this.position.y > S.maxClimbStep) {
        // Too tall to climb: treat as a wall.
        blocked = true;
        const before = this.speed;
        this.speed = Math.abs(this.speed) < 0.6 ? 0 : -this.speed * S.wallBounce;
        this.joltForward = before - this.speed;
      } else if (this.position.y - hit.y > S.groundSnapDown) {
        // Ground fell away (ramp lip / drop): go airborne carrying ramp launch velocity.
        this.grounded = false;
        this.velY = this.basisZ.y * this.speed;
        this.position.set(
          nx,
          this.position.y + this.velY * dt - 0.5 * S.airGravity * dt * dt,
          nz,
        );
        this.velY -= S.airGravity * dt;
      } else {
        this.position.set(nx, hit.y, nz);
        this.velY = 0;
        groundNormal = hit.normal;
      }
    } else {
      this.velY -= S.airGravity * dt;
      const nextY = this.position.y + this.velY * dt;
      if (hit && this.velY <= 0 && nextY <= hit.y) {
        const impact = -this.velY;
        this.position.set(nx, hit.y, nz);
        this.velY = 0;
        this.grounded = true;
        groundNormal = hit.normal;
        this.landingImpact = impact;
        landedHard = impact > S.landingHardImpact;
        if (landedHard) this.speed *= S.hardLandingSpeedKeep;
      } else {
        this.position.set(nx, nextY, nz);
      }
    }

    if (!blocked) this.yaw = newYaw;

    // --- orientation: follow ground normal on the ground, level out in the air ---
    this.targetQuat.setFromAxisAngle(UP, this.yaw);
    let smooth = S.airTiltSmooth;
    if (groundNormal) {
      this.basisY.copy(groundNormal);
      // local X = groundNormal x flatForward, local Z = X x groundNormal
      this.basisX.crossVectors(this.basisY, this.forward0).normalize();
      this.basisZ.crossVectors(this.basisX, this.basisY);
      this.basis.makeBasis(this.basisX, this.basisY, this.basisZ);
      this.targetQuat.setFromRotationMatrix(this.basis);
      smooth = S.groundTiltSmooth;
    }
    if (!blocked) {
      this.orientation.slerp(this.targetQuat, 1 - Math.exp(-smooth * dt));
    }

    // --- motion readouts for the stack ---
    this.yawRate = blocked ? 0 : yawRate;
    this.latAccel = this.speed * this.yawRate;
    this.longAccel = (this.speed - speedBefore) / dt;
    if (this.grounded) {
      this.forwardWorld.set(0, 0, 1).applyQuaternion(this.orientation);
      this.velocity.copy(this.forwardWorld).multiplyScalar(this.speed);
    } else {
      this.velocity.set(this.forward0.x * this.speed, this.velY, this.forward0.z * this.speed);
    }

    // --- drive the kinematic tray + visuals ---
    this.body.setNextKinematicTranslation(this.position);
    this.body.setNextKinematicRotation(this.orientation);
    this.mesh.position.copy(this.position);
    this.mesh.quaternion.copy(this.orientation);
  }

  private addTrayColliders(): void {
    const tray = CONFIG.scooter.tray;
    const outerX = tray.innerHalfWidth + tray.rimThickness;
    const outerZ = tray.innerHalfLength + tray.rimThickness;
    const rimY = tray.floorTopY + tray.rimHeight / 2;
    const rimZ = tray.centerZ + tray.innerHalfLength + tray.rimThickness / 2;

    const add = (hx: number, hy: number, hz: number, x: number, y: number, z: number) => {
      const desc = RAPIER.ColliderDesc.cuboid(hx, hy, hz)
        .setTranslation(x, y, z)
        .setFriction(tray.friction);
      this.physics.createCollider(desc, this.body);
    };

    add(outerX, tray.floorThickness / 2, outerZ, 0, tray.floorTopY - tray.floorThickness / 2, tray.centerZ);
    add(outerX, tray.rimHeight / 2, tray.rimThickness / 2, 0, rimY, rimZ);
    add(outerX, tray.rimHeight / 2, tray.rimThickness / 2, 0, rimY, 2 * tray.centerZ - rimZ);
    add(tray.rimThickness / 2, tray.rimHeight / 2, tray.innerHalfLength, tray.innerHalfWidth + tray.rimThickness / 2, rimY, tray.centerZ);
    add(tray.rimThickness / 2, tray.rimHeight / 2, tray.innerHalfLength, -(tray.innerHalfWidth + tray.rimThickness / 2), rimY, tray.centerZ);
  }

  private buildMesh(): void {
    const C = CONFIG.scooter.colors;
    const T = CONFIG.scooter.tray;
    const materials = new Map<number, THREE.MeshToonMaterial>();
    const mat = (color: number) => {
      let m = materials.get(color);
      if (!m) {
        m = toon(color);
        materials.set(color, m);
      }
      return m;
    };

    const addBox = (
      w: number, h: number, d: number, color: number,
      x: number, y: number, z: number, rotX = 0,
    ) => {
      const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat(color));
      mesh.position.set(x, y, z);
      mesh.rotation.x = rotX;
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      this.mesh.add(mesh);
      return mesh;
    };

    const addWheel = (z: number) => {
      const tire = new THREE.Mesh(new THREE.CylinderGeometry(0.28, 0.28, 0.14, 16), mat(C.tire));
      tire.rotation.z = Math.PI / 2;
      tire.position.set(0, 0.28, z);
      tire.castShadow = true;
      this.mesh.add(tire);
      const hub = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, 0.155, 10), mat(C.hub));
      hub.rotation.z = Math.PI / 2;
      hub.position.set(0, 0.28, z);
      this.mesh.add(hub);
    };

    // Deck, body, seat, steering column, handlebar, headlight, fork
    addBox(0.42, 0.1, 1.15, C.deck, 0, 0.43, 0.05);
    addBox(0.38, 0.26, 0.3, C.body, 0, 0.6, -0.4);
    addBox(0.34, 0.12, 0.55, C.seat, 0, 0.79, -0.14);
    addBox(0.1, 0.72, 0.1, C.body, 0, 0.82, 0.56, -0.22);
    addBox(0.66, 0.07, 0.07, C.deck, 0, 1.15, 0.48);
    addBox(0.14, 0.42, 0.08, C.metal, 0, 0.5, 0.6);

    const headlight = new THREE.Mesh(
      new THREE.SphereGeometry(0.09, 10, 8),
      toon(C.light, { emissive: C.light, emissiveIntensity: 1.4 }),
    );
    headlight.position.set(0, 1.02, 0.62);
    this.mesh.add(headlight);

    addWheel(0.62);
    addWheel(-0.55);

    // Rear tray: support, floor, four rims (visuals mirror the colliders)
    const outerX = T.innerHalfWidth + T.rimThickness;
    const outerZ = T.innerHalfLength + T.rimThickness;
    addBox(0.36, 0.36, 0.36, C.deck, 0, 0.64, T.centerZ);
    addBox(outerX * 2, T.floorThickness, outerZ * 2, C.tray, 0, T.floorTopY - T.floorThickness / 2, T.centerZ);

    const rimY = T.floorTopY + T.rimHeight / 2;
    const rimZ = T.centerZ + T.innerHalfLength + T.rimThickness / 2;
    addBox(outerX * 2, T.rimHeight, T.rimThickness, C.tray, 0, rimY, rimZ);
    addBox(outerX * 2, T.rimHeight, T.rimThickness, C.tray, 0, rimY, 2 * T.centerZ - rimZ);
    addBox(T.rimThickness, T.rimHeight, T.innerHalfLength * 2, C.tray, outerX - T.rimThickness / 2, rimY, T.centerZ);
    addBox(T.rimThickness, T.rimHeight, T.innerHalfLength * 2, C.tray, -(outerX - T.rimThickness / 2), rimY, T.centerZ);
  }
}
