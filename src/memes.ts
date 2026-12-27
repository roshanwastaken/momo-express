// Editable meme lines live in public/memes.json so writers can change copy
// without touching game code. Every line is optional; missing keys return ''.
// Lines may contain {placeholders} filled by passing values to getMeme().
export type MemeKey =
  | 'menu'
  | 'loading'
  | 'taunt'
  | 'crash'
  | 'fall'
  | 'kick'
  | 'horn'
  | 'momoThrow'
  | 'hit'
  | 'deliver'
  | 'restock'
  | 'win'
  | 'lose'
  | 'draw';

export type MemeBook = Partial<Record<MemeKey, string[]>>;

export const TAUNT_FALLBACK = 'Race karega? Pehle apna momo sambhal nepali';

let loaded: MemeBook = {};

function normalize(raw: unknown): MemeBook {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return {};
  const book: MemeBook = {};
  for (const [key, value] of Object.entries(raw as Record<string, unknown>)) {
    if (!Array.isArray(value)) continue;
    const lines = value.filter((line): line is string => typeof line === 'string' && line.trim().length > 0);
    if (lines.length > 0) book[key as MemeKey] = lines;
  }
  return book;
}

let loadPromise: Promise<MemeBook> | null = null;

export async function loadMemes(url = `${import.meta.env.BASE_URL}memes.json`): Promise<MemeBook> {
  if (loadPromise) return loadPromise;
  loadPromise = (async () => {
    try {
      const response = await fetch(url, { cache: 'no-store' });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      loaded = normalize(await response.json());
    } catch (err) {
      console.warn('[memes] Could not load memes.json; meme lines are disabled.', err);
      loaded = {};
    }
    return loaded;
  })();
  return loadPromise;
}

export function getMemes(): MemeBook {
  return loaded;
}

export function formatMeme(template: string, vars?: Record<string, string | number>): string {
  if (!vars) return template;
  return template.replace(/\{(\w+)\}/g, (match, key: string) =>
    key in vars ? String(vars[key]) : match,
  );
}

export function getMeme(key: MemeKey, vars?: Record<string, string | number>): string {
  const lines = loaded[key];
  if (!lines || lines.length === 0) return '';
  return formatMeme(lines[Math.floor(Math.random() * lines.length)], vars);
}

// Deterministic single-line lookup for UI captions such as the Vs AI taunt.
export function getMemeFirst(key: MemeKey, fallback = '', vars?: Record<string, string | number>): string {
  const line = loaded[key]?.[0];
  return formatMeme(line && line.trim().length > 0 ? line : fallback, vars);
}
