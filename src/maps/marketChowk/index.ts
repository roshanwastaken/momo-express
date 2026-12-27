import type { MapModule } from '../../stage';
import { MarketChowkStage } from './stage';
import { PLAY_HALF } from './data';

export const meta: MapModule['meta'] = {
  id: 'market-chowk',
  name: 'Market Chowk',
  subtitle: 'Momo Mahal · Sadak Bazaar',
  description: 'A compact looping market square wrapped around the Momo Mahal kiosk.',
};

export function createStage(physics: Parameters<MapModule['createStage']>[0], profile: Parameters<MapModule['createStage']>[1]) {
  return new MarketChowkStage(physics, profile);
}

export const playHalf = PLAY_HALF;
