// One input contract shared by the keyboard, touch controls, AI and (later)
// network riders. Gameplay code only ever reads throttle/steer/brake and
// consumes edge-triggered actions.
export type RiderAction = 'kickLeft' | 'kickRight' | 'throwMomo' | 'horn';

export interface RiderInput {
  readonly throttle: number;
  readonly steer: number;
  readonly brake: boolean;
  consume(action: RiderAction): boolean;
  endStep(): void;
}

export const KEY_ACTION_CODES: Record<RiderAction, string> = {
  kickLeft: 'KeyQ',
  kickRight: 'KeyE',
  throwMomo: 'KeyF',
  horn: 'KeyH',
};

export const KEYBOARD_ACTION_KEYS = Object.values(KEY_ACTION_CODES);

// Edge-triggered action queue, reused by menu/keyboard, touch and AI adapters.
export class ActionQueue {
  private readonly pressed = new Set<RiderAction>();

  press(action: RiderAction): void {
    this.pressed.add(action);
  }

  consume(action: RiderAction): boolean {
    if (!this.pressed.has(action)) return false;
    this.pressed.delete(action);
    return true;
  }

  clear(): void {
    this.pressed.clear();
  }

  get size(): number {
    return this.pressed.size;
  }
}

// Simple state holder used by the AI and by tests.
export class ScriptedRiderInput implements RiderInput {
  throttle = 0;
  steer = 0;
  brake = false;
  readonly actions = new ActionQueue();

  consume(action: RiderAction): boolean {
    return this.actions.consume(action);
  }

  endStep(): void {
    // Actions are queued by the AI for the next simulation step, then cleared
    // after the rider has had a chance to consume them.
    this.actions.clear();
  }
}

// Touch surface the combined player input reads (implemented by TouchControls).
export interface TouchInputLike {
  readonly throttle: number;
  readonly steer: number;
  readonly brake: boolean;
  consume(action: RiderAction): boolean;
  endStep(): void;
}

// Player input merges keyboard and touch so a hybrid device can use either at
// any moment without changing the Rider code.
export class PlayerRiderInput implements RiderInput {
  constructor(
    private readonly keyboard: {
      readonly throttle: number;
      readonly steer: number;
      readonly brake: boolean;
      consumePressed(code: string): boolean;
      endStep(): void;
    },
    private readonly touch: TouchInputLike | null = null,
  ) {}

  get throttle(): number {
    return Math.max(-1, Math.min(1, this.keyboard.throttle + (this.touch?.throttle ?? 0)));
  }

  get steer(): number {
    return Math.max(-1, Math.min(1, this.keyboard.steer + (this.touch?.steer ?? 0)));
  }

  get brake(): boolean {
    return this.keyboard.brake || (this.touch?.brake ?? false);
  }

  consume(action: RiderAction): boolean {
    const fromKeyboard = this.keyboard.consumePressed(KEY_ACTION_CODES[action]);
    const fromTouch = this.touch?.consume(action) ?? false;
    return fromKeyboard || fromTouch;
  }

  endStep(): void {
    this.keyboard.endStep();
    this.touch?.endStep();
  }
}
