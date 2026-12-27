// Tastier steering with Left/Right: A and Left arrow both mean "turn left".
// Q/E kick left/right, F throws a momo, H honks the horn.
const GAME_KEYS = new Set([
  'KeyW', 'KeyA', 'KeyS', 'KeyD',
  'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight',
  'Space', 'KeyR', 'KeyC',
  'KeyQ', 'KeyE', 'KeyF', 'KeyH',
]);

export class Input {
  private down = new Set<string>();
  private pressed = new Set<string>();
  private enabled = false;

  constructor(target: Window = window) {
    target.addEventListener('keydown', (e) => {
      if (!this.enabled) return;
      if (GAME_KEYS.has(e.code)) e.preventDefault();
      if (!this.down.has(e.code)) this.pressed.add(e.code);
      this.down.add(e.code);
    });
    target.addEventListener('keyup', (e) => {
      this.down.delete(e.code);
    });
    target.addEventListener('blur', () => {
      this.down.clear();
    });
  }

  // Gameplay keys are only captured while the ride is active so menu and
  // pause buttons keep their native Space/Enter/arrow behaviour.
  setEnabled(enabled: boolean): void {
    if (this.enabled === enabled) return;
    this.enabled = enabled;
    if (!enabled) this.clear();
  }

  clear(): void {
    this.down.clear();
    this.pressed.clear();
  }

  consumePressed(code: string): boolean {
    if (!this.enabled || !this.pressed.has(code)) return false;
    this.pressed.delete(code);
    return true;
  }

  // Call once per fixed physics step, after all actions were read.
  endStep(): void {
    this.pressed.clear();
  }

  get throttle(): number {
    if (!this.enabled) return 0;
    const up = this.down.has('KeyW') || this.down.has('ArrowUp');
    const down = this.down.has('KeyS') || this.down.has('ArrowDown');
    return (up ? 1 : 0) - (down ? 1 : 0);
  }

  get steer(): number {
    if (!this.enabled) return 0;
    const left = this.down.has('KeyA') || this.down.has('ArrowLeft');
    const right = this.down.has('KeyD') || this.down.has('ArrowRight');
    return (left ? 1 : 0) - (right ? 1 : 0);
  }

  get brake(): boolean {
    return this.enabled && this.down.has('Space');
  }
}
