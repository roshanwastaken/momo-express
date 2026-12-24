import * as THREE from 'three';
import { CONFIG } from './config';
import { RAPIER } from './physics';
import { PALETTE, toon, texToon } from './palette';
import { asphaltTexture, pavingTexture, woodTexture } from './textures';
import { addMesh, addBox } from './build';
import { createSky, createMountains } from './atmosphere';
import { Street } from './street';

export interface GroundHit {
  y: number;
  normal: THREE.Vector3;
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
      addMesh(this.scene, new THREE.PlaneGeometry(0.5, 2.0), lineMat, i * 1.45, 0.023, 1.05, {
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

    // Invisible perimeter walls keep the scooter in the block. The street
    // houses, gate and temple provide the visible edge.
    const half = W.yardHalf;
    const t = W.barrierThickness;
    const h = W.barrierHeight;
    const span = 2 * (half + t);
    this.fixedCuboid(span / 2, h / 2, t / 2, 0, h / 2, half + t / 2);
    this.fixedCuboid(span / 2, h / 2, t / 2, 0, h / 2, -(half + t / 2));
    this.fixedCuboid(t / 2, h / 2, span / 2, half + t / 2, h / 2, 0);
    this.fixedCuboid(t / 2, h / 2, span / 2, -(half + t / 2), h / 2, 0);

    this.street = new Street(this.scene, this.physics);
    this.ready = this.street.ready;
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

  private fixedCuboid(hx: number, hy: number, hz: number, x: number, y: number, z: number): void {
    const desc = RAPIER.ColliderDesc.cuboid(hx, hy, hz).setTranslation(x, y, z);
    this.physics.createCollider(desc);
  }
}
