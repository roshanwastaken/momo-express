import * as THREE from 'three';
import { RAPIER } from './physics';
import { PALETTE, toon, texToon, glowMaterial } from './palette';
import {
  addBox,
  addMesh,
  addCylinder,
  addSphere,
  addFixedCuboid,
  addFixedCylinder,
  batchStatic,
} from './build';
import { buildHouseAt, GOLD, GOLD_BRIGHT, BRASS, WOOD_DARK, WOOD, WOOD_WARM, WOOD_LIGHT, STONE_LIGHT, LEAF, LEAF_DARK, MARIGOLD, MARIGOLD_LIGHT, type HouseDesign } from './architecture';
import {
  addMarigoldGarland,
  addPlanter,
  buildChaitya,
  addUtilityPole,
  addWire,
} from './props';
import { LifeSystem, prayerFlagLine } from './life';
import { pavingTexture, asphaltTexture, stripedTexture, signTexture } from './textures';

// Open bazaar square east of the pagoda, reached through a lane beside the
// temple forecourt. All coordinates are world-space metres.
export const BAZAAR = {
  lane: { x0: 4.2, x1: 21.0, z0: 25.28, z1: 34.8 },
  chowk: { x0: 21.0, x1: 39.0, z0: 16.0, z1: 34.8 },
  tree: { x: 30.0, z: 26.2 },
};

const HALF_PI = Math.PI / 2;

// Ten townhouses wrap the lane and chowk: a four-storey corner block on the
// lane, a narrow gable on the south-west corner, shops and homes around the
// square, and a four-house row closing the north side.
const HOUSES: Array<{ design: HouseDesign; x: number; z: number; rotY: number; width: number }> = [
  // South side of the lane, facing north (+z). Joins the existing snacks house.
  {
    design: {
      name: 'house_bazaar_spices',
      floors: 4,
      wall: 'brick',
      wallColor: PALETTE.brick,
      seed: 71,
      windows: 3,
      litRatio: 0.46,
      doorSide: 1,
      balconyFloor: 2,
      balconySpan: 6.4,
      flowerWindow: 1,
      roofColor: PALETTE.roofTileWarm,
      roofRise: 1.4,
      shop: {
        text: 'मसला पसल',
        sub: 'SPICES & PICKLES',
        width: 2.9,
        bg: 0x7a3b1c,
        fg: 0xffe4a8,
        stripeA: PALETTE.clothYellow,
        stripeB: PALETTE.clothRed,
        lit: true,
      },
    },
    x: 16.6,
    z: 25.3,
    rotY: 0,
    width: 8.8,
  },
  // Narrow two-storey corner house on the south-west edge of the chowk.
  {
    design: {
      name: 'house_bazaar_corner',
      floors: 2,
      wall: 'plaster',
      wallColor: PALETTE.plasterCream,
      seed: 72,
      windows: 1,
      litRatio: 0.55,
      doorSide: 1,
      flowerWindow: 0,
      roofColor: PALETTE.roofTile,
      roofRise: 1.15,
    },
    x: 21.0,
    z: 17.95,
    rotY: HALF_PI, // faces +x into the chowk
    width: 3.9,
  },
  // South row of the chowk, facing north.
  {
    design: {
      name: 'house_bazaar_sweets',
      floors: 3,
      wall: 'plaster',
      wallColor: PALETTE.plasterOchre,
      seed: 73,
      windows: 3,
      litRatio: 0.48,
      doorSide: -1,
      balconyFloor: 2,
      balconySpan: 6.0,
      flowerWindow: 1,
      roofColor: PALETTE.roofTile,
      roofRise: 1.36,
      shop: {
        text: 'मिठाई पसल',
        sub: 'SWEETS & JERI',
        width: 2.8,
        bg: 0x6b2b3a,
        fg: 0xffe3a6,
        stripeA: PALETTE.plasterTeal,
        stripeB: PALETTE.clothWhite,
        lit: true,
      },
    },
    x: 25.5,
    z: 16.0,
    rotY: 0,
    width: 9.0,
  },
  {
    design: {
      name: 'house_bazaar_jewels',
      floors: 3,
      wall: 'brick',
      wallColor: PALETTE.brickWarm,
      seed: 74,
      windows: 3,
      litRatio: 0.42,
      doorSide: 1,
      balconyFloor: 2,
      balconySpan: 6.2,
      flowerWindow: 0,
      roofColor: PALETTE.roofTileWarm,
      roofRise: 1.38,
      dormer: true,
      shop: {
        text: 'गहना पसल',
        sub: 'JEWELLERY & BEADS',
        width: 3.0,
        bg: 0x5d1f2b,
        fg: 0xffe4a8,
        stripeA: PALETTE.marigold,
        stripeB: PALETTE.clothRed,
        lit: true,
      },
    },
    x: 34.5,
    z: 16.0,
    rotY: 0,
    width: 9.0,
  },
  // East row, facing west (-x).
  {
    design: {
      name: 'house_bazaar_brass',
      floors: 3,
      wall: 'plaster',
      wallColor: PALETTE.plasterRose,
      seed: 75,
      windows: 3,
      litRatio: 0.46,
      doorSide: -1,
      balconyFloor: 2,
      balconySpan: 6.4,
      flowerWindow: 2,
      roofColor: PALETTE.roofTile,
      roofRise: 1.36,
      shop: {
        text: 'भाँडा पसल',
        sub: 'BRASS & UTENSILS',
        width: 2.9,
        bg: 0x5a3520,
        fg: 0xffe5ae,
        stripeA: PALETTE.clothOrange,
        stripeB: PALETTE.plasterCream,
        lit: true,
      },
    },
    x: 39.0,
    z: 20.7,
    rotY: -HALF_PI,
    width: 9.4,
  },
  {
    design: {
      name: 'house_bazaar_pan',
      floors: 4,
      wall: 'brick',
      wallColor: PALETTE.brick,
      seed: 76,
      windows: 3,
      litRatio: 0.44,
      doorSide: 1,
      balconyFloor: 2,
      balconySpan: 6.6,
      flowerWindow: 1,
      roofColor: PALETTE.roofTileWarm,
      roofRise: 1.42,
      dormer: true,
      shop: {
        text: 'पान पसल',
        sub: 'PAN & SWEETS',
        width: 2.8,
        bg: 0x2e5a3e,
        fg: 0xffe8b0,
        stripeA: PALETTE.clothGreen,
        stripeB: PALETTE.clothWhite,
        lit: true,
      },
    },
    x: 39.0,
    z: 30.1,
    rotY: -HALF_PI,
    width: 9.4,
  },
  // North row, facing south (-z), running back toward the pagoda.
  {
    design: {
      name: 'house_bazaar_wood',
      floors: 2,
      wall: 'plaster',
      wallColor: PALETTE.plasterTeal,
      seed: 77,
      windows: 2,
      litRatio: 0.5,
      doorSide: 1,
      flowerWindow: 1,
      roofColor: PALETTE.roofTile,
      roofRise: 1.3,
      shop: {
        text: 'काठ पसल',
        sub: 'WOOD & MASKS',
        width: 2.7,
        bg: 0x5b3520,
        fg: 0xffe2a8,
        stripeA: PALETTE.clothOrange,
        stripeB: PALETTE.plasterCream,
        lit: true,
      },
    },
    x: 8.9,
    z: 34.8,
    rotY: Math.PI,
    width: 8.6,
  },
  {
    design: {
      name: 'house_bazaar_north_home',
      floors: 3,
      wall: 'brick',
      wallColor: PALETTE.brick,
      seed: 78,
      windows: 2,
      litRatio: 0.42,
      doorSide: -1,
      balconyFloor: 2,
      balconySpan: 5.6,
      flowerWindow: 0,
      roofColor: PALETTE.roofTileWarm,
      roofRise: 1.38,
    },
    x: 17.5,
    z: 34.8,
    rotY: Math.PI,
    width: 8.6,
  },
  {
    design: {
      name: 'house_bazaar_achaar',
      floors: 3,
      wall: 'plaster',
      wallColor: PALETTE.plasterBlue,
      seed: 79,
      windows: 3,
      litRatio: 0.46,
      doorSide: 1,
      balconyFloor: 2,
      balconySpan: 6.0,
      flowerWindow: 1,
      roofColor: PALETTE.roofTile,
      roofRise: 1.34,
      shop: {
        text: 'अचार पसल',
        sub: 'PICKLES & ACHAAR',
        width: 2.8,
        bg: 0x6c2e1e,
        fg: 0xffe4a8,
        stripeA: PALETTE.clothRed,
        stripeB: PALETTE.clothYellow,
        lit: true,
      },
    },
    x: 26.1,
    z: 34.8,
    rotY: Math.PI,
    width: 8.6,
  },
  {
    design: {
      name: 'house_bazaar_north_east',
      floors: 3,
      wall: 'plaster',
      wallColor: PALETTE.plasterMint,
      seed: 80,
      windows: 3,
      litRatio: 0.4,
      doorSide: -1,
      balconyFloor: 2,
      balconySpan: 5.8,
      flowerWindow: 2,
      roofColor: PALETTE.roofTileWarm,
      roofRise: 1.36,
      dormer: true,
    },
    x: 34.7,
    z: 34.8,
    rotY: Math.PI,
    width: 8.6,
  },
];

export interface BazaarVendor {
  position: THREE.Vector3;
  rotY: number;
}

export interface BazaarInfo {
  vendors: {
    veg: BazaarVendor;
    flowers: BazaarVendor;
    spice: BazaarVendor;
  };
}

export type StallGoods = 'veg' | 'flowers' | 'spice';

export interface StallSpec {
  name: string;
  x: number;
  z: number;
  rotY: number;
  signText: string;
  signSub: string;
  signBg: number;
  signFg: number;
  stripeA: number;
  stripeB: number;
  goods: StallGoods;
}

function localToWorld(spec: { x: number; z: number; rotY: number }, lx: number, lz: number): THREE.Vector3 {
  const c = Math.cos(spec.rotY);
  const s = Math.sin(spec.rotY);
  return new THREE.Vector3(spec.x + lx * c + lz * s, 0, spec.z - lx * s + lz * c);
}

// Wooden market stall: striped awning, counter, hanging sign, warm bulbs and
// produce/spice/flower goods. Batched into a handful of draw calls.
export function buildStall(
  scene: THREE.Object3D,
  physics: RAPIER.World,
  life: LifeSystem,
  spec: StallSpec,
): BazaarVendor {
  const g = new THREE.Group();
  g.name = spec.name;
  g.position.set(spec.x, 0.04, spec.z);
  g.rotation.y = spec.rotY;
  scene.add(g);

  // Counter cabinet with a thick top.
  addBox(g, 2.7, 0.9, 0.62, WOOD_WARM, 0, 0.49, 1.15, { outline: 0.03 });
  addBox(g, 2.86, 0.08, 0.8, WOOD_LIGHT, 0, 0.96, 1.15, { outline: 0.022 });
  // Painted cloth panel across the counter front.
  addBox(g, 2.5, 0.62, 0.04, toon(spec.stripeA), 0, 0.48, 1.47, { cast: false });
  for (const dx of [-0.82, 0, 0.82]) {
    addBox(g, 0.2, 0.2, 0.05, toon(spec.stripeB), dx, 0.48, 1.49, {
      rotZ: Math.PI / 4,
      cast: false,
    });
  }

  // Timber posts and beams.
  const postH = 2.55;
  for (const sx of [-1.5, 1.5]) {
    for (const sz of [0.1, 1.95]) {
      addBox(g, 0.1, postH, 0.1, WOOD_DARK, sx, postH / 2, sz, { outline: 0.024 });
    }
    addBox(g, 0.085, 0.085, 2.0, WOOD_DARK, sx, 2.5, 1.02, { outline: 0.02 });
  }
  addBox(g, 3.16, 0.1, 0.1, WOOD_DARK, 0, 2.5, 1.95, { outline: 0.022 });
  addBox(g, 3.16, 0.1, 0.1, WOOD_DARK, 0, 2.54, 0.1, { outline: 0.022 });

  // Striped cloth awning sloping toward the plaza.
  const awMat = texToon(stripedTexture(spec.stripeA, spec.stripeB), 6, 1, 0xffffff, {
    side: THREE.DoubleSide,
  });
  addBox(g, 3.5, 0.06, 2.14, awMat, 0, 2.58, 1.02, { rotX: 0.2, outline: 0.024 });
  addBox(g, 3.5, 0.24, 0.045, awMat, 0, 2.25, 2.0, { outline: 0.018 });
  for (let i = 0; i < 8; i++) {
    addBox(
      g,
      0.28,
      0.17,
      0.04,
      toon(i % 2 === 0 ? spec.stripeA : spec.stripeB),
      -1.48 + i * 0.42,
      2.09,
      2.005,
      { rotZ: Math.PI / 4, cast: false },
    );
  }

  // Hanging painted sign.
  addBox(g, 2.25, 0.42, 0.075, WOOD_DARK, 0, 1.8, 1.88, { outline: 0.024 });
  for (const cx of [-0.88, 0.88]) {
    addBox(g, 0.045, 0.4, 0.045, WOOD, cx, 2.2, 1.88, { cast: false });
  }
  const signMat = new THREE.MeshBasicMaterial({
    map: signTexture(spec.signText, spec.signBg, spec.signFg, spec.signSub),
    toneMapped: true,
  });
  addMesh(g, new THREE.PlaneGeometry(2.15, 0.36), signMat, 0, 1.8, 1.922, { cast: false, receive: false });

  // Marigold garland under the awning beam.
  addMarigoldGarland(g, new THREE.Vector3(-1.42, 2.42, 1.88), new THREE.Vector3(0, 2.42, 1.9), 0.2, 7, 0.062);
  addMarigoldGarland(g, new THREE.Vector3(0, 2.42, 1.9), new THREE.Vector3(1.42, 2.42, 1.88), 0.2, 7, 0.062);

  // Warm bulbs under the awning.
  const bulbMat = glowMaterial(0xffc06a, 3.1);
  for (let i = 0; i < 4; i++) {
    const bx = -1.05 + i * 0.7;
    const by = 2.27 - Math.sin((i / 3) * Math.PI) * 0.07;
    addBox(g, 0.03, 0.12, 0.03, WOOD_DARK, bx, by + 0.1, 1.62, { cast: false });
    addSphere(g, 0.052, bulbMat, bx, by, 1.62, 9, 7, { cast: false, receive: false });
  }

  const topY = 1.0; // counter top surface
  if (spec.goods === 'veg') {
    buildVegGoods(g, topY);
  } else if (spec.goods === 'flowers') {
    buildFlowerGoods(g, topY);
  } else {
    buildSpiceGoods(g, topY);
    const p = localToWorld(spec, -0.75, 1.15);
    life.addSteam(new THREE.Vector3(p.x, 1.78 + 0.04, p.z), {
      count: 7,
      height: 1.7,
      spread: 0.2,
      size: 0.42,
      alpha: 0.58,
      speed: 0.33,
    });
  }

  // Crate stack beside the counter.
  const crateMat = toon(PALETTE.woodWarm);
  addBox(g, 0.72, 0.5, 0.62, crateMat, 1.78, 0.29, 0.85, { outline: 0.024 });
  addBox(g, 0.62, 0.44, 0.56, toon(PALETTE.wood), 1.84, 0.76, 0.9, { rotY: 0.14, outline: 0.022 });

  // Collider covers counter, posts and the crate stack.
  const ccx = spec.x + Math.sin(spec.rotY) * 1.15;
  const ccz = spec.z + Math.cos(spec.rotY) * 1.15;
  addFixedCuboid(physics, 2.1, 1.3, 1.0, ccx, 0.72, ccz, spec.rotY);

  batchStatic(g);
  const v = localToWorld(spec, 0.1, 0.68);
  return { position: new THREE.Vector3(v.x, 0.04, v.z), rotY: spec.rotY };
}

function buildVegGoods(g: THREE.Group, topY: number): void {
  const basket = toon(0xb98348);
  const basketDark = toon(0x8c5f32);
  const produce: Array<[number, number, number, number]> = [
    [-0.95, 0xd24a36, 0.15, 0.075], // tomatoes
    [-0.45, 0xe08a2e, 0.16, 0.08], // pumpkins / squash
    [0.05, 0x5d9442, 0.16, 0.075], // gourds / greens
    [0.55, 0xe6cf9c, 0.14, 0.065], // radish / potatoes
  ];
  for (let i = 0; i < produce.length; i++) {
    const [x, color, r, pr] = produce[i];
    addCylinder(g, r + 0.03, r, 0.16, i % 2 === 0 ? basket : basketDark, x, topY + 0.08, 1.1, 12, {
      outline: 0.018,
    });
    // Produce mounds inside each basket.
    for (let k = 0; k < 5; k++) {
      const a = k * 1.26 + i;
      const rr = k === 4 ? 0 : r * 0.56;
      addSphere(
        g,
        pr,
        toon(color),
        x + Math.cos(a) * rr,
        topY + 0.17 + (k === 4 ? 0.05 : 0),
        1.1 + Math.sin(a) * rr * 0.75,
        7,
        5,
        { outline: 0.014 },
      );
    }
  }
  // Hanging bunch of bananas from the awning beam.
  for (let i = 0; i < 4; i++) {
    const s = addSphere(g, 0.07, toon(0xf0c94a), -1.2 + i * 0.055, 2.12 - i * 0.05, 1.74 - i * 0.03, 6, 5, {
      cast: false,
    });
    s.scale.set(0.8, 1.5, 0.8);
  }
  // Gunny sacks leaning at the side.
  const sack = toon(0xcaa878);
  for (let i = 0; i < 2; i++) {
    const s = addSphere(g, 0.24, sack, -1.72 - i * 0.06, 0.26, 0.62 + i * 0.34, 8, 6, { outline: 0.02 });
    s.scale.set(0.85, 1.12, 0.82);
  }
}

function buildFlowerGoods(g: THREE.Group, topY: number): void {
  const basket = toon(0xb98348);
  // Baskets heaped with marigold and rose petals.
  for (let i = 0; i < 3; i++) {
    const x = -0.85 + i * 0.8;
    addCylinder(g, 0.27, 0.23, 0.16, basket, x, topY + 0.08, 1.1, 12, { outline: 0.018 });
    for (let k = 0; k < 4; k++) {
      const a = k * 1.57 + i * 0.6;
      const rr = k === 3 ? 0 : 0.1;
      addSphere(
        g,
        0.11,
        i === 1 ? toon(PALETTE.clothRed) : k % 2 === 0 ? MARIGOLD : MARIGOLD_LIGHT,
        x + Math.cos(a) * rr,
        topY + 0.2,
        1.1 + Math.sin(a) * rr * 0.8,
        7,
        5,
        { outline: 0.014 },
      );
    }
  }
  // Garland swags strung along the front beam (local z = 1.9).
  addMarigoldGarland(g, new THREE.Vector3(-1.42, 1.56, 1.93), new THREE.Vector3(-0.48, 1.56, 1.95), 0.34, 8, 0.066);
  addMarigoldGarland(g, new THREE.Vector3(-0.48, 1.56, 1.95), new THREE.Vector3(0.48, 1.56, 1.95), 0.34, 8, 0.066);
  addMarigoldGarland(g, new THREE.Vector3(0.48, 1.56, 1.95), new THREE.Vector3(1.42, 1.56, 1.93), 0.34, 8, 0.066);
  // A brass vase of stems on the counter end.
  addCylinder(g, 0.09, 0.13, 0.32, BRASS, 1.05, topY + 0.16, 1.12, 10, { outline: 0.016 });
  for (let i = 0; i < 5; i++) {
    const a = i * 1.26;
    addSphere(
      g,
      0.06,
      i % 2 === 0 ? toon(PALETTE.marigold) : toon(0xf06f7a),
      1.05 + Math.cos(a) * 0.14,
      topY + 0.42 + (i % 2) * 0.05,
      1.12 + Math.sin(a) * 0.12,
      6,
      5,
      { cast: false },
    );
  }
}

function buildSpiceGoods(g: THREE.Group, topY: number): void {
  // Shallow brass bowls of ground spice.
  const spices: Array<[number, number, number]> = [];
  for (let i = 0; i < 4; i++) {
    const x = 0.42 + i * 0.2;
    const colors = [0xc9381f, 0xe3a12b, 0x8a5a2f, 0x6f8a3a];
    spices.push([x, colors[i], 0.11]);
  }
  for (const [x, color, r] of spices) {
    addCylinder(g, r, r * 0.82, 0.09, BRASS, x, topY + 0.045, 1.1, 12, { outline: 0.014 });
    addSphere(g, r * 0.72, toon(color), x, topY + 0.11, 1.1, 8, 5, { cast: false });
  }
  // Miniature momo steamer stack (steam added by the caller).
  const sx = -0.75;
  const sz = 1.15;
  const toonBasket = toon(PALETTE.stackBasket, { flat: true });
  const toonLid = toon(PALETTE.stackLid, { flat: true });
  addCylinder(g, 0.19, 0.19, 0.155, toonBasket, sx, topY + 0.08, sz, 14, { outline: 0.02 });
  addCylinder(g, 0.19, 0.19, 0.155, toonBasket, sx, topY + 0.24, sz, 14, { outline: 0.02 });
  addCylinder(g, 0.18, 0.19, 0.14, toonBasket, sx, topY + 0.39, sz, 14, { outline: 0.02 });
  addCylinder(g, 0.15, 0.185, 0.09, toonLid, sx, topY + 0.51, sz, 14, { outline: 0.02 });
  addSphere(g, 0.055, toonLid, sx, topY + 0.58, sz, 8, 6, { outline: 0.016 });
  // Brass kettle next to the baskets.
  addCylinder(g, 0.19, 0.23, 0.3, BRASS, -0.22, topY + 0.17, 1.15, 14, { outline: 0.022 });
  addCylinder(g, 0.13, 0.19, 0.08, BRASS, -0.22, topY + 0.36, 1.15, 14, { outline: 0.016 });
  addSphere(g, 0.05, GOLD_BRIGHT, -0.22, topY + 0.44, 1.15, 9, 7, { outline: 0.012 });
  addCylinder(g, 0.03, 0.06, 0.36, BRASS, -0.03, topY + 0.24, 1.15, 9, { rotZ: -0.95, outline: 0.016 });
  // Glass jars of whole spices on the back shelf line.
  for (let i = 0; i < 3; i++) {
    addCylinder(g, 0.075, 0.075, 0.24, toon(0xd7cdb5), 0.18 + i * 0.26, topY + 0.12, 0.96, 10, {
      outline: 0.014,
      cast: false,
    });
  }
}

// Large pipal tree in a circular brick planter.
export function buildPipalTree(scene: THREE.Object3D, physics: RAPIER.World, x: number, z: number): void {
  const g = new THREE.Group();
  g.name = 'bazaar_tree';
  g.position.set(x, 0, z);
  scene.add(g);

  const brick = texToon(pavingTexture(PALETTE.brickWarm, PALETTE.brickDark, 37), 2.4, 0.9);
  const soil = toon(0x5c4634);
  addCylinder(g, 2.18, 2.32, 0.52, brick, 0, 0.3, 0, 28, { outline: 0.036 });
  addCylinder(g, 2.32, 2.32, 0.14, STONE_LIGHT, 0, 0.62, 0, 28, { outline: 0.026 });
  addCylinder(g, 2.0, 2.0, 0.09, soil, 0, 0.63, 0, 24, { cast: false });
  // A ring of marigolds and a little brass offering bell on the rim.
  for (let i = 0; i < 14; i++) {
    const a = (i / 14) * Math.PI * 2;
    addSphere(
      g,
      0.075,
      i % 2 === 0 ? MARIGOLD : MARIGOLD_LIGHT,
      Math.cos(a) * 2.12,
      0.71,
      Math.sin(a) * 2.12,
      6,
      5,
      { cast: false },
    );
  }
  addCylinder(g, 0.05, 0.08, 0.18, BRASS, 2.0, 0.76, -0.85, 8, { outline: 0.014 });
  addSphere(g, 0.1, GOLD_BRIGHT, 2.0, 0.66, -0.85, 10, 8, { outline: 0.016 });

  // Gnarled trunk: tapered, slightly offset segments.
  const bark = toon(0x6a4a36);
  const barkDark = toon(0x4c3327);
  addCylinder(g, 0.62, 0.78, 0.7, barkDark, 0, 0.99, 0, 12, { outline: 0.036 });
  addCylinder(g, 0.48, 0.62, 1.5, bark, 0.08, 2.0, 0.04, 12, { outline: 0.034 });
  addCylinder(g, 0.36, 0.48, 1.5, bark, 0.24, 3.32, 0.06, 11, { outline: 0.03 });
  addCylinder(g, 0.24, 0.36, 1.3, barkDark, 0.42, 4.55, 0.02, 10, { outline: 0.028 });

  // Main limbs spreading to the canopy.
  const limbs: Array<[number, number, number, number, number]> = [
    [1.5, 3.2, 0.5, 0.62, 1.4],
    [-1.4, 3.0, 0.9, -0.7, 1.5],
    [0.4, 2.9, -1.5, 1.15, -0.55],
    [-0.3, 2.8, 1.45, -0.35, 0.7],
  ];
  for (const [bx, by, bz, tiltX, tiltZ] of limbs) {
    const limb = addCylinder(g, 0.16, 0.28, 2.3, bark, bx, by, bz, 8, { outline: 0.026 });
    limb.rotation.set(tiltX, 0, tiltZ);
  }

  // Layered leaf masses.
  const puffs: Array<[number, number, number, number, number, number]> = [
    [0.0, 6.9, 0.0, 2.5, 1.7, 0],
    [2.3, 6.2, 0.7, 1.8, 1.35, 1],
    [-2.1, 6.1, 0.9, 1.75, 1.3, 2],
    [0.5, 5.9, -2.2, 1.85, 1.35, 1],
    [-0.5, 6.0, 2.2, 1.7, 1.3, 1],
    [1.7, 7.3, -1.3, 1.5, 1.15, 0],
    [-1.6, 7.2, -1.0, 1.45, 1.1, 0],
    [0.0, 7.9, 0.3, 1.55, 1.15, 2],
    [2.9, 5.5, -0.6, 1.25, 1.0, 1],
    [-2.8, 5.5, -0.3, 1.3, 1.0, 2],
    [0.4, 5.3, 2.9, 1.25, 0.95, 2],
    [0.2, 5.4, -2.9, 1.3, 1.0, 0],
  ];
  const leafMats = [LEAF, LEAF_DARK, toon(PALETTE.leafWarm)];
  for (const [px, py, pz, r, squash, mi] of puffs) {
    const puff = addSphere(g, r, leafMats[mi], px, py, pz, 10, 7, { outline: 0.045 });
    puff.scale.y = squash / r;
    puff.rotation.set(mi * 0.4, mi * 1.1, 0);
  }

  // Garland tied around the trunk and a red cloth offering.
  addMarigoldGarland(g, new THREE.Vector3(-0.55, 1.7, 0.3), new THREE.Vector3(0.55, 1.7, 0.35), 0.3, 12, 0.055);
  addBox(g, 0.12, 0.5, 0.04, toon(PALETTE.clothRed), 0.5, 2.3, 0.18, { rotY: 0.4, outline: 0.014 });

  // Colliders: wide planter bowl + tall trunk for the camera sweep.
  addFixedCylinder(physics, 0.62, 2.28, x, 0.62, z);
  addFixedCylinder(physics, 2.2, 0.46, x + 0.15, 2.2, z + 0.05);

  batchStatic(g);
}

function addPavedGround(scene: THREE.Scene): void {
  const L = BAZAAR.lane;
  const Q = BAZAAR.chowk;
  const lanePave = texToon(pavingTexture(PALETTE.paver, PALETTE.paverDark, 31), 8.4, 4.8);
  const lane = addMesh(
    scene,
    new THREE.PlaneGeometry(L.x1 - L.x0, L.z1 - L.z0),
    lanePave,
    (L.x0 + L.x1) / 2,
    0.044,
    (L.z0 + L.z1) / 2,
    { rotX: -Math.PI / 2, cast: false, receive: true },
  );
  lane.name = 'bazaar_lane_paving';

  const chowkPave = texToon(pavingTexture(PALETTE.paver, PALETTE.paverDark, 32), 9.0, 9.4);
  const chowk = addMesh(
    scene,
    new THREE.PlaneGeometry(Q.x1 - Q.x0, Q.z1 - Q.z0),
    chowkPave,
    (Q.x0 + Q.x1) / 2,
    0.044,
    (Q.z0 + Q.z1) / 2,
    { rotX: -Math.PI / 2, cast: false, receive: true },
  );
  chowk.name = 'bazaar_chowk_paving';

  // Drivable asphalt ribbon along the lane with worn edge lines and dashes.
  // The strip starts at the main road edge so the turn reads as a street.
  const asphalt = texToon(asphaltTexture(), 4.0, 1.25);
  addMesh(scene, new THREE.PlaneGeometry(16.9, 5.2), asphalt, 12.65, 0.049, 30.04, {
    rotX: -Math.PI / 2,
    cast: false,
    receive: true,
  });
  const lineMat = toon(PALETTE.roadLine);
  for (const z of [27.55, 32.55]) {
    addMesh(scene, new THREE.PlaneGeometry(16.6, 0.1), lineMat, 12.6, 0.054, z, {
      rotX: -Math.PI / 2,
      cast: false,
      receive: false,
    });
  }
  for (let x = 6.4; x <= 19.2; x += 2.6) {
    addMesh(scene, new THREE.PlaneGeometry(1.35, 0.15), lineMat, x, 0.054, 30.04, {
      rotX: -Math.PI / 2,
      cast: false,
      receive: false,
    });
  }

  // Concentric stone rings set into the chowk around the pipal planter.
  const ringMat = toon(PALETTE.stoneDark);
  const ringMatLight = toon(PALETTE.stoneLight);
  addMesh(
    scene,
    new THREE.RingGeometry(2.42, 2.72, 36),
    ringMat,
    BAZAAR.tree.x,
    0.048,
    BAZAAR.tree.z,
    { rotX: -Math.PI / 2, cast: false, receive: true },
  );
  addMesh(
    scene,
    new THREE.RingGeometry(3.05, 3.18, 36),
    ringMatLight,
    BAZAAR.tree.x,
    0.048,
    BAZAAR.tree.z,
    { rotX: -Math.PI / 2, cast: false, receive: true },
  );
}

export function buildBazaar(scene: THREE.Scene, physics: RAPIER.World, life: LifeSystem): BazaarInfo {
  addPavedGround(scene);

  for (const h of HOUSES) {
    buildHouseAt(scene, physics, h.design, { x: h.x, z: h.z, rotY: h.rotY, width: h.width });
  }

  const stalls: StallSpec[] = [
    {
      name: 'bazaar_stall_veg',
      x: 25.0,
      z: 17.3,
      rotY: 0,
      signText: 'तरकारी पसल',
      signSub: 'TARKARI · FRESH VEG',
      signBg: 0x2f5a35,
      signFg: 0xffe6ad,
      stripeA: PALETTE.clothGreen,
      stripeB: PALETTE.clothWhite,
      goods: 'veg',
    },
    {
      name: 'bazaar_stall_flowers',
      x: 38.2,
      z: 27.0,
      rotY: -HALF_PI,
      signText: 'फूल पसल',
      signSub: 'PHOOL · GARLANDS',
      signBg: 0x6f2a1d,
      signFg: 0xffe2a2,
      stripeA: PALETTE.clothYellow,
      stripeB: PALETTE.marigold,
      goods: 'flowers',
    },
    {
      name: 'bazaar_stall_spice',
      x: 25.4,
      z: 33.5,
      rotY: Math.PI,
      signText: 'मसला मोमो',
      signSub: 'MASALA · STEAM MOMOS',
      signBg: 0x6b281a,
      signFg: 0xffe2a4,
      stripeA: PALETTE.clothRed,
      stripeB: PALETTE.clothYellow,
      goods: 'spice',
    },
  ];
  const vendors = {} as BazaarInfo['vendors'];
  for (const s of stalls) {
    const vendor = buildStall(scene, physics, life, s);
    if (s.goods === 'veg') vendors.veg = vendor;
    else if (s.goods === 'flowers') vendors.flowers = vendor;
    else vendors.spice = vendor;
  }

  buildPipalTree(scene, physics, BAZAAR.tree.x, BAZAAR.tree.z);

  // Flag poles at two chowk corners with prayer flags strung from the tree.
  const poleSpots: Array<[number, number, number]> = [
    [22.6, 33.9, 5.6],
    [37.6, 17.3, 5.6],
  ];
  for (const [px, pz, ph] of poleSpots) {
    addCylinder(scene, 0.07, 0.12, ph, WOOD_DARK, px, ph / 2, pz, 8, { outline: 0.026 });
    addCylinder(scene, 0.11, 0.14, 0.16, GOLD, px, 0.08, pz, 10, { outline: 0.02 });
    addSphere(scene, 0.12, GOLD_BRIGHT, px, ph + 0.08, pz, 12, 8, { outline: 0.02 });
    addFixedCuboid(physics, 0.15, 1.4, 0.15, px, 1.4, pz);
  }
  const treeTop = new THREE.Vector3(BAZAAR.tree.x + 0.35, 7.3, BAZAAR.tree.z);
  prayerFlagLine(scene, life, treeTop, new THREE.Vector3(22.6, 5.35, 33.9), {
    sag: 1.15,
    count: 15,
    size: 0.34,
  });
  prayerFlagLine(scene, life, treeTop, new THREE.Vector3(37.6, 5.35, 17.3), {
    sag: 1.15,
    count: 15,
    size: 0.34,
  });

  // Power lines feeding the bazaar.
  const p1 = addUtilityPole(scene, 20.6, 34.15, 5.9, 0.4);
  const p2 = addUtilityPole(scene, 38.2, 16.85, 5.9, -0.15);
  addFixedCuboid(physics, 0.16, 2.4, 0.16, 20.6, 2.4, 34.15);
  addFixedCuboid(physics, 0.16, 2.4, 0.16, 38.2, 2.4, 16.85);
  const wireMat = toon(0x251b1f);
  // Feeds from the main street pole at (5.95, 23.2) and between bazaar poles.
  addWire(scene, new THREE.Vector3(6.2, 5.75, 23.2), new THREE.Vector3(p1.x, 5.4, p1.z), 0.65, 0.026, wireMat);
  addWire(scene, new THREE.Vector3(p1.x, 5.35, p1.z), new THREE.Vector3(p2.x, 5.35, p2.z), 1.2, 0.026, wireMat);
  addWire(scene, new THREE.Vector3(p1.x, 4.9, p1.z), new THREE.Vector3(p2.x, 4.9, p2.z), 1.5, 0.032, wireMat);
  addWire(scene, new THREE.Vector3(8.9, 8.2, 40.2), new THREE.Vector3(p1.x, 5.45, p1.z), 0.4, 0.02, wireMat);
  addWire(scene, new THREE.Vector3(p2.x, 5.45, p2.z), new THREE.Vector3(44.4, 8.6, 20.7), 0.35, 0.02, wireMat);

  // Planters, a roadside chaitya and drifting petals by the tree.
  const planters: Array<[number, number, number, number]> = [
    [21.55, 25.75, 0.95, 11],
    [36.0, 34.35, 0.92, 12],
    [38.15, 23.4, 0.9, 13],
    [22.8, 16.65, 0.9, 14],
  ];
  for (const [px, pz, s, seed] of planters) {
    addPlanter(scene, px, pz, seed, s);
    addFixedCylinder(physics, 0.3 * s, 0.42 * s, px, 0.42 * s, pz);
  }
  // Chaitya set against the narrow corner house, facing the chowk.
  buildChaitya(scene, physics, 21.6, 18.4, HALF_PI);
  life.addPetals(scene, new THREE.Vector3(29.0, 3.4, 25.6), 14, 5.4);

  return { vendors };
}
