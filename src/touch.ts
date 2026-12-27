import { ActionQueue, type RiderAction, type TouchInputLike } from './riderInput';

const ACTIONS: RiderAction[] = ['kickLeft', 'kickRight', 'throwMomo', 'horn'];

function isTouchCapable(): boolean {
  if (typeof window === 'undefined') return false;
  const coarse = window.matchMedia('(pointer: coarse)').matches;
  const maxTouch = navigator.maxTouchPoints ?? 0;
  return coarse || (maxTouch > 0 && window.innerWidth < 1200);
}

// Multi-touch driving overlay: left joystick (throttle + steer), right-hand
// brake/kick/throw/horn buttons. Every touch is tracked by pointerId so
// steering and actions work at the same time.
export class TouchControls implements TouchInputLike {
  private readonly root = document.getElementById('touch-controls');
  private readonly pad = document.getElementById('touch-pad');
  private readonly knob = document.getElementById('touch-knob');
  private readonly buttons: HTMLButtonElement[] = [];
  private readonly actions = new ActionQueue();

  private steerValue = 0;
  private throttleValue = 0;
  private brakeValue = false;
  private padPointer: number | null = null;
  private enabled = false;
  private readonly padCenter = { x: 0, y: 0, radius: 52 };
  private readonly buttonPointers = new Map<number, HTMLButtonElement>();

  constructor() {
    if (this.root) document.body.classList.toggle('touch-capable', isTouchCapable());

    if (this.pad) {
      this.pad.addEventListener('pointerdown', (e) => this.onPadDown(e));
      this.pad.addEventListener('pointermove', (e) => this.onPadMove(e));
      this.pad.addEventListener('pointerup', (e) => this.onPadUp(e));
      this.pad.addEventListener('pointercancel', (e) => this.onPadUp(e));
      this.pad.addEventListener('lostpointercapture', (e) => this.onPadUp(e));
    }

    for (const action of [...ACTIONS, 'brake'] as const) {
      const el = this.root?.querySelector<HTMLButtonElement>(`[data-touch="${action}"]`);
      if (!el) continue;
      el.tabIndex = -1;
      this.buttons.push(el);
      el.addEventListener('pointerdown', (e) => this.onButtonDown(e, el, action));
      const release = (e: PointerEvent) => this.onButtonUp(e, el, action);
      el.addEventListener('pointerup', release);
      el.addEventListener('pointercancel', release);
      el.addEventListener('lostpointercapture', release);
      el.addEventListener('contextmenu', (e) => e.preventDefault());
    }
  }

  get throttle(): number {
    return this.enabled ? this.throttleValue : 0;
  }

  get steer(): number {
    return this.enabled ? this.steerValue : 0;
  }

  get brake(): boolean {
    return this.enabled && this.brakeValue;
  }

  setEnabled(enabled: boolean): void {
    this.enabled = enabled;
    if (!enabled) this.reset();
    if (!this.root) return;
    if (isTouchCapable()) document.body.classList.add('touch-capable');
    this.root.setAttribute('aria-hidden', enabled ? 'false' : 'true');
  }

  consume(action: RiderAction): boolean {
    if (!this.enabled) return false;
    return this.actions.consume(action);
  }

  endStep(): void {
    this.actions.clear();
  }

  clear(): void {
    this.reset();
  }

  private reset(): void {
    this.steerValue = 0;
    this.throttleValue = 0;
    this.brakeValue = false;
    this.padPointer = null;
    this.actions.clear();
    this.buttonPointers.clear();
    if (this.knob) this.knob.style.transform = 'translate3d(0px, 0px, 0)';
    for (const btn of this.buttons) btn.classList.remove('is-down');
  }

  private measurePad(): void {
    if (!this.pad) return;
    const rect = this.pad.getBoundingClientRect();
    this.padCenter.x = rect.left + rect.width / 2;
    this.padCenter.y = rect.top + rect.height / 2;
    this.padCenter.radius = Math.max(34, rect.width * 0.34);
  }

  private onPadDown(e: PointerEvent): void {
    if (!this.enabled || this.padPointer !== null) return;
    e.preventDefault();
    this.padPointer = e.pointerId;
    this.measurePad();
    this.pad?.setPointerCapture?.(e.pointerId);
    this.pad?.classList.add('is-active');
    this.updatePad(e.clientX, e.clientY);
  }

  private onPadMove(e: PointerEvent): void {
    if (e.pointerId !== this.padPointer) return;
    e.preventDefault();
    this.updatePad(e.clientX, e.clientY);
  }

  private onPadUp(e: PointerEvent): void {
    if (e.pointerId !== this.padPointer) return;
    this.padPointer = null;
    this.steerValue = 0;
    this.throttleValue = 0;
    this.pad?.classList.remove('is-active');
    if (this.knob) this.knob.style.transform = 'translate3d(0px, 0px, 0)';
  }

  private updatePad(clientX: number, clientY: number): void {
    const dx = clientX - this.padCenter.x;
    const dy = clientY - this.padCenter.y;
    const r = this.padCenter.radius;
    const len = Math.hypot(dx, dy);
    const clamped = Math.min(len, r);
    const nx = len > 0.001 ? (dx / len) * (clamped / r) : 0;
    const ny = len > 0.001 ? (dy / len) * (clamped / r) : 0;
    const dead = 0.14;
    const curve = (v: number) => {
      const a = Math.abs(v);
      if (a < dead) return 0;
      const scaled = (a - dead) / (1 - dead);
      return Math.sign(v) * scaled;
    };
    // Existing steering convention: positive steer turns left.
    this.steerValue = -curve(nx);
    this.throttleValue = -curve(ny);
    if (this.knob) {
      this.knob.style.transform = `translate3d(${(nx * r).toFixed(1)}px, ${(ny * r).toFixed(1)}px, 0)`;
    }
  }

  private onButtonDown(e: PointerEvent, el: HTMLButtonElement, action: RiderAction | 'brake'): void {
    if (!this.enabled) return;
    e.preventDefault();
    el.setPointerCapture?.(e.pointerId);
    this.buttonPointers.set(e.pointerId, el);
    el.classList.add('is-down');
    if (action === 'brake') this.brakeValue = true;
    else this.actions.press(action);
  }

  private onButtonUp(e: PointerEvent, el: HTMLButtonElement, action: RiderAction | 'brake'): void {
    if (!this.buttonPointers.has(e.pointerId)) return;
    this.buttonPointers.delete(e.pointerId);
    el.classList.remove('is-down');
    if (action === 'brake') {
      // Only release the brake once no pointer is holding it.
      this.brakeValue = false;
    }
  }
}
