import * as THREE from 'three';
import { CONFIG } from './config';
import { RAPIER } from './physics';
import { PALETTE, toon, texToon } from './palette';
import { asphaltTexture, pavingTexture, woodTexture } from './textures';
import { addMesh, addBox } from './build';
import { createSky, createMountains } from './atmosphere';
import { Street } from './street';
import { disposeObjectTree } from './dispose';

export interface GroundHit {
  y: number;
  normal: THREE.Vector3;
}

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

const CAMERA_QUERY_FLAGS =
  RAPIER.QueryFilterFlags.EXCLUDE_DYNAMIC | RAPIER.QueryFilterFlags.EXCLUDE_KINEMATIC;
const IDENTITY_ROT = { x: 0, y: 0, z: 0, w: 1 };

// Segment vs. axis-aligned box (slab test). Used to tell which buildings sit
// between the scooter and the camera so they can be faded.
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

interface RampSpec {
  x: number;
  z: number;
  width: number;
  length: number;
  height: number;
}

// Wedge: flat bottom on y=0, slope rising from z to z+length up to `height`.
function rampPositions(spec: RampSpec): number[] {
  const hw = spec.width / 2;
  const L = spec.length;
  const H = spec.height;
  const A = [-hw, 0, 0];
  const B = [hw, 0, 0];
  const C = [hw, 0, L];
  const D = [-hw, 0, L];
  const E = [hw, H, L];
  const F = [-hw, H, L];
  const tris = [
    A, E, B, A, F, E, // slope (faces up toward approaching scooter)
    D, C, E, C, E, F, // back wall
    A, D, F, // left side
    B, E, C, // right side
  ];
  return tris.flat();
}

function makeRampGeometry(spec: RampSpec): THREE.BufferGeometry {
  const geometry = new THREE.BufferGeometry();
  const positions = rampPositions(spec);
  const uv: number[] = [];
  for (let i = 0; i < positions.length; i += 3) {
    uv.push(positions[i] / 2.6, positions[i + 2] / 2.6 + positions[i + 1] / 2.6);
  }
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geometry.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  geometry.computeVertexNormals();
  return geometry;
}

export class GameWorld {
  readonly scene = new THREE.Scene();
  readonly ready: Promise<void>;
  private readonly sun: THREE.DirectionalLight;
  private readonly street: Street;
  readonly fadeTargets: FadeTarget[] = [];
  private cameraBall: RAPIER.Ball | null = null;

  constructor(private physics: RAPIER.World) {
    const W = CONFIG.world;
    const C = W.colors;

    const sky = createSky(new THREE.Vector3(-W.sunOffset.x, W.sunOffset.y * 0.42, W.sunOffset.z).normalize());
    this.scene.add(sky);
    this.scene.add(createMountains());
    this.scene.fog = new THREE.Fog(C.fog, W.fogNear, W.fogFar);

    const hemi = new THREE.HemisphereLight(C.hemiSky, C.hemiGround, W.hemiIntensity);
    this.scene.add(hemi);
    const fill = new THREE.AmbientLight(C.ambient, W.ambientIntensity);
    this.scene.add(fill);

    this.sun = new THREE.DirectionalLight(C.sun, W.sunIntensity);
    this.sun.castShadow = true;
    this.sun.shadow.mapSize.set(W.shadowMapSize, W.shadowMapSize);
    const sc = this.sun.shadow.camera;
    sc.left = -W.shadowHalfExtent;
    sc.right = W.shadowHalfExtent;
    sc.top = W.shadowHalfExtent;
    sc.bottom = -W.shadowHalfExtent;
    sc.near = 0.5;
    sc.far = 110;
    this.sun.shadow.bias = -0.0005;
    this.sun.shadow.normalBias = 0.04;
    this.scene.add(this.sun);
    this.scene.add(this.sun.target);

    // Warm earth ground under the town, fading into the foothills.
    const groundMat = texToon(pavingTexture(C.ground, C.groundDark, 3), 26, 26);
    addMesh(
      this.scene,
      new THREE.PlaneGeometry(W.groundSize, W.groundSize),
      groundMat,
      0,
      0,
      0,
      { rotX: -Math.PI / 2, cast: false, receive: true },
    );
    this.fixedCuboid(W.groundSize / 2, 0.5, W.groundSize / 2, 0, -0.5, 0);

    // Asphalt road strip with dashes and worn edge lines.
    addMesh(
      this.scene,
      new THREE.PlaneGeometry(W.roadWidth + 0.3, W.roadLength),
      texToon(asphaltTexture(), 2.2, 14),
      0,
      0.012,
      0,
      { rotX: -Math.PI / 2, cast: false, receive: true },
    );
    const lineMat = toon(C.roadLine);
    for (let z = -24; z <= 30; z += 4.4) {
      addMesh(this.scene, new THREE.PlaneGeometry(0.15, 1.9), lineMat, 0, 0.022, z, {
        rotX: -Math.PI / 2,
        cast: false,
        receive: false,
      });
    }
    for (const side of [-1, 1]) {
      addMesh(this.scene, new THREE.PlaneGeometry(0.1, W.roadLength), lineMat, side * (W.roadWidth / 2 - 0.2), 0.022, 0, {
        rotX: -Math.PI / 2,
        cast: false,
        receive: false,
      });
    }
    // Painted zebra crossing near the stupa court.
    for (let i = -2; i <= 2; i++) {
      addMesh(this.scene, new THREE.PlaneGeometry(0.5, 2.0), lineMat, i * 1.45, 0.026, 1.05, {
        rotX: -Math.PI / 2,
        cast: false,
        receive: false,
      });
    }
    // A round manhole cover.
    addMesh(
      this.scene,
      new THREE.CircleGeometry(0.42, 18),
      toon(PALETTE.stoneDark),
      -1.5,
      0.024,
      -8.2,
      { rotX: -Math.PI / 2, cast: false, receive: true },
    );

    // Ramps: timber-wrapped visual wedges + matching static trimesh colliders.
    const rampMat = texToon(woodTexture(C.ramp, C.rampDark, 9), 2.4, 2.4);
    for (const spec of W.ramps) {
      const mesh = addMesh(this.scene, makeRampGeometry(spec), rampMat, spec.x, 0, spec.z, {
        outline: 0.04,
      });
      mesh.name = 'ramp';
      // Festival side rails along the sloping edges.
      for (const s of [-1, 1]) {
        addBox(
          this.scene,
          0.12,
          0.14,
          Math.hypot(spec.length, spec.height),
          toon(PALETTE.marigold),
          spec.x + s * (spec.width / 2 + 0.02),
          spec.height / 2 + 0.04,
          spec.z + spec.length / 2,
          { rotX: -Math.atan2(spec.height, spec.length), outline: 0.02 },
        );
        addBox(
          this.scene,
          0.16,
          0.2,
          0.16,
          toon(PALETTE.clothRed),
          spec.x + s * (spec.width / 2 + 0.02),
          spec.height + 0.12,
          spec.z + spec.length,
          { outline: 0.02 },
        );
      }

      const positions = rampPositions(spec);
      const vertices = new Float32Array(positions);
      const indices = new Uint32Array(positions.length / 3);
      for (let i = 0; i < indices.length; i++) indices[i] = i;
      const desc = RAPIER.ColliderDesc.trimesh(vertices, indices).setTranslation(spec.x, 0, spec.z);
      physics.createCollider(desc);
    }

    // Invisible perimeter walls for the main street block. The bazaar lane
    // opens at the old north-east corner, so the north wall stops at the
    // pagoda edge and the east wall stops where the bazaar square begins.
    const half = W.yardHalf;
    const t = W.barrierThickness;
    const h = W.barrierHeight;
    const span = 2 * (half + t);
    this.fixedCuboid(span / 2, h / 2, t / 2, 0, h / 2, -(half + t / 2));
    this.fixedCuboid(t / 2, h / 2, span / 2, -(half + t / 2), h / 2, 0);
    const northEnd = 4.4; // right edge of the pagoda gap into the bazaar lane
    const northMin = -half - t;
    this.fixedCuboid(
      (northEnd - northMin) / 2,
      h / 2,
      t / 2,
      (northEnd + northMin) / 2,
      h / 2,
      half + t / 2,
    );
    const eastEnd = 16.0; // south edge of the bazaar square
    const eastMin = -half - t;
    this.fixedCuboid(
      t / 2,
      h / 2,
      (eastEnd - eastMin) / 2,
      half + t / 2,
      h / 2,
      (eastEnd + eastMin) / 2,
    );

    this.street = new Street(this.scene, this.physics);
    this.collectFadeTargets();
    this.ready = this.street.ready.then(() => {
      // Late-loaded actors (the parked van) also become fade targets.
      this.collectFadeTargets();
    });
  }

  // Sweep a ball from the scooter's head toward the wanted camera position
  // against fixed world colliders only. Returns the unobstructed distance.
  castCamera(from: THREE.Vector3, to: THREE.Vector3, radius: number): { distance: number; hit: boolean } {
    const dx = to.x - from.x;
    const dy = to.y - from.y;
    const dz = to.z - from.z;
    const len = Math.hypot(dx, dy, dz);
    if (len < 1e-5) return { distance: 0, hit: false };
    const inv = 1 / len;
    const ball = (this.cameraBall ??= new RAPIER.Ball(radius));
    const hit = this.physics.castShape(
      { x: from.x, y: from.y, z: from.z },
      IDENTITY_ROT,
      { x: dx * inv, y: dy * inv, z: dz * inv },
      ball,
      0,
      len,
      false,
      CAMERA_QUERY_FLAGS,
    );
    if (!hit) return { distance: len, hit: false };
    return { distance: Math.min(len, Math.max(0, hit.time_of_impact)), hit: true };
  }

  // Solid-world overlap test at a point (used to prove the camera never ends
  // a frame inside a wall).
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

  // Fade any building crossed by the scooter-to-camera line of sight.
  updateFades(from: THREE.Vector3, cameraPos: THREE.Vector3, dt: number): void {
    const C = CONFIG.camera;
    const k = dt > 0 ? 1 - Math.exp(-C.fadeSmooth * dt) : 1;
    for (const target of this.fadeTargets) {
      const blocking =
        segmentHitsBox(from, cameraPos, target.box) ||
        target.box.containsPoint(cameraPos);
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

  private collectFadeTargets(): void {
    const isFadeRoot = (name: string): boolean =>
      name.startsWith('house_') ||
      name.startsWith('backdrop_') ||
      name === 'stupa' ||
      name === 'pagoda_temple' ||
      name === 'street_gate' ||
      name === 'tea_stall' ||
      name.startsWith('bazaar_stall_') ||
      name === 'parked_van';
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
    // Shrink slightly so roof/awnings that overhang the street don't fade a
    // house while merely riding along its pavement.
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
      if ((obj as THREE.Mesh & { isSkinnedMesh?: boolean }).isSkinnedMesh) return;
      const mat = mesh.material;
      if (!mat) return;
      if (Array.isArray(mat)) {
        const mapped = mat.map((m) => (m.type === 'ShaderMaterial' ? m : cloneForFade(m)));
        mesh.material = mapped;
        mat.forEach((m, i) => {
          if (m.type === 'ShaderMaterial') return;
          materials.push({
            mesh,
            material: mapped[i],
            baseTransparent: m.transparent,
            baseDepthWrite: m.depthWrite,
            baseOpacity: m.opacity,
            baseRenderOrder: mesh.renderOrder,
          });
        });
        return;
      }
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

  // Downward ray against fixed geometry only (ground, ramps, walls, props).
  castGround(ray: RAPIER.Ray, maxToi: number): GroundHit | null {
    const flags = RAPIER.QueryFilterFlags.EXCLUDE_DYNAMIC | RAPIER.QueryFilterFlags.EXCLUDE_KINEMATIC;
    const hit = this.physics.castRayAndGetNormal(ray, maxToi, true, flags);
    if (!hit) return null;
    const y = ray.origin.y + ray.dir.y * hit.timeOfImpact;
    const normal = new THREE.Vector3(hit.normal.x, hit.normal.y, hit.normal.z);
    if (normal.y < 0) normal.negate();
    return { y, normal };
  }

  // Keep the sun's shadow box centred on the action; advance street life.
  update(focus: THREE.Vector3, dt: number, time: number): void {
    const o = CONFIG.world.sunOffset;
    this.sun.position.set(focus.x + o.x, focus.y + o.y, focus.z + o.z);
    this.sun.target.position.copy(focus);
    this.street.update(dt, time);
  }

  dispose(): void {
    this.street.dispose();
    this.scene.updateMatrixWorld(true);
    disposeObjectTree(this.scene);
    this.street.life.dispose();
    this.fadeTargets.length = 0;
    this.scene.clear();
  }

  private fixedCuboid(hx: number, hy: number, hz: number, x: number, y: number, z: number): void {
    const desc = RAPIER.ColliderDesc.cuboid(hx, hy, hz).setTranslation(x, y, z);
    this.physics.createCollider(desc);
  }
}
