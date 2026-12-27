import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { addOutline, toonGradient } from './palette';
import { RAPIER } from './physics';

// Shared vertex-coloured cel material: batchStatic folds every plain,
// untextured, non-emissive toon colour into one draw call.
const vertexToon = new THREE.MeshToonMaterial({
  color: 0xffffff,
  vertexColors: true,
  gradientMap: toonGradient,
});
const vertexToonDouble = new THREE.MeshToonMaterial({
  color: 0xffffff,
  vertexColors: true,
  gradientMap: toonGradient,
  side: THREE.DoubleSide,
});

function vertexToonFor(mat: THREE.Material): THREE.MeshToonMaterial | null {
  const m = mat as THREE.MeshToonMaterial;
  if (m.type !== 'MeshToonMaterial' || m.map || m.transparent || m.vertexColors) return null;
  if (m.opacity < 1 || m.alphaTest > 0 || m.emissive.getHex() !== 0) return null;
  if (m.side === THREE.FrontSide) return vertexToon;
  if (m.side === THREE.DoubleSide) return vertexToonDouble;
  return null;
}

export interface MeshOpts {
  cast?: boolean;
  receive?: boolean;
  outline?: number; // 0 / undefined = none, otherwise local hull thickness
  rotX?: number;
  rotY?: number;
  rotZ?: number;
  name?: string;
}

export function addMesh(
  parent: THREE.Object3D,
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  x = 0,
  y = 0,
  z = 0,
  opts: MeshOpts = {},
): THREE.Mesh {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.position.set(x, y, z);
  if (opts.rotX) mesh.rotation.x = opts.rotX;
  if (opts.rotY) mesh.rotation.y = opts.rotY;
  if (opts.rotZ) mesh.rotation.z = opts.rotZ;
  mesh.castShadow = opts.cast ?? true;
  mesh.receiveShadow = opts.receive ?? true;
  if (opts.name) mesh.name = opts.name;
  if (opts.outline) addOutline(mesh, opts.outline);
  parent.add(mesh);
  return mesh;
}

export function addBox(
  parent: THREE.Object3D,
  w: number,
  h: number,
  d: number,
  material: THREE.Material,
  x = 0,
  y = 0,
  z = 0,
  opts: MeshOpts = {},
): THREE.Mesh {
  return addMesh(parent, new THREE.BoxGeometry(w, h, d), material, x, y, z, opts);
}

export function addCylinder(
  parent: THREE.Object3D,
  rt: number,
  rb: number,
  h: number,
  material: THREE.Material,
  x = 0,
  y = 0,
  z = 0,
  radial = 16,
  opts: MeshOpts & { open?: boolean } = {},
): THREE.Mesh {
  return addMesh(
    parent,
    new THREE.CylinderGeometry(rt, rb, h, radial, 1, opts.open ?? false),
    material,
    x,
    y,
    z,
    opts,
  );
}

export function addSphere(
  parent: THREE.Object3D,
  radius: number,
  material: THREE.Material,
  x = 0,
  y = 0,
  z = 0,
  widthSeg = 16,
  heightSeg = 12,
  opts: MeshOpts = {},
): THREE.Mesh {
  return addMesh(parent, new THREE.SphereGeometry(radius, widthSeg, heightSeg), material, x, y, z, opts);
}

export interface MergedBox {
  w: number;
  h: number;
  d: number;
  x: number;
  y: number;
  z: number;
  rotY?: number;
  rotX?: number;
  rotZ?: number;
}

export function isSharedBatchMaterial(mat: THREE.Material): boolean {
  return mat === vertexToon || mat === vertexToonDouble;
}

// Many small trim pieces as one draw call.
export function mergedBoxGeometry(parts: MergedBox[]): THREE.BufferGeometry {
  const geos: THREE.BufferGeometry[] = [];
  const m = new THREE.Matrix4();
  const q = new THREE.Quaternion();
  const e = new THREE.Euler();
  for (const p of parts) {
    const g = new THREE.BoxGeometry(p.w, p.h, p.d);
    e.set(p.rotX ?? 0, p.rotY ?? 0, p.rotZ ?? 0);
    q.setFromEuler(e);
    m.compose(new THREE.Vector3(p.x, p.y, p.z), q, new THREE.Vector3(1, 1, 1));
    g.applyMatrix4(m);
    geos.push(g);
  }
  const merged = mergeGeometries(geos, false);
  for (const g of geos) g.dispose();
  if (!merged) throw new Error('mergedBoxGeometry failed');
  return merged;
}

// Collapse a finished static assembly (e.g. a house) into one mesh per
// material/mesh-state plus one merged ink-outline mesh per outline thickness.
// The original meshes are removed; the merged meshes are added to `root` in
// root-local space, so animated objects (flags, actors, steamers) must never
// be passed in here.
export function batchStatic(root: THREE.Object3D): number {
  root.updateMatrixWorld(true);
  const inv = new THREE.Matrix4().copy(root.matrixWorld).invert();
  const sources: THREE.Mesh[] = [];
  root.traverse((o) => {
    const m = o as THREE.Mesh;
    const kind = o as THREE.Mesh & { isSkinnedMesh?: boolean; isInstancedMesh?: boolean };
    if (!m.isMesh || kind.isSkinnedMesh || kind.isInstancedMesh) return;
    if (m.name.endsWith('_outline') || m.userData.noBatch) return;
    const mat = m.material;
    if (Array.isArray(mat) || (mat as THREE.Material).transparent) return;
    const geo = m.geometry;
    if (!geo || !geo.getAttribute('position') || !geo.getAttribute('normal')) return;
    // Only leaf geometry meshes (their sole children may be outline shells).
    for (const c of m.children) {
      if (!(c as THREE.Mesh).isMesh || !c.name.endsWith('_outline')) return;
    }
    sources.push(m);
  });
  if (sources.length < 2) return 0;

  interface Bucket {
    material: THREE.Material;
    cast: boolean;
    receive: boolean;
    parts: THREE.BufferGeometry[];
  }
  const buckets = new Map<string, Bucket>();
  const rel = new THREE.Matrix4();

  const addPart = (
    mesh: THREE.Mesh,
    source: THREE.BufferGeometry,
    material: THREE.Material,
    cast: boolean,
    receive: boolean,
  ) => {
    rel.multiplyMatrices(inv, mesh.matrixWorld);
    const g = source.index ? source.toNonIndexed() : source.clone();
    for (const name of Object.keys(g.attributes)) {
      if (name !== 'position' && name !== 'normal' && name !== 'uv') g.deleteAttribute(name);
    }
    const count = g.getAttribute('position').count;
    if (!g.getAttribute('uv')) g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(count * 2), 2));
    g.morphAttributes = {};
    g.applyMatrix4(rel);
    const vmat = vertexToonFor(material);
    const target = vmat ?? material;
    if (vmat) {
      const c = (material as THREE.MeshToonMaterial).color;
      const colors = new Float32Array(count * 3);
      for (let i = 0; i < count; i++) {
        colors[i * 3] = c.r;
        colors[i * 3 + 1] = c.g;
        colors[i * 3 + 2] = c.b;
      }
      g.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    }
    // Casting stays in its own bucket so decorative panels and glow strips do
    // not start filling the shadow map; receiving merges either way.
    const key = `${target.uuid}|${cast ? 1 : 0}`;
    let b = buckets.get(key);
    if (!b) {
      b = { material: target, cast, receive: false, parts: [] };
      buckets.set(key, b);
    }
    b.receive = b.receive || receive;
    b.parts.push(g);
  };

  for (const m of sources) {
    addPart(m, m.geometry, m.material as THREE.Material, m.castShadow, m.receiveShadow);
    for (const c of m.children) {
      const shell = c as THREE.Mesh;
      const sm = shell.material as THREE.Material;
      addPart(m, shell.geometry, sm, false, false);
    }
  }

  for (const b of buckets.values()) {
    const merged = mergeGeometries(b.parts, false);
    for (const p of b.parts) p.dispose();
    if (!merged) continue;
    const mesh = new THREE.Mesh(merged, b.material);
    mesh.castShadow = b.cast;
    mesh.receiveShadow = b.receive;
    mesh.name = `batch_${b.material.name || b.material.type}`;
    root.add(mesh);
  }
  for (const m of sources) m.removeFromParent();
  return buckets.size;
}

export function addMergedBoxes(
  parent: THREE.Object3D,
  parts: MergedBox[],
  material: THREE.Material,
  opts: MeshOpts = {},
): THREE.Mesh | null {
  if (parts.length === 0) return null;
  return addMesh(parent, mergedBoxGeometry(parts), material, 0, 0, 0, opts);
}

// Static physics cuboid (fixed to the world).
export function addFixedCuboid(
  physics: RAPIER.World,
  hx: number,
  hy: number,
  hz: number,
  x: number,
  y: number,
  z: number,
  rotY = 0,
): void {
  const desc = RAPIER.ColliderDesc.cuboid(hx, hy, hz).setTranslation(x, y, z);
  if (rotY !== 0) {
    const q = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), rotY);
    desc.setRotation({ x: q.x, y: q.y, z: q.z, w: q.w });
  }
  physics.createCollider(desc);
}

export function addFixedCylinder(
  physics: RAPIER.World,
  halfHeight: number,
  radius: number,
  x: number,
  y: number,
  z: number,
): void {
  physics.createCollider(RAPIER.ColliderDesc.cylinder(halfHeight, radius).setTranslation(x, y, z));
}
