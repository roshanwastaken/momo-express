import RAPIER from '@dimforge/rapier3d-compat';

let ready = false;

export async function initPhysics(): Promise<void> {
  if (ready) return;
  await RAPIER.init();
  ready = true;
}

export function createPhysicsWorld(fixedDt: number, gravity: number): RAPIER.World {
  const world = new RAPIER.World({ x: 0, y: -gravity, z: 0 });
  world.timestep = fixedDt;
  return world;
}

export { RAPIER };
