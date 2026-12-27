import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';

// Final print pass, run in display space after tone mapping: split-tone
// warmth (warm highs, cool shadows), gentle S-curve, vignette and fine grain.
const PrintGradeShader = {
  uniforms: {
    tDiffuse: { value: null as THREE.Texture | null },
    uTime: { value: 0 },
    uGrain: { value: 0.024 },
  },
  vertexShader: /* glsl */ `
    varying vec2 vUv;
    void main() {
      vUv = uv;
      gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
    }
  `,
  fragmentShader: /* glsl */ `
    uniform sampler2D tDiffuse;
    uniform float uTime;
    uniform float uGrain;
    varying vec2 vUv;

    float hash(vec2 p) {
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
    }

    void main() {
      vec3 col = texture2D(tDiffuse, vUv).rgb;
      float l = dot(col, vec3(0.2126, 0.7152, 0.0722));

      // Warm light, cooler shadows, never one global sepia.
      col *= mix(vec3(0.955, 0.985, 1.045), vec3(1.045, 1.005, 0.935), smoothstep(0.12, 0.82, l));
      col = mix(vec3(l), col, 1.085);
      col = mix(col, col * col * (3.0 - 2.0 * col), 0.16);

      // Soft vignette.
      vec2 q = vUv - 0.5;
      q.x *= 1.08;
      float vig = smoothstep(0.34, 0.86, dot(q, q));
      col *= 1.0 - vig * 0.30;
      // A breath of warm lift in the deepest tones.
      col = col * 0.992 + vec3(0.010, 0.008, 0.008);

      // Film grain as a share of the frame.
      vec2 gp = gl_FragCoord.xy * (1080.0 / 640.0) + vec2(hash(vec2(floor(uTime * 24.0), 2.3)), hash(vec2(floor(uTime * 24.0), 7.9))) * 91.0;
      float g = hash(gp) + hash(gp * 1.93 + 17.0) * 0.62 + hash(gp * 3.71 + 51.0) * 0.38;
      float resp = mix(0.3, 1.0, 4.0 * clamp(l, 0.0, 1.0) * (1.0 - clamp(l, 0.0, 1.0)));
      col += (g / 2.0 - 0.5) * uGrain * resp;

      gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
    }
  `,
};

export class PostPipeline {
  private readonly composer: EffectComposer;
  private readonly renderPass: RenderPass;
  private readonly bloom: UnrealBloomPass;
  private readonly grade: ShaderPass;
  private elapsed = 0;

  constructor(
    renderer: THREE.WebGLRenderer,
    scene: THREE.Scene,
    camera: THREE.PerspectiveCamera,
  ) {
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.02;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFShadowMap;

    const size = renderer.getSize(new THREE.Vector2());
    const pr = renderer.getPixelRatio();
    const target = new THREE.WebGLRenderTarget(Math.max(1, size.x * pr), Math.max(1, size.y * pr), {
      type: THREE.HalfFloatType,
      samples: 4,
    });
    this.composer = new EffectComposer(renderer, target);
    this.renderPass = new RenderPass(scene, camera);
    this.composer.addPass(this.renderPass);
    this.bloom = new UnrealBloomPass(new THREE.Vector2(size.x, size.y), 0.30, 0.62, 0.86);
    this.composer.addPass(this.bloom);
    this.composer.addPass(new OutputPass());
    this.grade = new ShaderPass(PrintGradeShader);
    this.composer.addPass(this.grade);
    this.setSize(size.x, size.y);
  }

  setSize(width: number, height: number): void {
    this.composer.setSize(width, height);
  }

  setPixelRatio(ratio: number): void {
    this.composer.setPixelRatio(ratio);
  }

  // Swap the active scene/camera when switching between menu street and a
  // dynamically loaded mode.
  setScene(scene: THREE.Scene, camera: THREE.PerspectiveCamera): void {
    this.renderPass.scene = scene;
    this.renderPass.camera = camera;
  }

  // Quality tiers can switch bloom off for low-end devices without
  // rebuilding the composer chain.
  setBloom(enabled: boolean): void {
    this.bloom.enabled = enabled;
  }

  render(dt: number): void {
    this.elapsed += dt;
    this.grade.uniforms.uTime.value = this.elapsed;
    this.composer.render(dt);
  }
}
