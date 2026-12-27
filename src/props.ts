import * as THREE from 'three';
import { RAPIER } from './physics';
import { PALETTE, toon, texToon } from './palette';
import { addBox, addMesh, addCylinder, addSphere, addFixedCuboid, batchStatic } from './build';
import {
  WOOD_DARK,
  WOOD,
  WOOD_WARM,
  WOOD_LIGHT,
  STONE,
  STONE_LIGHT,
  BRASS,
  GOLD,
  GOLD_BRIGHT,
  MARIGOLD,
  MARIGOLD_LIGHT,
  LEAF,
  LEAF_DARK,
} from './architecture';
import { signTexture, stripedTexture, pavingTexture } from './textures';
import { LifeSystem } from './life';

const CURVE = (a: THREE.Vector3, b: THREE.Vector3, sag: number): THREE.QuadraticBezierCurve3 => {
  const mid = a.clone().lerp(b, 0.5);
  mid.y -= sag * 2;
  return new THREE.QuadraticBezierCurve3(a.clone(), mid, b.clone());
};

// A sagging garland of marigold beads.
export function addMarigoldGarland(
  parent: THREE.Object3D,
  from: THREE.Vector3,
  to: THREE.Vector3,
  sag = 0.32,
  beads = 20,
  radius = 0.055,
): void {
  const curve = CURVE(from, to, sag);
  for (let i = 0; i < beads; i++) {
    const p = curve.getPoint((i + 0.5) / beads);
    const r = radius * (0.86 + ((i * 7) % 5) * 0.055);
    addSphere(parent, r, i % 2 === 0 ? MARIGOLD : MARIGOLD_LIGHT, p.x, p.y, p.z, 6, 5, {
      cast: false,
      receive: false,
    });
  }
}

function glowMaterial(r: number, g: number, b: number): THREE.MeshBasicMaterial {
  return new THREE.MeshBasicMaterial({ color: new THREE.Color(r, g, b) });
}

export const TEA_STALL_POS = { x: -6.5, z: -6.0, rotY: Math.PI / 2 };

// Hero street-food stall: striped awning, brass kettle, steaming momo baskets
// and a string of warm bulbs. Local +z faces the street.
export function buildTeaStall(
  scene: THREE.Scene,
  physics: RAPIER.World,
  life: LifeSystem,
): { group: THREE.Group; vendorLocal: THREE.Vector3; customerWorld: THREE.Vector3 } {
  const g = new THREE.Group();
  g.name = 'tea_stall';
  g.position.set(TEA_STALL_POS.x, 0.03, TEA_STALL_POS.z);
  g.rotation.y = TEA_STALL_POS.rotY;
  scene.add(g);

  // Counter cabinet + thick top.
  addBox(g, 3.25, 0.92, 0.62, WOOD_WARM, 0, 0.5, 1.2, { outline: 0.03 });
  addBox(g, 3.45, 0.08, 0.82, WOOD_LIGHT, 0, 1.0, 1.2, { outline: 0.024 });
  // Painted diamonds on the counter front.
  for (const dx of [-1.05, 1.05]) {
    addBox(g, 0.34, 0.34, 0.035, toon(PALETTE.plasterTeal), dx, 0.5, 1.525, {
      rotZ: Math.PI / 4,
      cast: false,
    });
    addBox(g, 0.16, 0.16, 0.04, GOLD, dx, 0.5, 1.55, { rotZ: Math.PI / 4, cast: false });
  }
  // Painted menu board on the cabinet.
  const menuMat = new THREE.MeshBasicMaterial({
    map: signTexture('गरम चिया', 0x7c2b1f, 0xffdda0, 'HOT TEA · 20'),
    toneMapped: true,
  });
  addBox(g, 1.24, 0.42, 0.04, WOOD_DARK, 0, 0.52, 1.53, { outline: 0.018 });
  addMesh(g, new THREE.PlaneGeometry(1.18, 0.36), menuMat, 0, 0.52, 1.556, { cast: false, receive: false });

  // Posts and beams.
  const postH = 2.62;
  for (const sx of [-1, 1]) {
    for (const sz of [0.12, 1.96]) {
      addBox(g, 0.1, postH, 0.1, WOOD_DARK, sx * 1.64, postH / 2, sz, { outline: 0.024 });
    }
    addBox(g, 0.085, 0.085, 2.02, WOOD_DARK, sx * 1.64, 2.56, 1.04, { outline: 0.02 });
  }
  addBox(g, 3.38, 0.11, 0.11, WOOD_DARK, 0, 2.56, 1.96, { outline: 0.024 });
  addBox(g, 3.38, 0.11, 0.11, WOOD_DARK, 0, 2.62, 0.12, { outline: 0.024 });
  // Low back rail behind the vendor.
  addBox(g, 3.2, 0.08, 0.08, WOOD_DARK, 0, 1.05, 0.16, { outline: 0.02 });

  // Striped cloth awning sloping toward the street.
  const awMat = texToon(stripedTexture(PALETTE.clothRed, PALETTE.clothWhite), 6, 1, 0xffffff, {
    side: THREE.DoubleSide,
  });
  addBox(g, 3.86, 0.06, 2.22, awMat, 0, 2.66, 1.08, { rotX: 0.2, outline: 0.024 });
  addBox(g, 3.86, 0.26, 0.045, awMat, 0, 2.32, 2.12, { outline: 0.018 });
  // Scalloped edge accents.
  for (let i = 0; i < 9; i++) {
    addBox(g, 0.305, 0.19, 0.04, i % 2 === 0 ? toon(PALETTE.clothRed) : toon(PALETTE.clothWhite), -1.72 + i * 0.43, 2.15, 2.125, {
      rotZ: Math.PI / 4,
      cast: false,
    });
  }

  // Hanging shop sign.
  addBox(g, 2.3, 0.44, 0.075, WOOD_DARK, 0, 1.86, 1.98, { outline: 0.026 });
  for (const cx of [-0.9, 0.9]) {
    addBox(g, 0.045, 0.42, 0.045, WOOD, cx, 2.28, 1.98, { cast: false });
  }
  const signMat = new THREE.MeshBasicMaterial({
    map: signTexture('चिया पसल', 0x6e2419, 0xffe3a8, 'CHIYA PASAL · TEA SHOP', 0xe7ad4d),
    toneMapped: true,
  });
  addMesh(g, new THREE.PlaneGeometry(2.2, 0.38), signMat, 0, 1.86, 2.022, { cast: false, receive: false });

  // Marigold garlands along the awning beam.
  addMarigoldGarland(g, new THREE.Vector3(-1.58, 2.5, 2.02), new THREE.Vector3(0, 2.5, 2.04), 0.24, 13, 0.058);
  addMarigoldGarland(g, new THREE.Vector3(0, 2.5, 2.04), new THREE.Vector3(1.58, 2.5, 2.02), 0.24, 13, 0.058);
  addMarigoldGarland(g, new THREE.Vector3(1.56, 2.46, 1.94), new THREE.Vector3(1.56, 2.5, 0.18), 0.28, 14, 0.055);
  addMarigoldGarland(g, new THREE.Vector3(-1.56, 2.46, 1.94), new THREE.Vector3(-1.56, 2.5, 0.18), 0.28, 14, 0.055);

  // Warm bulbs under the awning.
  const bulbMat = glowMaterial(3.4, 1.9, 0.62);
  const bulbCurve = CURVE(new THREE.Vector3(-1.45, 2.38, 1.7), new THREE.Vector3(1.45, 2.38, 1.7), 0.16);
  for (let i = 0; i < 5; i++) {
    const p = bulbCurve.getPoint((i + 0.5) / 5);
    addCylinder(g, 0.02, 0.02, 0.16, WOOD_DARK, p.x, p.y + 0.08, p.z, 6, { cast: false });
    addSphere(g, 0.055, bulbMat, p.x, p.y - 0.03, p.z, 10, 8, { cast: false, receive: false });
  }
  const lamp = new THREE.PointLight(0xffab5c, 5.5, 7.5, 2);
  lamp.position.set(0, 2.15, 1.7);
  g.add(lamp);

  // Brass kettle.
  const kx = 0.5;
  const kz = 1.22;
  addCylinder(g, 0.23, 0.23, 0.05, toon(0x3d2f2b), kx, 1.06, kz, 14, { cast: false });
  addCylinder(g, 0.21, 0.25, 0.34, BRASS, kx, 1.25, kz, 16, { outline: 0.026 });
  addCylinder(g, 0.15, 0.21, 0.09, BRASS, kx, 1.465, kz, 16, { outline: 0.02 });
  addSphere(g, 0.055, GOLD_BRIGHT, kx, 1.54, kz, 10, 8, { outline: 0.014 });
  addCylinder(g, 0.035, 0.07, 0.42, BRASS, kx + 0.2, 1.33, kz, 10, { rotZ: -0.95, outline: 0.02 });
  const handle = addMesh(g, new THREE.TorusGeometry(0.2, 0.032, 6, 14, Math.PI), BRASS, kx, 1.38, kz, {
    outline: 0.018,
  });
  handle.rotation.z = 0;

  // Miniature momo steamer stack (the cargo, in miniature).
  const mx = -0.92;
  const mz = 1.24;
  const basket = toon(PALETTE.stackBasket, { flat: true });
  const lid = toon(PALETTE.stackLid, { flat: true });
  addCylinder(g, 0.19, 0.19, 0.155, basket, mx, 1.12, mz, 14, { outline: 0.022 });
  addCylinder(g, 0.19, 0.19, 0.155, basket, mx, 1.28, mz, 14, { outline: 0.022 });
  addCylinder(g, 0.18, 0.19, 0.14, basket, mx, 1.43, mz, 14, { outline: 0.022 });
  addCylinder(g, 0.15, 0.185, 0.09, lid, mx, 1.55, mz, 14, { outline: 0.022 });
  addSphere(g, 0.055, lid, mx, 1.62, mz, 8, 6, { outline: 0.016 });

  // Steel tea glasses waiting on the counter.
  const glassMat = toon(0xd9ded9, { emissive: 0x373c3c, emissiveIntensity: 0.25 });
  for (const gx of [-0.32, -0.16, 0.0]) {
    addCylinder(g, 0.07, 0.058, 0.14, glassMat, gx, 1.11, 1.34, 10, { outline: 0.012, cast: true });
  }

  // Steam points (converted to world space after the stall transform is known).
  g.updateMatrixWorld(true);
  const kettleSpout = g.localToWorld(new THREE.Vector3(0.66, 1.5, 1.22));
  const steamerTop = g.localToWorld(new THREE.Vector3(mx, 1.68, mz));
  life.addSteam(kettleSpout, { count: 8, height: 1.45, spread: 0.16, size: 0.38, alpha: 0.62, speed: 0.36 });
  life.addSteam(steamerTop, { count: 9, height: 1.8, spread: 0.22, size: 0.48, alpha: 0.66, speed: 0.32 });

  // Collider: footprint at the counter and side posts.
  addFixedCuboid(physics, 1.12, 1.35, 1.92, TEA_STALL_POS.x + 1.08, 0.7, TEA_STALL_POS.z);

  batchStatic(g);
  return {
    group: g,
    vendorLocal: new THREE.Vector3(-0.28, 0, 0.84),
    customerWorld: new THREE.Vector3(-4.12, 0, -5.15),
  };
}

// Terracotta pot with a leafy shrub and a few marigolds.
export function addPlanter(scene: THREE.Object3D, x: number, z: number, seed = 1, scale = 1): void {
  const g = new THREE.Group();
  g.position.set(x, 0, z);
  g.scale.setScalar(scale);
  scene.add(g);
  const pot = toon(seed % 2 === 0 ? 0xb85a3a : 0xc27a4a);
  addCylinder(g, 0.27, 0.19, 0.48, pot, 0, 0.24, 0, 12, { outline: 0.024 });
  addCylinder(g, 0.31, 0.29, 0.09, pot, 0, 0.49, 0, 12, { outline: 0.02 });
  const rnd = (n: number) => ((Math.sin(seed * 91.7 + n * 43.3) + 1) * 0.5);
  const blobs: Array<[number, number, number, number, number]> = [
    [0, 0.84, 0, 0.36, 0.42],
    [0.2, 0.7, 0.08, 0.26, 0.8],
    [-0.18, 0.72, -0.06, 0.25, 0.7],
    [0.04, 0.66, -0.2, 0.22, 0.8],
    [-0.04, 0.99, 0.04, 0.22, 0.7],
  ];
  blobs.forEach(([bx, by, bz, r, squash], i) => {
    const leaf = addSphere(
      g,
      r * (0.9 + rnd(i) * 0.2),
      i % 2 === 0 ? LEAF : LEAF_DARK,
      bx + (rnd(i + 5) - 0.5) * 0.08,
      by,
      bz + (rnd(i + 9) - 0.5) * 0.08,
      7,
      5,
      { outline: 0.026, cast: true },
    );
    leaf.scale.y = squash;
  });
  for (let i = 0; i < 7; i++) {
    const a = i * 2.1 + seed;
    addSphere(
      g,
      0.065,
      i % 2 === 0 ? MARIGOLD : MARIGOLD_LIGHT,
      0.22 * Math.cos(a),
      0.7 + (i % 3) * 0.14,
      0.2 * Math.sin(a),
      6,
      5,
      { cast: false },
    );
  }
  batchStatic(g);
}

// Hanuman-style roadside chaitya / tiny neighbourhood shrine in a brick niche.
export function buildChaitya(scene: THREE.Object3D, physics: RAPIER.World, x: number, z: number, rotY: number): void {
  const g = new THREE.Group();
  g.position.set(x, 0, z);
  g.rotation.y = rotY;
  scene.add(g);
  const brick = toon(PALETTE.brickWarm);
  addBox(g, 1.15, 0.34, 0.85, STONE, 0, 0.17, 0, { outline: 0.026 });
  addBox(g, 0.86, 1.25, 0.62, brick, 0, 0.96, -0.04, { outline: 0.03 });
  // Niches with a warm lamp.
  addBox(g, 0.42, 0.58, 0.08, toon(0x30201e), 0, 1.02, 0.29, { outline: 0.02 });
  addBox(g, 0.2, 0.28, 0.12, GOLD, 0, 1.0, 0.31, { outline: 0.016 });
  addSphere(g, 0.07, glowMaterial(3.2, 1.7, 0.55), 0, 1.24, 0.34, 8, 6, { cast: false, receive: false });
  // Little stepped spire.
  addBox(g, 0.96, 0.12, 0.72, STONE_LIGHT, 0, 1.65, -0.04, { outline: 0.022 });
  addBox(g, 0.68, 0.14, 0.52, STONE, 0, 1.78, -0.04, { outline: 0.022 });
  addCylinder(g, 0.05, 0.22, 0.5, STONE_LIGHT, 0, 2.1, -0.04, 4, { rotY: Math.PI / 4, outline: 0.022 });
  addSphere(g, 0.085, GOLD, 0, 2.4, -0.04, 10, 8, { outline: 0.018 });
  addMarigoldGarland(g, new THREE.Vector3(-0.42, 1.6, 0.36), new THREE.Vector3(0.42, 1.6, 0.36), 0.14, 9, 0.05);
  addFixedCuboid(physics, 0.58, 0.8, 0.43, x, 0.8, z, rotY);
  batchStatic(g);
}

// ---------- Poles, wires and street lamps ----------

export function addWire(
  scene: THREE.Object3D,
  a: THREE.Vector3,
  b: THREE.Vector3,
  sag = 0.45,
  radius = 0.018,
  mat?: THREE.Material,
): THREE.Mesh {
  const curve = CURVE(a, b, sag);
  const mesh = addMesh(
    scene,
    new THREE.TubeGeometry(curve, 22, radius, 4, false),
    mat ?? toon(0x241a1d),
    0,
    0,
    0,
    { cast: false, receive: false },
  );
  return mesh;
}

export interface UtilityPole {
  x: number;
  z: number;
  top: number;
}

export function addUtilityPole(scene: THREE.Object3D, x: number, z: number, height = 6.3, armAngle = 0): UtilityPole {
  const g = new THREE.Group();
  g.position.set(x, 0, z);
  g.rotation.y = armAngle;
  scene.add(g);
  // Tapered timber pole.
  addCylinder(g, 0.085, 0.15, height, WOOD_DARK, 0, height / 2, 0, 8, { outline: 0.024 });
  addCylinder(g, 0.16, 0.2, 0.32, STONE_DARK_LOCAL, 0, 0.16, 0, 10, { outline: 0.02 });
  // Two crossarms with ceramic insulators.
  for (const [ay, w] of [
    [height - 0.42, 1.55],
    [height - 0.95, 1.15],
  ] as Array<[number, number]>) {
    addBox(g, w, 0.09, 0.11, WOOD_DARK, 0, ay, 0, { outline: 0.02 });
    for (const ix of [-w / 2 + 0.12, 0, w / 2 - 0.12]) {
      addCylinder(g, 0.045, 0.06, 0.14, toon(0x7fa6a0), ix, ay + 0.11, 0, 8, { outline: 0.014 });
    }
  }
  // A little transformer box and cable coil on some poles.
  addBox(g, 0.3, 0.44, 0.28, toon(0x5e6a63), 0.02, height - 1.65, 0.2, { outline: 0.022 });
  addBox(g, 0.36, 0.05, 0.34, toon(0x3a3e3c), 0.02, height - 1.42, 0.2);
  addMesh(g, new THREE.TorusGeometry(0.22, 0.03, 5, 12), toon(0x241a1d), 0, height - 2.25, 0.1, {
    rotY: 0.5,
    cast: false,
  });
  batchStatic(g);
  return { x, z, top: height - 0.42 };
}

const STONE_DARK_LOCAL = toon(PALETTE.stoneDark);

// Woven web of power lines along both sides of the street plus cross-street
// bundles and tangled service drops.
export function addPowerLines(scene: THREE.Scene): void {
  const L = [
    new THREE.Vector3(-5.92, 0, -24.4),
    new THREE.Vector3(-5.95, 0, -11.2),
    new THREE.Vector3(-5.96, 0, 3.4),
    new THREE.Vector3(-5.95, 0, 17.6),
  ];
  const R = [
    new THREE.Vector3(5.95, 0, -18.0),
    new THREE.Vector3(5.92, 0, -4.8),
    new THREE.Vector3(5.95, 0, 9.4),
    // Tucked against the shopfront so the bazaar lane mouth stays clear.
    new THREE.Vector3(6.2, 0, 23.2),
  ];
  const wireMat = toon(0x251b1f);
  for (const [side, list] of [
    [-1, L],
    [1, R],
  ] as Array<[number, THREE.Vector3[]]>) {
    for (const p of list) {
      addUtilityPole(scene, p.x, p.z, 6.3, side === 1 ? 0.18 : -0.12);
    }
    for (let i = 0; i < list.length - 1; i++) {
      const a = list[i];
      const b = list[i + 1];
      for (const off of [-0.62, 0, 0.62]) {
        addWire(
          scene,
          new THREE.Vector3(a.x + side * 0.02, 5.98, a.z + off * 0.25),
          new THREE.Vector3(b.x + side * 0.02, 5.98, b.z + off * 0.25),
          0.34 + Math.abs(off) * 0.07,
          0.02,
          wireMat,
        );
      }
      // Lower communication cable, fatter and saggier.
      addWire(scene, new THREE.Vector3(a.x, 5.3, a.z), new THREE.Vector3(b.x, 5.3, b.z), 0.62, 0.032, wireMat);
    }
  }
  // Cross-street diagonals (world points).
  const cross: Array<[THREE.Vector3, THREE.Vector3, number, number]> = [
    [new THREE.Vector3(-5.95, 5.95, -11.2), new THREE.Vector3(5.92, 5.95, -4.8), 0.55, 0.024],
    [new THREE.Vector3(-5.95, 5.86, -11.4), new THREE.Vector3(5.92, 5.8, -4.6), 0.82, 0.038],
    [new THREE.Vector3(-5.96, 5.95, 3.4), new THREE.Vector3(5.95, 5.95, 9.4), 0.5, 0.022],
    [new THREE.Vector3(-5.96, 5.4, 3.4), new THREE.Vector3(5.95, 5.45, 9.4), 0.75, 0.034],
    [new THREE.Vector3(-5.95, 5.95, 17.6), new THREE.Vector3(6.2, 5.95, 23.2), 0.58, 0.024],
    [new THREE.Vector3(5.92, 5.9, -4.8), new THREE.Vector3(6.6, 4.6, -6.5), 0.3, 0.02],
    [new THREE.Vector3(-5.95, 5.8, -11.2), new THREE.Vector3(-6.6, 5.2, -12.6), 0.26, 0.02],
    [new THREE.Vector3(5.95, 5.9, 9.4), new THREE.Vector3(6.6, 5.5, 11.2), 0.26, 0.02],
    // A tangle of extra loops slung across the central street.
    [new THREE.Vector3(-5.96, 5.75, 3.3), new THREE.Vector3(5.92, 5.5, -4.8), 1.05, 0.018],
    [new THREE.Vector3(-5.96, 5.45, 3.6), new THREE.Vector3(5.95, 5.85, 9.2), 0.92, 0.018],
    [new THREE.Vector3(-5.95, 5.7, 17.7), new THREE.Vector3(5.95, 5.35, 9.6), 0.86, 0.02],
    // Drop to tea stall and buildings.
    [new THREE.Vector3(-5.95, 5.5, -11.2), new THREE.Vector3(-5.05, 2.72, -6.1), 0.4, 0.02],
    [new THREE.Vector3(5.92, 5.35, -4.8), new THREE.Vector3(8.9, 3.4, -1.5), 0.35, 0.018],
  ];
  for (const [a, b, sag, rad] of cross) addWire(scene, a, b, sag, rad, wireMat);
}

// Tall gold-capped flag poles at the street mouth of the temple court.
export function addFlagPoles(scene: THREE.Scene, physics: RAPIER.World): void {
  const poles: Array<[number, number, number]> = [
    [-6.02, 20.2, 6.55],
    [6.38, 20.2, 6.55],
  ];
  for (const [x, z, h] of poles) {
    const pole = addCylinder(scene, 0.07, 0.12, h, WOOD_DARK, x, h / 2, z, 8, { outline: 0.026 });
    pole.name = 'flag_pole';
    addCylinder(scene, 0.11, 0.14, 0.16, GOLD, x, 0.08, z, 10, { outline: 0.02 });
    addSphere(scene, 0.12, GOLD_BRIGHT, x, h + 0.1, z, 12, 8, { outline: 0.02 });
    addSphere(scene, 0.07, GOLD, x, h + 0.26, z, 10, 6);
    addFixedCuboid(physics, 0.16, 1.2, 0.16, x, 1.2, z);
  }
}

// Paved sidewalk strip beside the road, built as a flat textured ribbon so the
// scooter never catches on a kerb while turning out of a doorway.
export function addSidewalks(scene: THREE.Scene): void {
  for (const side of [-1, 1]) {
    const w = 2.16;
    const cx = side * (4.52 + w / 2 - 0.08);
    // The right-hand strip stops at the bazaar lane mouth; the left strip runs
    // up to the temple court.
    const z0 = -33;
    const z1 = side === 1 ? 25.3 : 35;
    const len = z1 - z0;
    const cz = (z0 + z1) / 2;
    const mat = texToon(pavingTexture(PALETTE.paver, PALETTE.paverDark, 2), 1.15, len / 2.83);
    const strip = addMesh(scene, new THREE.PlaneGeometry(w, len), mat, cx, 0.035, cz, {
      rotX: -Math.PI / 2,
      cast: false,
      receive: true,
    });
    strip.name = 'sidewalk';
    // Gutter curb line.
    addBox(scene, 0.14, 0.08, len, toon(PALETTE.stone), side * 4.52, 0.03, cz, { cast: false });
  }
  // Paved temple forecourt and courtyard paving.
  const court = addMesh(
    scene,
    new THREE.PlaneGeometry(8.9, 10.4),
    texToon(pavingTexture(PALETTE.paver, PALETTE.paverDark, 5), 4.2, 5.0),
    0,
    0.04,
    30.6,
    { rotX: -Math.PI / 2, cast: false, receive: true },
  );
  court.name = 'temple_court';
}
