import { CONFIG } from './config';
import { getSettings, subscribeSettings, type QualityPreset } from './settings';

export type ResolvedQuality = 'low' | 'medium' | 'high';

export interface QualityProfile {
  tier: ResolvedQuality;
  requested: QualityPreset;
  isAuto: boolean;
  renderDistance: number;
  lodDistance: number;
  pixelRatio: number;
  bloom: boolean;
  shadows: number;
  fogNear: number;
  fogFar: number;
}

type Listener = (profile: QualityProfile) => void;

const ORDER: ResolvedQuality[] = ['low', 'medium', 'high'];

function detectTier(): ResolvedQuality {
  if (typeof navigator === 'undefined') return 'high';
  const nav = navigator as Navigator & { deviceMemory?: number };
  const coarse = typeof window !== 'undefined' && window.matchMedia('(pointer: coarse)').matches;
  const mobileUA = /Android|iPhone|iPad|iPod|Mobile/i.test(nav.userAgent || '');
  const mobile = coarse || mobileUA;
  const cores = nav.hardwareConcurrency ?? 4;
  const memory = nav.deviceMemory ?? 4;
  if (!mobile) {
    // Integrated GPUs / low-memory desktops still get the medium tier.
    if (memory <= 4 || cores <= 4) return 'medium';
    return 'high';
  }
  if (memory <= 3 || cores <= 4) return 'low';
  return 'medium';
}

// Resolves the player's quality preference (including mobile/desktop auto
// detection) and exposes live profiles for renderer, post, map chunks and LOD.
export class QualityController {
  private requested: QualityPreset;
  private autoTier: ResolvedQuality = detectTier();
  private profile: QualityProfile;
  private readonly listeners = new Set<Listener>();
  private warmup = 4; // seconds of frame samples before auto-downgrading
  private sampleTime = 0;
  private sampleFrames = 0;

  constructor() {
    this.requested = getSettings().quality;
    this.profile = this.makeProfile();
    subscribeSettings((s) => {
      if (s.quality === this.requested) return;
      this.requested = s.quality;
      if (s.quality === 'auto') this.autoTier = detectTier();
      this.warmup = 4;
      this.emit();
    });
  }

  get current(): QualityProfile {
    return this.profile;
  }

  onChange(listener: Listener): () => void {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  }

  // Feed rendered frame deltas while a scene is actively playing. In "auto"
  // mode a persistent sub-26 FPS run steps the tier down (never up, to avoid
  // oscillating while the player watches).
  reportFrame(dt: number, active: boolean): void {
    if (!active || this.requested !== 'auto') return;
    if (dt <= 0 || dt > 0.5) return;
    if (typeof document !== 'undefined' && document.hidden) return;
    if (this.warmup > 0) {
      this.warmup -= dt;
      return;
    }
    this.sampleTime += dt;
    this.sampleFrames++;
    if (this.sampleTime < 2.5) return;
    const fps = this.sampleFrames / this.sampleTime;
    this.sampleTime = 0;
    this.sampleFrames = 0;
    if (fps >= 26) return;
    const idx = ORDER.indexOf(this.autoTier);
    if (idx <= 0) return;
    this.autoTier = ORDER[idx - 1];
    this.warmup = 3;
    this.emit();
  }

  private makeProfile(): QualityProfile {
    const tier: ResolvedQuality =
      this.requested === 'auto' ? this.autoTier : (this.requested as ResolvedQuality);
    const q = CONFIG.quality[tier];
    return {
      tier,
      requested: this.requested,
      isAuto: this.requested === 'auto',
      renderDistance: q.renderDistance,
      lodDistance: q.lodDistance,
      pixelRatio: q.pixelRatio,
      bloom: q.bloom,
      shadows: q.shadows,
      fogNear: q.fogNear,
      fogFar: q.fogFar,
    };
  }

  private emit(): void {
    this.profile = this.makeProfile();
    for (const listener of this.listeners) listener(this.profile);
  }
}
