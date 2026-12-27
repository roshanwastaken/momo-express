import RAPIER from '@dimforge/rapier3d-compat';
await RAPIER.init();
export const deg = (r) => (r * 180 / Math.PI);
const wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a));

export const DEFAULTS = {
  mass: 150,
  comY: 0.44, comZ: -0.04,
  inertia: { x: 34, y: 28, z: 14 },
  chassis: { hx: 0.22, hy: 0.3, hz: 0.62, y: 0.48, friction: 0.12, restitution: 0.05 },
  wheelRadius: 0.28, hardY: 0.46, travel: 0.14,
  frontZ: 0.62, rearZ: -0.55,
  stiffness: 180, compression: 14, relaxation: 18, maxForce: 16000,
  frictionSlip: 2.4, sideStiff: 1.0,
  linearDamping: 0.02, angularDamping: 0.35,
  // drive
  maxSpeed: 13, reverseMaxSpeed: 5,
  engineAccel: 4.5, boostAccel: 4.0, boostMaxSpeedScale: 1.36, boostDuration: 2.6, boostRecharge: 5.0, boostMinRelease: 0.18,
  taper: 2.5, brakeDecel: 9.0, reverseAccel: 4.2, coastDecel: 1.8,
  handbrakeDecel: 22, handbrakeSlideDecel: 4.5,
  driftMinSpeed: 3.6, driftRearSide: 0.55, driftRearGrip: 1.35, driftEngineKeep: 0.7,
  maxSteerAngle: 0.50, steerRate: 4.0, steerReturn: 6.0,
  steerHighStart: 4.5, steerHighFactor: 0.30,
  // balance
  assistKp: 150, assistKd: 26, assistI: 22, airKp: 20, airKd: 8,
  targetMaxLean: 0.0, // rad of body lean into turns
  // visual
  visLeanGain: 0.028, visLeanMax: 0.34, visLeanSmooth: 7,
};

export function makeTestWorld() {
  const world = new RAPIER.World({ x: 0, y: -9.81, z: 0 });
  world.timestep = 1 / 60;
  world.createCollider(RAPIER.ColliderDesc.cuboid(200, 0.5, 200).setTranslation(0, -0.5, 0).setFriction(1.0));
  return world;
}

export function addRamp(world, x, z, width, length, height) {
  const hw = width / 2;
  const L = length, H = height;
  const A = [-hw, 0, 0], B = [hw, 0, 0], C = [hw, 0, L], D = [-hw, 0, L], E = [hw, H, L], F = [-hw, H, L];
  const pos = [A, E, B, A, F, E, D, C, E, C, E, F, A, D, F, B, E, C].flat();
  const verts = new Float32Array(pos);
  const idx = new Uint32Array(pos.length / 3);
  for (let i = 0; i < idx.length; i++) idx[i] = i;
  world.createCollider(RAPIER.ColliderDesc.trimesh(verts, idx).setTranslation(x, 0, z).setFriction(1.0));
}

export function makeDrive(world, overrides = {}) {
  const C = { ...DEFAULTS, ...overrides };
  const sag = 9.81 / (2 * C.stiffness);
  C.restLength = C.hardY - C.wheelRadius + sag;
  const body = world.createRigidBody(
    RAPIER.RigidBodyDesc.dynamic().setTranslation(0, 0, 0).setCanSleep(false)
      .setLinearDamping(C.linearDamping).setAngularDamping(C.angularDamping).setCcdEnabled(true)
  );
  world.createCollider(
    RAPIER.ColliderDesc.cuboid(C.chassis.hx, C.chassis.hy, C.chassis.hz)
      .setTranslation(0, C.chassis.y, 0)
      .setMassProperties(C.mass, { x: 0, y: C.comY, z: C.comZ }, C.inertia, { x: 0, y: 0, z: 0, w: 1 })
      .setFriction(C.chassis.friction).setRestitution(C.chassis.restitution),
    body,
  );
  const ctrl = world.createVehicleController(body);
  ctrl.indexUpAxis = 1;
  ctrl.setIndexForwardAxis = 2;
  for (const [i, z] of [[0, C.frontZ], [1, C.rearZ]]) {
    ctrl.addWheel({ x: 0, y: C.hardY, z }, { x: 0, y: -1, z: 0 }, { x: -1, y: 0, z: 0 }, C.restLength, C.wheelRadius);
    ctrl.setWheelSuspensionStiffness(i, C.stiffness);
    ctrl.setWheelSuspensionCompression(i, C.compression);
    ctrl.setWheelSuspensionRelaxation(i, C.relaxation);
    ctrl.setWheelMaxSuspensionTravel(i, C.travel);
    ctrl.setWheelMaxSuspensionForce(i, C.maxForce);
    ctrl.setWheelFrictionSlip(i, C.frictionSlip);
    ctrl.setWheelSideFrictionStiffness(i, C.sideStiff);
    ctrl.setWheelBrake(i, 0);
    ctrl.setWheelEngineForce(i, 0);
    ctrl.setWheelSteering(i, 0);
  }

  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const quatUp = (q) => ({ x: 2 * (q.x * q.y - q.w * q.z), y: 1 - 2 * (q.x * q.x + q.z * q.z), z: 2 * (q.y * q.z + q.w * q.x) });
  const quatFwd = (q) => ({ x: 2 * (q.x * q.z + q.w * q.y), y: 2 * (q.y * q.z - q.w * q.x), z: 1 - 2 * (q.x * q.x + q.y * q.y) });

  const st = {
    C, body, ctrl,
    pos: { x: 0, y: 0, z: 0 }, yaw: 0, speed: 0, latSpeed: 0, slipAngle: 0, grounded: true, wheelContacts: 0,
    boostCharge: 1, boostLocked: false, boosting: false,
    steerAngle: 0, drifting: false, handbrake: false,
    joltForward: 0, landingImpact: 0, latAccel: 0, longAccel: 0, yawRate: 0,
    roll: 0, pitch: 0, rollRate: 0, visLean: 0, airFrames: 0, maxRoll: 0, maxPitch: 0,
    _prevFwd: 0, _prevVx: 0, _prevVz: 0, _prevVy: 0, _prevYaw: 0, _grounded: true,
    reset() {
      body.setTranslation({ x: 0, y: 0.02, z: 0 }, true);
      body.setRotation({ x: 0, y: 0, z: 0, w: 1 }, true);
      body.setLinvel({ x: 0, y: 0, z: 0 }, true);
      body.setAngvel({ x: 0, y: 0, z: 0 }, true);
      st.steerAngle = 0; st.boostCharge = 1; st.boostLocked = false; st.boosting = false;
      for (let i = 0; i < 2; i++) { ctrl.setWheelBrake(i, 0); ctrl.setWheelEngineForce(i, 0); ctrl.setWheelSteering(i, 0); ctrl.setWheelSideFrictionStiffness(i, C.sideStiff); ctrl.setWheelFrictionSlip(i, C.frictionSlip); }
      Object.assign(st, { speed: 0, latSpeed: 0, slipAngle: 0, grounded: true, wheelContacts: 2, drifting: false, handbrake: false, joltForward: 0, landingImpact: 0, latAccel: 0, longAccel: 0, yawRate: 0, roll: 0, pitch: 0, visLean: 0, _prevFwd: 0, _prevVx: 0, _prevVz: 0, _prevVy: 0, _prevYaw: 0, _grounded: true });
    },
    step(input, dt = 1 / 60, maxSpeedScale = 1) {
      const q = body.rotation();
      const up = quatUp(q), fwd = quatFwd(q);
      const v = body.linvel();
      const fl = Math.hypot(fwd.x, fwd.z) || 1;
      const fx = fwd.x / fl, fz = fwd.z / fl;
      const fwdSpeed = v.x * fx + v.z * fz;
      const maxSp = C.maxSpeed * maxSpeedScale;
      // steering: less angle at speed
      const absSp = Math.abs(fwdSpeed);
      const fast = clamp((absSp - C.steerHighStart) / Math.max(0.01, maxSp - C.steerHighStart), 0, 1);
      const angleLimit = C.maxSteerAngle * (1 - (1 - C.steerHighFactor) * fast);
      const steerIn = clamp(input.steer ?? 0, -1, 1);
      const target = steerIn * angleLimit;
      const rate = Math.abs(steerIn) < 0.02 ? C.steerReturn : C.steerRate;
      st.steerAngle += clamp(target - st.steerAngle, -rate * dt, rate * dt);
      // boost
      const throttle = clamp(input.throttle ?? 0, -1, 1);
      const handbrake = !!input.brake;
      const wantBoost = !!input.boost && throttle > 0 && fwdSpeed > -0.5;
      if (st.boostLocked && st.boostCharge >= C.boostMinRelease) st.boostLocked = false;
      const boosting = wantBoost && st.boostCharge > 0 && !st.boostLocked;
      st.boosting = boosting;
      if (boosting) {
        st.boostCharge = Math.max(0, st.boostCharge - dt / C.boostDuration);
        if (st.boostCharge <= 0) st.boostLocked = true;
      } else if (st.boostCharge < 1) {
        st.boostCharge = Math.min(1, st.boostCharge + dt / C.boostRecharge);
      }
      // longitudinal plan
      const speedCap = maxSp * (boosting ? C.boostMaxSpeedScale : 1);
      const drifting = handbrake && fwdSpeed > C.driftMinSpeed && Math.abs(steerIn) > 0.15;
      st.drifting = drifting;
      st.handbrake = handbrake;
      let accel = 0, brakeDecel = 0, rearBrake = 0, frontBrake = 0;
      if (drifting) {
        // Handbrake drift: keep some drive, bleed speed gently, kick the rear.
        accel = throttle > 0 ? throttle * C.engineAccel * C.driftEngineKeep : 0;
        if (throttle < 0) brakeDecel = -throttle * C.brakeDecel;
        rearBrake = C.handbrakeSlideDecel;
      } else if (handbrake) {
        // Straight handbrake: skid to a stop.
        rearBrake = C.handbrakeDecel;
      } else if (throttle > 0) {
        if (fwdSpeed < -0.4) brakeDecel = throttle * C.brakeDecel;
        else {
          const taper = clamp((speedCap - fwdSpeed) / C.taper, 0, 1);
          accel = throttle * (C.engineAccel + (boosting ? C.boostAccel : 0)) * taper;
          if (fwdSpeed > speedCap + 0.25) brakeDecel = C.coastDecel * 1.5;
        }
      } else if (throttle < 0) {
        if (fwdSpeed > 0.4) brakeDecel = -throttle * C.brakeDecel;
        else {
          const taper = clamp((C.reverseMaxSpeed + fwdSpeed) / 1.2, 0, 1);
          accel = throttle * C.reverseAccel * taper;
        }
      } else {
        brakeDecel = Math.abs(fwdSpeed) > 0.12 ? C.coastDecel : 0;
        if (brakeDecel === 0 && Math.abs(fwdSpeed) <= 0.12) brakeDecel = 1.2;
      }
      if (brakeDecel > 0) accel = 0;

      // per-wheel controls
      const force = C.mass * accel / 2;
      const brakeImp = C.mass * brakeDecel * dt;
      for (let i = 0; i < 2; i++) {
        const rear = i === 1;
        ctrl.setWheelEngineForce(i, force);
        ctrl.setWheelBrake(i, rear ? rearBrake * C.mass * dt : frontBrake * C.mass * dt + brakeImp / 2);
        ctrl.setWheelSteering(i, i === 0 ? st.steerAngle : 0);
        ctrl.setWheelSideFrictionStiffness(i, rear && drifting ? C.driftRearSide : C.sideStiff);
        ctrl.setWheelFrictionSlip(i, rear && drifting ? C.driftRearGrip : C.frictionSlip);
      }

      // contact normals
      let contacts = 0, nx = 0, ny = 0, nz = 0;
      for (let i = 0; i < 2; i++) {
        if (ctrl.wheelIsInContact(i)) {
          const cn = ctrl.wheelContactNormal(i);
          if (cn) { nx += cn.x; ny += cn.y; nz += cn.z; contacts++; }
        }
      }
      const grounded = contacts > 0;
      let tux = 0, tuy = 1, tuz = 0;
      if (grounded) { const l = Math.hypot(nx, ny, nz) || 1; tux = nx / l; tuy = ny / l; tuz = nz / l; }
      // balance assist: target up = ground normal (optionally tilted into steer)
      if (C.targetMaxLean > 0 && grounded) {
        // tilt target up toward inside of the turn about flat forward
        const lean = -steerIn * C.targetMaxLean * clamp(absSp / (maxSp * 0.5), 0, 1);
        // rotate target around forward: up' = up cos + (fwd x up) sin ... approximate
        const rx = fz, rz = -fx; // world right? compute left dir
        // left vector (world) for yaw facing (fx,fz): (fz, 0, -fx)
        const lx = fz, lz = -fx;
        tux += lx * -lean; tuz += lz * -lean;
        const l = Math.hypot(tux, tuy, tuz); tux /= l; tuy /= l; tuz /= l;
      }
      const ex = up.y * tuz - up.z * tuy;
      const ey = up.z * tux - up.x * tuz;
      const ez = up.x * tuy - up.y * tux;
      const w = body.angvel();
      const wd = w.x * up.x + w.y * up.y + w.z * up.z;
      const kp = grounded ? C.assistKp : C.airKp;
      const kd = grounded ? C.assistKd : C.airKd;
      const I = C.assistI;
      let tx = (kp * ex - kd * (w.x - up.x * wd)) * I * dt;
      let ty = (kp * ey - kd * (w.y - up.y * wd)) * I * dt * 0.25;
      let tz = (kp * ez - kd * (w.z - up.z * wd)) * I * dt;
      if (up.y < 0.2) {
        // upside-down rescue: torque toward world up around body's forward axis
        tx = -fz * 30 * dt; tz = fx * 30 * dt;
      }
      body.applyTorqueImpulse({ x: tx, y: ty, z: tz }, true);

      ctrl.updateVehicle(dt, RAPIER.QueryFilterFlags.EXCLUDE_DYNAMIC);
      // wheel spin-driven? no
      world.step();

      // ---- after physics ----
      const p = body.translation();
      const q2 = body.rotation();
      const up2 = quatUp(q2), fwd2 = quatFwd(q2);
      const v2 = body.linvel();
      const fl2 = Math.hypot(fwd2.x, fwd2.z) || 1;
      const f2x = fwd2.x / fl2, f2z = fwd2.z / fl2;
      const r2x = f2z, r2z = -f2x; // left in world (yaw positive = left)
      const newFwd = v2.x * f2x + v2.z * f2z;
      const newLat = v2.x * r2x + v2.z * r2z;
      let c2 = 0;
      for (let i = 0; i < 2; i++) if (ctrl.wheelIsInContact(i)) c2++;
      const wasGrounded = st._grounded;
      st.landingImpact = 0;
      if (!wasGrounded && c2 > 0) st.landingImpact = Math.max(0, -st._prevVy);
      if (wasGrounded && c2 === 0) st.airFrames++;
      st._grounded = c2 > 0;
      // readouts
      const dvx = v2.x - st._prevVx, dvz = v2.z - st._prevVz;
      const rawLat = (dvx * r2x + dvz * r2z) / dt;
      const rawLong = (dvx * f2x + dvz * f2z) / dt;
      st.latAccel += (rawLat - st.latAccel) * 0.55;
      st.longAccel += (rawLong - st.longAccel) * 0.55;
      const dvFwd = newFwd - st._prevFwd;
      st.joltForward = dvFwd < -0.85 && brakeDecel < 3 && !drifting && !handbrake ? Math.max(0, -dvFwd - 0.85) : 0;
      const yaw = Math.atan2(f2x, f2z);
      st.yawRate = wrap(yaw - st._prevYaw) / dt;
      st._prevYaw = yaw; st._prevFwd = newFwd; st._prevVx = v2.x; st._prevVz = v2.z; st._prevVy = v2.y;
      st.speed = newFwd; st.latSpeed = newLat; st.yaw = yaw;
      st.slipAngle = Math.atan2(newLat, Math.max(0.01, Math.abs(newFwd)));
      st.pos.x = p.x; st.pos.y = p.y; st.pos.z = p.z; st.vy = v2.y; st.vx = v2.x; st.vz = v2.z;
      st.wheelContacts = c2; st.grounded = c2 > 0;
      // body roll/pitch relative to world
      const pitch = Math.asin(clamp(fwd2.y, -1, 1));
      const roll = Math.atan2(up2.x * f2x + up2.x * f2z, up2.y);
      // proper roll: up2 dotted with left dir (signed)
      const lean = Math.atan2(up2.x * r2x + up2.z * r2z, up2.y); // positive = top toward left? up tilts right... just magnitude
      st.roll = lean;
      st.pitch = pitch;
      st.rollRate = body.angvel().x * f2x + body.angvel().z * f2z;
      st.maxRoll = Math.max(st.maxRoll, Math.abs(lean));
      st.maxPitch = Math.max(st.maxPitch, Math.abs(pitch));
      // visual lean target = latAccel * gain (into turn)
      const visTarget = clamp(st.latAccel * C.visLeanGain, -C.visLeanMax, C.visLeanMax);
      st.visLean += (visTarget - st.visLean) * (1 - Math.exp(-C.visLeanSmooth * dt));
      return st;
    },
  };
  st.reset();
  return st;
}
