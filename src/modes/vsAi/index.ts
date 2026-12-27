import { createVsAiMatch, type VsAiMatch, type VsAiMatchOptions } from './mode';

export const meta = {
  id: 'vs-ai',
  name: 'Ooo Shabji race karega mein',
  subtitle: 'Vs AI · 1v1',
  description: 'Delivery brawl — steal momos, land kicks, own the chowk.',
} as const;

export function createMatch(opts: VsAiMatchOptions): VsAiMatch {
  return createVsAiMatch(opts);
}

export type { VsAiMatch, VsAiMatchOptions, MatchResult, MatchHudState } from './mode';
