import type * as THREE from 'three';
import type { RAPIER } from './physics';

export interface GroundHit {
  y: number;
  normal: THREE.Vector3;
}

export interface SpawnPoint {
  x: number;
  y?: number;
  z: number;
  yaw: number;
}

// A union of rectangles describing where a rider may drive.
export interface BoundsRect {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
}

// Minimal stage contract the scooter needs: a scene to live in and a downward
// ground probe. The street GameWorld and generated map stages both satisfy it.
export interface ScooterStage {
  scene: THREE.Scene;
  castGround(ray: RAPIER.Ray, maxToi: number): GroundHit | null;
}

// Stage contract for the follow camera: ground, camera ball sweep and building
// fade targets.
export interface CameraStage extends ScooterStage {
  castCamera(from: THREE.Vector3, to: THREE.Vector3, radius: number): { distance: number; hit: boolean };
  updateFades(from: THREE.Vector3, cameraPos: THREE.Vector3, dt: number): void;
}

// ---------- Map modules (data-defined, dynamically imported) ----------

export interface MapWaypointData {
  id: string;
  x: number;
  z: number;
  edges: string[];
  tag: string;
}

export interface MapDeliveryData {
  id: string;
  x: number;
  z: number;
  label: string;
  labelNp?: string;
  waypoint: string;
}

export interface MapFightSpotData {
  id: string;
  x: number;
  z: number;
  radius: number;
  label: string;
}

export interface MapShopData {
  x: number;
  z: number;
  innerRadius: number;
  outerRadius: number;
}

export interface MapStageStats {
  chunksVisible: number;
  chunksTotal: number;
  lodProxies: number;
  buildings: number;
}

export interface MapStage extends CameraStage {
  readonly waypoints: Map<string, MapWaypointData>;
  readonly deliveryPoints: MapDeliveryData[];
  readonly fightSpots: MapFightSpotData[];
  readonly spawns: { player: SpawnPoint; rival: SpawnPoint };
  readonly shop: MapShopData;
  readonly bounds: BoundsRect[];
  readonly stats: MapStageStats;
  applyQuality(profile: import('./quality').QualityProfile): void;
  update(focus: THREE.Vector3, dt: number, time: number): void;
  dispose(): void;
}

export interface MapMeta {
  id: string;
  name: string;
  subtitle: string;
  description: string;
}

export interface MapModule {
  meta: MapMeta;
  createStage(physics: RAPIER.World, profile: import('./quality').QualityProfile): MapStage;
}
