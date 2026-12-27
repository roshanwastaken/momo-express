// Small persisted UI preferences. Gameplay tuning stays in src/config.ts;
// these are only player-facing options that the shell, audio and quality
// systems read.

export type QualityPreset = 'auto' | 'low' | 'medium' | 'high';
export type AiDifficulty = 'easy' | 'normal' | 'hard';

export interface Settings {
  muted: boolean;
  quality: QualityPreset;
  difficulty: AiDifficulty;
}

export const DEFAULT_SETTINGS: Settings = {
  muted: false,
  quality: 'auto',
  difficulty: 'normal',
};

const STORAGE_KEY = 'momo.settings.v1';
const QUALITY_PRESETS: QualityPreset[] = ['auto', 'low', 'medium', 'high'];
const DIFFICULTIES: AiDifficulty[] = ['easy', 'normal', 'hard'];

type Listener = (settings: Settings) => void;
const listeners = new Set<Listener>();

function isQuality(value: unknown): value is QualityPreset {
  return typeof value === 'string' && (QUALITY_PRESETS as string[]).includes(value);
}

function isDifficulty(value: unknown): value is AiDifficulty {
  return typeof value === 'string' && (DIFFICULTIES as string[]).includes(value);
}

function readStorage(): Settings {
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    if (!raw) return { ...DEFAULT_SETTINGS };
    const parsed = JSON.parse(raw) as Partial<Settings> | null;
    if (!parsed || typeof parsed !== 'object') return { ...DEFAULT_SETTINGS };
    return {
      muted: typeof parsed.muted === 'boolean' ? parsed.muted : DEFAULT_SETTINGS.muted,
      quality: isQuality(parsed.quality) ? parsed.quality : DEFAULT_SETTINGS.quality,
      difficulty: isDifficulty(parsed.difficulty) ? parsed.difficulty : DEFAULT_SETTINGS.difficulty,
    };
  } catch {
    return { ...DEFAULT_SETTINGS };
  }
}

let current: Settings = readStorage();

function applyToDocument(settings: Settings): void {
  if (typeof document === 'undefined' || !document.body) return;
  document.body.dataset.quality = settings.quality;
  document.body.dataset.muted = settings.muted ? 'true' : 'false';
  document.body.dataset.difficulty = settings.difficulty;
  document.body.classList.toggle('is-muted', settings.muted);
}

applyToDocument(current);

export function getSettings(): Settings {
  return { ...current };
}

export function updateSettings(patch: Partial<Settings>): Settings {
  const next: Settings = {
    muted: typeof patch.muted === 'boolean' ? patch.muted : current.muted,
    quality: isQuality(patch.quality) ? patch.quality : current.quality,
    difficulty: isDifficulty(patch.difficulty) ? patch.difficulty : current.difficulty,
  };
  current = next;
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(next));
  } catch {
    // Private mode or blocked storage: keep the in-memory setting.
  }
  applyToDocument(next);
  for (const listener of listeners) listener({ ...next });
  return { ...next };
}

export function resetSettings(): Settings {
  current = { ...DEFAULT_SETTINGS };
  try {
    window.localStorage.removeItem(STORAGE_KEY);
  } catch {
    // Ignore unavailable storage.
  }
  applyToDocument(current);
  for (const listener of listeners) listener({ ...current });
  return { ...current };
}

export function subscribeSettings(listener: Listener): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}
