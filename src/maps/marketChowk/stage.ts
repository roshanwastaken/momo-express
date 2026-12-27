import * as THREE from 'three';
import { RAPIER } from '../../physics';
import { CONFIG } from '../../config';
import type { CameraStage, GroundHit } from '../../stage';
import type { QualityProfile } from '../../quality';
import { PALETTE, toon, texToon, glowMaterial } from '../../palette';
import {
  addBox,
  addMesh,
  addCylinder,
  addSphere,
  addFixedCuboid,
  addFixedCylinder,
  mergedBoxGeometry,
  batchStatic,
} from '../../build';
import {
  buildHouseAt,
  addHipRoof,
  makeHipRoofGeometry,
  WOOD_DARK,
  WOOD_WARM,
  WOOD_LIGHT,
  STONE,
  GOLD,
  GOLD_BRIGHT,
  BRASS,
  PANE_LIT,
} from '../../architecture';
import {
  addPlanter,
  buildChaitya,
  addUtilityPole,
  addWire,
  addMarigoldGarland,
} from '../../props';
import { buildPipalTree, buildStall } from '../../bazaar';
import { LifeSystem, prayerFlagLine } from '../../life';
import { createSky, createMountains } from '../../atmosphere';
import { asphaltTexture, pavingTexture, stripedTexture, signTexture, plasterTexture } from '../../textures';
import { disposeObjectTree } from '../../dispose';
import {
  PLAY_HALF,
  CHUNK_GRID,
  CHUNK_SIZE,
  SHOP,
  MARKET_HOUSES,
  RAMPS,
  DELIVERY_POINTS,
  FIGHT_SPOTS,
  WAYPOINTS,
  SPAWNS,
  STALLS,
  TREES,
  PLANTERS,
  CRATES,
  BOLLARDS,
  LANTERNS,
  LANTERN_WIRES,
  FLAG_LINES,
  PLAY_BOUNDS,
  type MarketHouse,
  type MarketRamp,
} from './data';

const CAMERA_QUERY_FLAGS =
  RAPIER.QueryFilterFlags.EXCLUDE_DYNAMIC | RAPIER.QueryFilterFlags.EXCLUDE_KINEMATIC;
const IDENTITY_ROT = { x: 0, y: 0, z: 0, w: 1 };
const Y_AXIS = new THREE.Vector3(0, 1, 0);

interface FadeMaterial {
  mesh: THREE.Mesh;
  material: THREE.Material;
  baseTransparent: boolean;
  baseDepthWrite: boolean;
  baseOpacity: number;
  baseRenderOrder: number;
}

interface FadeTarget {
  root: THREE.Object3D;
  box: THREE.Box3;
  materials: FadeMaterial[];
  outlines: THREE.Mesh[];
  opacity: number;
  outlineVisible: boolean;
}

interface LodBuilding {
  detail: THREE.Group;
  proxy: THREE.Group;
  cx: number;
  cz: number;
  detailVisible: boolean;
}

interface Chunk {
  index: number;
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
  group: THREE.Group;
}

interface InstanceSpec {
  x: number;
  y: number;
  z: number;
  rotY: number;
  scale: number;
}

function segmentHitsBox(a: THREE.Vector3, b: THREE.Vector3, box: THREE.Box3): boolean {
  let tMin = 0;
  let tMax = 1;
  for (const axis of ['x', 'y', 'z'] as const) {
    const start = a[axis];
    const delta = b[axis] - start;
    const lo = box.min[axis];
    const hi = box.max[axis];
    if (Math.abs(delta) < 1e-8) {
      if (start < lo || start > hi) return false;
      continue;
    }
    let t1 = (lo - start) / delta;
    let t2 = (hi - start) / delta;
    if (t1 > t2) {
      const tmp = t1;
      t1 = t2;
      t2 = tmp;
    }
    tMin = Math.max(tMin, t1);
    tMax = Math.min(tMax, t2);
    if (tMin > tMax) return false;
  }
  return true;
}

function rampPositions(spec: MarketRamp): number[] {
  const hw = spec.width / 2;
  const L = spec.length;
  const H = spec.height;
  const A = [-hw, 0, 0];
  const B = [hw, 0, 0];
  const C = [hw, 0, L];
  const D = [-hw, 0, L];
  const E = [hw, H, L];
  const F = [-hw, H, L];
  return [A, E, B, A, F, E, D, C, E, C, E, F, A, D, F, B, E, C].flat();
}

function makeRampGeometry(spec: MarketRamp): THREE.BufferGeometry {
  const positions = rampPositions(spec);
  const geometry = new THREE.BufferGeometry();
  const uv: number[] = [];
  for (let i = 0; i < positions.length; i += 3) {
    uv.push(positions[i] / 2.6, positions[i + 2] / 2.6 + positions[i + 1] / 2.6);
  }
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geometry.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  geometry.computeVertexNormals();
  return geometry;
}

import type { MapStageStats as MarketStageStats, MapWaypointData, MapShopData } from '../../stage';

// Market Chowk map stage. Owns its own scene, lights, life system and GPU
// resources; the caller owns the Rapier world and frees it after dispose().
export class MarketChowkStage implements CameraStage {
  readonly scene = new THREE.Scene();
  readonly life = new LifeSystem();
  readonly waypoints = new Map<string, MapWaypointData>();
  readonly deliveryPoints = DELIVERY_POINTS;
  readonly fightSpots = FIGHT_SPOTS;
  readonly spawns = SPAWNS;
  readonly bounds = PLAY_BOUNDS;
  readonly shop: MapShopData = {
    x: SHOP.x,
    z: SHOP.z,
    innerRadius: SHOP.innerRadius,
    outerRadius: CONFIG.vsAi.restock.radius,
  };

  private readonly physics: RAPIER.World;
  private readonly chunks: Chunk[] = [];
  private readonly lodBuildings: LodBuilding[] = [];
  readonly fadeTargets: FadeTarget[] = [];
  private readonly root = new THREE.Group();
  private readonly sun: THREE.DirectionalLight;
  private readonly focus = new THREE.Vector3();
  private readonly cameraBall = new RAPIER.Ball(0.34);
  private profile: QualityProfile;
  private disposed = false;

  constructor(physics: RAPIER.World, profile: QualityProfile) {
    this.physics = physics;
    this.profile = profile;

    for (const wp of WAYPOINTS) this.waypoints.set(wp.id, wp);

    const W = CONFIG.world;
    const C = W.colors;
    const sky = createSky(new THREE.Vector3(-W.sunOffset.x, W.sunOffset.y * 0.42, W.sunOffset.z).normalize());
    this.scene.add(sky);
    this.scene.add(createMountains());
    this.scene.fog = new THREE.Fog(C.fog, profile.fogNear, profile.fogFar);

    this.scene.add(new THREE.HemisphereLight(C.hemiSky, C.hemiGround, W.hemiIntensity));
    this.scene.add(new THREE.AmbientLight(C.ambient, W.ambientIntensity));
    this.sun = new THREE.DirectionalLight(C.sun, W.sunIntensity);
    this.sun.castShadow = true;
    this.configureShadow(profile.shadows);
    const sc = this.sun.shadow.camera;
    sc.left = -34;
    sc.right = 34;
    sc.top = 34;
    sc.bottom = -34;
    sc.near = 0.5;
    sc.far = 120;
    this.sun.shadow.bias = -0.0005;
    this.sun.shadow.normalBias = 0.04;
    this.scene.add(this.sun);
    this.scene.add(this.sun.target);

    const lamp = new THREE.PointLight(0xffab5c, 8.5, 12, 2);
    lamp.position.set(0, 3.4, 2.2);
    this.scene.add(lamp);

    this.scene.add(this.root);
    for (let i = 0; i < CHUNK_GRID * CHUNK_GRID; i++) {
      const col = i % CHUNK_GRID;
      const row = Math.floor(i / CHUNK_GRID);
      const minX = -PLAY_HALF + col * CHUNK_SIZE;
      const minZ = -PLAY_HALF + row * CHUNK_SIZE;
      const group = new THREE.Group();
      group.name = `chunk_${col}_${row}`;
      this.scene.add(group);
      this.chunks.push({
        index: i,
        minX,
        maxX: minX + CHUNK_SIZE,
        minZ,
        maxZ: minZ + CHUNK_SIZE,
        group,
      });
    }

    // Physics ground slab, top surface at y = 0.
    this.physics.createCollider(RAPIER.ColliderDesc.cuboid(70, 0.5, 70).setTranslation(0, -0.5, 0));

    this.buildGround();
    this.buildKiosk();
    this.buildHouses();
    this.buildRamps();
    this.buildProps();
    this.buildLife();
    this.collectFadeTargets();
    this.updateChunks(true);
  }

  get stats(): MarketStageStats {
    let chunksVisible = 0;
    for (const c of this.chunks) if (c.group.visible) chunksVisible++;
    let lodProxies = 0;
    for (const b of this.lodBuildings) if (!b.detailVisible) lodProxies++;
    return {
      chunksVisible,
      chunksTotal: this.chunks.length,
      lodProxies,
      buildings: this.lodBuildings.length,
    };
  }

  applyQuality(profile: QualityProfile): void {
    this.profile = profile;
    if (this.scene.fog instanceof THREE.Fog) {
      // Keep fog at least as tight as the chunk render distance so hidden
      // edge chunks never pop against clear air.
      const fogFar = Math.min(profile.fogFar, profile.renderDistance + 18);
      const fogNear = Math.min(profile.fogNear, fogFar * 0.62);
      this.scene.fog.near = fogNear;
      this.scene.fog.far = fogFar;
    }
    if (this.sun.shadow.mapSize.x !== profile.shadows) {
      this.configureShadow(profile.shadows);
      this.sun.shadow.map?.dispose();
      this.sun.shadow.map = null;
    }
    this.updateChunks(true);
  }

  private configureShadow(size: number): void {
    this.sun.shadow.mapSize.set(size, size);
  }

  private chunkFor(x: number, z: number): Chunk {
    const col = Math.min(CHUNK_GRID - 1, Math.max(0, Math.floor((x + PLAY_HALF) / CHUNK_SIZE)));
    const row = Math.min(CHUNK_GRID - 1, Math.max(0, Math.floor((z + PLAY_HALF) / CHUNK_SIZE)));
    return this.chunks[row * CHUNK_GRID + col];
  }

  // ---------- Ground and paving ----------

  private buildGround(): void {
    const color = CONFIG.world.colors;
    const base = addMesh(
      this.root,
      new THREE.PlaneGeometry(140, 140),
      texToon(pavingTexture(color.ground, color.groundDark, 3), 26, 26),
      0,
      0,
      0,
      { rotX: -Math.PI / 2, cast: false, receive: true },
    );
    base.name = 'mc_ground';

    // Outer ring race band (17.5 -> 25.5 m) in worn warm asphalt.
    const ringMat = texToon(asphaltTexture(), 5.0, 5.0, 0xffffff);
    const band = 8;
    const outer = PLAY_HALF;
    for (const [x, z, w, d] of [
      [0, -(outer - band / 2), 51, band],
      [0, outer - band / 2, 51, band],
      [-(outer - band / 2), 0, band, 35],
      [outer - band / 2, 0, band, 35],
    ] as Array<[number, number, number, number]>) {
      addMesh(this.root, new THREE.PlaneGeometry(w, d), ringMat, x, 0.008, z, {
        rotX: -Math.PI / 2,
        cast: false,
        receive: true,
      });
    }
    // Worn cream edge lines around the outer band on both sides.
    const lineMat = toon(color.roadLine);
    for (const r of [17.7, 25.3]) {
      const s = r * 2;
      for (const [x, z, w, d] of [
        [0, -r, s, 0.12],
        [0, r, s, 0.12],
        [-r, 0, 0.12, s],
        [r, 0, 0.12, s],
      ] as Array<[number, number, number, number]>) {
        addMesh(this.root, new THREE.PlaneGeometry(w, d), lineMat, x, 0.014, z, {
          rotX: -Math.PI / 2,
          cast: false,
          receive: false,
        });
      }
    }

    // Inner plaza disc: lighter warm stone paving.
    addMesh(
      this.root,
      new THREE.CircleGeometry(9.7, 48),
      texToon(pavingTexture(PALETTE.paver, PALETTE.paverDark, 33), 7.0, 7.0),
      0,
      0.012,
      0,
      { rotX: -Math.PI / 2, cast: false, receive: true },
    );
    // Restock apron ring around the Momo Mahal kiosk.
    addMesh(
      this.root,
      new THREE.RingGeometry(SHOP.innerRadius, CONFIG.vsAi.restock.radius, 48),
      toon(PALETTE.marigold),
      0,
      0.019,
      0,
      { rotX: -Math.PI / 2, cast: false, receive: true },
    );
    addMesh(
      this.root,
      new THREE.RingGeometry(SHOP.innerRadius - 0.1, SHOP.innerRadius, 48),
      toon(PALETTE.stoneDark),
      0,
      0.02,
      0,
      { rotX: -Math.PI / 2, cast: false, receive: false },
    );
    addMesh(
      this.root,
      new THREE.RingGeometry(CONFIG.vsAi.restock.radius, CONFIG.vsAi.restock.radius + 0.1, 48),
      toon(PALETTE.stoneDark),
      0,
      0.02,
      0,
      { rotX: -Math.PI / 2, cast: false, receive: false },
    );

    // Shortcut alleys: pale flagstone strips that read at a glance.
    const alleyMat = texToon(pavingTexture(PALETTE.stoneLight, PALETTE.paver, 37), 2.4, 4.2);
    addMesh(this.root, new THREE.PlaneGeometry(3.0, 8.0), alleyMat, 0, 0.016, 13.5, {
      rotX: -Math.PI / 2,
      cast: false,
      receive: true,
    });
    addMesh(this.root, new THREE.PlaneGeometry(8.0, 3.0), alleyMat, 13.5, 0.016, 0, {
      rotX: -Math.PI / 2,
      cast: false,
      receive: true,
    });

    // Delivery drop markers: painted rings with a small marigold centre.
    for (const dp of DELIVERY_POINTS) {
      const ch = this.chunkFor(dp.x, dp.z);
      addMesh(
        ch.group,
        new THREE.RingGeometry(2.3, 2.62, 32),
        toon(PALETTE.clothRed),
        dp.x,
        0.022,
        dp.z,
        { rotX: -Math.PI / 2, cast: false, receive: true },
      );
      addMesh(
        ch.group,
        new THREE.RingGeometry(2.72, 2.84, 32),
        toon(PALETTE.clothWhite),
        dp.x,
        0.022,
        dp.z,
        { rotX: -Math.PI / 2, cast: false, receive: true },
      );
      addMesh(
        ch.group,
        new THREE.CircleGeometry(0.22, 14),
        toon(PALETTE.marigold),
        dp.x,
        0.024,
        dp.z,
        { rotX: -Math.PI / 2, cast: false, receive: false },
      );
    }

    // Ramp warning chevrons on the ring floor at each ramp approach.
    const chevMat = toon(PALETTE.clothYellow);
    for (const r of RAMPS) {
      const ch = this.chunkFor(r.x, r.z);
      for (let i = 0; i < 3; i++) {
        const t = (i + 1) / 4;
        const x = r.x + Math.sin(r.rotY) * (r.length * t);
        const z = r.z + Math.cos(r.rotY) * (r.length * t);
        const stripe = addBox(ch.group, r.width * 0.82, 0.02, 0.22, chevMat, x, 0.03, z, {
          rotY: r.rotY,
          cast: false,
          receive: false,
        });
        stripe.name = 'ramp_chevron';
      }
    }
  }

  // ---------- Hero kiosk ----------

  private buildKiosk(): void {
    const centerChunk = this.chunkFor(SHOP.x, SHOP.z);
    const g = new THREE.Group();
    g.name = 'house_momo_mahal';
    g.position.set(SHOP.x, 0, SHOP.z);
    centerChunk.group.add(g);

    const half = SHOP.half;
    const bodyH = 2.6;
    const baseY = 0.34;
    addBox(g, half * 2 + 0.46, 0.34, half * 2 + 0.46, STONE, 0, 0.17, 0, { outline: 0.03 });
    addBox(
      g,
      half * 2,
      bodyH,
      half * 2,
      texToon(plasterTexture(PALETTE.plasterCream, 5), 2.4, 1.8),
      0,
      baseY + bodyH / 2,
      0,
      { outline: 0.04 },
    );
    // Brick banding and dark timber corner posts.
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        addBox(g, 0.24, bodyH, 0.24, WOOD_DARK, sx * (half - 0.02), baseY + bodyH / 2, sz * (half - 0.02), {
          outline: 0.026,
        });
      }
    }
    addBox(g, half * 2 + 0.12, 0.16, half * 2 + 0.12, WOOD_WARM, 0, baseY + 0.1, 0, { outline: 0.02 });
    addBox(g, half * 2 + 0.12, 0.14, half * 2 + 0.12, WOOD_WARM, 0, baseY + bodyH - 0.08, 0, { outline: 0.02 });

    const signMat = new THREE.MeshBasicMaterial({
      map: signTexture(SHOP.sign, 0x6b281a, 0xffe4a8, SHOP.sub),
      toneMapped: true,
    });
    const awningMat = texToon(stripedTexture(PALETTE.clothRed, PALETTE.clothYellow), 5, 1, 0xffffff, {
      side: THREE.DoubleSide,
    });
    const steamerBasket = toon(CONFIG.stack.colors.basket);
    const steamerLid = toon(CONFIG.stack.colors.lid);
    const bulbMat = glowMaterial(0xffc06a, 3.2);
    const sideAngles = [0, Math.PI / 2, Math.PI, -Math.PI / 2];
    for (const a of sideAngles) {
      const side = new THREE.Group();
      side.rotation.y = a;
      g.add(side);
      // Warm glowing service hatch with lattice frame.
      addBox(side, 1.85, 1.05, 0.12, PANE_LIT, 0, 1.95, half + 0.015, { cast: false, receive: false });
      for (const px of [-0.96, 0.96]) {
        addBox(side, 0.1, 1.25, 0.16, WOOD_DARK, px, 1.95, half + 0.05, { outline: 0.02 });
      }
      addBox(side, 2.04, 0.1, 0.16, WOOD_DARK, 0, 2.56, half + 0.05, { outline: 0.02 });
      addBox(side, 2.04, 0.09, 0.16, WOOD_DARK, 0, 1.34, half + 0.05, { outline: 0.02 });
      for (const bx of [-0.48, 0]) {
        addBox(side, 0.05, 1.02, 0.06, WOOD_DARK, bx, 1.95, half + 0.09, { cast: false });
      }
      // Counter shelf with momo steamers and a brass pot.
      addBox(side, 2.18, 0.12, 0.5, WOOD_LIGHT, 0, 1.32, half + 0.28, { outline: 0.022 });
      addBox(side, 1.95, 0.55, 0.2, WOOD_WARM, 0, 0.95, half + 0.22, { outline: 0.022 });
      for (const sx of [-0.64, 0.62]) {
        addCylinder(side, 0.22, 0.22, 0.1, steamerBasket, sx, 1.44, half + 0.3, 12, { outline: 0.018 });
        addCylinder(side, 0.19, 0.19, 0.08, steamerLid, sx, 1.53, half + 0.3, 12, { outline: 0.014 });
      }
      addCylinder(side, 0.13, 0.16, 0.24, BRASS, 0.0, 1.5, half + 0.3, 10, { outline: 0.018 });
      // Garland, sign and striped awning.
      addMarigoldGarland(
        side,
        new THREE.Vector3(-1.1, 2.56, half + 0.2),
        new THREE.Vector3(1.1, 2.56, half + 0.2),
        0.18,
        10,
        0.055,
      );
      addBox(side, 2.76, 0.62, 0.1, WOOD_DARK, 0, 3.12, half + 0.08, { outline: 0.024 });
      addMesh(side, new THREE.PlaneGeometry(2.58, 0.5), signMat, 0, 3.12, half + 0.136, {
        cast: false,
        receive: false,
      });
      addBox(side, 2.72, 0.06, 0.76, awningMat, 0, 2.84, half + 0.34, {
        rotX: 0.24,
        outline: 0.02,
      });
      for (const bx of [-0.9, 0, 0.9]) {
        addSphere(side, 0.055, bulbMat, bx, 2.67, half + 0.52, 8, 6, { cast: false, receive: false });
      }
    }

    // Two-tier Newari pagoda roof.
    const roofParent = new THREE.Group();
    roofParent.position.z = half;
    g.add(roofParent);
    addHipRoof(roofParent, half * 2, half * 2, baseY + bodyH, {
      rise: 1.1,
      overhang: 0.72,
      color: PALETTE.roofTileWarm,
      dark: PALETTE.roofTileDark,
      seed: 77,
      outline: 0.045,
    });
    const upper = new THREE.Group();
    upper.position.set(0, 0, 0);
    g.add(upper);
    addBox(upper, 1.5, 0.6, 1.5, WOOD_WARM, 0, 4.16, 0, { outline: 0.028 });
    addNewariWindowBox(upper);
    const upperRoof = new THREE.Group();
    upperRoof.position.z = 0.75;
    upper.add(upperRoof);
    addHipRoof(upperRoof, 1.5, 1.5, 4.46, {
      rise: 0.95,
      overhang: 0.46,
      color: PALETTE.roofTile,
      dark: PALETTE.roofTileDark,
      seed: 78,
      outline: 0.04,
    });
    addCylinder(g, 0.05, 0.16, 0.5, GOLD, 0, 5.72, 0, 8, { outline: 0.02 });
    addSphere(g, 0.15, GOLD_BRIGHT, 0, 6.0, 0, 12, 8, { outline: 0.02 });

    addFixedCuboid(this.physics, half + 0.15, 2.6, half + 0.15, SHOP.x, 2.6, SHOP.z);
    batchStatic(g);
  }

  // ---------- Houses, LODs, fade targets ----------

  private buildHouses(): void {
    for (const h of MARKET_HOUSES) this.buildLodHouse(h);
  }

  private buildLodHouse(house: MarketHouse): void {
    const chunk = this.chunkFor(house.placement.x, house.placement.z);
    const detail = buildHouseAt(chunk.group, this.physics, house.design, house.placement);
    const proxy = this.buildProxy(chunk.group, house);
    const D = house.placement.depth ?? house.design.depth ?? 5.4;
    const cx = house.placement.x - Math.sin(house.placement.rotY) * (D / 2);
    const cz = house.placement.z - Math.cos(house.placement.rotY) * (D / 2);
    this.lodBuildings.push({ detail, proxy, cx, cz, detailVisible: true });
  }

  private buildProxy(parent: THREE.Object3D, house: MarketHouse): THREE.Group {
    const { design, placement } = house;
    const g = new THREE.Group();
    g.name = `lodproxy_${design.name}`;
    g.position.set(placement.x, 0, placement.z);
    g.rotation.y = placement.rotY;
    parent.add(g);
    const W = placement.width;
    const D = placement.depth ?? design.depth ?? 5.4;
    const groundH = design.groundH ?? 3.5;
    const floorH = design.floorH ?? 2.92;
    const H = groundH + floorH * (design.floors - 1);
    const roofRise = design.roofRise ?? 1.32;
    addBox(g, W, H, D, toon(design.wallColor), 0, H / 2, -D / 2, { cast: true, receive: false });
    addMesh(
      g,
      makeHipRoofGeometry(W, D, roofRise, 0.42, Math.min(W * 0.18, D * 0.36)),
      toon(design.roofColor ?? PALETTE.roofTile),
      0,
      H + 0.02,
      0,
      { cast: true, receive: false },
    );
    // Ground-floor shop glow and a dark awning strip.
    addBox(g, Math.min(W - 1.6, 4.6), 0.46, 0.15, toon(0xffc45c, { emissive: 0xff9a3c, emissiveIntensity: 0.9 }), 0, groundH * 0.56, 0.04, {
      cast: false,
      receive: false,
    });
    addBox(g, Math.min(W - 0.8, 5.6), 0.16, 0.75, toon(PALETTE.clothRed), 0, groundH - 0.55, 0.3, {
      cast: false,
      receive: false,
    });
    batchStatic(g);
    return g;
  }

  private collectFadeTargets(): void {
    const isFadeRoot = (name: string): boolean =>
      name.startsWith('house_') || name.startsWith('mc_stall_');
    this.scene.updateMatrixWorld(true);
    const added: THREE.Object3D[] = [];
    this.scene.traverse((obj) => {
      if (!isFadeRoot(obj.name)) return;
      if (this.fadeTargets.some((t) => t.root === obj)) return;
      added.push(obj);
    });
    for (const root of added) this.fadeTargets.push(this.makeFadeTarget(root));
  }

  private makeFadeTarget(root: THREE.Object3D): FadeTarget {
    const box = new THREE.Box3().setFromObject(root);
    box.expandByScalar(-0.3);
    const materials: FadeMaterial[] = [];
    const outlines: THREE.Mesh[] = [];
    const cloned = new Map<THREE.Material, THREE.Material>();
    const cloneForFade = (source: THREE.Material): THREE.Material => {
      let mat = cloned.get(source);
      if (!mat) {
        mat = source.clone();
        cloned.set(source, mat);
      }
      return mat;
    };
    root.traverse((obj) => {
      const mesh = obj as THREE.Mesh;
      if (!mesh.isMesh) return;
      const mat = mesh.material;
      if (!mat) return;
      if (Array.isArray(mat)) return;
      if (mat.type === 'ShaderMaterial' || mesh.name.endsWith('_outline')) {
        outlines.push(mesh);
        return;
      }
      if (mat.transparent) return;
      const clonedMat = cloneForFade(mat);
      mesh.material = clonedMat;
      materials.push({
        mesh,
        material: clonedMat,
        baseTransparent: mat.transparent,
        baseDepthWrite: mat.depthWrite,
        baseOpacity: mat.opacity,
        baseRenderOrder: mesh.renderOrder,
      });
    });
    return { root, box, materials, outlines, opacity: 1, outlineVisible: true };
  }

  // ---------- Ramps ----------

  private buildRamps(): void {
    const rampMat = texToon(
      pavingTexture(CONFIG.world.colors.ramp, CONFIG.world.colors.rampDark, 9),
      2.4,
      2.4,
    );
    const railMat = toon(PALETTE.marigold);
    const postMat = toon(PALETTE.clothRed);
    for (const spec of RAMPS) {
      const ch = this.chunkFor(spec.x, spec.z);
      const g = new THREE.Group();
      g.position.set(spec.x, 0, spec.z);
      g.rotation.y = spec.rotY;
      ch.group.add(g);
      const mesh = addMesh(g, makeRampGeometry(spec), rampMat, 0, 0, 0, { outline: 0.04 });
      mesh.name = 'mc_ramp';
      for (const s of [-1, 1]) {
        addBox(
          g,
          0.12,
          0.14,
          Math.hypot(spec.length, spec.height),
          railMat,
          s * (spec.width / 2 + 0.02),
          spec.height / 2 + 0.04,
          spec.length / 2,
          { rotX: -Math.atan2(spec.height, spec.length), outline: 0.02 },
        );
        addBox(g, 0.16, 0.2, 0.16, postMat, s * (spec.width / 2 + 0.02), spec.height + 0.12, spec.length, {
          outline: 0.02,
        });
      }
      batchStatic(g);
      const positions = rampPositions(spec);
      const vertices = new Float32Array(positions);
      const indices = new Uint32Array(positions.length / 3);
      for (let i = 0; i < indices.length; i++) indices[i] = i;
      const q = new THREE.Quaternion().setFromAxisAngle(Y_AXIS, spec.rotY);
      const desc = RAPIER.ColliderDesc.trimesh(vertices, indices)
        .setTranslation(spec.x, 0, spec.z)
        .setRotation({ x: q.x, y: q.y, z: q.z, w: q.w });
      this.physics.createCollider(desc);
    }
  }

  // ---------- Props, stalls, trees, instancing ----------

  private buildProps(): void {
    for (const s of STALLS) {
      const ch = this.chunkFor(s.spec.x, s.spec.z);
      buildStall(ch.group, this.physics, this.life, s.spec);
    }
    for (const t of TREES) {
      const ch = this.chunkFor(t.x, t.z);
      buildPipalTree(ch.group, this.physics, t.x, t.z);
    }
    for (const p of PLANTERS) {
      const ch = this.chunkFor(p.x, p.z);
      addPlanter(ch.group, p.x, p.z, p.seed, p.scale);
      addFixedCylinder(this.physics, 0.3 * p.scale, 0.3 * p.scale, p.x, 0.3 * p.scale, p.z);
    }
    // Two roadside chaityas against the outer ring walls.
    const chaityas: Array<[number, number, number]> = [
      [-24.2, 3.0, Math.PI / 2],
      [24.2, 3.0, -Math.PI / 2],
    ];
    for (const [x, z, rot] of chaityas) {
      const ch = this.chunkFor(x, z);
      buildChaitya(ch.group, this.physics, x, z, rot);
    }

    // Wooden crates, brass-capped bollards, hanging lanterns as instanced props.
    const crateGeo = mergedBoxGeometry([
      { w: 0.62, h: 0.48, d: 0.62, x: 0, y: 0.24, z: 0 },
      { w: 0.68, h: 0.07, d: 0.68, x: 0, y: 0.515, z: 0 },
      { w: 0.07, h: 0.46, d: 0.66, x: 0.3, y: 0.24, z: 0 },
    ]);
    const crateMat = toon(PALETTE.woodWarm);
    const postGeo = new THREE.CylinderGeometry(0.09, 0.14, 0.56, 8);
    postGeo.translate(0, 0.28, 0);
    const capGeo = new THREE.SphereGeometry(0.11, 8, 6);
    capGeo.translate(0, 0.61, 0);
    const postMat = toon(PALETTE.stoneDark);
    const capMat = toon(PALETTE.marigold, { emissive: 0x7a3200, emissiveIntensity: 0.25 });
    const lanternBodyGeo = new THREE.SphereGeometry(0.21, 10, 8);
    lanternBodyGeo.scale(1, 0.84, 1);
    const lanternCapGeo = mergedBoxGeometry([
      { w: 0.2, h: 0.06, d: 0.2, x: 0, y: 0.19, z: 0 },
      { w: 0.14, h: 0.08, d: 0.14, x: 0, y: -0.2, z: 0 },
    ]);
    const lanternMat = toon(PALETTE.clothRed, { emissive: 0xd23a22, emissiveIntensity: 0.9 });
    const lanternCapMat = toon(PALETTE.gold);

    this.buildInstances(crateGeo, crateMat, CRATES.map((c) => ({ x: c.x, y: 0, z: c.z, rotY: c.rotY, scale: c.scale })), 'crates');
    this.buildInstances(postGeo, postMat, BOLLARDS.map((b) => ({ x: b.x, y: 0, z: b.z, rotY: 0, scale: 1 })), 'bollards');
    this.buildInstances(capGeo, capMat, BOLLARDS.map((b) => ({ x: b.x, y: 0, z: b.z, rotY: 0, scale: 1 })), 'bollard_caps');
    this.buildInstances(lanternBodyGeo, lanternMat, LANTERNS.map((l) => ({ x: l.x, y: l.y, z: l.z, rotY: 0, scale: l.scale })), 'lanterns');
    this.buildInstances(lanternCapGeo, lanternCapMat, LANTERNS.map((l) => ({ x: l.x, y: l.y, z: l.z, rotY: 0, scale: l.scale })), 'lantern_caps');

    // Lantern wires across the two alleys.
    const wireMat = toon(0x251b1f);
    for (const w of LANTERN_WIRES) {
      const mid = w.axis === 'z' ? { x: 0, z: w.at } : { x: w.at, z: 0 };
      const ch = this.chunkFor(mid.x, mid.z);
      const a =
        w.axis === 'z'
          ? new THREE.Vector3(-1.5, w.y, w.at)
          : new THREE.Vector3(w.at, w.y, -1.5);
      const b =
        w.axis === 'z'
          ? new THREE.Vector3(1.5, w.y, w.at)
          : new THREE.Vector3(w.at, w.y, 1.5);
      addWire(ch.group, a, b, 0.14, 0.018, wireMat);
    }

    // Perimeter utility poles and sagging service wires.
    const poles: Array<[number, number]> = [
      [-24.6, -12],
      [-24.6, 12],
      [24.6, -12],
      [24.6, 12],
      [-12, -24.6],
      [12, -24.6],
      [-12, 24.6],
      [12, 24.6],
    ];
    const tops: Array<{ x: number; z: number; top: number }> = [];
    for (const [x, z] of poles) {
      const ch = this.chunkFor(x, z);
      const pole = addUtilityPole(ch.group, x, z, 5.6, x < 0 || z < 0 ? 0.25 : -0.25);
      tops.push(pole);
      addFixedCuboid(this.physics, 0.16, 2.4, 0.16, x, 2.4, z);
    }
    const wirePairs: Array<[number, number]> = [
      [0, 1], [2, 3], [0, 2], [1, 3],
      [4, 5], [6, 7], [4, 6], [5, 7],
    ];
    for (const [ia, ib] of wirePairs) {
      const a = tops[ia];
      const b = tops[ib];
      addWire(this.root, new THREE.Vector3(a.x, a.top, a.z), new THREE.Vector3(b.x, b.top, b.z), 0.8, 0.028, wireMat);
    }

    // Flag poles at the ends of the cross-market prayer flag lines.
    for (const line of FLAG_LINES) {
      if (Math.abs(line.from[0] - line.to[0]) < 1) continue;
      for (const p of [line.from, line.to]) {
        const ch = this.chunkFor(p[0], p[2]);
        const pole = addCylinder(ch.group, 0.07, 0.11, p[1] + 0.3, WOOD_DARK, p[0], (p[1] + 0.3) / 2, p[2], 8, {
          outline: 0.026,
        });
        pole.name = 'mc_flag_pole';
        addFixedCuboid(this.physics, 0.14, 1.8, 0.14, p[0], 1.8, p[2]);
      }
    }
  }

  private buildInstances(
    geometry: THREE.BufferGeometry,
    material: THREE.Material,
    items: InstanceSpec[],
    name: string,
  ): void {
    const byChunk = new Map<Chunk, InstanceSpec[]>();
    for (const item of items) {
      const ch = this.chunkFor(item.x, item.z);
      const list = byChunk.get(ch);
      if (list) list.push(item);
      else byChunk.set(ch, [item]);
    }
    const matrix = new THREE.Matrix4();
    const quat = new THREE.Quaternion();
    const scale = new THREE.Vector3();
    const pos = new THREE.Vector3();
    for (const [ch, list] of byChunk) {
      const mesh = new THREE.InstancedMesh(geometry, material, list.length);
      mesh.name = `inst_${name}`;
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      for (let i = 0; i < list.length; i++) {
        const it = list[i];
        quat.setFromAxisAngle(Y_AXIS, it.rotY);
        scale.setScalar(it.scale);
        pos.set(it.x, it.y, it.z);
        matrix.compose(pos, quat, scale);
        mesh.setMatrixAt(i, matrix);
      }
      mesh.instanceMatrix.needsUpdate = true;
      mesh.computeBoundingSphere?.();
      ch.group.add(mesh);
    }
  }

  // ---------- Ambient life ----------

  private buildLife(): void {
    this.life.addSteam(new THREE.Vector3(0, 5.1, 0), {
      count: 10,
      height: 2.8,
      spread: 0.42,
      size: 0.55,
      alpha: 0.5,
      speed: 0.31,
    });
    this.life.addSteam(new THREE.Vector3(0, 2.6, 2.6), {
      count: 5,
      height: 1.8,
      spread: 0.25,
      size: 0.34,
      alpha: 0.38,
      speed: 0.35,
    });
    this.life.attachSteamSprites(this.scene);
    this.life.addBirds(this.scene, 0, 0, 6, 26);
    this.life.addPetals(this.scene, new THREE.Vector3(0, 6.2, 0), 18, 7.5);
    for (const line of FLAG_LINES) {
      prayerFlagLine(
        this.scene,
        this.life,
        new THREE.Vector3(...line.from),
        new THREE.Vector3(...line.to),
        { sag: line.sag, count: line.count, size: 0.34 },
      );
    }
  }

  // ---------- Chunks and LOD ----------

  private updateChunks(force = false): void {
    const profile = this.profile;
    const focus = this.focus;
    const chunkVisible = new Map<Chunk, boolean>();
    for (const c of this.chunks) {
      const dx = focus.x < c.minX ? c.minX - focus.x : focus.x > c.maxX ? focus.x - c.maxX : 0;
      const dz = focus.z < c.minZ ? c.minZ - focus.z : focus.z > c.maxZ ? focus.z - c.maxZ : 0;
      const dist = Math.hypot(dx, dz);
      const visible = dist <= profile.renderDistance;
      chunkVisible.set(c, visible);
      if (force || c.group.visible !== visible) c.group.visible = visible;
    }
    const lodDist = profile.lodDistance;
    for (const b of this.lodBuildings) {
      const dist = Math.hypot(b.cx - focus.x, b.cz - focus.z);
      let showDetail = b.detailVisible;
      if (showDetail) {
        if (dist > lodDist + 1.5) showDetail = false;
      } else if (dist < lodDist - 1.5) {
        showDetail = true;
      }
      if (showDetail !== b.detailVisible) {
        b.detailVisible = showDetail;
      }
      if (force || b.detail.visible !== showDetail) {
        b.detail.visible = showDetail;
        b.proxy.visible = !showDetail;
      }
    }
  }

  // ---------- Stage contracts ----------

  castGround(ray: RAPIER.Ray, maxToi: number): GroundHit | null {
    const hit = this.physics.castRayAndGetNormal(ray, maxToi, true, CAMERA_QUERY_FLAGS);
    if (!hit) return null;
    const y = ray.origin.y + ray.dir.y * hit.timeOfImpact;
    const normal = new THREE.Vector3(hit.normal.x, hit.normal.y, hit.normal.z);
    if (normal.y < 0) normal.negate();
    return { y, normal };
  }

  castCamera(from: THREE.Vector3, to: THREE.Vector3, radius: number): { distance: number; hit: boolean } {
    const dx = to.x - from.x;
    const dy = to.y - from.y;
    const dz = to.z - from.z;
    const len = Math.hypot(dx, dy, dz);
    if (len < 1e-5) return { distance: 0, hit: false };
    const inv = 1 / len;
    this.cameraBall.radius = radius;
    const hit = this.physics.castShape(
      { x: from.x, y: from.y, z: from.z },
      IDENTITY_ROT,
      { x: dx * inv, y: dy * inv, z: dz * inv },
      this.cameraBall,
      0,
      len,
      false,
      CAMERA_QUERY_FLAGS,
    );
    if (!hit) return { distance: len, hit: false };
    return { distance: Math.min(len, Math.max(0, hit.time_of_impact)), hit: true };
  }

  pointInsideFixed(point: THREE.Vector3, radius = 0.04): boolean {
    let inside = false;
    const ball = new RAPIER.Ball(radius);
    this.physics.intersectionsWithShape(
      { x: point.x, y: point.y, z: point.z },
      IDENTITY_ROT,
      ball,
      () => {
        inside = true;
        return false;
      },
      CAMERA_QUERY_FLAGS,
    );
    return inside;
  }

  updateFades(from: THREE.Vector3, cameraPos: THREE.Vector3, dt: number): void {
    const C = CONFIG.camera;
    const k = dt > 0 ? 1 - Math.exp(-C.fadeSmooth * dt) : 1;
    for (const target of this.fadeTargets) {
      const blocking = segmentHitsBox(from, cameraPos, target.box) || target.box.containsPoint(cameraPos);
      const goal = blocking ? C.fadeOpacity : 1;
      target.opacity += (goal - target.opacity) * k;
      if (Math.abs(target.opacity - goal) < 0.004) target.opacity = goal;
      const fading = target.opacity < 0.995;
      for (const entry of target.materials) {
        const material = entry.material;
        if (fading) {
          material.transparent = true;
          material.opacity = entry.baseOpacity * target.opacity;
          material.depthWrite = false;
          entry.mesh.renderOrder = 2;
        } else {
          material.transparent = entry.baseTransparent;
          material.opacity = entry.baseOpacity;
          material.depthWrite = entry.baseDepthWrite;
          entry.mesh.renderOrder = entry.baseRenderOrder;
        }
      }
      const outlineVisible = target.opacity > 0.72;
      if (target.outlineVisible !== outlineVisible) {
        target.outlineVisible = outlineVisible;
        for (const o of target.outlines) o.visible = outlineVisible;
      }
    }
  }

  update(focus: THREE.Vector3, dt: number, time: number): void {
    if (this.disposed) return;
    this.focus.copy(focus);
    this.updateChunks(false);
    const o = CONFIG.world.sunOffset;
    this.sun.position.set(focus.x + o.x, focus.y + o.y, focus.z + o.z);
    this.sun.target.position.copy(focus);
    this.sun.target.updateMatrixWorld();
    this.life.update(dt, time);
  }

  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    this.scene.updateMatrixWorld(true);
    disposeObjectTree(this.scene);
    this.life.dispose();
    this.fadeTargets.length = 0;
    this.lodBuildings.length = 0;
    this.chunks.length = 0;
    this.root.clear();
    this.scene.clear();
  }
}

// Small carved window on the kiosk's upper drum.
function addNewariWindowBox(parent: THREE.Object3D): void {
  for (const a of [0, Math.PI / 2, Math.PI, -Math.PI / 2]) {
    const side = new THREE.Group();
    side.rotation.y = a;
    parent.add(side);
    addBox(side, 0.62, 0.34, 0.06, toon(PALETTE.woodDark), 0, 4.18, 0.76, { cast: false });
    addBox(side, 0.46, 0.22, 0.07, toon(0xffc45c, { emissive: 0xff9a3c, emissiveIntensity: 1.0 }), 0, 4.18, 0.79, {
      cast: false,
      receive: false,
    });
  }
}
