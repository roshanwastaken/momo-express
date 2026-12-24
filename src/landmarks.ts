import * as THREE from 'three';
import { RAPIER } from './physics';
import { PALETTE, toon, texToon } from './palette';
import { addBox, addMesh, addCylinder, addSphere, addFixedCuboid, addFixedCylinder, batchStatic } from './build';
import {
  GOLD,
  GOLD_BRIGHT,
  BRASS,
  WHITE_WASH,
  WOOD_DARK,
  WOOD,
  STONE,
  STONE_LIGHT,
  addNewariWindow,
  addDoor,
} from './architecture';
import { brickTexture, buddhaEyesTexture, plasterTexture, roofTexture } from './textures';
import { LifeSystem, prayerFlagLine } from './life';

const Y_AXIS = new THREE.Vector3(0, 1, 0);

// ---------- Stupa ----------

export function buildStupa(
  scene: THREE.Scene,
  physics: RAPIER.World,
  life: LifeSystem,
  cx: number,
  cz: number,
  groundY = 0.055,
): THREE.Group {
  const g = new THREE.Group();
  g.name = 'stupa';
  g.position.set(cx, groundY, cz);
  scene.add(g);

  // Whitewashed stepped plinth.
  addBox(g, 4.5, 0.3, 4.5, STONE_LIGHT, 0, 0.15, 0, { outline: 0.032 });
  addBox(g, 3.72, 0.3, 3.72, STONE, 0, 0.45, 0, { outline: 0.03 });
  addBox(g, 3.04, 0.34, 3.04, STONE_LIGHT, 0, 0.77, 0, { outline: 0.03 });
  addBox(g, 2.66, 0.1, 2.66, toon(PALETTE.brick), 0, 0.95, 0, {
    outline: 0.022,
  });

  // Dome drum and whitewashed dome.
  addCylinder(g, 1.52, 1.66, 0.44, WHITE_WASH, 0, 1.2, 0, 28, { outline: 0.04 });
  const dome = addMesh(
    g,
    new THREE.SphereGeometry(1.5, 28, 14, 0, Math.PI * 2, 0, Math.PI / 2),
    WHITE_WASH,
    0,
    1.4,
    0,
    { outline: 0.046 },
  );
  dome.scale.y = 0.95;

  // Harmika with the wisdom eyes on all four sides.
  addBox(g, 0.96, 0.98, 0.96, WHITE_WASH, 0, 3.25, 0, { outline: 0.03 });
  addBox(g, 1.08, 0.11, 1.08, GOLD, 0, 2.78, 0, { outline: 0.022 });
  addBox(g, 1.06, 0.1, 1.06, GOLD, 0, 3.72, 0, { outline: 0.022 });

  const eyesMat = new THREE.MeshBasicMaterial({
    map: buddhaEyesTexture(),
    toneMapped: true,
  });
  const eyesGeo = new THREE.PlaneGeometry(0.8, 0.8);
  const sides: Array<{ pos: [number, number, number]; rotY: number }> = [
    { pos: [0, 3.25, 0.487], rotY: 0 },
    { pos: [0, 3.25, -0.487], rotY: Math.PI },
    { pos: [0.487, 3.25, 0], rotY: Math.PI / 2 },
    { pos: [-0.487, 3.25, 0], rotY: -Math.PI / 2 },
  ];
  for (const s of sides) {
    addMesh(g, eyesGeo, eyesMat, ...s.pos, { rotY: s.rotY, cast: false, receive: false });
  }

  // Gilded spire: base bowl, thirteen rings, tapering cone and jewel.
  addCylinder(g, 0.38, 0.54, 0.26, GOLD, 0, 3.86, 0, 18, { outline: 0.028 });
  const ringRadii = [0.48, 0.43, 0.38, 0.33, 0.28, 0.235, 0.19];
  for (let i = 0; i < ringRadii.length; i++) {
    const ring = addMesh(g, new THREE.TorusGeometry(ringRadii[i], 0.042, 6, 20), GOLD_BRIGHT, 0, 4.06 + i * 0.145, 0, {
      rotX: Math.PI / 2,
      outline: 0.016,
    });
    ring.name = `spire_ring_${i}`;
  }
  addCylinder(g, 0.008, 0.19, 1.22, GOLD_BRIGHT, 0, 5.24, 0, 14, { outline: 0.022 });
  addSphere(g, 0.145, GOLD_BRIGHT, 0, 5.9, 0, 14, 10, { outline: 0.022 });
  addSphere(g, 0.07, GOLD, 0, 6.08, 0, 10, 8);

  // Four prayer-flag poles from the spire crown.
  const top = new THREE.Vector3(cx, groundY + 5.82, cz);
  const corners: Array<[number, number]> = [
    [3.15, 3.15],
    [-3.15, 3.15],
    [3.15, -3.15],
    [-3.15, -3.15],
  ];
  for (const [dx, dz] of corners) {
    const px = cx + dx;
    const pz = cz + dz;
    addCylinder(scene, 0.05, 0.075, 4.0, WOOD_DARK, px, 2.0, pz, 8, { outline: 0.022 });
    addSphere(scene, 0.095, GOLD, px, 4.05, pz, 10, 8, { outline: 0.018 });
    prayerFlagLine(scene, life, top, new THREE.Vector3(px, 3.96, pz), { sag: 0.6, count: 11, size: 0.3 });
  }

  // Solid plinth for the scooter.
  addFixedCylinder(physics, 1.3, 2.3, cx, 1.3, cz);
  batchStatic(g);
  return g;
}

// ---------- Tiered pagoda temple ----------

export function makePagodaRoofGeometry(
  bx: number,
  bz: number,
  tx: number,
  tz: number,
  rise: number,
  lift: number,
): THREE.BufferGeometry {
  const pos: number[] = [];
  const uv: number[] = [];
  const addTri = (a: THREE.Vector3, b: THREE.Vector3, c: THREE.Vector3, ua: [number, number], ub: [number, number], uc: [number, number]) => {
    pos.push(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z);
    uv.push(ua[0], ua[1], ub[0], ub[1], uc[0], uc[1]);
  };
  const side = (ha: number, ho: number, ta: number, to: number, ang: number) => {
    const raw = [
      new THREE.Vector3(-ha, lift, ho),
      new THREE.Vector3(0, 0, ho),
      new THREE.Vector3(ha, lift, ho),
      new THREE.Vector3(-ta, rise, to),
      new THREE.Vector3(0, rise, to),
      new THREE.Vector3(ta, rise, to),
    ];
    for (const p of raw) p.applyAxisAngle(Y_AXIS, ang);
    const [cL, mid, cR, tL, tM, tR] = raw;
    const vU = (ha * 2) / 2.2;
    const uL0 = 0;
    const uM0 = vU * 0.5;
    const uR0 = vU;
    const uTL = uL0 + (vU * (ha - ta)) / (2 * ha);
    const uTR = uR0 - (vU * (ha - ta)) / (2 * ha);
    const vTop = rise / 1.8;
    addTri(cL, mid, tM, [uL0, 0], [uM0, 0], [uM0, vTop]);
    addTri(cL, tM, tL, [uL0, 0], [uM0, vTop], [uTL, vTop]);
    addTri(mid, cR, tR, [uM0, 0], [uR0, 0], [uTR, vTop]);
    addTri(mid, tR, tM, [uM0, 0], [uTR, vTop], [uM0, vTop]);
  };
  side(bx, bz, tx, tz, 0);
  side(bz, bx, tz, tx, Math.PI / 2);
  side(bx, bz, tx, tz, Math.PI);
  side(bz, bx, tz, tx, -Math.PI / 2);
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  geo.computeVertexNormals();
  return geo;
}

interface TierOpts {
  y: number;
  z: number;
  bx: number;
  bz: number;
  tx: number;
  tz: number;
  rise: number;
  lift: number;
  seed: number;
}

function addRoofTier(parent: THREE.Object3D, o: TierOpts): void {
  const mat = texToon(roofTexture(PALETTE.roofTileWarm, PALETTE.roofTileDark, o.seed), 1, 1, 0xffffff, {
    side: THREE.DoubleSide,
  });
  addMesh(parent, makePagodaRoofGeometry(o.bx, o.bz, o.tx, o.tz, o.rise, o.lift), mat, 0, o.y, o.z, {
    outline: 0.05,
  });
  // Dark carved eave board around the perimeter.
  const th = 0.17;
  addBox(parent, o.bx * 2, th, th, WOOD_DARK, 0, o.y - 0.01, o.z + o.bz, { outline: 0.024 });
  addBox(parent, o.bx * 2, th, th, WOOD_DARK, 0, o.y - 0.01, o.z - o.bz, { outline: 0.024 });
  addBox(parent, th, th, o.bz * 2, WOOD_DARK, -o.bx, o.y - 0.01, o.z, { outline: 0.024 });
  addBox(parent, th, th, o.bz * 2, WOOD_DARK, o.bx, o.y - 0.01, o.z, { outline: 0.024 });
  // Gilt tips on the upturned corners.
  for (const sx of [-1, 1]) {
    for (const sz of [-1, 1]) {
      const cone = addMesh(
        parent,
        new THREE.ConeGeometry(0.11, 0.36, 8),
        GOLD_BRIGHT,
        sx * o.bx,
        o.y + o.lift + 0.1,
        o.z + sz * o.bz,
        { outline: 0.016 },
      );
      cone.rotation.z = -sx * 0.3;
    }
  }
  // Slanted timber struts under the front eave.
  for (let i = -2; i <= 2; i++) {
    addBox(parent, 0.12, 0.12, 1.05, WOOD, i * (o.bx * 0.28), o.y - 0.24, o.z + o.bz * 0.62, {
      rotX: -0.5,
      cast: false,
    });
  }
}

export function buildPagoda(
  scene: THREE.Scene,
  physics: RAPIER.World,
  life: LifeSystem,
  worldX: number,
  worldZ: number,
): THREE.Group {
  const g = new THREE.Group();
  g.name = 'pagoda_temple';
  g.position.set(worldX, 0, worldZ);
  g.rotation.y = Math.PI; // local +z faces down the street toward the camera
  scene.add(g);

  // Broad stone stair and three-step plinth.
  addBox(g, 8.8, 0.22, 8.2, STONE, 0, 0.11, 2.1, { outline: 0.035 });
  addBox(g, 7.8, 0.22, 7.2, STONE_LIGHT, 0, 0.33, 1.95, { outline: 0.032 });
  addBox(g, 6.9, 0.22, 6.2, STONE, 0, 0.55, 1.85, { outline: 0.03 });
  // Central red carpet on the stair edges: narrow brick side balustrades.
  for (const s of [-1, 1]) {
    addBox(g, 0.42, 0.55, 1.25, toon(PALETTE.brick), s * 2.35, 0.28, 5.78, { outline: 0.028 });
    addBox(g, 0.52, 0.12, 1.34, STONE_LIGHT, s * 2.35, 0.6, 5.78, { outline: 0.02 });
  }

  const brickTex = texToon(
    brickTexture(PALETTE.brick, PALETTE.brickDark, 5),
    Math.max(2, 4.8 / 1.7),
    Math.max(2, 2.7 / 1.5),
  );
  // Level 1 sanctum.
  addBox(g, 4.8, 2.7, 4.2, brickTex, 0, 0.66 + 1.35, 1.9, { outline: 0.045 });
  for (const sx of [-1, 1]) {
    for (const sz of [-1, 1]) {
      addBox(g, 0.24, 2.74, 0.24, WOOD_DARK, sx * 2.38, 0.66 + 1.37, 1.9 + sz * 2.08, { outline: 0.03 });
    }
  }
  addBox(g, 4.95, 0.26, 0.17, WOOD_DARK, 0, 3.18, 4.05, { outline: 0.026 });
  const rosettes: number[] = [-1.7, -0.85, 0, 0.85, 1.7];
  for (const rx of rosettes) {
    addBox(g, 0.15, 0.15, 0.05, GOLD, rx, 3.18, 4.155, { rotZ: Math.PI / 4, cast: false });
  }

  // Carved door and lattice windows on the front.
  addDoor(g, 0, 0.66, 1.35, 2.02, 4.0);
  addNewariWindow(g, -1.62, 2.08, 4.0, 0.7, 1.02, { lit: true, dim: true });
  addNewariWindow(g, 1.62, 2.08, 4.0, 0.7, 1.02, { lit: true });

  // Side windows wrapped around the corners.
  for (const s of [-1, 1]) {
    const side = new THREE.Group();
    side.position.set(s * 2.4, 0, 1.9);
    side.rotation.y = (s * Math.PI) / 2;
    g.add(side);
    addNewariWindow(side, 0, 2.12, 0, 0.78, 1.04, { lit: s < 0, dim: true, outline: 0.022 });
  }

  addRoofTier(g, { y: 3.32, z: 1.9, bx: 3.35, bz: 2.98, tx: 1.15, tz: 0.92, rise: 1.22, lift: 0.34, seed: 21 });

  // Level 2.
  const wall2 = texToon(plasterTexture(0xe9c795, 31), 1.5, 1.2);
  addBox(g, 3.25, 1.96, 2.65, wall2, 0, 5.15, 1.9, { outline: 0.04 });
  for (const sx of [-1, 1]) {
    addBox(g, 0.19, 1.9, 0.19, WOOD_DARK, sx * 1.58, 5.12, 3.22, { outline: 0.026 });
  }
  addNewariWindow(g, 0, 5.12, 3.225, 1.12, 1.12, { lit: true });
  addBox(g, 3.4, 0.18, 0.15, WOOD_DARK, 0, 5.95, 3.25, { outline: 0.022 });
  addRoofTier(g, { y: 6.08, z: 1.9, bx: 2.56, bz: 2.32, tx: 0.62, tz: 0.5, rise: 1.12, lift: 0.3, seed: 22 });

  // Level 3.
  const wall3 = texToon(brickTexture(PALETTE.brickWarm, PALETTE.brickDark, 6), 1.2, 1.0);
  addBox(g, 2.05, 1.58, 1.72, wall3, 0, 7.68, 1.9, { outline: 0.036 });
  addNewariWindow(g, 0, 7.7, 2.76, 0.7, 0.86, { lit: true, dim: true, outline: 0.022 });
  addRoofTier(g, { y: 8.38, z: 1.9, bx: 1.72, bz: 1.56, tx: 0.16, tz: 0.16, rise: 1.22, lift: 0.28, seed: 23 });

  // Gilded finial (gajur).
  addCylinder(g, 0.34, 0.44, 0.28, GOLD, 0, 9.75, 1.9, 16, { outline: 0.026 });
  const rings = [0.3, 0.25, 0.2, 0.15];
  for (let i = 0; i < rings.length; i++) {
    addMesh(g, new THREE.TorusGeometry(rings[i], 0.046, 6, 18), GOLD_BRIGHT, 0, 9.99 + i * 0.17, 1.9, {
      rotX: Math.PI / 2,
      outline: 0.016,
    });
  }
  addCylinder(g, 0.008, 0.17, 0.95, GOLD_BRIGHT, 0, 10.98, 1.9, 14, { outline: 0.022 });
  addSphere(g, 0.165, GOLD_BRIGHT, 0, 11.5, 1.9, 14, 10, { outline: 0.02 });
  addSphere(g, 0.075, GOLD, 0, 11.7, 1.9, 10, 8);

  // Brass offering lamps on the stair posts, with HDR flames for bloom.
  const flameMat = new THREE.MeshBasicMaterial({ color: new THREE.Color(2.8, 1.55, 0.5) });
  for (const s of [-1, 1]) {
    addBox(g, 0.5, 0.62, 0.5, STONE_LIGHT, s * 2.35, 0.31, 5.85, { outline: 0.024 });
    addCylinder(g, 0.055, 0.085, 1.55, BRASS, s * 2.35, 1.4, 5.85, 10, { outline: 0.022 });
    addCylinder(g, 0.23, 0.12, 0.18, BRASS, s * 2.35, 2.24, 5.85, 12, { outline: 0.02 });
    const flame = addSphere(g, 0.11, flameMat, s * 2.35, 2.48, 5.85, 10, 8, { cast: false, receive: false });
    flame.scale.set(0.85, 1.7, 0.85);
    addBox(g, 0.42, 0.08, 0.42, STONE, s * 2.35, 2.62, 5.85, { rotY: Math.PI / 4, cast: false });
  }

  // Two strings of prayer flags from the finial down to street poles (world space).
  const topWorld = new THREE.Vector3(worldX, 11.45, worldZ - 1.9);
  const targetL = new THREE.Vector3(worldX - 5.75, 6.35, worldZ - 11.4);
  const targetR = new THREE.Vector3(worldX + 5.75, 6.35, worldZ - 11.4);
  prayerFlagLine(scene, life, topWorld, targetL, { sag: 1.7, count: 17, size: 0.38 });
  prayerFlagLine(scene, life, topWorld, targetR, { sag: 1.7, count: 17, size: 0.38 });

  // Physics: plinth blocks the far end of the street.
  addFixedCuboid(physics, 4.6, 2.2, 5.3, worldX, 2.2, worldZ - 1.0);

  batchStatic(g);
  return g;
}
