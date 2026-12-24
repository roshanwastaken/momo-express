import * as THREE from 'three';
import { GLTFLoader, type GLTF } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { clone as cloneSkeleton } from 'three/examples/jsm/utils/SkeletonUtils.js';
import { toonGradient } from './palette';

const loader = new GLTFLoader();
const cache = new Map<string, Promise<GLTF>>();

export function loadGltf(url: string): Promise<GLTF> {
  let p = cache.get(url);
  if (!p) {
    p = loader.loadAsync(url);
    cache.set(url, p);
  }
  return p;
}

// Clone a loaded GLB and restyle every material to the shared cel ramp so
// imported models sit inside the same palette and lighting as the code-built
// street.
export function instantiate(gltf: GLTF, opts: { cast?: boolean; receive?: boolean } = {}): THREE.Object3D {
  const root = cloneSkeleton(gltf.scene);
  root.traverse((obj) => {
    const mesh = obj as THREE.Mesh;
    if (!mesh.isMesh) return;
    mesh.castShadow = opts.cast ?? true;
    mesh.receiveShadow = opts.receive ?? true;
    const convert = (mat: THREE.Material): THREE.MeshToonMaterial => {
      const std = mat as THREE.MeshStandardMaterial;
      return new THREE.MeshToonMaterial({
        color: std.color ? std.color.clone() : new THREE.Color(0xffffff),
        map: std.map ?? null,
        gradientMap: toonGradient,
        side: std.side ?? THREE.FrontSide,
        transparent: std.transparent ?? false,
        alphaTest: std.alphaTest ?? 0,
        vertexColors: std.vertexColors ?? false,
        emissive: std.emissive ? std.emissive.clone() : new THREE.Color(0x000000),
        emissiveIntensity: std.emissiveIntensity ?? 1,
      });
    };
    mesh.material = Array.isArray(mesh.material)
      ? mesh.material.map(convert)
      : convert(mesh.material);
    if ((mesh as THREE.SkinnedMesh).isSkinnedMesh) mesh.frustumCulled = false;
  });
  return root;
}

// Scale a model to a real-world height and drop its feet onto y=0, centred
// on x/z. Works for static and skinned GLBs.
export function fitToHeight(root: THREE.Object3D, height: number): THREE.Object3D {
  root.updateMatrixWorld(true);
  const b1 = new THREE.Box3().setFromObject(root);
  const s1 = b1.getSize(new THREE.Vector3());
  if (s1.y > 1e-6) root.scale.multiplyScalar(height / s1.y);
  root.updateMatrixWorld(true);
  const b2 = new THREE.Box3().setFromObject(root);
  const c = b2.getCenter(new THREE.Vector3());
  root.position.x -= c.x;
  root.position.z -= c.z;
  root.position.y -= b2.min.y;
  return root;
}

// Rotate upper arms down from an A/T-pose into a relaxed standing idle.
export function lowerArms(root: THREE.Object3D, leftAngle = 1.04, rightAngle = 1.04, reverse = false): void {
  root.updateMatrixWorld(true);
  const z = new THREE.Vector3(0, 0, 1);
  const l = root.getObjectByName('UpperArmL') ?? root.getObjectByName('UpperArm.L');
  const r = root.getObjectByName('UpperArmR') ?? root.getObjectByName('UpperArm.R');
  // Men's and women's Quaternius rigs have opposite shoulder roll axes (the
  // women's rigs mirror the arm chain), so the rotation sign flips.
  const dir = reverse ? -1 : 1;
  if (l) l.rotateOnWorldAxis(z, leftAngle * dir);
  if (r) r.rotateOnWorldAxis(z, -rightAngle * dir);
  root.updateMatrixWorld(true);
}

export function playClip(
  root: THREE.Object3D,
  gltf: GLTF,
  keyword: string,
  opts: { loop?: boolean; timeScale?: number } = {},
): THREE.AnimationMixer | null {
  const clip = gltf.animations.find((a) => a.name.toLowerCase().includes(keyword.toLowerCase()));
  if (!clip) return null;
  const mixer = new THREE.AnimationMixer(root);
  const action = mixer.clipAction(clip);
  action.setLoop(opts.loop === false ? THREE.LoopOnce : THREE.LoopRepeat, opts.loop === false ? 1 : Infinity);
  action.timeScale = opts.timeScale ?? 1;
  action.play();
  return mixer;
}
