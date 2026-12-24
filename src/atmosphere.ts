import * as THREE from 'three';
import { PALETTE } from './palette';

// Gradient golden-hour sky with a sun disc and painted cloud streaks. The dome
// follows the camera so the horizon stays put while driving.
export function createSky(sunDir: THREE.Vector3): THREE.Mesh {
  const geo = new THREE.SphereGeometry(330, 40, 24);
  const mat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    uniforms: {
      uSunDir: { value: sunDir.clone().normalize() },
      uZenith: { value: new THREE.Color(PALETTE.skyZenith) },
      uMid: { value: new THREE.Color(0xdf8a74) },
      uHorizon: { value: new THREE.Color(PALETTE.skyHorizon) },
    },
    vertexShader: /* glsl */ `
      varying vec3 vDir;
      void main() {
        vDir = normalize(position);
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform vec3 uSunDir;
      uniform vec3 uZenith;
      uniform vec3 uMid;
      uniform vec3 uHorizon;
      varying vec3 vDir;

      float hash21(vec2 p) {
        p = fract(p * vec2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
      }
      float vnoise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash21(i);
        float b = hash21(i + vec2(1.0, 0.0));
        float c = hash21(i + vec2(0.0, 1.0));
        float d = hash21(i + vec2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
      }
      float fbm(vec2 p) {
        float v = 0.0;
        float a = 0.5;
        for (int i = 0; i < 5; i++) {
          v += a * vnoise(p);
          p = p * 2.03 + vec2(17.1, 9.2);
          a *= 0.5;
        }
        return v;
      }

      void main() {
        vec3 dir = normalize(vDir);
        float h = dir.y;
        float t = clamp(h, 0.0, 1.0);

        vec3 col = mix(uHorizon, uMid, smoothstep(0.0, 0.20, t));
        col = mix(col, uZenith, smoothstep(0.12, 0.72, t));
        col = mix(vec3(0.86, 0.60, 0.49), col, smoothstep(-0.08, 0.035, h));

        // Broad warm glow and a hard little sun disc.
        float sd = max(dot(dir, uSunDir), 0.0);
        col += vec3(1.0, 0.44, 0.15) * pow(sd, 9.0) * 0.32;
        col += vec3(1.0, 0.64, 0.30) * pow(sd, 70.0) * 0.42;
        col += vec3(1.0, 0.82, 0.55) * pow(sd, 520.0) * 1.15;
        float disk = smoothstep(0.99952, 0.99980, sd);
        col = mix(col, vec3(3.8, 2.7, 1.45), disk);

        // Soft lenticular cloud streaks lit from the sun side.
        float band = smoothstep(0.018, 0.11, h) * (1.0 - smoothstep(0.52, 0.92, h));
        vec2 cuv = dir.xz / (max(h, 0.0) + 0.20);
        float n1 = fbm(cuv * vec2(0.52, 1.45) + vec2(2.0, 1.0));
        float n2 = fbm(cuv * vec2(1.15, 2.6) + vec2(7.0, 3.0));
        float cloud = smoothstep(0.53, 0.79, n1 + 0.24 * n2) * band;
        float sunSide = pow(sd, 3.0);
        vec3 cloudShade = mix(vec3(0.55, 0.40, 0.52), vec3(0.95, 0.60, 0.47), smoothstep(0.0, 0.75, sunSide + 0.18));
        vec3 cloudLit = mix(vec3(1.0, 0.72, 0.58), vec3(1.0, 0.90, 0.76), smoothstep(0.35, 0.95, n1));
        vec3 cloudCol = mix(cloudShade, cloudLit, clamp(0.22 + 0.65 * n1 + sunSide * 0.25, 0.0, 1.0));
        cloudCol += vec3(1.0, 0.52, 0.22) * sunSide * 0.38;
        col = mix(col, cloudCol, cloud * 0.86);

        // Warm horizon seam.
        col += vec3(1.0, 0.52, 0.20) * exp(-max(h, 0.0) * 20.0) * 0.10;
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  const mesh = new THREE.Mesh(geo, mat);
  mesh.name = 'sky';
  mesh.frustumCulled = false;
  mesh.renderOrder = -10;
  mesh.onBeforeRender = (_renderer, _scene, camera) => {
    mesh.position.copy(camera.position);
    mesh.updateMatrixWorld();
  };
  return mesh;
}

interface RidgeSpec {
  radius: number;
  base: number;
  peaks: Array<{ angle: number; height: number; width: number }>;
  low: number;
  high: number;
  seed: number;
  snow: number;
}

// A ring of Himalayan silhouettes around the valley: layered blue-violet
// ridges warming into a peach haze at their feet.
function mountainRing(spec: RidgeSpec): THREE.Mesh {
  const segments = 240;
  const positions: number[] = [];
  const uvs: number[] = [];
  const indices: number[] = [];
  const heights: number[] = [];
  const seed = spec.seed;

  const angleDelta = (a: number, b: number): number => {
    let d = a - b;
    while (d > Math.PI) d -= Math.PI * 2;
    while (d < -Math.PI) d += Math.PI * 2;
    return d;
  };

  for (let i = 0; i <= segments; i++) {
    const a = (i / segments) * Math.PI * 2;
    let n = 0.5 + 0.26 * Math.sin(a * 3 + seed * 0.7) + 0.16 * Math.sin(a * 7 + seed * 1.9);
    n += 0.09 * Math.sin(a * 13 + seed * 2.7) + 0.045 * Math.sin(a * 29 + seed * 0.3);
    n += 0.025 * Math.sin(a * 53 + seed * 4.1);
    let h = spec.base * (0.45 + 0.55 * n);
    for (const p of spec.peaks) {
      const d = angleDelta(a, p.angle) / p.width;
      h += p.height * Math.exp(-d * d);
      // Sharper secondary shoulder so peaks read like rock, not bells.
      h += p.height * 0.28 * Math.exp(-Math.pow(d * 2.3 + 0.35, 2));
    }
    heights.push(h);
    const x = Math.sin(a) * spec.radius;
    const z = Math.cos(a) * spec.radius;
    positions.push(x, -8, z, x, h, z);
    uvs.push(i / segments, 0, i / segments, 1);
  }
  for (let i = 0; i < segments; i++) {
    const a = i * 2;
    indices.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();

  // Pass peak height as a second UV channel for the snow line.
  const hs = new Float32Array((segments + 1) * 2);
  for (let i = 0; i <= segments; i++) {
    hs[i * 2] = 0;
    hs[i * 2 + 1] = heights[i];
  }
  geo.setAttribute('aHeight', new THREE.BufferAttribute(hs, 1));

  const mat = new THREE.ShaderMaterial({
    fog: false,
    side: THREE.DoubleSide,
    uniforms: {
      uLow: { value: new THREE.Color(spec.low) },
      uHigh: { value: new THREE.Color(spec.high) },
      uSnow: { value: spec.snow },
      uSnowLine: { value: 22 + (seed % 5) * 1.5 },
      uSnowColor: { value: new THREE.Color(0xffd9bd) },
    },
    vertexShader: /* glsl */ `
      attribute float aHeight;
      varying float vH;
      varying float vY;
      void main() {
        vY = uv.y;
        vH = aHeight;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform vec3 uLow;
      uniform vec3 uHigh;
      uniform float uSnow;
      uniform float uSnowLine;
      uniform vec3 uSnowColor;
      varying float vH;
      varying float vY;
      void main() {
        vec3 col = mix(uLow, uHigh, smoothstep(0.08, 0.82, vY));
        float snow = smoothstep(uSnowLine, uSnowLine + 7.0, vH) * uSnow;
        // Only the upper flanks keep snow; the feet stay hazy.
        snow *= smoothstep(0.45, 0.85, vY);
        col = mix(col, uSnowColor, snow * 0.72);
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  const mesh = new THREE.Mesh(geo, mat);
  mesh.frustumCulled = false;
  return mesh;
}

export function createMountains(): THREE.Group {
  const g = new THREE.Group();
  g.name = 'himalaya';
  // Far snowy wall, then two warmer, darker foothill rings.
  g.add(
    mountainRing({
      radius: 205,
      base: 36,
      peaks: [
        { angle: 0.06, height: 56, width: 0.2 },
        { angle: 0.56, height: 42, width: 0.2 },
        { angle: 1.15, height: 38, width: 0.16 },
        { angle: 1.55, height: 44, width: 0.2 },
        { angle: 2.02, height: 34, width: 0.15 },
        { angle: 2.5, height: 40, width: 0.17 },
        { angle: 3.35, height: 38, width: 0.2 },
        { angle: 4.2, height: 42, width: 0.21 },
        { angle: 5.05, height: 38, width: 0.16 },
        { angle: 5.72, height: 46, width: 0.22 },
      ],
      low: 0xf0b392,
      high: 0x8e86ad,
      seed: 3,
      snow: 1,
    }),
  );
  g.add(
    mountainRing({
      radius: 158,
      base: 26,
      peaks: [
        { angle: 0.24, height: 30, width: 0.2 },
        { angle: 0.86, height: 28, width: 0.2 },
        { angle: 1.32, height: 28, width: 0.18 },
        { angle: 1.86, height: 31, width: 0.2 },
        { angle: 2.34, height: 24, width: 0.2 },
        { angle: 3.05, height: 28, width: 0.22 },
        { angle: 4.05, height: 30, width: 0.22 },
        { angle: 5.1, height: 28, width: 0.2 },
        { angle: 5.85, height: 28, width: 0.2 },
      ],
      low: 0xeaa487,
      high: 0x79668f,
      seed: 11,
      snow: 0.35,
    }),
  );
  g.add(
    mountainRing({
      radius: 118,
      base: 13,
      peaks: [
        { angle: 1.45, height: 13, width: 0.26 },
        { angle: 2.1, height: 15, width: 0.24 },
        { angle: 2.85, height: 11, width: 0.28 },
        { angle: 3.9, height: 15, width: 0.26 },
        { angle: 4.8, height: 14, width: 0.26 },
        { angle: 5.7, height: 12, width: 0.26 },
        { angle: 0.6, height: 12, width: 0.24 },
      ],
      low: 0xe2987e,
      high: 0x635473,
      seed: 23,
      snow: 0,
    }),
  );
  return g;
}
