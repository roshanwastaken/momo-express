import * as THREE from 'three';
import { PALETTE, toon } from './palette';
import { petalTexture, steamTexture, makeRng } from './textures';

interface FlagItem {
  mesh: THREE.Mesh;
  phase: number;
  speed: number;
  amp: number;
  baseY: number;
}

interface SteamItem {
  sprite: THREE.Sprite;
  base: THREE.Vector3;
  height: number;
  drift: number;
  speed: number;
  offset: number;
  size: number;
  alpha: number;
}

interface Bird {
  group: THREE.Group;
  wingL: THREE.Mesh;
  wingR: THREE.Mesh;
  radius: number;
  speed: number;
  phase: number;
  height: number;
  cx: number;
  cz: number;
  flap: number;
}

interface FallingPetal {
  sprite: THREE.Sprite;
  origin: THREE.Vector3;
  phase: number;
  driftX: number;
  driftZ: number;
  speed: number;
  range: number;
}

// Everything that moves without physics: prayer flags, kettle steam, birds,
// drifting marigold petals and glTF animation mixers.
export class LifeSystem {
  private readonly flags: FlagItem[] = [];
  private readonly steam: SteamItem[] = [];
  private readonly birds: Bird[] = [];
  private readonly petals: FallingPetal[] = [];
  private readonly mixers: THREE.AnimationMixer[] = [];
  private readonly steamTex = steamTexture();
  private readonly petalTex = petalTexture();

  addFlag(mesh: THREE.Mesh, amp = 0.3, speed = 2.6): void {
    this.flags.push({
      mesh,
      phase: this.flags.length * 1.37,
      speed: speed * (0.85 + ((this.flags.length * 37) % 23) / 70),
      amp,
      baseY: mesh.rotation.y,
    });
  }

  addMixer(mixer: THREE.AnimationMixer | null): void {
    if (mixer) this.mixers.push(mixer);
  }

  addSteam(base: THREE.Vector3, opts: { count?: number; height?: number; spread?: number; size?: number; alpha?: number; speed?: number } = {}): void {
    const count = opts.count ?? 4;
    for (let i = 0; i < count; i++) {
      const mat = new THREE.SpriteMaterial({
        map: this.steamTex,
        transparent: true,
        depthWrite: false,
        opacity: 0,
        color: 0xfff3df,
        fog: true,
      });
      const sprite = new THREE.Sprite(mat);
      sprite.renderOrder = 5;
      sprite.position.copy(base);
      this.steam.push({
        sprite,
        base: base.clone(),
        height: opts.height ?? 1.1,
        drift: opts.spread ?? 0.16,
        speed: (opts.speed ?? 0.35) * (0.8 + (i % 3) * 0.14),
        offset: i / count + (i % 2) * 0.09,
        size: (opts.size ?? 0.3) * (0.8 + (i % 3) * 0.18),
        alpha: opts.alpha ?? 0.42,
      });
    }
  }

  attachSteamSprites(scene: THREE.Scene): void {
    for (const s of this.steam) scene.add(s.sprite);
  }

  addBirds(scene: THREE.Scene, cx: number, cz: number, count = 5, height = 24): void {
    const mat = toon(PALETTE.inkSoft, { emissive: 0x1a1018, emissiveIntensity: 0.4 });
    const wingGeo = new THREE.BufferGeometry();
    wingGeo.setAttribute('position', new THREE.Float32BufferAttribute([0, 0, 0, 0.42, 0.05, -0.1, 0.08, 0.0, 0.22], 3));
    wingGeo.computeVertexNormals();
    const rnd = makeRng(812);
    for (let i = 0; i < count; i++) {
      const group = new THREE.Group();
      const wingL = new THREE.Mesh(wingGeo, mat);
      const wingR = new THREE.Mesh(wingGeo, mat);
      wingR.scale.x = -1;
      group.add(wingL, wingR);
      const scale = 1.45 + rnd() * 0.6;
      group.scale.setScalar(scale);
      scene.add(group);
      this.birds.push({
        group,
        wingL,
        wingR,
        radius: 13 + rnd() * 15,
        speed: 0.09 + rnd() * 0.06,
        phase: rnd() * Math.PI * 2,
        height: height + rnd() * 8,
        cx: cx + (rnd() - 0.5) * 14,
        cz: cz + (rnd() - 0.5) * 16,
        flap: 7 + rnd() * 3.5,
      });
    }
  }

  addPetals(scene: THREE.Scene, origin: THREE.Vector3, count = 16, spread = 4): void {
    const mat = new THREE.SpriteMaterial({
      map: this.petalTex,
      transparent: true,
      depthWrite: false,
      opacity: 0.92,
      fog: true,
    });
    const rnd = makeRng(553);
    for (let i = 0; i < count; i++) {
      const sprite = new THREE.Sprite(mat);
      const s = 0.075 + rnd() * 0.06;
      sprite.scale.set(s, s * 0.7, 1);
      scene.add(sprite);
      this.petals.push({
        sprite,
        origin: origin.clone(),
        phase: rnd() * 40,
        driftX: 0.25 + rnd() * 0.55,
        driftZ: 0.15 + rnd() * 0.35,
        speed: 0.28 + rnd() * 0.3,
        range: spread * (0.6 + rnd() * 0.8),
      });
    }
  }

  dispose(): void {
    for (const f of this.flags) f.mesh.removeFromParent();
    this.flags.length = 0;
    for (const s of this.steam) {
      s.sprite.removeFromParent();
      (s.sprite.material as THREE.SpriteMaterial).dispose();
    }
    this.steam.length = 0;
    const birdGeos = new Set<THREE.BufferGeometry>();
    const birdMats = new Set<THREE.Material>();
    for (const b of this.birds) {
      b.group.removeFromParent();
      birdGeos.add(b.wingL.geometry);
      birdMats.add(b.wingL.material as THREE.Material);
    }
    for (const g of birdGeos) g.dispose();
    for (const m of birdMats) m.dispose();
    this.birds.length = 0;
    const petalMats = new Set<THREE.Material>();
    for (const p of this.petals) {
      p.sprite.removeFromParent();
      petalMats.add(p.sprite.material as THREE.Material);
    }
    for (const m of petalMats) m.dispose();
    this.petals.length = 0;
    for (const m of this.mixers) m.stopAllAction();
    this.mixers.length = 0;
  }

  update(dt: number, time: number): void {
    for (const m of this.mixers) m.update(dt);

    for (const f of this.flags) {
      const t = time * f.speed + f.phase;
      f.mesh.rotation.y = f.baseY + Math.sin(t * 0.75) * f.amp * 0.9;
      f.mesh.rotation.x = Math.sin(t * 1.9 + 0.7) * f.amp * 0.34;
      f.mesh.rotation.z = Math.sin(t * 1.25) * f.amp * 0.55;
    }

    for (const s of this.steam) {
      const u = (time * s.speed + s.offset) % 1;
      const wob = Math.sin((time * 0.9 + s.offset * 9) * Math.PI * 2);
      const sp = s.sprite;
      sp.position.set(
        s.base.x + wob * s.drift * (0.35 + u),
        s.base.y + u * s.height,
        s.base.z + Math.cos((time * 0.7 + s.offset * 7) * Math.PI * 2) * s.drift * 0.6 * u,
      );
      const grow = 0.45 + u * 1.45;
      sp.scale.setScalar(s.size * grow);
      const mat = sp.material as THREE.SpriteMaterial;
      mat.opacity = s.alpha * Math.min(1, u * 6) * Math.pow(1 - u, 1.25);
      mat.rotation = (s.offset * 3.1 + u * 0.6) % (Math.PI * 2);
    }

    for (const b of this.birds) {
      const a = time * b.speed + b.phase;
      const flap = Math.sin(time * b.flap + b.phase * 2.0);
      b.group.position.set(
        b.cx + Math.cos(a) * b.radius,
        b.height + Math.sin(a * 1.7 + b.phase) * 1.3,
        b.cz + Math.sin(a) * b.radius * 0.72,
      );
      b.group.rotation.y = -a;
      b.group.rotation.z = Math.sin(a * 1.3) * 0.12;
      b.wingL.rotation.z = flap * 0.55 + 0.08;
      b.wingR.rotation.z = -flap * 0.55 - 0.08;
    }

    for (const p of this.petals) {
      const life = (time * p.speed + p.phase) % 1;
      const sp = p.sprite;
      const t = time * 1.9 + p.phase;
      sp.position.set(
        p.origin.x + Math.sin(t) * p.driftX * 2.0 + life * 2.2,
        p.origin.y + (1 - life) * p.range,
        p.origin.z + Math.cos(t * 0.8) * p.driftZ * 2.0 + life * 1.6,
      );
      const m = sp.material as THREE.SpriteMaterial;
      m.rotation = t * 0.55;
      m.opacity = 0.9 * Math.min(1, life * 8) * Math.min(1, (1 - life) * 5);
    }
  }
}

const flagGeo = (() => {
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute([-0.5, 0, 0, 0.5, 0, 0, 0, -1, 0], 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute([0, 1, 1, 1, 0.5, 0], 2));
  g.computeVertexNormals();
  return g;
})();

export function isSharedLifeGeometry(geo: THREE.BufferGeometry): boolean {
  return geo === flagGeo;
}

const FLAG_COLORS = [
  PALETTE.clothBlue,
  PALETTE.clothWhite,
  PALETTE.clothRed,
  PALETTE.clothGreen,
  PALETTE.clothYellow,
];

// A sagging string of five-colour Tibetan prayer flags between two world points.
export function prayerFlagLine(
  parent: THREE.Object3D,
  life: LifeSystem,
  from: THREE.Vector3,
  to: THREE.Vector3,
  opts: { sag?: number; count?: number; size?: number; stringColor?: number } = {},
): { flags: THREE.Mesh[]; curve: THREE.QuadraticBezierCurve3 } {
  const sag = opts.sag ?? 0.8;
  const count = opts.count ?? 14;
  const size = opts.size ?? 0.34;
  const mid = from.clone().lerp(to, 0.5);
  mid.y -= sag * 2;
  const curve = new THREE.QuadraticBezierCurve3(from.clone(), mid, to.clone());

  const tube = new THREE.Mesh(
    new THREE.TubeGeometry(curve, 28, 0.014, 4, false),
    toon(opts.stringColor ?? PALETTE.inkSoft),
  );
  tube.castShadow = false;
  tube.receiveShadow = false;
  parent.add(tube);

  const flags: THREE.Mesh[] = [];
  const mats = FLAG_COLORS.map((c) => toon(c, { side: THREE.DoubleSide, emissive: c, emissiveIntensity: 0.22 }));
  for (let i = 0; i < count; i++) {
    const t = (i + 0.7) / (count + 0.4);
    const pos = curve.getPoint(t);
    const tan = curve.getTangent(t);
    const mesh = new THREE.Mesh(flagGeo, mats[i % mats.length]);
    mesh.scale.set(size * (0.82 + ((i * 13) % 5) * 0.045), size * 1.28, 1);
    mesh.position.copy(pos);
    mesh.position.y -= 0.015;
    mesh.rotation.y = Math.atan2(tan.x, tan.z);
    mesh.castShadow = false;
    mesh.receiveShadow = false;
    parent.add(mesh);
    life.addFlag(mesh, 0.3, 2.5);
    flags.push(mesh);
  }
  return { flags, curve };
}
