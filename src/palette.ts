import * as THREE from 'three';

// One shared palette for the whole game: warm terracotta, marigold, teal and
// dusty Himalayan blues on a plum ink outline.
export const PALETTE = {
  ink: 0x2a1b24,
  inkSoft: 0x472c35,

  // Sky and atmosphere
  skyZenith: 0x4e7fb4,
  skyMid: 0xe9a57a,
  skyHorizon: 0xffd8a4,
  haze: 0xf3bd92,
  sun: 0xfff2cf,
  sunLight: 0xffd1a0,
  hemiSky: 0xbdd4ee,
  hemiGround: 0xc68e67,

  // Stone and earth
  stone: 0xc7a582,
  stoneLight: 0xe3c59f,
  stoneDark: 0x9a7a61,
  earth: 0x9d6e4c,
  grass: 0x86994f,
  soil: 0xb98b5e,

  // Masonry
  brick: 0xb9553c,
  brickDark: 0x8f3e31,
  brickWarm: 0xc56f4d,
  plasterCream: 0xf0d7a8,
  plasterOchre: 0xdfa35b,
  plasterRose: 0xd98e76,
  plasterTeal: 0x5f9d96,
  plasterBlue: 0x93a9bd,
  plasterMint: 0xa9c3a0,

  // Wood, roofs and metal
  wood: 0x60382a,
  woodDark: 0x3b231e,
  woodWarm: 0x8a5236,
  woodLight: 0xb17a4d,
  roofTile: 0x8e3f33,
  roofTileDark: 0x71302b,
  roofTileWarm: 0xa64c39,
  patina: 0x4e8a82,
  gold: 0xf2b84a,
  goldBright: 0xffd56b,
  brass: 0xc88e3d,
  white: 0xf4ebd8,
  glass: 0x31465c,

  // Road
  asphalt: 0x4c474f,
  asphaltLight: 0x5b555d,
  roadLine: 0xf0d7a4,
  paver: 0xc09770,
  paverDark: 0xa67e5c,

  // Cloth and flowers
  clothBlue: 0x3f80c2,
  clothWhite: 0xf6f0e2,
  clothRed: 0xd0453c,
  clothGreen: 0x4c9a58,
  clothYellow: 0xf3c24f,
  clothOrange: 0xe98b3b,
  marigold: 0xf28c28,
  marigoldLight: 0xffc247,
  leaf: 0x4f8a54,
  leafDark: 0x3b6846,
  leafWarm: 0x8a9a45,

  // Vehicles
  vanGreen: 0x3e8a5c,
  taxiYellow: 0xf2b23e,
  carRed: 0xc94434,
  stackBasket: 0xd9aa5e,
  stackLid: 0xb57f3c,
} as const;

// Four cel bands: deep shade, core shadow, lit, highlight.
const GRADIENT_STEPS = new Uint8Array([24, 92, 168, 224, 255]);
export const toonGradient = new THREE.DataTexture(GRADIENT_STEPS, GRADIENT_STEPS.length, 1, THREE.RedFormat);
toonGradient.minFilter = THREE.NearestFilter;
toonGradient.magFilter = THREE.NearestFilter;
toonGradient.generateMipmaps = false;
toonGradient.needsUpdate = true;

export interface ToonOpts {
  flat?: boolean;
  side?: THREE.Side;
  map?: THREE.Texture | null;
  emissive?: number;
  emissiveIntensity?: number;
  transparent?: boolean;
  opacity?: number;
}

const toonCache = new Map<string, THREE.MeshToonMaterial>();

// Shared cached cel material.
export function toon(color: number, opts: ToonOpts = {}): THREE.MeshToonMaterial {
  const key = [
    color,
    opts.flat ? 1 : 0,
    opts.side ?? THREE.FrontSide,
    opts.map?.uuid ?? '-',
    opts.emissive ?? 0,
    opts.emissiveIntensity ?? 0,
    opts.transparent ? 1 : 0,
    opts.opacity ?? 1,
  ].join('|');
  let mat = toonCache.get(key);
  if (!mat) {
    mat = new THREE.MeshToonMaterial({
      color,
      gradientMap: toonGradient,
      side: opts.side ?? THREE.FrontSide,
      map: opts.map ?? null,
      emissive: opts.emissive ?? 0x000000,
      emissiveIntensity: opts.emissiveIntensity ?? 0,
      transparent: opts.transparent ?? false,
      opacity: opts.opacity ?? 1,
    });
    toonCache.set(key, mat);
  }
  return mat;
}

// Unlit HDR colour for lamps, sunlit bulbs and anything that should bloom.
export function glowMaterial(color: number, intensity = 1): THREE.MeshBasicMaterial {
  const c = new THREE.Color(color).multiplyScalar(intensity);
  return new THREE.MeshBasicMaterial({ color: c, toneMapped: true });
}

const outlineCache = new Map<string, THREE.ShaderMaterial>();

// Inverted-hull ink outline. Vertex normals are pushed out in local space.
export function outlineMaterial(thickness = 0.03, color: number = PALETTE.ink): THREE.ShaderMaterial {
  // Snap to three ink weights so merged assemblies only pay for a few outline
  // draw calls instead of one per decorative trim thickness.
  thickness = thickness < 0.019 ? 0.016 : thickness < 0.029 ? 0.023 : 0.034;
  const key = `${thickness}|${color}`;
  let mat = outlineCache.get(key);
  if (!mat) {
    mat = new THREE.ShaderMaterial({
      uniforms: {
        uThickness: { value: thickness },
        uColor: { value: new THREE.Color(color) },
      },
      vertexShader: /* glsl */ `
        uniform float uThickness;
        void main() {
          vec3 p = position + normalize(normal) * uThickness;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(p, 1.0);
        }
      `,
      fragmentShader: /* glsl */ `
        uniform vec3 uColor;
        void main() {
          gl_FragColor = vec4(uColor, 1.0);
        }
      `,
      side: THREE.BackSide,
    });
    outlineCache.set(key, mat);
  }
  return mat;
}

// Adds a child mesh sharing the geometry. localThickness is in the mesh's
// local units (divide by world scale for scaled GLB roots).
export function addOutline(mesh: THREE.Mesh, localThickness = 0.03, color: number = PALETTE.ink): THREE.Mesh {
  const shell = new THREE.Mesh(mesh.geometry, outlineMaterial(localThickness, color));
  shell.castShadow = false;
  shell.receiveShadow = false;
  shell.frustumCulled = mesh.frustumCulled;
  shell.name = `${mesh.name || 'mesh'}_outline`;
  mesh.add(shell);
  return shell;
}

const texMatCache = new Map<string, THREE.MeshToonMaterial>();

// Textured cel material with its own repeat, cached by texture + repeat.
export function texToon(
  texture: THREE.Texture,
  repeatX = 1,
  repeatY = 1,
  color: number = 0xffffff,
  opts: ToonOpts = {},
): THREE.MeshToonMaterial {
  const key = `tx|${texture.uuid}|${repeatX}|${repeatY}|${color}|${opts.flat ? 1 : 0}|${opts.side ?? 0}|${opts.emissive ?? 0}|${opts.emissiveIntensity ?? 0}`;
  let mat = texMatCache.get(key);
  if (!mat) {
    const map = texture.clone();
    map.repeat.set(repeatX, repeatY);
    map.wrapS = texture.wrapS;
    map.wrapT = texture.wrapT;
    map.needsUpdate = true;
    mat = new THREE.MeshToonMaterial({
      color,
      map,
      gradientMap: toonGradient,
      side: opts.side ?? THREE.FrontSide,
      emissive: opts.emissive ?? 0x000000,
      emissiveIntensity: opts.emissiveIntensity ?? 0,
      transparent: opts.transparent ?? false,
      opacity: opts.opacity ?? 1,
    });
    texMatCache.set(key, mat);
  }
  return mat;
}

export const tmpColor = new THREE.Color();

// True when a material comes from one of the shared caches (toon/texToon/
// outline). Map teardown must leave shared materials alive for other maps.
export function isCachedMaterial(mat: THREE.Material): boolean {
  for (const m of toonCache.values()) if (m === mat) return true;
  for (const m of texMatCache.values()) if (m === mat) return true;
  for (const m of outlineCache.values()) if (m === mat) return true;
  return false;
}

// True when a texture is the map of a cached texToon material; map teardown
// must not dispose textures still referenced by shared materials.
export function isCachedMaterialMap(tex: THREE.Texture | null | undefined): boolean {
  if (!tex) return false;
  for (const m of texMatCache.values()) if (m.map === tex) return true;
  return false;
}
