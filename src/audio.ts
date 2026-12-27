import { getSettings, subscribeSettings } from './settings';

// All race sound effects are synthesised locally with Web Audio — no remote
// services or sample packs. The Vs AI spoken taunt is an optional local file
// at public/audio/vsai-taunt.mp3; when it is missing every call stays silent.

type AudioCtor = typeof AudioContext;

function AudioContextClass(): AudioCtor | null {
  if (typeof window === 'undefined') return null;
  const w = window as typeof window & { webkitAudioContext?: AudioCtor };
  return window.AudioContext ?? w.webkitAudioContext ?? null;
}

function taperGain(ctx: AudioContext, param: AudioParam, value: number, time = 0.04): void {
  const now = ctx.currentTime;
  param.cancelScheduledValues(now);
  param.setTargetAtTime(Math.max(0.0001, value), now, time);
}

class AudioManager {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private muted = getSettings().muted;
  private tauntEl: HTMLAudioElement | null = null;
  private listenersBound = false;

  constructor() {
    subscribeSettings((s) => {
      this.muted = s.muted;
      const gain = s.muted ? 0 : 1;
      if (this.master && this.ctx) taperGain(this.ctx, this.master.gain, gain, 0.03);
      if (this.tauntEl) {
        this.tauntEl.muted = s.muted;
        this.tauntEl.volume = s.muted ? 0 : 1;
      }
    });
  }

  get isMuted(): boolean {
    return this.muted;
  }

  // Browsers block autoplay until a gesture; call from any pointer/key/touch.
  bindUnlockListeners(): void {
    if (this.listenersBound || typeof window === 'undefined') return;
    this.listenersBound = true;
    const unlock = () => void this.unlock();
    window.addEventListener('pointerdown', unlock, { passive: true });
    window.addEventListener('keydown', unlock);
    window.addEventListener('touchstart', unlock, { passive: true });
  }

  async unlock(): Promise<AudioContext | null> {
    const Ctor = AudioContextClass();
    if (!Ctor) return null;
    try {
      if (!this.ctx) {
        this.ctx = new Ctor();
        this.master = this.ctx.createGain();
        this.master.gain.value = this.muted ? 0 : 1;
        this.master.connect(this.ctx.destination);
      }
      if (this.ctx.state === 'suspended') await this.ctx.resume();
      return this.ctx;
    } catch {
      return null;
    }
  }

  get context(): AudioContext | null {
    if (!this.ctx || this.muted) return null;
    if (this.ctx.state !== 'running') void this.ctx.resume().catch(() => undefined);
    return this.ctx;
  }

  // Schedule a short pitched tone.
  tone(
    freqStart: number,
    freqEnd: number,
    duration: number,
    type: OscillatorType,
    gain: number,
    delay = 0,
  ): void {
    const ctx = this.context;
    if (!ctx || !this.master) return;
    try {
      const t0 = ctx.currentTime + delay;
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = type;
      osc.frequency.setValueAtTime(Math.max(20, freqStart), t0);
      osc.frequency.exponentialRampToValueAtTime(Math.max(20, freqEnd), t0 + duration);
      g.gain.setValueAtTime(0.0001, t0);
      g.gain.exponentialRampToValueAtTime(Math.max(0.0002, gain), t0 + 0.012);
      g.gain.exponentialRampToValueAtTime(0.0001, t0 + duration);
      osc.connect(g).connect(this.master);
      osc.start(t0);
      osc.stop(t0 + duration + 0.03);
    } catch {
      // Audio is a nicety; never let it break gameplay.
    }
  }

  noise(duration: number, gain: number, filterHz: number, delay = 0, q = 0.8): void {
    const ctx = this.context;
    if (!ctx || !this.master) return;
    try {
      const t0 = ctx.currentTime + delay;
      const length = Math.max(1, Math.floor(ctx.sampleRate * duration));
      const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
      const data = buffer.getChannelData(0);
      for (let i = 0; i < length; i++) data[i] = Math.random() * 2 - 1;
      const src = ctx.createBufferSource();
      src.buffer = buffer;
      const filter = ctx.createBiquadFilter();
      filter.type = 'bandpass';
      filter.frequency.value = filterHz;
      filter.Q.value = q;
      const g = ctx.createGain();
      g.gain.setValueAtTime(Math.max(0.0002, gain), t0);
      g.gain.exponentialRampToValueAtTime(0.0001, t0 + duration);
      src.connect(filter).connect(g).connect(this.master);
      src.start(t0);
      src.stop(t0 + duration + 0.02);
    } catch {
      // Ignore audio failures.
    }
  }

  horn(): void {
    this.tone(392, 392, 0.16, 'square', 0.075, 0);
    this.tone(494, 494, 0.16, 'square', 0.06, 0);
    this.tone(392, 392, 0.13, 'square', 0.07, 0.2);
    this.tone(494, 494, 0.13, 'square', 0.055, 0.2);
  }

  kick(): void {
    this.noise(0.12, 0.16, 1100, 0, 0.7);
    this.tone(180, 70, 0.14, 'sine', 0.16, 0);
  }

  hit(): void {
    this.noise(0.18, 0.22, 720, 0, 0.6);
    this.tone(140, 46, 0.22, 'triangle', 0.22, 0);
    this.tone(920, 420, 0.09, 'square', 0.05, 0.01);
  }

  throwMomo(): void {
    this.noise(0.24, 0.1, 1900, 0, 1.6);
    this.tone(520, 880, 0.16, 'sine', 0.045, 0);
  }

  delivery(): void {
    this.tone(659, 659, 0.11, 'triangle', 0.09, 0);
    this.tone(880, 880, 0.13, 'triangle', 0.09, 0.1);
    this.tone(1318, 1318, 0.18, 'triangle', 0.075, 0.2);
  }

  restock(): void {
    this.tone(330, 440, 0.09, 'sine', 0.06, 0);
    this.noise(0.16, 0.05, 2600, 0.02, 1.2);
  }

  crash(): void {
    this.noise(0.2, 0.18, 320, 0, 0.5);
    this.tone(90, 42, 0.2, 'sine', 0.16, 0);
  }

  finish(): void {
    this.tone(523, 523, 0.14, 'triangle', 0.09, 0);
    this.tone(659, 659, 0.14, 'triangle', 0.09, 0.13);
    this.tone(784, 784, 0.22, 'triangle', 0.09, 0.26);
    this.tone(1046, 1046, 0.34, 'triangle', 0.08, 0.42);
  }

  // Plays the local taunt file once. Resolves with 'ended' only when the clip
  // actually finished; a missing/blocked file resolves 'missing' silently so
  // the caller's 2.5 s timeout stays in charge. Muted returns 'muted'.
  playTaunt(url: string): Promise<'ended' | 'missing' | 'muted'> {
    this.stopTaunt();
    if (this.muted) return Promise.resolve('muted');
    if (typeof Audio === 'undefined') return Promise.resolve('missing');
    return new Promise((resolve) => {
      let el: HTMLAudioElement;
      try {
        el = new Audio();
      } catch {
        resolve('missing');
        return;
      }
      this.tauntEl = el;
      el.preload = 'auto';
      el.volume = 1;
      el.muted = false;
      let settled = false;
      const finish = (result: 'ended' | 'missing' | 'muted') => {
        if (settled) return;
        settled = true;
        el.removeEventListener('ended', onEnded);
        el.removeEventListener('error', onError);
        if (this.tauntEl === el) this.tauntEl = null;
        resolve(result);
      };
      const onEnded = () => finish('ended');
      const onError = () => finish('missing');
      el.addEventListener('ended', onEnded);
      el.addEventListener('error', onError);
      el.src = url;
      try {
        const play = el.play();
        if (play && typeof play.catch === 'function') {
          play.catch(() => finish('missing'));
        }
      } catch {
        finish('missing');
      }
      // If the audio is already cached and zero-length, ended still fires;
      // safety net: do not let a stalled clip resolve later than the timeout.
    });
  }

  stopTaunt(): void {
    const el = this.tauntEl;
    this.tauntEl = null;
    if (!el) return;
    try {
      el.pause();
      el.removeAttribute('src');
      el.load();
    } catch {
      // Ignore element teardown failures.
    }
  }
}

export const audio = new AudioManager();

// Lightweight continuous scooter engine voice owned by a match; disposed when
// the player leaves the race.
export class RaceAudio {
  private osc: OscillatorNode | null = null;
  private sub: OscillatorNode | null = null;
  private gain: GainNode | null = null;
  private filter: BiquadFilterNode | null = null;
  private disposed = false;

  start(): void {
    const ctx = audio.context;
    if (!ctx || !ctx.createGain) return;
    try {
      this.osc = ctx.createOscillator();
      this.sub = ctx.createOscillator();
      this.filter = ctx.createBiquadFilter();
      this.gain = ctx.createGain();
      this.osc.type = 'sawtooth';
      this.sub.type = 'triangle';
      this.osc.frequency.value = 64;
      this.sub.frequency.value = 32;
      this.filter.type = 'lowpass';
      this.filter.frequency.value = 320;
      this.filter.Q.value = 0.7;
      this.gain.gain.value = 0.0001;
      this.osc.connect(this.filter);
      this.sub.connect(this.filter);
      this.filter.connect(this.gain);
      this.gain.connect(ctx.destination);
      this.osc.start();
      this.sub.start();
      // if muted, fade gain to zero
      if (audio.isMuted) this.gain.gain.value = 0.0001;
    } catch {
      this.dispose();
    }
  }

  update(speedRatio: number, throttle: number, dt: number): void {
    if (this.disposed) return;
    // Audio may only unlock after the match was constructed (first gesture).
    if (!this.osc) this.start();
    if (!this.osc || !this.gain || !this.filter || !this.osc.context) return;
    const ctx = this.osc.context;
    const targetFreq = 58 + speedRatio * 78 + Math.max(0, throttle) * 14;
    const targetGain = audio.isMuted ? 0.0001 : 0.018 + speedRatio * 0.02 + Math.max(0, throttle) * 0.01;
    const k = 1 - Math.exp(-dt * 8);
    this.osc.frequency.value += (targetFreq - this.osc.frequency.value) * k;
    if (this.sub) this.sub.frequency.value = this.osc.frequency.value * 0.5;
    this.filter.frequency.value += (260 + speedRatio * 520 - this.filter.frequency.value) * k;
    this.gain.gain.value += (targetGain - this.gain.gain.value) * k;
    void ctx;
  }

  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    try {
      this.osc?.stop();
      this.sub?.stop();
    } catch {
      // Already stopped.
    }
    this.osc?.disconnect();
    this.sub?.disconnect();
    this.filter?.disconnect();
    this.gain?.disconnect();
    this.osc = null;
    this.sub = null;
    this.filter = null;
    this.gain = null;
  }
}
