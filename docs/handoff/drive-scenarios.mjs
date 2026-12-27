// Standalone tuning harness for the Rapier DynamicRayCastVehicleController
// scooter prototype. Run from the repo root after `npm install`:
//   node docs/handoff/drive-scenarios.mjs [idle|accel|steer|drift|ramp|reverse|wall|all]
// It imports the vehicle model from ./vehicle-proto.mjs and prints per-scenario
// summaries plus optional traces. Not part of the Vite build.
import RAPIER from '@dimforge/rapier3d-compat';
import { makeTestWorld, makeDrive, addRamp, deg } from './vehicle-proto.mjs';

function run(name, inputFn, steps, overrides = {}, opts = {}) {
  const world = makeTestWorld();
  if (opts.ramp) addRamp(world, 0, opts.ramp.z, opts.ramp.w ?? 4.6, opts.ramp.l ?? 9, opts.ramp.h ?? 1.7);
  if (opts.wallX !== undefined) {
    world.createCollider(RAPIER.ColliderDesc.cuboid(0.4, 1.5, 40).setTranslation(opts.wallX, 1.5, 0));
  }
  if (opts.wallZ !== undefined) {
    world.createCollider(RAPIER.ColliderDesc.cuboid(30, 1.5, 0.4).setTranslation(0, 1.5, opts.wallZ));
  }
  const d = makeDrive(world, overrides);
  const sum = { maxSpd: 0, maxRoll: 0, maxPitch: 0, maxSlip: 0, maxY: -9, minY: 9, maxJolt: 0, maxLand: 0, maxLat: 0 };
  let line = '';
  for (let k = 0; k < steps; k++) {
    const t = k / 60;
    const inp = inputFn(t, d) ?? {};
    d.step(inp);
    sum.maxSpd = Math.max(sum.maxSpd, Math.abs(d.speed));
    sum.maxRoll = Math.max(sum.maxRoll, Math.abs(d.roll));
    sum.maxPitch = Math.max(sum.maxPitch, Math.abs(d.pitch));
    sum.maxSlip = Math.max(sum.maxSlip, Math.abs(d.slipAngle));
    sum.maxY = Math.max(sum.maxY, d.pos.y);
    sum.minY = Math.min(sum.minY, d.pos.y);
    sum.maxJolt = Math.max(sum.maxJolt, d.joltForward);
    sum.maxLand = Math.max(sum.maxLand, d.landingImpact);
    sum.maxLat = Math.max(sum.maxLat, Math.abs(d.latAccel));
    if (opts.trace && k % opts.trace === 0) {
      line += ` [${t.toFixed(2)} p(${d.pos.x.toFixed(1)},${d.pos.y.toFixed(2)},${d.pos.z.toFixed(1)}) yaw${deg(d.yaw).toFixed(0)} s${d.speed.toFixed(1)} sl${deg(d.slipAngle).toFixed(0)} r${deg(d.roll).toFixed(0)} p${deg(d.pitch).toFixed(0)} w${d.wheelContacts}${d.boosting ? 'B' : ''}${d.drifting ? 'D' : ''} l${d.landingImpact.toFixed(1)}]`;
    }
  }
  console.log(
    `${name.padEnd(30)} spd=${sum.maxSpd.toFixed(1)}(${(sum.maxSpd * 3.6).toFixed(0)}k) roll=${deg(sum.maxRoll).toFixed(1)}° pitch=${deg(sum.maxPitch).toFixed(1)}° slip=${deg(sum.maxSlip).toFixed(0)}° lat=${sum.maxLat.toFixed(1)} y=[${sum.minY.toFixed(2)},${sum.maxY.toFixed(2)}] jolt=${sum.maxJolt.toFixed(1)} land=${sum.maxLand.toFixed(1)} endPos=(${d.pos.x.toFixed(1)},${d.pos.z.toFixed(1)}) yaw=${deg(d.yaw).toFixed(0)}`,
  );
  if (line) console.log('   ' + line);
  return { d, sum };
}

const which = process.argv[2] ?? 'all';
if (which === 'all' || which === 'idle') {
  run('idle 10s', () => ({}), 600);
}
if (which === 'all' || which === 'accel') {
  run('straight accel 8s', () => ({ throttle: 1 }), 480, {}, { trace: 60 });
  run('boost 0.5-4.5s', (t) => ({ throttle: 1, boost: t > 0.5 && t < 4.5 }), 600);
  run('accel 3s then brake', (t) => ({ throttle: t < 3 ? 1 : 0, brake: t > 3.05 }), 480);
  run('accel 3s then reverse', (t) => ({ throttle: t < 3 ? 1 : -1 }), 420);
}
if (which === 'all' || which === 'steer') {
  run('mid steer .8 1.2s', (t) => ({ throttle: 1, steer: t > 1.5 && t < 2.7 ? 0.8 : 0 }), 210);
  run('high steer 1 0.9s', (t) => ({ throttle: 1, steer: t > 3.0 && t < 3.9 ? 1 : 0 }), 300);
  run('slalom .6 sine', (t) => ({ throttle: 1, steer: Math.sin(t * 2.1) * 0.6 }), 360);
  run('tight low .55+steer1', (t) => ({ throttle: 0.55, steer: t > 0.5 ? 1 : 0 }), 300);
}
if (which === 'all' || which === 'drift') {
  run(
    'drift .9s + release',
    (t) => ({
      throttle: t < 2.2 || t > 3.3 ? 1 : 0.35,
      steer: t > 2.1 && t < 4.0 ? 0.8 : 0,
      brake: t > 2.3 && t < 3.25,
    }),
    300,
  );
  run(
    'drift gentle .45s',
    (t) => ({ throttle: 1, steer: t > 2.4 && t < 3.6 ? 0.5 : 0, brake: t > 2.5 && t < 2.95 }),
    270,
  );
  run('handbrake straight', (t) => ({ throttle: t < 2.4 ? 1 : 0, brake: t > 2.45 && t < 3.6 }), 300);
}
if (which === 'all' || which === 'ramp') {
  run(
    'ramp 1.7m at speed',
    (t, d) => ({ throttle: 1, boost: d.pos.z > 1 && d.pos.z < 16 }),
    300,
    {},
    { ramp: { z: 14, l: 9, h: 1.7, w: 4.6 }, trace: 6 },
  );
}
if (which === 'all' || which === 'reverse') {
  run('reverse + steer', (t) => ({ throttle: t > 0.2 ? -1 : 0, steer: 0.8 }), 240, {}, { trace: 15 });
}
if (which === 'all' || which === 'wall') {
  run('angled wall x=8', (t) => ({ throttle: 1, steer: t > 1.3 && t < 1.7 ? 0.5 : 0 }), 180, {}, { wallX: 8, trace: 6 });
  run('head-on wall z=22', (t) => ({ throttle: 1, boost: t > 0.8 }), 180, {}, { wallZ: 22, trace: 6 });
}
