import * as THREE from 'three';
import { RAPIER } from './physics';
import { PALETTE, toon, texToon } from './palette';
import { addBox, addMesh, addCylinder, addSphere, addMergedBoxes, addFixedCuboid, batchStatic, type MergedBox } from './build';
import { plasterTexture, brickTexture, pavingTexture, roofTexture, signTexture } from './textures';
import {
  buildHouse,
  addHipRoof,
  addNewariWindow,
  GOLD,
  GOLD_BRIGHT,
  WOOD_DARK,
  STONE,
  STONE_LIGHT,
  type HouseSpec,
} from './architecture';
import { buildStupa, buildPagoda, makePagodaRoofGeometry } from './landmarks';
import {
  buildTeaStall,
  addSidewalks,
  addPowerLines,
  addFlagPoles,
  addPlanter,
  buildChaitya,
  TEA_STALL_POS,
} from './props';
import { LifeSystem } from './life';
import { buildBazaar, type BazaarInfo } from './bazaar';
import { instantiate, loadGltf, fitToHeight, lowerArms, playClip } from './assets';

const rand = (seed: number): number => {
  const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
};

const HOUSES: HouseSpec[] = [
  // ----- Left row (odd numbers) -----
  {
    name: 'house_l_kirana',
    side: -1,
    z0: -27.4,
    z1: -14.2,
    floors: 3,
    wall: 'brick',
    wallColor: PALETTE.brick,
    seed: 11,
    windows: 3,
    litRatio: 0.4,
    doorSide: 1,
    balconyFloor: 2,
    balconySpan: 7.8,
    flowerWindow: 1,
    roofColor: PALETTE.roofTile,
    roofRise: 1.38,
    shop: {
      text: 'किराना पसल',
      sub: 'KIRANA · GROCERY',
      width: 3.0,
      bg: 0x24544a,
      fg: 0xffe4a6,
      stripeA: PALETTE.clothGreen,
      stripeB: PALETTE.plasterCream,
      lit: true,
    },
  },
  {
    name: 'house_l_ochre',
    side: -1,
    z0: -14.2,
    z1: -3.4,
    floors: 3,
    wall: 'plaster',
    wallColor: PALETTE.plasterOchre,
    seed: 12,
    windows: 3,
    litRatio: 0.45,
    doorSide: 1,
    balconyFloor: 2,
    balconySpan: 7.2,
    flowerWindow: 0,
    roofColor: PALETTE.roofTileWarm,
    roofRise: 1.36,
    dormer: false,
  },
  {
    name: 'house_l_momo',
    side: -1,
    z0: -3.4,
    z1: 5.4,
    floors: 3,
    wall: 'brick',
    wallColor: PALETTE.brick,
    seed: 13,
    windows: 3,
    litRatio: 0.48,
    doorSide: 1,
    flowerWindow: 1,
    roofColor: PALETTE.roofTileWarm,
    roofRise: 1.46,
    shop: {
      text: 'ममो घर',
      sub: 'MOMO GHAR · STEAM KITCHEN',
      width: 3.05,
      bg: 0x6f281b,
      fg: 0xffdf9e,
      stripeA: PALETTE.marigold,
      stripeB: PALETTE.plasterCream,
      lit: true,
    },
  },
  {
    name: 'house_l_rose',
    side: -1,
    z0: 5.4,
    z1: 15.2,
    floors: 3,
    wall: 'plaster',
    wallColor: PALETTE.plasterRose,
    seed: 14,
    windows: 3,
    litRatio: 0.42,
    doorSide: 1,
    balconyFloor: 2,
    balconySpan: 6.6,
    flowerWindow: 2,
    roofColor: PALETTE.roofTile,
    roofRise: 1.36,
    dormer: true,
    shop: {
      text: 'हस्तकला',
      sub: 'HANDICRAFTS',
      width: 3.0,
      bg: 0x264a63,
      fg: 0xffe7b4,
      stripeA: PALETTE.clothBlue,
      stripeB: PALETTE.clothWhite,
      lit: true,
    },
  },
  {
    name: 'house_l_books',
    side: -1,
    z0: 15.2,
    z1: 25.3,
    floors: 4,
    wall: 'brick',
    wallColor: PALETTE.brick,
    seed: 15,
    windows: 3,
    litRatio: 0.38,
    doorSide: 1,
    balconyFloor: 3,
    balconySpan: 6.8,
    flowerWindow: 0,
    roofColor: PALETTE.roofTileWarm,
    roofRise: 1.3,
    shop: {
      text: 'पुस्तक पसल',
      sub: 'BOOKS & STATIONERY',
      width: 2.9,
      bg: 0x2f4e3a,
      fg: 0xffe9b5,
      stripeA: PALETTE.plasterMint,
      stripeB: PALETTE.plasterCream,
      lit: true,
    },
  },

  // ----- Right row (even) -----
  {
    name: 'house_r_pharmacy',
    side: 1,
    z0: -27.4,
    z1: -15.4,
    floors: 3,
    wall: 'plaster',
    wallColor: PALETTE.plasterBlue,
    seed: 21,
    windows: 3,
    litRatio: 0.42,
    doorSide: 1,
    balconyFloor: 2,
    balconySpan: 7.3,
    flowerWindow: 1,
    roofColor: PALETTE.roofTile,
    roofRise: 1.42,
    shop: {
      text: 'औषधि पसल',
      sub: 'PHARMACY',
      width: 3.0,
      bg: 0x1f4d48,
      fg: 0xfff0c2,
      stripeA: PALETTE.plasterTeal,
      stripeB: PALETTE.clothWhite,
      lit: true,
    },
  },
  {
    name: 'house_r_tailors',
    side: 1,
    z0: -15.4,
    z1: -4.4,
    floors: 3,
    wall: 'brick',
    wallColor: PALETTE.brick,
    seed: 22,
    windows: 3,
    litRatio: 0.5,
    doorSide: 1,
    balconyFloor: 2,
    balconySpan: 7.0,
    flowerWindow: 2,
    roofColor: PALETTE.roofTileWarm,
    roofRise: 1.42,
    dormer: true,
    shop: {
      text: 'नमस्ते टेलर्स',
      sub: 'TAILORS',
      width: 2.9,
      bg: 0x6c3a2a,
      fg: 0xffe2aa,
      stripeA: PALETTE.clothBlue,
      stripeB: PALETTE.clothYellow,
      lit: true,
    },
  },
  {
    // Tall house closing the back of the stupa courtyard.
    name: 'house_courtyard',
    side: 1,
    z0: -4.4,
    z1: 6.2,
    floors: 4,
    wall: 'plaster',
    wallColor: PALETTE.plasterRose,
    seed: 27,
    windows: 3,
    litRatio: 0.48,
    doorSide: 1,
    balconyFloor: 3,
    balconySpan: 6.6,
    flowerWindow: 1,
    roofColor: PALETTE.roofTile,
    roofRise: 1.38,
    setBack: 5.95,
    depth: 5.2,
  },
  {
    name: 'house_r_shoes',
    side: 1,
    z0: 6.2,
    z1: 16.4,
    floors: 3,
    wall: 'plaster',
    wallColor: PALETTE.plasterTeal,
    seed: 23,
    windows: 3,
    litRatio: 0.44,
    doorSide: -1,
    balconyFloor: 2,
    balconySpan: 6.8,
    flowerWindow: 1,
    roofColor: PALETTE.roofTile,
    roofRise: 1.4,
    shop: {
      text: 'जुत्ता पसल',
      sub: 'SHOES & SANDALS',
      width: 3.0,
      bg: 0x74351f,
      fg: 0xffe6ae,
      stripeA: PALETTE.clothRed,
      stripeB: PALETTE.plasterCream,
      lit: true,
    },
  },
  {
    name: 'house_r_snacks',
    side: 1,
    z0: 16.4,
    z1: 25.3,
    floors: 3,
    wall: 'brick',
    wallColor: PALETTE.brickWarm,
    seed: 24,
    windows: 3,
    litRatio: 0.46,
    doorSide: 1,
    balconyFloor: 2,
    balconySpan: 6.0,
    flowerWindow: 0,
    roofColor: PALETTE.roofTileWarm,
    roofRise: 1.36,
    shop: {
      text: 'चिया नास्ता',
      sub: 'TEA & SNACKS',
      width: 2.8,
      bg: 0x5d2a27,
      fg: 0xffe1a2,
      stripeA: PALETTE.clothYellow,
      stripeB: PALETTE.clothRed,
      lit: true,
    },
  },
];

export class Street {
  readonly life = new LifeSystem();
  ready: Promise<void>;
  private readonly scene: THREE.Scene;
  private readonly physics: RAPIER.World;
  private readonly bazaar: BazaarInfo;
  private disposed = false;

  constructor(scene: THREE.Scene, physics: RAPIER.World) {
    this.scene = scene;
    this.physics = physics;

    addSidewalks(scene);

    for (const spec of HOUSES) buildHouse(scene, physics, spec);

    // Layer of taller roofs behind the street frontage.
    const backRow: Array<[-1 | 1, number, number, number, number, number, 'brick' | 'plaster', number]> = [
      [-1, -27, -14, 13.2, 4.2, -12.55, 'plaster', PALETTE.plasterCream],
      [-1, -13.6, -1.4, 14.0, 4.0, -12.6, 'plaster', PALETTE.plasterRose],
      [-1, 0, 12.8, 12.8, 4.1, -12.6, 'plaster', PALETTE.plasterBlue],
      [-1, 14.4, 27.6, 13.8, 4.2, -12.55, 'brick', PALETTE.brickWarm],
      [1, -27.4, -16.2, 13.6, 4.2, 12.6, 'brick', PALETTE.brick],
      [1, -14.8, -4.4, 14.2, 4.0, 12.6, 'plaster', PALETTE.plasterOchre],
      [1, 7.2, 15.6, 13.0, 4.0, 12.6, 'plaster', PALETTE.plasterCream],
      // The old right-row backdrop north of z=15.6 is replaced by the bazaar
      // lane houses in src/bazaar.ts.
    ];
    for (let i = 0; i < backRow.length; i++) {
      const [side, z0, z1, H, D, xAbs, kind, color] = backRow[i];
      this.addBackdropHouse(side, z0, z1, H, D, xAbs, kind, color, 30 + i);
    }

    this.buildStupaCourtyard();
    buildStupa(scene, physics, this.life, 8.95, 1.0, 0.065);
    buildPagoda(scene, physics, this.life, -0.3, 31.6);
    this.bazaar = buildBazaar(scene, physics, this.life);

    // Hero tea stall.
    const stall = buildTeaStall(scene, physics, this.life);
    this.life.attachSteamSprites(scene);

    // Roadside furniture.
    addPowerLines(scene);
    addFlagPoles(scene, physics);
    buildChaitya(scene, physics, 6.18, -8.3, -Math.PI / 2);
    const planters: Array<[number, number, number, number]> = [
      [-6.24, -13.5, 0.95, 1],
      [-6.22, -2.9, 1.05, 2],
      [-6.24, 14.8, 0.95, 3],
      [-6.2, 25.0, 1.0, 4],
      [6.24, -15.9, 1.0, 5],
      [6.25, 6.55, 1.08, 6],
      [6.24, 16.95, 0.94, 7],
      [6.32, 24.15, 1.0, 8],
    ];
    for (const [x, z, s, seed] of planters) addPlanter(scene, x, z, seed, s);

    // Gate at the near end of the street.
    this.buildGate();

    // Distant roofscape beyond the temple, fading into the haze.
    this.buildDistantRoofscape();

    // Small moving life that needs no assets.
    this.life.addBirds(scene, -0.3, 18, 6, 24);
    this.life.addPetals(scene, new THREE.Vector3(-4.7, 2.0, -5.4), 18, 4.2);
    this.life.addPetals(scene, new THREE.Vector3(-2.0, 5.0, 9.0), 12, 6.5);

    this.ready = this.loadActors(stall);
  }

  update(dt: number, time: number): void {
    if (this.disposed) return;
    this.life.update(dt, time);
  }

  dispose(): void {
    this.disposed = true;
  }

  private addBackdropHouse(
    side: -1 | 1,
    z0: number,
    z1: number,
    H: number,
    D: number,
    xAbs: number,
    kind: 'brick' | 'plaster',
    color: number,
    seed: number,
  ): void {
    const g = new THREE.Group();
    const W = z1 - z0;
    // xAbs is signed already: negative for the left row, positive for the right.
    g.position.set(xAbs, 0, (z0 + z1) / 2);
    g.rotation.y = side === -1 ? Math.PI / 2 : -Math.PI / 2;
    g.name = `backdrop_${seed}`;
    this.scene.add(g);
    const mat =
      kind === 'brick'
        ? texToon(brickTexture(color, PALETTE.brickDark, seed), Math.max(2, W / 1.7), Math.max(2, H / 1.5))
        : texToon(plasterTexture(color, seed), Math.max(1.5, W / 3), Math.max(1.5, H / 3));
    addBox(g, W, H, D, mat, 0, H / 2, -D / 2, { outline: 0.04, cast: true, receive: true });
    addHipRoof(g, W, D, H, {
      rise: 1.45,
      overhang: 0.5,
      color: seed % 2 ? PALETTE.roofTile : PALETTE.roofTileWarm,
      dark: PALETTE.roofTileDark,
      seed,
      outline: 0.045,
    });
    // A thin eave/dhanusa band and a couple of rooftop water tanks for skyline.
    addBox(g, W + 0.05, 0.17, 0.12, WOOD_DARK, 0, H - 0.38, 0.035, { outline: 0.022, cast: false });
    if (seed % 2 === 0) {
      const tx = W * 0.22;
      addCylinder(g, 0.5, 0.5, 0.9, toon(0x2c3740), tx, H + 1.05, -D * 0.3, 12, { outline: 0.03 });
      addCylinder(g, 0.08, 0.1, 0.35, toon(0x2c3740), tx, H + 1.65, -D * 0.3, 8);
    } else {
      addBox(g, 0.9, 0.7, 0.9, toon(PALETTE.brickDark), -W * 0.25, H + 0.74, -D * 0.28, { outline: 0.028 });
    }
    batchStatic(g);
    // Physics wall for the whole backdrop house volume.
    addFixedCuboid(
      this.physics,
      D / 2,
      H / 2 + 0.6,
      W / 2 + 0.02,
      xAbs + side * (D / 2),
      H / 2,
      (z0 + z1) / 2,
    );
  }

  private buildStupaCourtyard(): void {
    const scene = this.scene;
    const physics = this.physics;
    const wallBrick = texToon(brickTexture(PALETTE.brickWarm, PALETTE.brickDark, 8), 2.4, 1.2);
    const xWall = 6.74;
    const zA = -4.4;
    const zB = 6.2;
    const gateA = -0.35;
    const gateB = 2.35;

    // Courtyard paving.
    addMesh(
      scene,
      new THREE.PlaneGeometry(5.7, 10.6),
      texToon(pavingTexture(PALETTE.paver, PALETTE.paverDark, 7), 2.8, 5.2),
      9.55,
      0.04,
      0.9,
      { rotX: -Math.PI / 2, cast: false, receive: true },
    );

    // Street-facing wall either side of the gate.
    const segments: Array<[number, number]> = [
      [zA, gateA],
      [gateB, zB],
    ];
    for (const [a, b] of segments) {
      const len = b - a;
      const cz = (a + b) / 2;
      addBox(scene, 0.36, 1.22, len, wallBrick, xWall, 0.61, cz, { outline: 0.03 });
      addBox(scene, 0.46, 0.13, len + 0.03, STONE_LIGHT, xWall, 1.27, cz, { outline: 0.024 });
    }
    // Side walls to the tall house behind the court.
    for (const z of [zA, zB]) {
      addBox(scene, 5.75, 1.22, 0.34, wallBrick, 9.56, 0.61, z, { outline: 0.03 });
      addBox(scene, 5.82, 0.13, 0.44, STONE_LIGHT, 9.56, 1.27, z, { outline: 0.024 });
      addFixedCuboid(physics, 2.9, 0.8, 0.24, 9.5, 0.8, z);
    }

    // Gate piers.
    for (const z of [gateA, gateB]) {
      addBox(scene, 0.64, 1.86, 0.64, wallBrick, xWall, 0.93, z, { outline: 0.032 });
      addBox(scene, 0.78, 0.15, 0.78, STONE_LIGHT, xWall, 1.9, z, { outline: 0.024 });
      addCylinder(scene, 0.1, 0.16, 0.22, GOLD, xWall, 2.09, z, 8, { outline: 0.02 });
      addSphere(scene, 0.13, GOLD_BRIGHT, xWall, 2.28, z, 12, 8, { outline: 0.02 });
    }

    // Iron gate across the opening, with a gilt dharma wheel.
    const iron = toon(0x26323a);
    for (const y of [0.34, 1.5]) {
      addBox(scene, 0.08, 0.085, gateB - gateA - 0.5, iron, xWall, y, 1.0, { outline: 0.02 });
    }
    const bars: MergedBox[] = [];
    const nBars = 13;
    for (let i = 0; i < nBars; i++) {
      const z = gateA + 0.28 + ((gateB - gateA - 0.56) * i) / (nBars - 1);
      bars.push({ w: 0.05, h: 1.5, d: 0.05, x: xWall, y: 0.92, z });
      bars.push({ w: 0.085, h: 0.085, d: 0.085, x: xWall, y: 1.72, z, rotX: Math.PI / 4 });
    }
    addMergedBoxes(scene, bars, iron, { cast: true, receive: false });
    addMesh(scene, new THREE.TorusGeometry(0.28, 0.05, 6, 20), GOLD, xWall - 0.06, 1.08, 1.0, {
      rotY: Math.PI / 2,
      outline: 0.018,
    });
    addSphere(scene, 0.09, GOLD_BRIGHT, xWall - 0.07, 1.08, 1.0, 10, 8);

    // Physics: the whole street face of the courtyard blocks movement.
    addFixedCuboid(physics, 0.34, 1.4, (zB - zA) / 2, xWall - 0.02, 1.3, (zA + zB) / 2);
  }

  private buildGate(): void {
    const scene = this.scene;
    const physics = this.physics;
    const g = new THREE.Group();
    g.name = 'street_gate';
    g.position.set(0, 0, -26.2);
    scene.add(g);
    const brick = texToon(brickTexture(PALETTE.brick, PALETTE.brickDark, 41), 2.2, 5.8);

    for (const s of [-1, 1]) {
      const px = s * 5.18;
      addBox(g, 1.95, 0.55, 2.0, STONE, px, 0.28, 0, { outline: 0.035 });
      addBox(g, 1.8, 6.0, 1.8, brick, px, 3.5, 0, { outline: 0.04 });
      addBox(g, 2.02, 0.24, 2.02, WOOD_DARK, px, 6.55, 0, { outline: 0.03 });
      addBox(g, 2.0, 0.14, 2.0, GOLD, px, 6.72, 0, { cast: false });
      const roof = addMesh(
        g,
        makePagodaRoofGeometry(1.45, 1.45, 0.35, 0.35, 1.0, 0.28),
        texToon(roofTexture(PALETTE.roofTileWarm, PALETTE.roofTileDark, 42), 1, 1, 0xffffff, {
          side: THREE.DoubleSide,
        }),
        px,
        6.86,
        0,
        { outline: 0.045 },
      );
      roof.name = 'gate_pillar_roof';
      addSphere(g, 0.16, GOLD_BRIGHT, px, 8.1, 0, 12, 8, { outline: 0.022 });
      addCylinder(scene, 0.02, 0.03, 1.2, WOOD_DARK, px, 8.7, -26.2, 6, { cast: false });
      addFixedCuboid(physics, 1.0, 3.2, 1.0, px, 3.2, -26.2);
    }

    // Lintel beam and the long gate roof.
    addBox(g, 8.7, 0.9, 1.2, brick, 0, 6.6, 0, { outline: 0.04 });
    addBox(g, 8.78, 0.16, 1.32, WOOD_DARK, 0, 6.1, 0, { outline: 0.028 });
    addBox(g, 8.78, 0.2, 1.3, WOOD_DARK, 0, 7.08, 0, { outline: 0.028 });
    addMesh(
      g,
      makePagodaRoofGeometry(4.75, 1.05, 2.3, 0.3, 1.05, 0.3),
      texToon(roofTexture(PALETTE.roofTileWarm, PALETTE.roofTileDark, 43), 1, 1, 0xffffff, {
        side: THREE.DoubleSide,
      }),
      0,
      7.18,
      0,
      { outline: 0.05 },
    );
    // Painted name board facing up the street.
    addBox(g, 4.7, 0.86, 0.14, WOOD_DARK, 0, 6.56, 0.68, { outline: 0.03 });
    addMesh(
      g,
      new THREE.PlaneGeometry(4.55, 0.74),
      new THREE.MeshBasicMaterial({
        map: signTexture('ममो एक्सप्रेस', 0x5c1f1a, 0xffd98a, 'MOMO EXPRESS · KATHMANDU', 0xe0a445),
        toneMapped: true,
      }),
      0,
      6.56,
      0.758,
      { cast: false, receive: false },
    );
    // Two glow lanterns hanging under the beam.
    const glow = new THREE.MeshBasicMaterial({ color: new THREE.Color(3.0, 1.6, 0.55) });
    for (const s of [-1, 1]) {
      addBox(g, 0.05, 0.34, 0.05, WOOD_DARK, s * 3.2, 5.92, 0.5, { cast: false });
      addSphere(g, 0.19, glow, s * 3.2, 5.68, 0.5, 10, 8, { cast: false, receive: false });
      addCylinder(g, 0.13, 0.13, 0.08, WOOD_DARK, s * 3.2, 5.86, 0.5, 8, { cast: false });
    }
    // Flower garlands under the beam.
    for (const s of [-1, 1]) {
      for (let i = 0; i < 11; i++) {
        const x = s * (1.2 + i * 0.18);
        const y = 6.09 - Math.sin((i / 10) * Math.PI) * 0.28;
        addSphere(g, 0.09, i % 2 ? toon(PALETTE.marigold) : toon(PALETTE.marigoldLight), x, y, 0.54, 6, 5, {
          cast: false,
        });
      }
    }
  }

  private buildDistantRoofscape(): void {
    const blocks: Array<[number, number, number, number, number, number]> = [
      [-13, 42, 9, 7, 10.5, PALETTE.plasterCream],
      [-4.2, 45, 7.5, 6, 9.2, PALETTE.plasterRose],
      [3.9, 44.6, 8, 7, 11.0, PALETTE.plasterOchre],
      [13.6, 45.6, 9, 7, 10.6, PALETTE.plasterBlue],
      [-20, 50, 11, 8, 9.0, PALETTE.brickWarm],
      [-7.5, 54, 10, 8, 10.2, PALETTE.plasterOchre],
      [5.8, 56, 10, 8, 9.6, PALETTE.plasterRose],
      [19.0, 53.2, 10.5, 8, 9.4, PALETTE.plasterCream],
      [-15, 64, 13, 9, 8.5, PALETTE.plasterBlue],
      [1.5, 68, 12, 9, 9.0, PALETTE.plasterOchre],
      [17, 65, 13, 9, 8.6, PALETTE.plasterRose],
      [-29, 58, 12, 9, 8.2, PALETTE.brick],
      [31.2, 60, 12, 9, 8.4, PALETTE.plasterCream],
    ];
    for (let i = 0; i < blocks.length; i++) {
      const [x, z, w, d, h, color] = blocks[i];
      const mat = texToon(plasterTexture(color, 50 + i), Math.max(1.5, w / 3), Math.max(1.5, h / 3));
      const g = new THREE.Group();
      g.position.set(x, 0, z);
      g.name = `distant_block_${i}`;
      this.scene.add(g);
      addBox(g, w, h, d, mat, 0, h / 2, 0, { cast: false, receive: false });
      addFixedCuboid(this.physics, w / 2, h / 2, d / 2, x, h / 2, z);
      // Ground-floor eave line and Newari window rows so distant houses read
      // as a lived-in Kathmandu skyline instead of plain blocks.
      addBox(g, w + 0.12, 0.16, d + 0.1, WOOD_DARK, 0, 3.05, 0, { cast: false, receive: false });
      const fg = new THREE.Group();
      fg.position.set(0, 0, -d / 2 - 0.07);
      fg.rotation.y = Math.PI;
      g.add(fg);
      const cols = Math.max(2, Math.round(w / 3.0));
      const rows = h >= 9 ? 3 : 2;
      for (let r = 0; r < rows; r++) {
        const wy = 4.05 + r * 2.55;
        if (wy > h - 1.2) break;
        for (let c = 0; c < cols; c++) {
          const wx = cols === 1 ? 0 : -w / 2 + 1.25 + ((w - 2.5) * c) / (cols - 1);
          const lit = (i * 5 + r * 3 + c * 7) % 4 === 0;
          addNewariWindow(fg, wx, wy, 0, 0.82, 1.08, {
            lit,
            dim: lit && (i + c) % 2 === 0,
            outline: 0.02,
          });
        }
      }
      addHipRoof(g, w, d, h, {
        rise: 1.2 + (i % 3) * 0.25,
        overhang: 0.35,
        color: i % 2 ? PALETTE.roofTile : PALETTE.roofTileWarm,
        dark: PALETTE.roofTileDark,
        seed: 60 + i,
        outline: 0.035,
      });
      batchStatic(g);
    }
    // A distant white stupa dome on the skyline, a nod to the valley's many chaityas.
    const far = new THREE.Group();
    far.position.set(23, 0, 47);
    this.scene.add(far);
    addBox(far, 3.0, 7.5, 3.0, texToon(plasterTexture(PALETTE.plasterCream, 77), 1, 2), 0, 3.75, 0, { cast: false, receive: false });
    addMesh(far, new THREE.SphereGeometry(1.5, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), toon(0xf3e9da), 0, 7.5, 0, {
      cast: false,
      receive: false,
    });
    addCylinder(far, 0.0, 0.5, 2.4, GOLD, 0, 9.5, 0, 8, { cast: false, receive: false });
    addFixedCuboid(this.physics, 1.5, 3.75, 1.5, 23, 3.75, 47);
    batchStatic(far);
  }

  private async loadActors(stall: ReturnType<typeof buildTeaStall>): Promise<void> {
    const scene = this.scene;
    const physics = this.physics;
    const life = this.life;

    const placeActor = (root: THREE.Object3D, pos: THREE.Vector3, rotY: number, name: string): THREE.Group => {
      const wrap = new THREE.Group();
      wrap.name = name;
      wrap.position.copy(pos);
      wrap.rotation.y = rotY;
      if (this.disposed) return wrap;
      wrap.add(root);
      scene.add(wrap);
      return wrap;
    };

    const loadCharacter = async (
      url: string,
      height: number,
      pos: THREE.Vector3,
      rotY: number,
      name: string,
      armL = 1.36,
      armR = 1.36,
    ): Promise<void> => {
      const gltf = await loadGltf(url);
      if (this.disposed) return;
      const root = instantiate(gltf, { cast: true, receive: false });
      lowerArms(root, armL, armR, url.includes('/women/'));
      fitToHeight(root, height);
      placeActor(root, pos, rotY, name);
    };

    const jobs: Array<Promise<void>> = [];

    // Blue van parked at the right edge, near the spawn.
    jobs.push(
      (async () => {
        const gltf = await loadGltf('/assets/kenney/car-kit/van.glb');
        if (this.disposed) return;
        const van = instantiate(gltf, { cast: true, receive: true });
        fitToHeight(van, 1.66);
        const wrap = new THREE.Group();
        wrap.name = 'parked_van';
        wrap.position.set(3.52, 0, -13.9);
        wrap.rotation.y = 0;
        wrap.add(van);
        scene.add(wrap);
        addFixedCuboid(physics, 0.92, 0.82, 1.96, 3.52, 0.82, -13.9);
      })(),
    );

    // Tea vendor behind the counter.
    stall.group.updateMatrixWorld(true);
    const vendorPos = stall.group.localToWorld(stall.vendorLocal.clone());
    jobs.push(
      loadCharacter(
        '/assets/quaternius/characters/women/Worker.glb',
        1.68,
        vendorPos,
        TEA_STALL_POS.rotY + 0.12,
        'vendor',
        1.16,
        1.24,
      ),
    );

    // Customer at the tea stall, with the dog waiting beside them.
    jobs.push(
      loadCharacter(
        '/assets/quaternius/characters/men/Farmer.glb',
        1.72,
        stall.customerWorld,
        -Math.PI / 2 + 0.28,
        'tea_customer',
        1.3,
        1.36,
      ),
    );

    jobs.push(
      (async () => {
        const gltf = await loadGltf('/assets/quaternius/animals/ShibaInu.glb');
        if (this.disposed) return;
        const root = instantiate(gltf);
        fitToHeight(root, 0.56);
        const wrap = placeActor(root, new THREE.Vector3(-4.95, 0.03, -7.35), Math.PI / 2 + 0.45, 'street_dog');
        void wrap;
        if (!this.disposed) life.addMixer(playClip(root, gltf, 'Idle_2', { timeScale: 0.95 }));
      })(),
    );

    // Aunty window-shopping at the momo shop.
    jobs.push(
      loadCharacter(
        '/assets/quaternius/characters/women/Casual.glb',
        1.6,
        new THREE.Vector3(-5.2, 0.03, 4.15),
        -Math.PI / 2 - 0.15,
        'momo_regular',
        1.38,
        1.38,
      ),
    );

    // Pilgrim pausing outside the stupa court.
    jobs.push(
      loadCharacter(
        '/assets/quaternius/characters/men/Casual2.glb',
        1.74,
        new THREE.Vector3(5.12, 0.03, 8.65),
        Math.PI / 2 - 0.35,
        'stupa_visitor',
        1.3,
        1.38,
      ),
    );

    // Tourist with a backpack looking up at the pagoda.
    jobs.push(
      loadCharacter(
        '/assets/quaternius/characters/men/Adventurer.glb',
        1.76,
        new THREE.Vector3(5.85, 0.03, 18.5),
        0.15,
        'temple_visitor',
        1.38,
        1.38,
      ),
    );

    // The neighbourhood cow, idling at the edge of the lane.
    jobs.push(
      (async () => {
        const gltf = await loadGltf('/assets/quaternius/animals/Cow.glb');
        if (this.disposed) return;
        const root = instantiate(gltf);
        fitToHeight(root, 1.36);
        placeActor(root, new THREE.Vector3(5.2, 0.03, 14.9), -1.05, 'street_cow');
        if (!this.disposed) life.addMixer(playClip(root, gltf, 'Idle', { timeScale: 0.62 }));
      })(),
    );

    // Bazaar vendors and a hillside bull resting under the pipal tree.
    const bazaar = this.bazaar.vendors;
    jobs.push(
      loadCharacter(
        '/assets/quaternius/characters/men/Worker.glb',
        1.7,
        bazaar.veg.position,
        bazaar.veg.rotY + 0.1,
        'bazaar_veg_vendor',
        1.3,
        1.36,
      ),
    );
    jobs.push(
      loadCharacter(
        '/assets/quaternius/characters/women/Adventurer.glb',
        1.64,
        bazaar.flowers.position,
        bazaar.flowers.rotY - 0.1,
        'bazaar_flower_vendor',
        1.36,
        1.36,
      ),
    );
    jobs.push(
      (async () => {
        const gltf = await loadGltf('/assets/quaternius/animals/Bull.glb');
        if (this.disposed) return;
        const root = instantiate(gltf);
        fitToHeight(root, 1.45);
        placeActor(root, new THREE.Vector3(33.15, 0.03, 21.2), -0.95, 'bazaar_bull');
        if (!this.disposed) life.addMixer(playClip(root, gltf, 'Idle_Headlow', { timeScale: 0.62 }));
      })(),
    );

    const results = await Promise.allSettled(jobs);
    results.forEach((r, i) => {
      if (r.status === 'rejected') console.warn(`[street] actor ${i} failed to load`, r.reason);
    });
  }
}

// Keep the bundler from dropping the paving/roof texture helpers that are only
// referenced by props/architecture.
void pavingTexture;
void rand;
