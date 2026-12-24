// Tastier steering with Left/Right: A and Left arrow both mean "turn left".
const GAME_KEYS = new Set([
  'KeyW', 'KeyA', 'KeyS', 'KeyD',
  'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight',
  'Space', 'KeyR', 'KeyC',
]);

export class Input {
  private down = new Set<string>();
  private pressed = new Set<string>();

  constructor(target: Window = window) {
    target.addEventListener('keydown', (e) => {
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

  consumePressed(code: string): boolean {
    if (!this.pressed.has(code)) return false;
    this.pressed.delete(code);
    return true;
  }

  // Call once per fixed physics step, after all actions were read.
  endStep(): void {
    this.pressed.clear();
  }

  get throttle(): number {
    const up = this.down.has('KeyW') || this.down.has('ArrowUp');
    const down = this.down.has('KeyS') || this.down.has('ArrowDown');
    return (up ? 1 : 0) - (down ? 1 : 0);
  }

  get steer(): number {
    const left = this.down.has('KeyA') || this.down.has('ArrowLeft');
    const right = this.down.has('KeyD') || this.down.has('ArrowRight');
    return (left ? 1 : 0) - (right ? 1 : 0);
  }

  get brake(): boolean {
    return this.down.has('Space');
  }
}
