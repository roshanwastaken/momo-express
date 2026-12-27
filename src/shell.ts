import { getMeme, loadMemes, type MemeKey } from './memes';
import {
  getSettings,
  resetSettings,
  subscribeSettings,
  updateSettings,
  type QualityPreset,
} from './settings';
import type { MatchHudState } from './modes/vsAi/mode';

export interface ShellHandlers {
  onPlayVsAi: () => void;
  onSkipTaunt: () => void;
  onPause: () => void;
  onResume: () => void;
  onRestart: () => void;
  onQuit: () => void;
}

export type ResultOutcome = 'win' | 'lose' | 'draw';

export interface ResultView {
  outcome: ResultOutcome;
  kicker: string;
  title: string;
  subtitle?: string;
  meme?: string;
  stats?: Array<{ label: string; value: string }>;
}

const DEFAULT_LOADING_TEXT = 'Steaming the momos…';

function focusableIn(root: HTMLElement): HTMLElement[] {
  const nodes = root.querySelectorAll<HTMLElement>(
    'button:not([disabled]), [href], input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])',
  );
  return Array.from(nodes).filter((node) => {
    if (node.hidden) return false;
    const style = window.getComputedStyle(node);
    if (style.visibility === 'hidden' || style.display === 'none') return false;
    return node.getClientRects().length > 0;
  });
}

export class Shell {
  private readonly menu = this.byId<HTMLElement>('menu');
  private readonly loading = this.byId<HTMLElement>('loading');
  private readonly loadingText = this.byId<HTMLElement>('loading-text');
  private readonly loadingMeme = this.byId<HTMLElement>('loading-meme');
  private readonly menuMeme = this.byId<HTMLElement>('menu-meme');
  private readonly menuStatus = this.byId<HTMLElement>('menu-status');
  private readonly playBtn = this.byId<HTMLButtonElement>('mode-vsai');
  private readonly storyBtn = this.byId<HTMLButtonElement>('mode-story');
  private readonly pauseMenu = this.byId<HTMLElement>('pause-menu');
  private readonly resultOverlay = this.byId<HTMLElement>('result');
  private readonly resultSheet = this.byId<HTMLElement>('result-sheet');
  private readonly resultKicker = this.byId<HTMLElement>('result-kicker');
  private readonly resultTitle = this.byId<HTMLElement>('result-title');
  private readonly resultSubtitle = this.byId<HTMLElement>('result-subtitle');
  private readonly resultMeme = this.byId<HTMLElement>('result-meme');
  private readonly resultStats = this.byId<HTMLElement>('result-stats');
  private readonly settingsModal = this.byId<HTMLElement>('settings-modal');
  private readonly controlsModal = this.byId<HTMLElement>('controls-modal');
  private readonly soundBtn = this.byId<HTMLButtonElement>('setting-sound');
  private readonly soundState = this.byId<HTMLElement>('sound-state');
  private readonly qualityButtons = Array.from(
    document.querySelectorAll<HTMLButtonElement>('#quality-options [data-quality]'),
  );
  private readonly difficultyButtons = Array.from(
    document.querySelectorAll<HTMLButtonElement>('#difficulty-options [data-difficulty]'),
  );
  private readonly taunt = this.byId<HTMLElement>('taunt');
  private readonly tauntText = this.byId<HTMLElement>('taunt-text');
  private readonly toast = this.byId<HTMLElement>('toast');
  private readonly steamers = this.byId<HTMLElement>('steamers');
  private readonly scorePlayer = this.byId<HTMLElement>('score-player');
  private readonly scoreRival = this.byId<HTMLElement>('score-rival');
  private readonly matchTime = this.byId<HTMLElement>('match-time');
  private readonly matchClock = this.byId<HTMLElement>('match-clock');
  private readonly matchPrompt = this.byId<HTMLElement>('match-prompt');
  private readonly abilityKick = this.byId<HTMLElement>('ab-kick');
  private readonly abilityThrow = this.byId<HTMLElement>('ab-throw');
  private readonly abilityHorn = this.byId<HTMLElement>('ab-horn');
  private readonly minimap = this.byId<HTMLCanvasElement>('minimap');
  private readonly debugOverlay = this.byId<HTMLElement>('debug-overlay');
  private readonly minimapCtx = this.minimap.getContext('2d');
  private toastTimer = 0;

  private activeDialog: HTMLElement | null = null;
  private modalOpener: HTMLElement | null = null;
  private starting = false;

  constructor(private readonly handlers: ShellHandlers) {
    this.storyBtn.disabled = true;
    this.storyBtn.setAttribute('aria-disabled', 'true');

    // Start hidden; main reveals the shell once the live scene is on screen.
    this.setVisible(this.menu, false);
    this.setVisible(this.pauseMenu, false);
    this.setVisible(this.resultOverlay, false);
    this.setVisible(this.settingsModal, false);
    this.setVisible(this.controlsModal, false);
    this.setVisible(this.taunt, false);

    this.playBtn.addEventListener('click', () => {
      if (this.starting) return;
      this.handlers.onPlayVsAi();
    });
    this.byId<HTMLButtonElement>('open-settings').addEventListener('click', (e) => {
      this.openPanel(this.settingsModal, e.currentTarget as HTMLElement);
    });
    this.byId<HTMLButtonElement>('open-controls').addEventListener('click', (e) => {
      this.openPanel(this.controlsModal, e.currentTarget as HTMLElement);
    });

    this.byId<HTMLButtonElement>('pause-btn').addEventListener('click', () => this.handlers.onPause());
    this.byId<HTMLButtonElement>('pause-resume').addEventListener('click', () => this.handlers.onResume());
    this.byId<HTMLButtonElement>('pause-restart').addEventListener('click', () => this.handlers.onRestart());
    this.byId<HTMLButtonElement>('pause-quit').addEventListener('click', () => this.handlers.onQuit());
    this.byId<HTMLButtonElement>('result-again').addEventListener('click', () => this.handlers.onRestart());
    this.byId<HTMLButtonElement>('result-menu').addEventListener('click', () => this.handlers.onQuit());

    for (const node of document.querySelectorAll<HTMLElement>('[data-close]')) {
      node.addEventListener('click', () => this.closeModal());
    }
    for (const modal of [this.settingsModal, this.controlsModal]) {
      modal.addEventListener('click', (e) => {
        if (e.target === modal) this.closeModal();
      });
    }

    this.soundBtn.addEventListener('click', () => {
      updateSettings({ muted: !getSettings().muted });
    });
    for (const btn of this.qualityButtons) {
      btn.addEventListener('click', () => {
        const quality = btn.dataset.quality as QualityPreset | undefined;
        if (quality) updateSettings({ quality });
      });
    }
    for (const btn of this.difficultyButtons) {
      btn.addEventListener('click', () => {
        const difficulty = btn.dataset.difficulty as 'easy' | 'normal' | 'hard' | undefined;
        if (difficulty) updateSettings({ difficulty });
      });
    }
    const skipTaunt = (e: Event) => {
      e.preventDefault();
      if (!this.taunt.classList.contains('is-hidden')) this.handlers.onSkipTaunt();
    };
    this.taunt.addEventListener('pointerdown', skipTaunt);
    this.taunt.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') skipTaunt(e);
    });
    this.byId<HTMLButtonElement>('settings-reset').addEventListener('click', () => {
      resetSettings();
    });

    subscribeSettings(() => this.syncSettings());
    this.syncSettings();

    document.addEventListener('keydown', (e) => this.trapFocus(e));

    void loadMemes().then(() => {
      this.applyMeme(this.menuMeme, 'menu');
      this.applyMeme(this.loadingMeme, 'loading');
    });
  }

  private byId<T extends HTMLElement>(id: string): T {
    const node = document.getElementById(id);
    if (!node) throw new Error(`Missing shell element #${id}`);
    return node as T;
  }

  private setVisible(node: HTMLElement, visible: boolean): void {
    node.classList.toggle('is-hidden', !visible);
    node.setAttribute('aria-hidden', visible ? 'false' : 'true');
    node.inert = !visible;
  }

  private applyMeme(target: HTMLElement, key: MemeKey): void {
    target.textContent = getMeme(key);
  }

  refreshMenuMeme(): void {
    this.applyMeme(this.menuMeme, 'menu');
  }

  setMenuStatus(message: string): void {
    this.menuStatus.textContent = message;
    this.menuStatus.hidden = message.length === 0;
  }

  revealMenu(): void {
    this.setVisible(this.menu, true);
    this.setVisible(this.loading, false);
    this.setVisible(this.taunt, false);
    document.body.classList.remove('playing', 'paused', 'result-open', 'mode-vsai');
    this.setStarting(false);
    this.refreshMenuMeme();
  }

  setMode(mode: 'street' | 'vsAi'): void {
    document.body.classList.toggle('mode-vsai', mode === 'vsAi');
  }

  showTaunt(text: string): void {
    this.tauntText.textContent = text;
    this.setVisible(this.taunt, true);
  }

  hideTaunt(): void {
    this.setVisible(this.taunt, false);
  }

  showToast(text: string): void {
    if (!text) return;
    this.toast.textContent = text;
    this.toast.classList.add('is-visible');
    window.clearTimeout(this.toastTimer);
    this.toastTimer = window.setTimeout(() => {
      this.toast.classList.remove('is-visible');
    }, 2100);
  }

  hideToast(): void {
    window.clearTimeout(this.toastTimer);
    this.toast.classList.remove('is-visible');
  }

  setDebugOverlay(visible: boolean, text = ''): void {
    this.debugOverlay.hidden = !visible;
    if (visible) this.debugOverlay.textContent = text;
  }

  updateDebugOverlay(text: string): void {
    if (!this.debugOverlay.hidden) this.debugOverlay.textContent = text;
  }

  // Live match HUD: scoreboard, delivery prompt, ability cooldowns and minimap.
  updateMatchHud(state: MatchHudState): void {
    const mins = Math.floor(state.timeLeft / 60);
    const secs = state.timeLeft % 60;
    this.matchTime.textContent = `${mins}:${String(secs).padStart(2, '0')}`;
    this.matchClock.classList.toggle('is-low', state.timeLeft <= 10);
    this.scorePlayer.textContent = String(state.playerScore);
    this.scoreRival.textContent = String(state.rivalScore);
    this.steamers.innerHTML = `<span>${state.playerSteamers}</span> / ${state.maxSteamers} <small>steamers</small>`;
    this.matchPrompt.textContent = state.prompt;
    this.setAbility(this.abilityKick, state.cooldownKick);
    this.setAbility(this.abilityThrow, state.cooldownThrow);
    this.setAbility(this.abilityHorn, state.cooldownHorn);
    this.drawMinimap(state);
  }

  private setAbility(el: HTMLElement, cooldownFraction: number): void {
    const cd = Math.max(0, Math.min(1, cooldownFraction));
    el.style.setProperty('--cd', cd.toFixed(3));
    el.classList.toggle('is-cooling', cd > 0.02);
  }

  private drawMinimap(state: MatchHudState): void {
    const ctx = this.minimapCtx;
    if (!ctx) return;
    const W = this.minimap.width;
    const H = this.minimap.height;
    const half = 26;
    const pad = 6;
    const scale = (W - pad * 2) / (half * 2);
    const px = (x: number) => W / 2 + x * scale;
    const py = (z: number) => H / 2 - z * scale;
    ctx.clearRect(0, 0, W, H);
    ctx.fillStyle = '#fff4dc';
    ctx.fillRect(0, 0, W, H);

    // Outer ring road band.
    ctx.strokeStyle = 'rgba(27, 18, 48, 0.16)';
    ctx.lineWidth = 8 * scale;
    ctx.strokeRect(px(-21.5), py(21.5), 43 * scale, 43 * scale);

    // Mid-block buildings.
    ctx.fillStyle = 'rgba(27, 18, 48, 0.3)';
    const blocks: Array<[number, number, number, number]> = [
      [-6.8, 9.5, 6.8, 17.5],
      [-6.8, -17.5, 6.8, -9.5],
      [9.5, 6.8, 17.5, -6.8],
      [-17.5, 6.8, -9.5, -6.8],
    ];
    for (const [x0, z0, x1, z1] of blocks) {
      ctx.fillRect(px(x0), py(z1), (x1 - x0) * scale, (z1 - z0) * scale);
    }
    // Shortcut alleys stay open: punch cream back through north/east blocks.
    ctx.fillStyle = '#fff4dc';
    ctx.fillRect(px(-1.5), py(17.5), 3 * scale, 8 * scale);
    ctx.fillRect(px(9.5), py(1.5), 8 * scale, 3 * scale);

    // Shop apron and Momo Mahal kiosk.
    ctx.strokeStyle = '#ffb000';
    ctx.lineWidth = Math.max(2, 0.9 * scale);
    ctx.beginPath();
    ctx.arc(px(0), py(0), 2.4 * scale, 0, Math.PI * 2);
    ctx.stroke();
    ctx.fillStyle = '#e8432e';
    ctx.strokeStyle = '#1b1230';
    ctx.lineWidth = 2;
    const k = 1.7 * scale;
    ctx.fillRect(px(-1.7), py(1.7), k * 2, k * 2);
    ctx.strokeRect(px(-1.7), py(1.7), k * 2, k * 2);

    // Shared delivery marker with a pulsing ring.
    const pulse = 1 + Math.sin(state.elapsed * 5) * 0.14;
    ctx.strokeStyle = '#0fa3a3';
    ctx.lineWidth = Math.max(2, 0.8 * scale);
    ctx.beginPath();
    ctx.arc(px(state.deliveryX), py(state.deliveryZ), 2.8 * scale * pulse, 0, Math.PI * 2);
    ctx.stroke();
    ctx.fillStyle = '#1b1230';
    ctx.beginPath();
    ctx.arc(px(state.deliveryX), py(state.deliveryZ), 1.05 * scale, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#ffb000';
    ctx.beginPath();
    ctx.arc(px(state.deliveryX), py(state.deliveryZ), 0.55 * scale, 0, Math.PI * 2);
    ctx.fill();

    // Riders as little scooters/arrows.
    this.drawRiderArrow(ctx, px(state.rivalX), py(state.rivalZ), state.rivalYaw, '#0fa3a3', 0.95);
    this.drawRiderArrow(ctx, px(state.playerX), py(state.playerZ), state.playerYaw, '#e8432e', 1.15);
  }

  private drawRiderArrow(
    ctx: CanvasRenderingContext2D,
    x: number,
    y: number,
    yaw: number,
    color: string,
    size: number,
  ): void {
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(yaw);
    ctx.scale(size, size);
    ctx.beginPath();
    ctx.moveTo(0, -9);
    ctx.lineTo(6.5, 7);
    ctx.lineTo(0, 3.6);
    ctx.lineTo(-6.5, 7);
    ctx.closePath();
    ctx.fillStyle = color;
    ctx.fill();
    ctx.strokeStyle = '#1b1230';
    ctx.lineWidth = 2;
    ctx.stroke();
    ctx.restore();
  }

  bootError(message: string): void {
    this.setVisible(this.loading, false);
    this.setVisible(this.menu, true);
    this.setVisible(this.pauseMenu, false);
    this.setMenuStatus(`3D scene could not start: ${message}`);
    this.playBtn.disabled = true;
    this.playBtn.setAttribute('aria-disabled', 'true');
  }

  setStarting(active: boolean): void {
    this.starting = active;
    if (this.playBtn.getAttribute('aria-disabled') === 'true') return;
    this.playBtn.disabled = active;
    this.playBtn.setAttribute('aria-busy', active ? 'true' : 'false');
  }

  showLoading(text = DEFAULT_LOADING_TEXT): void {
    this.loadingText.textContent = text;
    this.applyMeme(this.loadingMeme, 'loading');
    this.setVisible(this.loading, true);
  }

  hideLoading(): void {
    this.setVisible(this.loading, false);
  }

  enterGame(mode: 'street' | 'vsAi' = 'vsAi'): void {
    this.closeModal();
    this.setVisible(this.menu, false);
    this.setVisible(this.loading, false);
    this.setVisible(this.pauseMenu, false);
    this.setVisible(this.resultOverlay, false);
    this.setVisible(this.taunt, false);
    this.setMode(mode);
    document.body.classList.remove('paused', 'result-open');
    document.body.classList.add('playing');
    this.activeDialog = null;
    this.blurActive();
  }

  returnToMenu(): void {
    this.closeModal();
    this.setVisible(this.pauseMenu, false);
    this.setVisible(this.resultOverlay, false);
    this.setVisible(this.loading, false);
    this.setVisible(this.taunt, false);
    this.setVisible(this.menu, true);
    this.hideToast();
    document.body.classList.remove('playing', 'paused', 'result-open', 'mode-vsai');
    this.activeDialog = null;
    this.setStarting(false);
    this.refreshMenuMeme();
    this.blurActive();
  }

  showPause(): void {
    this.hideToast();
    this.setVisible(this.pauseMenu, true);
    document.body.classList.add('paused');
    this.activeDialog = this.pauseMenu;
    this.blurActive();
    this.byId<HTMLButtonElement>('pause-resume').focus({ preventScroll: true });
  }

  hidePause(): void {
    this.setVisible(this.pauseMenu, false);
    document.body.classList.remove('paused');
    if (this.activeDialog === this.pauseMenu) this.activeDialog = null;
    this.blurActive();
  }

  showResult(view: ResultView): void {
    this.hideToast();
    this.setVisible(this.pauseMenu, false);
    this.resultSheet.dataset.outcome = view.outcome;
    this.resultKicker.textContent = view.kicker;
    this.resultTitle.textContent = view.title;
    this.resultSubtitle.textContent = view.subtitle ?? '';
    this.resultSubtitle.hidden = !view.subtitle;
    this.resultMeme.textContent = view.meme ?? getMeme(view.outcome);
    this.resultMeme.hidden = this.resultMeme.textContent.length === 0;
    this.resultStats.replaceChildren();
    const stats = view.stats ?? [];
    for (const stat of stats) {
      const cell = document.createElement('div');
      cell.className = 'stat';
      const label = document.createElement('span');
      label.className = 'stat-label';
      label.textContent = stat.label;
      const value = document.createElement('strong');
      value.className = 'stat-value';
      value.textContent = stat.value;
      cell.append(label, value);
      this.resultStats.append(cell);
    }
    this.resultStats.hidden = stats.length === 0;
    this.setVisible(this.resultOverlay, true);
    document.body.classList.add('result-open');
    this.activeDialog = this.resultOverlay;
    this.blurActive();
    this.byId<HTMLButtonElement>('result-again').focus({ preventScroll: true });
  }

  hideResult(): void {
    this.setVisible(this.resultOverlay, false);
    document.body.classList.remove('result-open');
    if (this.activeDialog === this.resultOverlay) this.activeDialog = null;
    this.blurActive();
  }

  /** Close settings/controls if one is open. Used by the global Escape key. */
  closeModal(): boolean {
    const dialog = this.activeDialog;
    if (!dialog || (dialog !== this.settingsModal && dialog !== this.controlsModal)) return false;
    this.setVisible(dialog, false);
    this.activeDialog = null;
    const opener = this.modalOpener;
    this.modalOpener = null;
    if (opener && opener.isConnected && opener.getClientRects().length > 0 && !opener.hasAttribute('disabled')) {
      opener.focus({ preventScroll: true });
    } else {
      this.blurActive();
    }
    return true;
  }

  private openPanel(modal: HTMLElement, opener: HTMLElement): void {
    this.closeModal();
    this.modalOpener = opener;
    this.activeDialog = modal;
    this.setVisible(modal, true);
    const focusables = focusableIn(modal);
    (focusables[0] ?? modal).focus({ preventScroll: true });
  }

  private syncSettings(): void {
    const s = getSettings();
    const soundOn = !s.muted;
    this.soundBtn.setAttribute('aria-checked', soundOn ? 'true' : 'false');
    this.soundBtn.classList.toggle('is-on', soundOn);
    this.soundState.textContent = soundOn ? 'On' : 'Off';
    for (const btn of this.qualityButtons) {
      const active = btn.dataset.quality === s.quality;
      btn.setAttribute('aria-pressed', active ? 'true' : 'false');
    }
    for (const btn of this.difficultyButtons) {
      const active = btn.dataset.difficulty === s.difficulty;
      btn.setAttribute('aria-pressed', active ? 'true' : 'false');
    }
  }

  private blurActive(): void {
    const active = document.activeElement;
    if (active instanceof HTMLElement && active !== document.body) active.blur();
  }

  private trapFocus(e: KeyboardEvent): void {
    if (e.key !== 'Tab') return;
    const dialog = this.activeDialog;
    if (!dialog || dialog.classList.contains('is-hidden')) return;
    const items = focusableIn(dialog);
    if (items.length === 0) {
      e.preventDefault();
      return;
    }
    const first = items[0];
    const last = items[items.length - 1];
    const active = document.activeElement;
    if (e.shiftKey) {
      if (active === first || !dialog.contains(active)) {
        e.preventDefault();
        last.focus();
      }
    } else if (active === last || !dialog.contains(active)) {
      e.preventDefault();
      first.focus();
    }
  }
}
