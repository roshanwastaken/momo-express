import * as THREE from 'three';
import { RAPIER } from './physics';
import { PALETTE, toon, texToon } from './palette';
import { brickTexture, plasterTexture, roofTexture, stripedTexture, signTexture, woodTexture, makeRng } from './textures';
import {
  addBox,
  addMesh,
  addCylinder,
  addFixedCuboid,
  addMergedBoxes,
  batchStatic,
  type MergedBox,
} from './build';

export const WOOD_DARK = toon(PALETTE.woodDark);
export const WOOD = toon(PALETTE.wood);
export const WOOD_WARM = toon(PALETTE.woodWarm);
export const WOOD_LIGHT = toon(PALETTE.woodLight);
export const STONE = toon(PALETTE.stone);
export const STONE_LIGHT = toon(PALETTE.stoneLight);
export const STONE_DARK = toon(PALETTE.stoneDark);
export const BRICK = toon(PALETTE.brick);
export const BRICK_DARK = toon(PALETTE.brickDark);
export const GOLD = toon(PALETTE.gold, { emissive: 0x4a2a06, emissiveIntensity: 0.32 });
export const GOLD_BRIGHT = toon(PALETTE.goldBright, { emissive: 0x6a3c08, emissiveIntensity: 0.45 });
export const BRASS = toon(PALETTE.brass, { emissive: 0x2b1a05, emissiveIntensity: 0.2 });
export const WHITE_WASH = toon(0xf5ecdc);
export const PANE_DARK = toon(0x2f4658, { emissive: 0x1c3042, emissiveIntensity: 0.5 });
export const PANE_LIT = toon(0xffc45c, { emissive: 0xff9a3c, emissiveIntensity: 1.05 });
export const PANE_LIT_DIM = toon(0xf3a84a, { emissive: 0xd97a2e, emissiveIntensity: 0.7 });
export const LEAF = toon(PALETTE.leaf);
export const LEAF_DARK = toon(PALETTE.leafDark);
export const MARIGOLD = toon(PALETTE.marigold, { emissive: 0x7a3200, emissiveIntensity: 0.25 });
export const MARIGOLD_LIGHT = toon(PALETTE.marigoldLight, { emissive: 0x6a4200, emissiveIntensity: 0.22 });
const INK_WOOD = toon(0x2a1a16);

// ---------- Newari windows, doors, balconies, shop fronts ----------

export interface WindowOpts {
  lit?: boolean;
  dim?: boolean;
  outline?: number;
  lintel?: boolean;
  scaleDetail?: boolean;
  simple?: boolean; // distant skyline windows: no outline/sill/boss
}

// A carved Newari jhyal: deep timber frame, lattice bars, projecting sill and
// a carved lintel with a small gilt boss. Trim is merged per material so each
// window costs only a handful of draw calls.
export function addNewariWindow(
  parent: THREE.Object3D,
  x: number,
  y: number,
  z: number,
  w: number,
  h: number,
  opts: WindowOpts = {},
): THREE.Group {
  const g = new THREE.Group();
  g.position.set(x, y, z);
  parent.add(g);
  const out = opts.outline ?? 0.026;
  const simple = opts.simple ?? false;
  const hasLintel = opts.lintel !== false;

  // Dark timber backboard, lintel and brackets merged into one mesh.
  const dark: MergedBox[] = [{ w, h, d: 0.13, x: 0, y: 0, z: 0.03 }];
  if (hasLintel) {
    dark.push({ w: w + 0.36, h: 0.14, d: 0.22, x: 0, y: h / 2 + 0.1, z: 0.07 });
    for (const s of [-1, 1]) {
      dark.push({ w: 0.08, h: 0.2, d: 0.15, x: s * (w / 2 + 0.04), y: h / 2 - 0.1, z: 0.06 });
    }
  }
  addMergedBoxes(g, dark, WOOD_DARK, { outline: simple ? 0 : out, cast: !simple });

  // Glowing or cool glass pane, sitting just proud of the frame.
  const pane = addBox(
    g,
    w - 0.18,
    h - 0.18,
    0.045,
    opts.lit ? (opts.dim ? PANE_LIT_DIM : PANE_LIT) : PANE_DARK,
    0,
    0,
    0.095,
    { cast: false, receive: !simple },
  );
  pane.name = 'window_pane';

  // Lattice bars.
  const iw = w - 0.2;
  const ih = h - 0.2;
  const bars: MergedBox[] = [];
  const bar = 0.048;
  for (const fx of [-0.25, 0.25]) {
    bars.push({ w: bar, h: ih, d: 0.05, x: fx * iw, y: 0, z: 0.13 });
  }
  for (const fy of [-0.24, 0.24]) {
    bars.push({ w: iw, h: bar, d: 0.05, x: 0, y: fy * ih, z: 0.13 });
  }
  // Inner carved square in the middle.
  const c = Math.min(iw, ih) * 0.22;
  bars.push({ w: c, h: bar * 0.8, d: 0.055, x: 0, y: c * 0.6, z: 0.14, rotZ: Math.PI / 4 });
  bars.push({ w: c, h: bar * 0.8, d: 0.055, x: 0, y: c * 0.6, z: 0.14, rotZ: -Math.PI / 4 });
  addMergedBoxes(g, bars, WOOD_WARM, { cast: false, receive: !simple });

  if (simple) return g;

  // Projecting sill.
  addBox(g, w + 0.28, 0.1, 0.28, WOOD_LIGHT, 0, -h / 2 - 0.07, 0.1, { outline: 0.02 });

  if (hasLintel) {
    addBox(g, 0.11, 0.11, 0.04, GOLD, 0, h / 2 + 0.1, 0.185, {
      cast: false,
      receive: false,
      rotZ: Math.PI / 4,
    });
  }
  return g;
}

export function addFlowerBox(parent: THREE.Object3D, x: number, y: number, z: number, width = 1.0, seed = 1): void {
  addBox(parent, width, 0.16, 0.24, WOOD_WARM, x, y, z, { outline: 0.016, cast: false });
  const rnd = makeRng(seed * 71 + 13);
  const leavesA: MergedBox[] = [];
  const leavesB: MergedBox[] = [];
  const flowersA: MergedBox[] = [];
  const flowersB: MergedBox[] = [];
  const n = Math.max(4, Math.round(width * 5));
  for (let i = 0; i < n; i++) {
    const fx = -width / 2 + 0.08 + (width - 0.16) * (i / (n - 1));
    const lh = 0.16 + rnd() * 0.15;
    const item: MergedBox = {
      w: 0.13 + rnd() * 0.05,
      h: lh,
      d: 0.15,
      x: fx + (rnd() - 0.5) * 0.05,
      y: y + 0.08 + lh / 2,
      z: z + (rnd() - 0.5) * 0.06,
      rotZ: (rnd() - 0.5) * 0.35,
    };
    (i % 2 ? leavesA : leavesB).push(item);
    const fl: MergedBox = {
      w: 0.08 + rnd() * 0.035,
      h: 0.08 + rnd() * 0.03,
      d: 0.09,
      x: fx + (rnd() - 0.5) * 0.12,
      y: y + 0.31 + rnd() * 0.07,
      z: z + 0.025 + (rnd() - 0.5) * 0.07,
      rotZ: rnd() * 1.2,
    };
    (i % 3 === 0 ? flowersB : flowersA).push(fl);
  }
  addMergedBoxes(parent, leavesA, LEAF, { cast: false });
  addMergedBoxes(parent, leavesB, LEAF_DARK, { cast: false });
  addMergedBoxes(parent, flowersA, MARIGOLD, { cast: false });
  addMergedBoxes(parent, flowersB, MARIGOLD_LIGHT, { cast: false });
}

export function addDoor(
  parent: THREE.Object3D,
  x: number,
  yBase: number,
  w = 1.05,
  h = 2.15,
  z = 0,
  opts: { dark?: boolean; outline?: number } = {},
): THREE.Group {
  const g = new THREE.Group();
  g.position.set(x, 0, z);
  parent.add(g);
  const out = opts.outline ?? 0.028;
  // Stone threshold step.
  addBox(g, w + 0.42, 0.15, 0.52, STONE_LIGHT, 0, yBase + 0.02, 0.22, { outline: 0.02 });
  addBox(g, w + 0.26, h + 0.16, 0.16, WOOD_DARK, 0, yBase + 0.12 + h / 2, 0.05, { outline: out });
  addBox(g, w, h, 0.1, opts.dark ? WOOD_DARK : WOOD_WARM, 0, yBase + 0.06 + h / 2, 0.09, { outline: 0.024 });
  // Recessed panels.
  addBox(g, w - 0.26, h * 0.3, 0.035, opts.dark ? WOOD_DARK : WOOD, 0, yBase + h * 0.32, 0.15, { cast: false });
  addBox(g, w - 0.26, h * 0.34, 0.035, opts.dark ? WOOD_DARK : WOOD, 0, yBase + h * 0.72, 0.15, { cast: false });
  // Gilt handles and a carved central post.
  addBox(g, 0.045, h, 0.06, WOOD_DARK, 0, yBase + 0.06 + h / 2, 0.16, { cast: false });
  for (const s of [-1, 1]) {
    addBox(g, 0.075, 0.075, 0.06, GOLD, s * 0.17, yBase + 1.04, 0.17, { cast: false });
  }
  // Door lamp above.
  addBox(g, 0.2, 0.1, 0.16, WOOD_DARK, 0, yBase + h + 0.26, 0.12, { outline: 0.016 });
  addBox(g, 0.13, 0.15, 0.13, GOLD_BRIGHT, 0, yBase + h + 0.16, 0.2, { cast: false });
  return g;
}

export function addBalcony(
  parent: THREE.Object3D,
  span: number,
  y: number,
  z = 0,
  depth = 0.62,
  opts: { railColor?: number } = {},
): void {
  const rail = opts.railColor !== undefined ? toon(opts.railColor) : WOOD_DARK;
  addBox(parent, span, 0.11, depth, WOOD_WARM, 0, y, z + depth / 2, { outline: 0.028 });
  // Joinery brackets under the slab.
  for (const fx of [-0.4, -0.12, 0.12, 0.4]) {
    addBox(parent, 0.13, 0.24, depth * 0.62, WOOD_DARK, fx * span, y - 0.16, z + depth * 0.28, { cast: false });
  }
  // Top and bottom rails.
  addBox(parent, span, 0.085, 0.095, rail, 0, y + 0.93, z + depth - 0.05, { outline: 0.024 });
  addBox(parent, span, 0.06, 0.075, rail, 0, y + 0.22, z + depth - 0.05, { cast: false });
  for (const s of [-1, 1]) {
    addBox(parent, 0.095, 0.085, depth, rail, s * (span / 2 - 0.048), y + 0.93, z + depth / 2, { outline: 0.02 });
    addBox(parent, 0.075, 0.06, depth, rail, s * (span / 2 - 0.048), y + 0.22, z + depth / 2, { cast: false });
  }
  const balusters: MergedBox[] = [];
  const n = Math.max(5, Math.round(span / 0.26));
  for (let i = 0; i <= n; i++) {
    const bx = -span / 2 + 0.06 + ((span - 0.12) * i) / n;
    balusters.push({ w: 0.055, h: 0.72, d: 0.055, x: bx, y: y + 0.57, z: z + depth - 0.05 });
  }
  for (const s of [-1, 1]) {
    for (let i = 1; i <= 2; i++) {
      balusters.push({
        w: 0.055,
        h: 0.72,
        d: 0.055,
        x: s * (span / 2 - 0.05),
        y: y + 0.57,
        z: z + (depth * i) / 3,
      });
    }
  }
  addMergedBoxes(parent, balusters, WOOD, { cast: true });
}

// ---------- Roof geometry ----------

export function makeHipRoofGeometry(W: number, D: number, rise: number, ov: number, inset: number): THREE.BufferGeometry {
  const hw = W / 2 + ov;
  const front = ov;
  const back = -D - ov;
  const zr = -D / 2;
  const xr0 = -W / 2 + inset;
  const xr1 = W / 2 - inset;
  const E0: [number, number, number] = [-hw, 0, front];
  const E1: [number, number, number] = [hw, 0, front];
  const E2: [number, number, number] = [hw, 0, back];
  const E3: [number, number, number] = [-hw, 0, back];
  const R0: [number, number, number] = [xr0, rise, zr];
  const R1: [number, number, number] = [xr1, rise, zr];

  const pos: number[] = [];
  const uv: number[] = [];
  const tri = (a: THREE.Vector3, b: THREE.Vector3, c: THREE.Vector3, ua: [number, number], ub: [number, number], uc: [number, number]) => {
    pos.push(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z);
    uv.push(ua[0], ua[1], ub[0], ub[1], uc[0], uc[1]);
  };
  const V = (p: [number, number, number]) => new THREE.Vector3(...p);
  const vE0 = V(E0), vE1 = V(E1), vE2 = V(E2), vE3 = V(E3), vR0 = V(R0), vR1 = V(R1);
  const TU = 2.2; // tile size in metres
  const TV = 1.9;
  const vFront = (front - zr) / TV;
  const vBack = (zr - back) / TV;
  // Front slope.
  tri(vE0, vE1, vR1, [0, 0], [(2 * hw) / TU, 0], [(xr1 + hw) / TU, vFront]);
  tri(vE0, vR1, vR0, [0, 0], [(xr1 + hw) / TU, vFront], [(xr0 + hw) / TU, vFront]);
  // Back slope.
  tri(vE2, vE3, vR0, [0, 0], [(2 * hw) / TU, 0], [(hw - xr0) / TU, vBack]);
  tri(vE2, vR0, vR1, [0, 0], [(hw - xr0) / TU, vBack], [(hw - xr1) / TU, vBack]);
  // Left hip.
  const zLen = front - back;
  tri(vE3, vE0, vR0, [0, 0], [zLen / TU, 0], [(front - zr) / TU, (hw + xr0) / TV * 0.8 + 0.5]);
  // Right hip.
  tri(vE1, vE2, vR1, [0, 0], [zLen / TU, 0], [(zr - back) / TU, (hw - xr1) / TV * 0.8 + 0.5]);

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  geo.computeVertexNormals();
  return geo;
}

export function addHipRoof(
  parent: THREE.Object3D,
  W: number,
  D: number,
  y: number,
  opts: { rise?: number; overhang?: number; color?: number; dark?: number; seed?: number; outline?: number } = {},
): THREE.Mesh {
  const rise = opts.rise ?? 1.35;
  const ov = opts.overhang ?? 0.56;
  const inset = Math.min(W * 0.18, D * 0.36);
  const roofColor = opts.color ?? PALETTE.roofTile;
  const dark = opts.dark ?? PALETTE.roofTileDark;
  const mat = texToon(roofTexture(roofColor, dark, opts.seed ?? 1), 1, 1, 0xffffff, { side: THREE.DoubleSide });
  const roof = addMesh(parent, makeHipRoofGeometry(W, D, rise, ov, inset), mat, 0, y, 0, {
    outline: opts.outline ?? 0.045,
    name: 'roof',
  });
  // Eave fascia and rafter ends along the street edge.
  addBox(parent, W + 2 * ov, 0.17, 0.17, WOOD_DARK, 0, y - 0.02, ov - 0.09, { outline: 0.026 });
  const rafters: MergedBox[] = [];
  const count = Math.max(6, Math.round((W + 2 * ov) / 0.62));
  for (let i = 0; i <= count; i++) {
    const x = -(W / 2 + ov - 0.2) + ((W + 2 * ov - 0.4) * i) / count;
    rafters.push({ w: 0.09, h: 0.13, d: 0.18, x, y: y - 0.14, z: ov - 0.12 });
  }
  addMergedBoxes(parent, rafters, WOOD, { cast: false, receive: false });
  // Ridge cap with little gilt tips.
  addBox(parent, W - 2 * inset + 0.18, 0.16, 0.25, toon(dark), 0, y + rise + 0.03, -D / 2, { outline: 0.024 });
  for (const s of [-1, 1]) {
    addBox(parent, 0.15, 0.26, 0.2, GOLD, s * (W / 2 - inset + 0.03), y + rise + 0.14, -D / 2, {
      outline: 0.018,
    });
  }
  return roof;
}

// ---------- Shop fronts ----------

export interface ShopSpec {
  text: string;
  sub?: string;
  width: number;
  lit?: boolean;
  bg: number;
  fg: number;
  stripeA: number;
  stripeB: number;
}

function addShopFront(parent: THREE.Object3D, x: number, spec: ShopSpec, seed: number): void {
  const g = new THREE.Group();
  g.position.set(x, 0, 0);
  parent.add(g);
  const sw = spec.width;
  const baseY = 0.28;
  const sh = 2.22;
  const topY = baseY + sh;

  // Warm interior glow panel. Keep its front face slightly proud of the
  // facade wall (front face of this box at local z = +0.012) so the emissive
  // pane never shares a depth plane with the textured wall behind it.
  addBox(g, sw, sh, 0.08, spec.lit === false ? PANE_LIT_DIM : PANE_LIT, 0, baseY + sh / 2, -0.028, {
    cast: false,
    receive: false,
  });
  // Back shelves with jars and packages.
  const rnd = makeRng(seed * 733 + 7);
  const goods: Array<{ color: number; parts: MergedBox[] }> = [
    { color: PALETTE.plasterTeal, parts: [] },
    { color: PALETTE.brick, parts: [] },
    { color: PALETTE.marigold, parts: [] },
    { color: PALETTE.plasterCream, parts: [] },
  ];
  for (const sy of [1.22, 1.74]) {
    addBox(g, sw - 0.08, 0.07, 0.11, WOOD, 0, sy, -0.01, { cast: false });
  }
  for (let s = 0; s < 2; s++) {
    const sy = s === 0 ? 1.25 : 1.77;
    const n = Math.max(4, Math.round(sw / 0.34));
    for (let i = 0; i < n; i++) {
      if (rnd() < 0.18) continue;
      const gx = -sw / 2 + 0.2 + ((sw - 0.4) * i) / Math.max(1, n - 1);
      const h = 0.18 + rnd() * 0.22;
      goods[Math.floor(rnd() * goods.length)].parts.push({
        w: 0.15 + rnd() * 0.07,
        h,
        d: 0.13,
        x: gx,
        y: sy + 0.035 + h / 2,
        z: 0.03,
      });
    }
  }
  for (const grp of goods) {
    if (grp.parts.length) addMergedBoxes(g, grp.parts, toon(grp.color), { cast: false, receive: false });
  }
  // Counter.
  addBox(g, sw + 0.06, 0.44, 0.26, WOOD_WARM, 0, baseY + 0.22, 0.07, { outline: 0.022 });
  addBox(g, sw + 0.1, 0.07, 0.32, WOOD_LIGHT, 0, baseY + 0.46, 0.08, { cast: false });

  // Frame posts, lintel and stone threshold.
  for (const s of [-1, 1]) {
    addBox(g, 0.17, sh + 0.28, 0.25, WOOD_DARK, s * (sw / 2 + 0.085), baseY + sh / 2, 0.05, { outline: 0.028 });
  }
  addBox(g, sw + 0.36, 0.19, 0.27, WOOD_DARK, 0, topY + 0.095, 0.05, { outline: 0.028 });
  addBox(g, sw + 0.42, 0.12, 0.36, STONE_LIGHT, 0, 0.12, 0.08, { outline: 0.02 });
  // Little brass boss on the lintel.
  addBox(g, 0.12, 0.12, 0.04, GOLD, 0, topY + 0.095, 0.19, { rotZ: Math.PI / 4, cast: false });

  // Striped cloth awning sloping down toward the street, with a scalloped valance.
  const awMat = texToon(stripedTexture(spec.stripeA, spec.stripeB), Math.max(2, Math.round((sw + 0.55) / 0.58)), 1, 0xffffff, {
    side: THREE.DoubleSide,
  });
  const tilt = 0.3;
  addBox(g, sw + 0.58, 0.07, 1.02, awMat, 0, 2.87, 0.43, { rotX: tilt, outline: 0.024 });
  addBox(g, sw + 0.58, 0.25, 0.045, awMat, 0, 2.6, 0.915, { outline: 0.016 });
  // Thin timber arms holding the awning.
  for (const s of [-1, 1]) {
    addBox(g, 0.07, 0.07, 0.9, WOOD_DARK, s * (sw / 2 + 0.2), 3.02, 0.33, {
      rotX: tilt,
      cast: false,
    });
  }

  // Painted signboard above the awning.
  const signW = Math.min(sw + 0.45, 3.6);
  addBox(g, signW + 0.1, 0.58, 0.1, WOOD_DARK, 0, 3.17, 0.07, { outline: 0.028 });
  const signMat = new THREE.MeshBasicMaterial({
    map: signTexture(spec.text, spec.bg, spec.fg, spec.sub),
    toneMapped: true,
  });
  addMesh(g, new THREE.PlaneGeometry(signW - 0.06, 0.47), signMat, 0, 3.17, 0.128, {
    cast: false,
    receive: false,
  });
}

// ---------- Houses ----------

export interface HouseSpec {
  name: string;
  side: -1 | 1;
  z0: number;
  z1: number;
  floors: number;
  groundH?: number;
  floorH?: number;
  wall: 'brick' | 'plaster';
  wallColor: number;
  trimColor?: number;
  roofColor?: number;
  roofDark?: number;
  roofRise?: number;
  depth?: number;
  setBack?: number;
  windows?: number;
  litRatio?: number;
  litWindows?: number[]; // optional explicit pattern per floor/window
  balconyFloor?: number; // which upper floor (1-based) gets a balcony
  balconySpan?: number;
  shop?: ShopSpec;
  doorSide?: -1 | 1;
  flowerWindow?: number; // window index on one upper floor
  seed?: number;
  dormer?: boolean;
}

export const SIDEWALK_HALF = 4.55; // road edge / curb starts
export const FACADE_X = 6.65;

export interface HousePlacement {
  x: number; // facade centre in world space
  z: number;
  rotY: number; // local +z (the facade) points this way
  width: number; // facade width along local x
  depth?: number; // overrides spec.depth when set
}

export type HouseDesign = Omit<HouseSpec, 'side' | 'z0' | 'z1'>;

// Build one house at an arbitrary facade anchor and yaw. Used by the main
// street rows and by off-street areas such as the bazaar square.
export function buildHouseAt(
  scene: THREE.Object3D,
  physics: RAPIER.World,
  spec: HouseDesign,
  placement: HousePlacement,
): THREE.Group {
  const g = new THREE.Group();
  g.name = spec.name;
  const W = placement.width;
  const D = placement.depth ?? spec.depth ?? 5.4;
  const groundH = spec.groundH ?? 3.5;
  const floorH = spec.floorH ?? 2.92;
  const H = groundH + floorH * (spec.floors - 1);
  g.position.set(placement.x, 0, placement.z);
  g.rotation.y = placement.rotY;
  scene.add(g);

  const rnd = makeRng((spec.seed ?? 1) * 977 + 31);
  const wallMat =
    spec.wall === 'brick'
      ? texToon(brickTexture(spec.wallColor, PALETTE.inkSoft, spec.seed ?? 1), Math.max(2, W / 1.7), Math.max(2, H / 1.5))
      : texToon(plasterTexture(spec.wallColor, spec.seed ?? 1), Math.max(1.5, W / 2.8), Math.max(1.5, H / 2.8));
  const trimMat = spec.trimColor !== undefined ? toon(spec.trimColor) : WOOD_DARK;

  // Main volume.
  addBox(g, W, H, D, wallMat, 0, H / 2, -D / 2, { outline: 0.04, name: 'body' });
  // Stone plinth.
  addBox(g, W + 0.05, 0.6, 0.13, STONE, 0, 0.3, 0.035, { outline: 0.022 });
  addBox(g, W + 0.05, 0.11, 0.17, STONE_LIGHT, 0, 0.62, 0.05, { cast: false });

  // String courses between floors.
  for (let i = 1; i < spec.floors; i++) {
    const y = groundH + (i - 1) * floorH;
    addBox(g, W + 0.08, 0.16, 0.17, trimMat, 0, y, 0.035, { outline: 0.022 });
    addBox(g, W + 0.08, 0.045, 0.23, GOLD, 0, y + 0.095, 0.05, { cast: false });
  }

  // Upper-floor windows.
  const nWin = spec.windows ?? (W >= 9.5 ? 3 : 2);
  const margin = nWin >= 3 ? 1.25 : Math.min(1.55, W * 0.20);
  const winW = 0.84;
  const winH = 1.16;
  const litRatio = spec.litRatio ?? 0.42;
  for (let i = 1; i < spec.floors; i++) {
    const yBase = groundH + (i - 1) * floorH;
    const wy = yBase + floorH * 0.53;
    for (let k = 0; k < nWin; k++) {
      const wx = nWin === 1 ? 0 : -W / 2 + margin + ((W - 2 * margin) * k) / (nWin - 1);
      const idx = (i - 1) * nWin + k;
      const lit = spec.litWindows ? spec.litWindows.includes(idx) : rnd() < litRatio;
      const dim = lit && rnd() < 0.4;
      addNewariWindow(g, wx, wy, 0, winW + (i === spec.floors - 1 ? -0.04 : 0), winH, { lit, dim });
    }
    if (spec.balconyFloor === i) {
      const span = spec.balconySpan ?? W * 0.62;
      addBalcony(g, span, yBase + 0.12, 0, 0.64);
      // French door opening onto the balcony centre.
      addDoor(g, 0, yBase + 0.17, 0.82, 1.95, 0.0, { outline: 0.025 });
    }
    if (spec.flowerWindow !== undefined && i >= 1) {
      const k = spec.flowerWindow % nWin;
      const wx = nWin === 1 ? 0 : -W / 2 + margin + ((W - 2 * margin) * k) / (nWin - 1);
      addFlowerBox(g, wx, wy - winH / 2 - 0.36, 0.24, 0.92, (spec.seed ?? 1) * 13 + i + k);
    }
  }

  // Ground floor: door plus either a shop or street windows.
  const doorSide = spec.doorSide ?? 1;
  const xDoor = doorSide * (W / 2 - 1.2);
  if (spec.shop) {
    const sw = spec.shop.width;
    const xShop = -doorSide * Math.max(sw / 2 + 0.45, W / 2 - 1.35 - sw / 2);
    addShopFront(g, xShop, spec.shop, (spec.seed ?? 1) * 7 + 3);
    addDoor(g, xDoor, 0.04, 1.02, 2.16, 0);
    // Small high window beside the door if the facade has room.
    if (W > 10.5) {
      addNewariWindow(g, doorSide * (W / 2 - 0.85), 2.05, 0, 0.62, 0.86, { lit: rnd() < 0.5 });
    }
  } else {
    addDoor(g, xDoor, 0.04, 1.06, 2.18, 0);
    const xw = -doorSide * (W / 2 - 1.65);
    addNewariWindow(g, xw, 1.9, 0, 1.04, 1.34, { lit: rnd() < 0.55, dim: rnd() < 0.4 });
    addFlowerBox(g, xw, 0.92, 0.26, 1.1, (spec.seed ?? 1) * 3 + 9);
    if (W > 9.5) addNewariWindow(g, -doorSide * 0.6, 1.95, 0, 0.86, 1.16, { lit: rnd() < 0.4 });
  }

  // Roof with deep Newari eaves.
  const roofColor = spec.roofColor ?? PALETTE.roofTile;
  const roofDark = spec.roofDark ?? PALETTE.roofTileDark;
  addHipRoof(g, W, D, H, {
    rise: spec.roofRise ?? 1.32,
    color: roofColor,
    dark: roofDark,
    seed: spec.seed ?? 1,
  });

  // A vent pipe and a little roof shrine/khushi on some houses.
  if ((spec.seed ?? 0) % 2 === 0) {
    addCylinder(g, 0.055, 0.055, 1.15, INK_WOOD, W * 0.25, H + (spec.roofRise ?? 1.32) * 0.56, -D * 0.33, 8, {
      outline: 0.018,
    });
    addCylinder(g, 0.11, 0.09, 0.09, INK_WOOD, W * 0.25, H + (spec.roofRise ?? 1.32) * 0.56 + 0.6, -D * 0.33, 8);
  }

  // A small hip-roofed dormer (roof window) on the street slope.
  if (spec.dormer) {
    const dy = H + 0.42;
    const dz = -D * 0.22;
    addBox(g, 1.05, 0.78, 0.9, WOOD_DARK, W * 0.12, dy, dz + 0.22, { outline: 0.026 });
    addNewariWindow(g, W * 0.12, dy, dz + 0.7, 0.7, 0.56, { lit: true, lintel: false, outline: 0.018 });
    addMesh(g, makeHipRoofGeometry(1.35, 1.1, 0.5, 0.18, 0.25), texToon(roofTexture(roofColor, roofDark, spec.seed ?? 1), 1, 1, 0xffffff, { side: THREE.DoubleSide }), W * 0.12, dy + 0.42, dz + 0.38, {
      outline: 0.026,
    });
  }

  // Physics wall for the whole house volume. The box spans local x
  // [-W/2, W/2] and local z [-D, 0], rotated with the facade.
  const cx = placement.x - Math.sin(placement.rotY) * (D / 2);
  const cz = placement.z - Math.cos(placement.rotY) * (D / 2);
  addFixedCuboid(physics, W / 2 + 0.02, H / 2 + 0.6, D / 2, cx, H / 2, cz, placement.rotY);

  batchStatic(g);
  return g;
}

export function buildHouse(scene: THREE.Scene, physics: RAPIER.World, spec: HouseSpec): THREE.Group {
  const xFront = spec.side * (FACADE_X + (spec.setBack ?? 0));
  const zMid = (spec.z0 + spec.z1) / 2;
  return buildHouseAt(scene, physics, spec, {
    x: xFront,
    z: zMid,
    rotY: spec.side === -1 ? Math.PI / 2 : -Math.PI / 2,
    width: spec.z1 - spec.z0,
  });
}

export function shopSignMaterial(text: string, bg: number, fg: number, sub?: string): THREE.MeshBasicMaterial {
  return new THREE.MeshBasicMaterial({ map: signTexture(text, bg, fg, sub), toneMapped: true });
}

// Reusable wood material helper for miscellaneous props.
export function woodMat(color: number, rx = 1, ry = 1): THREE.MeshToonMaterial {
  return texToon(woodTexture(color, PALETTE.inkSoft, color % 7), rx, ry);
}
