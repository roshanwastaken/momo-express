import * as THREE from 'three';
import { isCachedMaterial, isCachedMaterialMap } from './palette';
import { isSharedBatchMaterial } from './build';
import { isCachedTexture } from './textures';
import { isSharedLifeGeometry } from './life';
import { isSharedSteamerGeometry } from './stack';

// Releases every map-owned GPU resource under `root` while leaving materials,
// textures and geometries that live in shared cross-map caches untouched.
export function disposeObjectTree(root: THREE.Object3D): void {
  const geometries = new Set<THREE.BufferGeometry>();
  const materials = new Set<THREE.Material>();
  const textures = new Set<THREE.Texture>();

  root.traverse((obj) => {
    const renderable = obj as THREE.Mesh & { isInstancedMesh?: boolean };
    const geo = (renderable as { geometry?: THREE.BufferGeometry }).geometry;
    if (geo) geometries.add(geo);
    if (renderable.isInstancedMesh && typeof renderable.dispose === 'function') renderable.dispose();
    const mat = (renderable as { material?: THREE.Material | THREE.Material[] }).material;
    if (Array.isArray(mat)) {
      for (const m of mat) if (m) materials.add(m);
    } else if (mat) {
      materials.add(mat);
    }
    // Lights own a shadow render target texture.
    const light = obj as THREE.Light & { shadow?: THREE.LightShadow };
    if (light.isLight && light.shadow?.map) {
      light.shadow.map.dispose();
      light.shadow.map = null;
    }
  });

  for (const mat of materials) {
    if (isCachedMaterial(mat) || isSharedBatchMaterial(mat)) continue;
    const record = mat as unknown as Record<string, unknown>;
    for (const key of ['map', 'alphaMap', 'emissiveMap', 'normalMap', 'roughnessMap', 'metalnessMap']) {
      const value = record[key];
      if (value instanceof THREE.Texture) textures.add(value);
    }
    mat.dispose();
  }
  for (const tex of textures) {
    if (!isCachedTexture(tex) && !isCachedMaterialMap(tex)) tex.dispose();
  }
  for (const geo of geometries) {
    if (isSharedLifeGeometry(geo) || isSharedSteamerGeometry(geo)) continue;
    geo.dispose();
  }
}

// Detach a group from its parent, dispose everything under it and clear it.
export function disposeGroup(root: THREE.Object3D): void {
  disposeObjectTree(root);
  root.removeFromParent();
  root.clear();
}

// Dispose every material/texture on a single object without touching geometry.
export function disposeMaterial(obj: THREE.Object3D): void {
  const mat = (obj as THREE.Mesh).material;
  if (!mat) return;
  const list = Array.isArray(mat) ? mat : [mat];
  for (const m of list) {
    if (!m || isCachedMaterial(m) || isSharedBatchMaterial(m)) continue;
    const record = m as unknown as Record<string, unknown>;
    for (const key of ['map', 'alphaMap', 'emissiveMap']) {
      const value = record[key];
      if (value instanceof THREE.Texture && !isCachedTexture(value) && !isCachedMaterialMap(value)) value.dispose();
    }
    m.dispose();
  }
}
