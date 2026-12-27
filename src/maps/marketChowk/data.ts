import { PALETTE } from '../../palette';
import type { BoundsRect, SpawnPoint, MapWaypointData } from '../../stage';
import type { HouseDesign, HousePlacement } from '../../architecture';
import type { StallSpec } from '../../bazaar';

// Ooo Shabji race karega mein — Market Chowk map layout.
//
// One square market precinct (~51 m) built entirely from data so generated
// maps can reuse the same schema:
//   * central Momo Mahal kiosk with a restock apron,
//   * inner loop around the kiosk,
//   * four cardinal market blocks with a north and an east shortcut alley,
//   * diagonal connectors through the open quadrants,
//   * outer ring road framed by 16 shop houses,
//   * two timber launch ramps tucked onto the outer ring.

export const PLAY_HALF = 25.5;
export const CHUNK_GRID = 3;
export const CHUNK_SIZE = (PLAY_HALF * 2) / CHUNK_GRID; // 17 m squares

export const PLAY_BOUNDS: BoundsRect[] = [
  { minX: -PLAY_HALF, maxX: PLAY_HALF, minZ: -PLAY_HALF, maxZ: PLAY_HALF },
];

export const SHOP = {
  x: 0,
  z: 0,
  half: 1.7,
  height: 3.55,
  roofRise: 1.35,
  name: 'Momo Mahal',
  sign: 'ममो महल',
  sub: 'MOMO MAHAL · HOT & FRESH',
  // Restock zone is an annulus around the kiosk; the outer radius mirrors
  // CONFIG.vsAi.restock.radius and the inner edge clears the kiosk collider.
  innerRadius: 2.05,
};

export interface MarketHouse {
  design: HouseDesign;
  placement: HousePlacement;
  lod: boolean;
}

const C = PALETTE;

interface RowDesc {
  name: string;
  seed: number;
  floors: number;
  wall: 'brick' | 'plaster';
  color: number;
  shop: { text: string; sub: string; bg: number; fg: number; a: number; b: number };
  balcony?: boolean;
  dormer?: boolean;
  flower?: number;
  roof?: number;
}

function makeDesign(d: RowDesc): HouseDesign {
  return {
    name: `house_mc_${d.name}`,
    floors: d.floors,
    wall: d.wall,
    wallColor: d.color,
    seed: d.seed,
    windows: 3,
    litRatio: 0.44 + ((d.seed % 5) * 0.03),
    doorSide: d.seed % 2 === 0 ? 1 : -1,
    balconyFloor: d.balcony ? d.floors - 1 : undefined,
    balconySpan: d.balcony ? 6.2 : undefined,
    flowerWindow: d.flower,
    roofColor: d.roof ?? (d.seed % 3 === 0 ? C.roofTileWarm : C.roofTile),
    roofRise: 1.24 + (d.seed % 3) * 0.08,
    dormer: d.dormer,
    shop: {
      text: d.shop.text,
      sub: d.shop.sub,
      width: 3.0,
      bg: d.shop.bg,
      fg: d.shop.fg,
      stripeA: d.shop.a,
      stripeB: d.shop.b,
      lit: true,
    },
  };
}

// 16 perimeter shop houses: 4 per side, facade ~25.9 m from centre facing in.
const ROW_SOUTH: RowDesc[] = [
  { name: 's1', seed: 101, floors: 4, wall: 'brick', color: C.brick, balcony: true, flower: 1, shop: { text: 'ममो पसल', sub: 'STEAMED MOMO', bg: 0x6b281a, fg: 0xffe3a4, a: C.clothRed, b: C.clothYellow } },
  { name: 's2', seed: 102, floors: 3, wall: 'plaster', color: C.plasterCream, dormer: true, flower: 0, shop: { text: 'चिया पसल', sub: 'CHIYA & BISCUIT', bg: 0x2e5a3e, fg: 0xffe8b0, a: C.clothGreen, b: C.clothWhite } },
  { name: 's3', seed: 103, floors: 3, wall: 'plaster', color: C.plasterRose, flower: 2, shop: { text: 'लस्सी भण्डार', sub: 'LASSI & DAHI', bg: 0x5a3520, fg: 0xffe5ae, a: C.clothOrange, b: C.plasterCream } },
  { name: 's4', seed: 104, floors: 4, wall: 'brick', color: C.brickWarm, balcony: true, dormer: true, shop: { text: 'सुन्तला पसल', sub: 'SUNTALA & FRUIT', bg: 0x77501a, fg: 0xfff0bd, a: C.marigold, b: C.clothGreen } },
];

const ROW_NORTH: RowDesc[] = [
  { name: 'n1', seed: 111, floors: 3, wall: 'plaster', color: C.plasterOchre, dormer: true, flower: 1, shop: { text: 'थकाली भोजन', sub: 'THAKALI KITCHEN', bg: 0x5d1f2b, fg: 0xffe4a8, a: C.clothRed, b: C.clothWhite } },
  { name: 'n2', seed: 112, floors: 4, wall: 'brick', color: C.brick, balcony: true, shop: { text: 'स्टिम ममो', sub: 'HOT STEAMER', bg: 0x6b281a, fg: 0xffe3a4, a: C.clothYellow, b: C.clothRed } },
  { name: 'n3', seed: 113, floors: 3, wall: 'plaster', color: C.plasterMint, flower: 0, shop: { text: 'मिठाई पसल', sub: 'SWEETS & JERI', bg: 0x6b2b3a, fg: 0xffe3a6, a: C.plasterTeal, b: C.clothWhite } },
  { name: 'n4', seed: 114, floors: 3, wall: 'plaster', color: C.plasterCream, dormer: true, shop: { text: 'बेकरी', sub: 'FRESH BREAD', bg: 0x7a3b1c, fg: 0xffe4a8, a: C.clothOrange, b: C.clothYellow } },
];

const ROW_EAST: RowDesc[] = [
  { name: 'e1', seed: 121, floors: 4, wall: 'brick', color: C.brick, balcony: true, flower: 2, shop: { text: 'मसला पसल', sub: 'SPICES & ACHAR', bg: 0x7a3b1c, fg: 0xffe4a8, a: C.clothYellow, b: C.clothRed } },
  { name: 'e2', seed: 122, floors: 3, wall: 'plaster', color: C.plasterTeal, dormer: true, shop: { text: 'पोते पसल', sub: 'POTE & BANGLES', bg: 0x5d1f2b, fg: 0xffe4a8, a: C.marigold, b: C.clothRed } },
  { name: 'e3', seed: 123, floors: 3, wall: 'plaster', color: C.plasterBlue, flower: 1, shop: { text: 'कपडा पसल', sub: 'CLOTH & SHAWL', bg: 0x2f4a6b, fg: 0xffe8c0, a: C.clothBlue, b: C.clothWhite } },
  { name: 'e4', seed: 124, floors: 4, wall: 'brick', color: C.brickWarm, balcony: true, shop: { text: 'फोटो स्टुडियो', sub: 'PHOTO STUDIO', bg: 0x31465c, fg: 0xffe8c0, a: C.clothBlue, b: C.marigold } },
];

const ROW_WEST: RowDesc[] = [
  { name: 'w1', seed: 131, floors: 3, wall: 'plaster', color: C.plasterOchre, flower: 0, shop: { text: 'भाँडा पसल', sub: 'BRASS & UTENSILS', bg: 0x5a3520, fg: 0xffe5ae, a: C.clothOrange, b: C.plasterCream } },
  { name: 'w2', seed: 132, floors: 4, wall: 'brick', color: C.brick, balcony: true, dormer: true, shop: { text: 'नापी पसल', sub: 'TAILOR & CLOTH', bg: 0x3b4a2f, fg: 0xffe8b0, a: C.clothGreen, b: C.clothYellow } },
  { name: 'w3', seed: 133, floors: 3, wall: 'plaster', color: C.plasterRose, dormer: true, shop: { text: 'सानो पसल', sub: 'KIRANA & DAILY', bg: 0x6b2b3a, fg: 0xffe3a6, a: C.clothRed, b: C.clothWhite } },
  { name: 'w4', seed: 134, floors: 3, wall: 'plaster', color: C.plasterCream, shop: { text: 'गितार पसल', sub: 'MUSIC & RADIO', bg: 0x2e4a5a, fg: 0xffe8c0, a: C.plasterTeal, b: C.marigold } },
];

function perimeterRow(
  descs: RowDesc[],
  anchor: (t: number) => { x: number; z: number; rotY: number },
): MarketHouse[] {
  const centres = [-18.75, -6.25, 6.25, 18.75];
  return descs.map((d, i) => {
    const a = anchor(centres[i]);
    return {
      design: makeDesign(d),
      placement: { x: a.x, z: a.z, rotY: a.rotY, width: 12.1 },
      lod: true,
    };
  });
}

const perimeter: MarketHouse[] = [
  ...perimeterRow(ROW_SOUTH, (x) => ({ x, z: -25.92, rotY: 0 })),
  ...perimeterRow(ROW_NORTH, (x) => ({ x, z: 25.92, rotY: Math.PI })),
  ...perimeterRow(ROW_EAST, (z) => ({ x: 25.92, z, rotY: -Math.PI / 2 })),
  ...perimeterRow(ROW_WEST, (z) => ({ x: -25.92, z, rotY: Math.PI / 2 })),
];

// Eight mid-ring shops framing the inner loop, the two alleys and the ramps.
const mid: MarketHouse[] = [
  {
    design: makeDesign({ name: 'mid_nw', seed: 141, floors: 3, wall: 'plaster', color: C.plasterCream, flower: 1, shop: { text: 'आचार घर', sub: 'ACHAR & PICKLE', bg: 0x6b2b1a, fg: 0xffe3a4, a: C.clothRed, b: C.clothYellow } }),
    placement: { x: -4.15, z: 9.5, rotY: Math.PI, width: 5.3, depth: 8 },
    lod: true,
  },
  {
    design: makeDesign({ name: 'mid_ne', seed: 142, floors: 3, wall: 'brick', color: C.brick, balcony: true, shop: { text: 'चिया सेवा', sub: 'MASALA CHIYA', bg: 0x2e5a3e, fg: 0xffe8b0, a: C.clothGreen, b: C.clothWhite } }),
    placement: { x: 4.15, z: 9.5, rotY: Math.PI, width: 5.3, depth: 8 },
    lod: true,
  },
  {
    design: makeDesign({ name: 'mid_sw', seed: 143, floors: 3, wall: 'plaster', color: C.plasterOchre, dormer: true, shop: { text: 'ममो भण्डार', sub: 'MOMO STORE', bg: 0x5d1f2b, fg: 0xffe4a8, a: C.clothRed, b: C.clothWhite } }),
    placement: { x: -3.4, z: -9.5, rotY: 0, width: 6.8, depth: 8 },
    lod: true,
  },
  {
    design: makeDesign({ name: 'mid_se', seed: 144, floors: 3, wall: 'plaster', color: C.plasterRose, flower: 0, shop: { text: 'तरकारी', sub: 'FRESH VEG', bg: 0x2f5a35, fg: 0xffe6ad, a: C.clothGreen, b: C.clothWhite } }),
    placement: { x: 3.4, z: -9.5, rotY: 0, width: 6.8, depth: 8 },
    lod: true,
  },
  {
    design: makeDesign({ name: 'mid_es', seed: 145, floors: 3, wall: 'plaster', color: C.plasterBlue, shop: { text: 'पान पसल', sub: 'PAN & SWEETS', bg: 0x2e5a3e, fg: 0xffe8b0, a: C.clothGreen, b: C.clothWhite } }),
    placement: { x: 9.5, z: -4.15, rotY: -Math.PI / 2, width: 5.3, depth: 8 },
    lod: true,
  },
  {
    design: makeDesign({ name: 'mid_en', seed: 146, floors: 3, wall: 'brick', color: C.brickWarm, balcony: true, shop: { text: 'मिठाई घर', sub: 'SWEET HOUSE', bg: 0x6b2b3a, fg: 0xffe3a6, a: C.marigold, b: C.clothRed } }),
    placement: { x: 9.5, z: 4.15, rotY: -Math.PI / 2, width: 5.3, depth: 8 },
    lod: true,
  },
  {
    design: makeDesign({ name: 'mid_ws', seed: 147, floors: 3, wall: 'plaster', color: C.plasterMint, flower: 1, shop: { text: 'फूल पसल', sub: 'PHOOL & MALA', bg: 0x6f2a1d, fg: 0xffe2a2, a: C.clothYellow, b: C.marigold } }),
    placement: { x: -9.5, z: -3.4, rotY: Math.PI / 2, width: 6.8, depth: 8 },
    lod: true,
  },
  {
    design: makeDesign({ name: 'mid_wn', seed: 148, floors: 3, wall: 'plaster', color: C.plasterCream, dormer: true, shop: { text: 'जुत्ता पसल', sub: 'SHOES & REPAIR', bg: 0x4a3520, fg: 0xffe5ae, a: C.clothOrange, b: C.clothWhite } }),
    placement: { x: -9.5, z: 3.4, rotY: Math.PI / 2, width: 6.8, depth: 8 },
    lod: true,
  },
];

export const MARKET_HOUSES: MarketHouse[] = [...perimeter, ...mid];

export interface MarketRamp {
  x: number;
  z: number;
  width: number;
  length: number;
  height: number;
  rotY: number;
}

export const RAMPS: MarketRamp[] = [
  // South outer ring, launching east.
  { x: -10.5, z: -19.2, width: 2.8, length: 6.0, height: 1.25, rotY: Math.PI / 2 },
  // East outer ring, launching north.
  { x: 19.2, z: 8.0, width: 2.8, length: 6.0, height: 1.25, rotY: 0 },
];

export interface DeliveryPoint {
  id: string;
  x: number;
  z: number;
  label: string;
  labelNp: string;
  waypoint: string;
}

export const DELIVERY_POINTS: DeliveryPoint[] = [
  { id: 'south', x: -15.5, z: -22.6, label: 'Suntala Bazaar', labelNp: 'सुन्तला बजार', waypoint: 'wp_s' },
  { id: 'north', x: 15.5, z: 22.0, label: 'Gaushala Chowk', labelNp: 'गौशाला चोक', waypoint: 'wp_n' },
  { id: 'east', x: 22.8, z: -9.0, label: 'Pote Gali', labelNp: 'पोते गल्ली', waypoint: 'wp_e' },
  { id: 'west', x: -21.8, z: 8.5, label: 'Tarkari Tole', labelNp: 'तरकारी टोल', waypoint: 'wp_w' },
];

export interface FightSpot {
  id: string;
  x: number;
  z: number;
  radius: number;
  label: string;
}

export const FIGHT_SPOTS: FightSpot[] = [
  { id: 'inner_s', x: 0, z: -6.2, radius: 4.2, label: 'Momo Mahal Forecourt' },
  { id: 'inner_n', x: 0, z: 6.4, radius: 4.0, label: 'Momo Mahal Gate' },
  { id: 'ne', x: 14.5, z: 14.5, radius: 4.6, label: 'North-East Chauraha' },
  { id: 'nw', x: -14.5, z: 14.5, radius: 4.6, label: 'North-West Chauraha' },
  { id: 'se', x: 14.5, z: -14.5, radius: 4.6, label: 'South-East Chauraha' },
  { id: 'sw', x: -14.5, z: -14.5, radius: 4.6, label: 'South-West Chauraha' },
];

export type MarketWaypoint = MapWaypointData;

// Hand-authored waypoint graph. Every edge was checked against the building
// footprints, kiosk, ramp footprints and planters in this file.
export const WAYPOINTS: MarketWaypoint[] = [
  // Outer ring (clockwise from south).
  { id: 'o_s', x: 0, z: -22.6, edges: ['wp_s', 'o_se'], tag: 'ring' },
  { id: 'wp_s', x: -15.5, z: -22.6, edges: ['o_s', 'o_sw'], tag: 'delivery' },
  { id: 'o_sw', x: -22.4, z: -22.4, edges: ['wp_s', 'o_w', 'c_sw'], tag: 'ring' },
  { id: 'o_w', x: -21.8, z: 0, edges: ['o_sw', 'wp_w'], tag: 'ring' },
  { id: 'wp_w', x: -21.8, z: 8.5, edges: ['o_w', 'o_nw'], tag: 'delivery' },
  { id: 'o_nw', x: -22.0, z: 22.0, edges: ['wp_w', 'o_n', 'c_nw'], tag: 'ring' },
  { id: 'o_n', x: 0, z: 22.0, edges: ['o_nw', 'wp_n', 'n_out'], tag: 'ring' },
  { id: 'wp_n', x: 15.5, z: 22.0, edges: ['o_n', 'o_ne'], tag: 'delivery' },
  { id: 'o_ne', x: 22.4, z: 22.4, edges: ['wp_n', 'o_e', 'c_ne'], tag: 'ring' },
  { id: 'o_e', x: 22.8, z: 0, edges: ['o_ne', 'wp_e', 'e_out'], tag: 'ring' },
  { id: 'wp_e', x: 22.8, z: -9.0, edges: ['o_e', 'o_se'], tag: 'delivery' },
  { id: 'o_se', x: 22.4, z: -22.4, edges: ['wp_e', 'o_s', 'c_se'], tag: 'ring' },

  // Inner loop around the Momo Mahal kiosk.
  { id: 'i_n', x: 0, z: 6.8, edges: ['i_nw', 'i_ne', 'n_in'], tag: 'inner' },
  { id: 'i_ne', x: 6.5, z: 6.5, edges: ['i_n', 'i_e', 'c_ne'], tag: 'inner' },
  { id: 'i_e', x: 6.8, z: 0, edges: ['i_ne', 'i_se', 'e_in'], tag: 'inner' },
  { id: 'i_se', x: 6.5, z: -6.5, edges: ['i_e', 'i_s', 'c_se'], tag: 'inner' },
  { id: 'i_s', x: 0, z: -6.8, edges: ['i_se', 'i_sw'], tag: 'inner' },
  { id: 'i_sw', x: -6.5, z: -6.5, edges: ['i_s', 'i_w', 'c_sw'], tag: 'inner' },
  { id: 'i_w', x: -6.8, z: 0, edges: ['i_sw', 'i_nw'], tag: 'inner' },
  { id: 'i_nw', x: -6.5, z: 6.5, edges: ['i_w', 'i_n', 'c_nw'], tag: 'inner' },

  // Shortcut alleys (north block through x=0, east block through z=0).
  { id: 'n_in', x: 0, z: 9.8, edges: ['i_n', 'n_mid'], tag: 'alley' },
  { id: 'n_mid', x: 0, z: 13.5, edges: ['n_in', 'n_out'], tag: 'alley' },
  { id: 'n_out', x: 0, z: 17.2, edges: ['n_mid', 'o_n'], tag: 'alley' },
  { id: 'e_in', x: 9.8, z: 0, edges: ['i_e', 'e_mid'], tag: 'alley' },
  { id: 'e_mid', x: 13.5, z: 0, edges: ['e_in', 'e_out'], tag: 'alley' },
  { id: 'e_out', x: 17.2, z: 0, edges: ['e_mid', 'o_e'], tag: 'alley' },

  // Diagonal quadrant connectors linking inner loop to outer ring.
  { id: 'c_ne', x: 14.6, z: 14.6, edges: ['i_ne', 'o_ne'], tag: 'connector' },
  { id: 'c_nw', x: -14.6, z: 14.6, edges: ['i_nw', 'o_nw'], tag: 'connector' },
  { id: 'c_se', x: 14.6, z: -14.6, edges: ['i_se', 'o_se'], tag: 'connector' },
  { id: 'c_sw', x: -14.6, z: -14.6, edges: ['i_sw', 'o_sw'], tag: 'connector' },
];

export const SPAWNS: { player: SpawnPoint; rival: SpawnPoint } = {
  // Both riders line up opposite each other on the outer ring, facing the
  // same counter-clockwise race direction (south edge east, north edge west).
  // Keeping the spawns on the 8 m ring leaves full chase-camera clearance.
  player: { x: 0, z: -21.6, yaw: Math.PI / 2 },
  rival: { x: 0, z: 21.6, yaw: -Math.PI / 2 },
};

export interface MarketStall {
  spec: StallSpec;
}

export const STALLS: MarketStall[] = [
  {
    spec: {
      name: 'mc_stall_chiya',
      x: -4.15,
      z: 17.95,
      rotY: 0,
      signText: 'चिया नास्ता',
      signSub: 'CHIYA & NASTA',
      signBg: 0x2e5a3e,
      signFg: 0xffe8b0,
      stripeA: PALETTE.clothGreen,
      stripeB: PALETTE.clothWhite,
      goods: 'veg',
    },
  },
  {
    spec: {
      name: 'mc_stall_phool',
      x: 18.0,
      z: 4.15,
      rotY: Math.PI / 2,
      signText: 'फूल माला',
      signSub: 'PHOOL & MALA',
      signBg: 0x6f2a1d,
      signFg: 0xffe2a2,
      stripeA: PALETTE.clothYellow,
      stripeB: PALETTE.marigold,
      goods: 'flowers',
    },
  },
  {
    spec: {
      name: 'mc_stall_tarkari',
      x: 3.4,
      z: -17.95,
      rotY: Math.PI,
      signText: 'तरकारी बजार',
      signSub: 'TARKARI BAZAAR',
      signBg: 0x2f5a35,
      signFg: 0xffe6ad,
      stripeA: PALETTE.clothGreen,
      stripeB: PALETTE.clothYellow,
      goods: 'veg',
    },
  },
  {
    spec: {
      name: 'mc_stall_masala',
      x: -18.0,
      z: -3.4,
      rotY: -Math.PI / 2,
      signText: 'मसला मोमो',
      signSub: 'MASALA & STEAM',
      signBg: 0x6b281a,
      signFg: 0xffe4a8,
      stripeA: PALETTE.clothRed,
      stripeB: PALETTE.clothYellow,
      goods: 'spice',
    },
  },
];

export interface TreeSpec {
  x: number;
  z: number;
}

export const TREES: TreeSpec[] = [
  { x: 11.5, z: 17.8 },
  { x: -17.8, z: -11.5 },
];

export interface PlanterSpec {
  x: number;
  z: number;
  seed: number;
  scale: number;
}

// Planters stay off the waypoint graph and outside the restock apron.
export const PLANTERS: PlanterSpec[] = [
  { x: -12.2, z: 17.2, seed: 21, scale: 0.95 },
  { x: 19.6, z: -13.5, seed: 22, scale: 0.92 },
  { x: 11.4, z: -17.8, seed: 23, scale: 0.95 },
  { x: -13.0, z: -8.2, seed: 24, scale: 0.92 },
  { x: -24.1, z: -6.4, seed: 25, scale: 0.9 },
  { x: 24.0, z: 16.4, seed: 26, scale: 0.9 },
  { x: -7.8, z: 19.4, seed: 27, scale: 0.9 },
  { x: 7.8, z: -19.5, seed: 28, scale: 0.9 },
];

// Instanced prop clusters: crates by stalls and delivery points, bollards
// guarding the kiosk apron, and hanging pennant posts at the alley mouths.
export const CRATES: Array<{ x: number; z: number; rotY: number; scale: number }> = [
  { x: -6.2, z: 18.1, rotY: 0.1, scale: 1.0 },
  { x: 1.9, z: 18.0, rotY: 0.5, scale: 0.85 },
  { x: 18.2, z: 6.5, rotY: -0.2, scale: 0.95 },
  { x: 18.2, z: 1.8, rotY: 0.3, scale: 0.85 },
  { x: 5.9, z: -18.2, rotY: 0.2, scale: 0.95 },
  { x: 0.9, z: -18.2, rotY: -0.4, scale: 0.9 },
  { x: -18.2, z: -6.1, rotY: 0.4, scale: 0.95 },
  { x: -18.2, z: -0.7, rotY: 0.9, scale: 0.9 },
  { x: -17.3, z: -24.2, rotY: 0.2, scale: 0.9 },
  { x: 17.3, z: 23.6, rotY: -0.3, scale: 0.9 },
  { x: 24.4, z: -10.8, rotY: 0.1, scale: 0.9 },
  { x: -24.1, z: 10.2, rotY: 0.6, scale: 0.9 },
];

export const BOLLARDS: Array<{ x: number; z: number }> = [];

// Ring of eight brass-capped posts around the Momo Mahal restock apron.
for (let i = 0; i < 8; i++) {
  const a = (i / 8) * Math.PI * 2 + Math.PI / 8;
  BOLLARDS.push({ x: Math.round(Math.cos(a) * 4.35 * 100) / 100, z: Math.round(Math.sin(a) * 4.35 * 100) / 100 });
}

function lanternString(axis: 'x' | 'z', at: number): Array<{ x: number; y: number; z: number; scale: number }> {
  return [-0.9, 0, 0.9].map((offset, i) => ({
    x: axis === 'x' ? at : offset,
    y: 4.25 - Math.abs(offset) * 0.22 + (i % 2) * 0.05,
    z: axis === 'z' ? at : offset,
    scale: 1.0,
  }));
}

export const LANTERNS: Array<{ x: number; y: number; z: number; scale: number }> = [
  ...lanternString('z', 10.4),
  ...lanternString('z', 15.2),
  ...lanternString('x', 10.4),
  ...lanternString('x', 15.2),
];

export const LANTERN_WIRES: Array<{ axis: 'x' | 'z'; at: number; y: number }> = [
  { axis: 'z', at: 10.4, y: 4.7 },
  { axis: 'z', at: 15.2, y: 4.7 },
  { axis: 'x', at: 10.4, y: 4.7 },
  { axis: 'x', at: 15.2, y: 4.7 },
];

export interface FlagLine {
  from: [number, number, number];
  to: [number, number, number];
  sag: number;
  count: number;
}

export const FLAG_LINES: FlagLine[] = [
  { from: [-25.4, 5.4, -8], to: [25.4, 5.4, -8], sag: 1.4, count: 16 },
  { from: [-25.4, 5.4, 8], to: [25.4, 5.4, 8], sag: 1.4, count: 16 },
  { from: [0, 3.4, -1.9], to: [0, 3.4, 1.9], sag: 0.25, count: 5 },
];

export const SUN_OFFSET = { x: -11, y: 15, z: 20 };
export const LIGHT_POSITIONS: Array<{ x: number; z: number }> = [
  { x: -12.6, z: 19.2 },
  { x: 12.4, z: -19.6 },
];
