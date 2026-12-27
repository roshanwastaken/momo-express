import { CONFIG } from '../../config';
import { ScriptedRiderInput } from '../../riderInput';
import type { MapDeliveryData, MapShopData, MapWaypointData } from '../../stage';
import type { Rider } from './rider';

export type AiDifficulty = keyof typeof CONFIG.vsAi.ai;

export interface AiContext {
  self: Rider;
  opponent: Rider;
  waypoints: Map<string, MapWaypointData>;
  shop: MapShopData;
  delivery: MapDeliveryData;
  deliveryRadius: number;
  dt: number;
}

type AiState = 'restock' | 'deliver' | 'recover';

function wrapAngle(a: number): number {
  return Math.atan2(Math.sin(a), Math.cos(a));
}

// Waypoint-graph driver for the AI rival. It shares the exact same Rider,
// physics and combat code as the player; difficulty only tunes throttle,
// steering gain, restock threshold and how often it attacks.
export class AiDriver extends ScriptedRiderInput {
  readonly difficulty: AiDifficulty;
  private readonly difficultyConfig: (typeof CONFIG.vsAi.ai)[AiDifficulty];
  private readonly cfg = CONFIG.vsAi;

  private state: AiState = 'deliver';
  private path: string[] = [];
  private pathIndex = 0;
  private goalKey = '';
  private replanTimer = 0;

  private goalX = 0;
  private goalZ = 0;
  private hasGoal = false;
  private restockAngle = 0;

  private stuckTimer = 0;
  private recoverTimer = 0;
  private recoverSteer = 1;
  private recoverCount = 0;
  private cleanTimer = 0;

  private kickTimer = 0;
  private throwTimer = 0;
  private hornTimer = 2;

  constructor(difficulty: AiDifficulty) {
    super();
    this.difficulty = difficulty;
    this.difficultyConfig = this.cfg.ai[difficulty];
    this.reset();
  }

  reset(): void {
    this.throttle = 0;
    this.steer = 0;
    this.brake = false;
    this.actions.clear();
    this.state = 'deliver';
    this.path = [];
    this.pathIndex = 0;
    this.goalKey = '';
    this.replanTimer = 0;
    this.hasGoal = false;
    this.stuckTimer = 0;
    this.recoverTimer = 0;
    this.recoverCount = 0;
    this.cleanTimer = 0;
    this.kickTimer = 1.5;
    this.throwTimer = 2.5;
    this.hornTimer = 4;
  }

  get currentState(): AiState {
    return this.state;
  }

  think(ctx: AiContext): void {
    const { dt, self, opponent } = ctx;
    const D = this.difficultyConfig;
    const cfg = this.cfg;

    this.kickTimer = Math.max(0, this.kickTimer - dt);
    this.throwTimer = Math.max(0, this.throwTimer - dt);
    this.hornTimer = Math.max(0, this.hornTimer - dt);

    // --- State transitions ---
    const distToDelivery = Math.hypot(self.position.x - ctx.delivery.x, self.position.z - ctx.delivery.z);
    const atDelivery = distToDelivery <= ctx.deliveryRadius;
    const empty = self.steamers === 0;
    const lowCargo = self.steamers <= D.restockAt;
    const needsRestock = empty || (lowCargo && !atDelivery);

    if (this.state === 'recover') {
      this.recoverTimer -= dt;
      if (this.recoverTimer <= 0) {
        const stillStuck = Math.abs(self.speed) < 0.7;
        if (stillStuck || this.recoverCount >= 3) {
          this.teleportToWaypoint(ctx);
          return;
        }
        this.state = needsRestock ? 'restock' : 'deliver';
        this.stuckTimer = 0;
        this.cleanTimer = 0;
        this.path = [];
        this.replanTimer = 0;
        this.goalKey = '';
      }
    } else if (needsRestock) {
      if (this.state !== 'restock') {
        this.state = 'restock';
        this.replanTimer = 0;
        this.goalKey = '';
        // Latch the apron point on the bearing we arrive from; re-aiming every
        // frame would orbit the kiosk instead of pulling in to restock.
        const dx0 = self.position.x - ctx.shop.x;
        const dz0 = self.position.z - ctx.shop.z;
        this.restockAngle = Math.atan2(dz0, dx0);
      }
    } else if (this.state !== 'deliver') {
      this.state = 'deliver';
      this.replanTimer = 0;
    }

    if (this.state === 'recover') {
      this.throttle = -1;
      this.brake = false;
      // Reverse while swinging the bars to break free of a wall or corner.
      this.steer = this.recoverSteer;
      return;
    }

    // --- Pick destination ---
    const shopDx = self.position.x - ctx.shop.x;
    const shopDz = self.position.z - ctx.shop.z;
    const distToShop = Math.hypot(shopDx, shopDz);
    if (this.state === 'restock') {
      // If a hit sent us far around the kiosk, re-aim the apron point from the
      // new bearing; small corrections keep the latched point.
      if (distToShop > 8) {
        const bearing = Math.atan2(shopDz, shopDx);
        if (Math.abs(wrapAngle(bearing - this.restockAngle)) > 0.6) {
          this.restockAngle = bearing;
          this.goalKey = '';
        }
      }
      const r = (ctx.shop.innerRadius + ctx.shop.outerRadius) / 2;
      const px = ctx.shop.x + Math.cos(this.restockAngle) * r;
      const pz = ctx.shop.z + Math.sin(this.restockAngle) * r;
      this.setGoal(self, px, pz, 'shop', ctx, D.lookAhead);
    } else {
      this.setGoal(self, ctx.delivery.x, ctx.delivery.z, `delivery:${ctx.delivery.id}`, ctx, D.lookAhead);
    }

    // --- Follow route / steer to goal ---
    const target = this.nextWaypointTarget(ctx);
    const dx = target.x - self.position.x;
    const dz = target.z - self.position.z;
    const dist = Math.hypot(dx, dz);

    let desiredSteer = 0;
    let headingError = 0;
    if (dist > 0.25) {
      const desiredYaw = Math.atan2(dx, dz);
      headingError = wrapAngle(desiredYaw - self.yaw);
      desiredSteer = Math.max(-1, Math.min(1, headingError * D.steerGain));
    }

    // Corner-aware speed plan. Steering below steerFullSpeed keeps the same
    // ~3.3 m turn radius, so hard heading errors and bends are taken slowly:
    // lateral acceleration stays small (tower stays upright) and even a
    // three-point-width lane never pushes the scooter into a wall.
    const absError = Math.abs(headingError);
    const cruise = CONFIG.scooter.maxSpeed * self.scooter.maxSpeedScale * 0.72;
    let targetSpeed = Math.max(2.4, cruise * (1 - 0.86 * Math.min(1, absError / 1.5)));
    const upcoming = this.upcomingTurn(ctx);
    if (upcoming.turn > 0.45) {
      const reach = 2.8 + Math.abs(self.speed) * 1.0;
      if (upcoming.dist < reach) {
        const sharp = Math.min(1, (upcoming.turn - 0.45) / 1.25);
        const cornerSpeed = 4.0 - sharp * 1.25;
        targetSpeed = Math.min(targetSpeed, cornerSpeed);
      }
    }

    // Fight-steer: when the opponent is close and we're not parked, close in.
    let throttle = D.throttle;
    let brake = false;
    const oppDx = opponent.position.x - self.position.x;
    const oppDz = opponent.position.z - self.position.z;
    const oppDist = Math.hypot(oppDx, oppDz);
    const inRestockApron =
      distToShop >= ctx.shop.innerRadius - 0.08 && distToShop <= ctx.shop.outerRadius + 0.12;
    const inRestockHold = this.state === 'restock' && this.hasGoal && inRestockApron && dist < 1.0;
    const inDeliveryHold = this.state === 'deliver' && this.hasGoal && dist < 0.55;

    if (inRestockHold || inDeliveryHold) {
      if (self.speed > 1.2) {
        throttle = -0.7;
      } else if (self.speed > 0.35) {
        throttle = 0;
      } else {
        throttle = 0;
        brake = true;
      }
    } else if (dist < 3.4) {
      // Slow approach: ease off early so the tower doesn't tip in a corner.
      const ratio = Math.max(0, Math.min(1, (dist - 0.6) / 2.8));
      targetSpeed = Math.min(targetSpeed, 4.5 * ratio + 1.8);
    }

    if (!(inRestockHold || inDeliveryHold)) {
      const cap = D.throttle;
      const speedErr = targetSpeed - self.speed;
      if (self.speed < -0.35) {
        // Never keep reversing after a recovery finishes.
        throttle = cap;
      } else if (speedErr < -0.55) {
        throttle = -0.9;
      } else if (speedErr > 0.55) {
        throttle = Math.min(cap, 0.45 + speedErr * 0.22);
      } else {
        throttle = Math.min(cap, 0.14);
      }
    }

    // Combat decisions: opportunistic, timer-gated by difficulty.
    if (oppDist > 0.01 && !inRestockHold && !inDeliveryHold) {
      const fx = self.forwardX();
      const fz = self.forwardZ();
      const lx = Math.cos(self.yaw);
      const lz = -Math.sin(self.yaw);
      const ux = oppDx / oppDist;
      const uz = oppDz / oppDist;
      const fDot = fx * ux + fz * uz;
      const lDot = lx * ux + lz * uz;

      // Kick on either side when close enough and facing the victim.
      const K = cfg.combat.kick;
      if (
        this.kickTimer <= 0 &&
        self.canUse('kickLeft') &&
        oppDist <= K.range * 0.94 &&
        fDot * oppDist <= K.forwardReach &&
        (fDot > -0.1 || oppDist < 1.7) &&
        Math.random() < 0.35 + D.aggression * 0.65
      ) {
        this.actions.press(lDot >= 0 ? 'kickLeft' : 'kickRight');
        this.kickTimer = D.kickEvery * (0.75 + Math.random() * 0.5);
      }

      // Throw a momo at mid-range when the opponent is in front. Throwing the
      // last steamer is allowed by the rules (and by this AI on hard).
      const canThrow = self.steamers > 0 && (self.steamers > 1 || D.aggression > 0.7 || oppDist < 5);
      if (
        canThrow &&
        this.throwTimer <= 0 &&
        self.canUse('throwMomo') &&
        oppDist > 2.8 &&
        oppDist < 16 &&
        fDot > 0.82 &&
        Math.random() < 0.3 + D.aggression * 0.6
      ) {
        this.actions.press('throwMomo');
        this.throwTimer = D.throwEvery * (0.8 + Math.random() * 0.4);
      }

      // Harass steering: nudge toward the opponent for a side-kick chance,
      // but only on gentle route sections so the AI never steers into a wall.
      if (
        oppDist < cfg.combat.kick.range * 1.15 &&
        self.canUse('kickLeft') &&
        this.kickTimer < 0.45 &&
        Math.abs(headingError) < 0.7
      ) {
        const oppYaw = Math.atan2(oppDx, oppDz);
        const oppError = wrapAngle(oppYaw - self.yaw);
        if (Math.abs(oppError) < 1.1) {
          desiredSteer = Math.max(-1, Math.min(1, oppError * D.steerGain));
        }
      }
    }

    // Occasional horn, more often when recovering.
    if (this.hornTimer <= 0 && self.canUse('horn')) {
      this.actions.press('horn');
      this.hornTimer = 9 + Math.random() * 9;
    }

    this.steer = desiredSteer;
    this.throttle = throttle;
    this.brake = brake;

    // --- Stuck detection ---
    const holding = inRestockHold || inDeliveryHold;
    const tryingToMove = throttle > 0.25 && !brake && !holding;
    if (tryingToMove && Math.abs(self.speed) < 0.55) {
      this.stuckTimer += dt;
    } else {
      this.stuckTimer = Math.max(0, this.stuckTimer - dt * 1.5);
    }
    if (tryingToMove && Math.abs(self.speed) > 1.5) {
      this.cleanTimer += dt;
      if (this.cleanTimer > 3 && this.recoverCount > 0) {
        this.recoverCount = 0;
        this.cleanTimer = 0;
      }
    }
    if (this.stuckTimer > D.stuckTime) {
      this.recoverCount++;
      this.stuckTimer = 0;
      this.recoverTimer = 1.15;
      this.recoverSteer = Math.random() < 0.5 ? -1 : 1;
      this.state = 'recover';
      this.actions.press('horn');
    }
  }

  // Distance to the waypoint we are currently steering toward and how sharply
  // the route bends once we pass it (radians, 0 = straight).
  private upcomingTurn(ctx: AiContext): { dist: number; turn: number } {
    if (this.pathIndex >= this.path.length - 1) return { dist: Infinity, turn: 0 };
    const cur = ctx.waypoints.get(this.path[this.pathIndex]);
    const next = ctx.waypoints.get(this.path[this.pathIndex + 1]);
    if (!cur || !next) return { dist: Infinity, turn: 0 };
    const self = ctx.self;
    const inYaw = Math.atan2(cur.x - self.position.x, cur.z - self.position.z);
    const outYaw = Math.atan2(next.x - cur.x, next.z - cur.z);
    const dist = Math.hypot(cur.x - self.position.x, cur.z - self.position.z);
    return { dist, turn: Math.abs(wrapAngle(outYaw - inYaw)) };
  }

  private setGoal(self: Rider, x: number, z: number, key: string, ctx: AiContext, lookAhead: number): void {
    this.goalX = x;
    this.goalZ = z;
    this.hasGoal = true;
    this.replanTimer -= ctx.dt;
    if (this.goalKey === key && this.replanTimer > 0) return;
    this.goalKey = key;
    this.replanTimer = 0.55;
    this.planRoute(ctx.waypoints, self, lookAhead);
  }

  private planRoute(waypoints: Map<string, MapWaypointData>, self: Rider, lookAhead: number): void {
    const start = this.nearestWaypoint(waypoints, self.position.x, self.position.z);
    const end = this.nearestWaypoint(waypoints, this.goalX, this.goalZ);
    const nodes = this.route(waypoints, start, end, self, lookAhead);
    if (!nodes) {
      this.path = [];
      this.pathIndex = 0;
      return;
    }
    // Skip the first node when we're already near it; otherwise head for it.
    const d0 = Math.hypot(start.x - self.position.x, start.z - self.position.z);
    this.path = nodes.map((n) => n.id);
    this.pathIndex = d0 < lookAhead && nodes.length > 1 ? 1 : 0;
  }

  // Direction-aware Dijkstra: edge cost is travel distance plus a steering
  // penalty for sharp bends and a large penalty for an immediate U-turn. On
  // the ring loop this makes the rival continue forward around the block
  // instead of attempting an impossible U-turn inside the 8 m lane.
  private route(
    waypoints: Map<string, MapWaypointData>,
    start: MapWaypointData,
    end: MapWaypointData,
    self: Rider,
    lookAhead: number,
  ): MapWaypointData[] | null {
    // Goal shares our nearest node: drive straight at the goal, don't route
    // via the start node (which would pull the rider back out to the ring).
    if (start.id === end.id) return [];
    const penalty = (turn: number): number => {
      const a = Math.abs(turn);
      let cost = 0.9 * a * a;
      if (a > 1.85) cost += 30 * (a - 1.85);
      return cost;
    };

    // State key: previous node id ('@' = scooter start) | current node id.
    const startKey = `@|${start.id}`;
    const dist = new Map<string, number>();
    const prev = new Map<string, string | null>();
    const visited = new Set<string>();
    dist.set(startKey, 0);
    prev.set(startKey, null);
    const d0 = Math.hypot(start.x - self.position.x, start.z - self.position.z);

    while (true) {
      let key: string | null = null;
      let best = Infinity;
      for (const [k, v] of dist) {
        if (!visited.has(k) && v < best) {
          best = v;
          key = k;
        }
      }
      if (!key) break;
      visited.add(key);
      const [prevId, curId] = key.split('|');
      if (curId === end.id) {
        const pathIds: string[] = [];
        let cur: string | null = key;
        while (cur) {
          const parts = cur.split('|');
          pathIds.unshift(parts[1]);
          cur = prev.get(cur) ?? null;
        }
        const out: MapWaypointData[] = [];
        for (const id of pathIds) {
          const wp = waypoints.get(id);
          if (wp) out.push(wp);
        }
        return out;
      }
      const cur = waypoints.get(curId);
      if (!cur) continue;
      for (const raw of cur.edges) {
        const nextId = raw.replace('?', '');
        const next = waypoints.get(nextId);
        if (!next) continue;
        let yawIn: number;
        let yawOut = Math.atan2(next.x - cur.x, next.z - cur.z);
        if (prevId === '@') {
          // First target depends on whether the start node is skipped.
          const first = d0 < lookAhead ? next : cur;
          yawIn = Math.atan2(first.x - self.position.x, first.z - self.position.z);
          if (d0 < lookAhead) yawOut = yawIn;
          else yawOut = Math.atan2(next.x - cur.x, next.z - cur.z);
        } else {
          const prevNode = waypoints.get(prevId);
          if (!prevNode) continue;
          yawIn = Math.atan2(cur.x - prevNode.x, cur.z - prevNode.z);
        }
        const leg = prevId === '@' && d0 < lookAhead
          ? Math.hypot(next.x - self.position.x, next.z - self.position.z)
          : Math.hypot(next.x - cur.x, next.z - cur.z);
        const turn = prevId === '@' ? wrapAngle(yawOut - self.yaw) : wrapAngle(yawOut - yawIn);
        const cost = best + leg + penalty(turn);
        const nextKey = `${curId}|${nextId}`;
        if (!visited.has(nextKey) && cost < (dist.get(nextKey) ?? Infinity)) {
          dist.set(nextKey, cost);
          prev.set(nextKey, key);
        }
      }
    }
    return null;
  }

  private nextWaypointTarget(ctx: AiContext): { x: number; z: number } {
    const wp = ctx.waypoints;
    const D = this.difficultyConfig;
    // Follow the route until the last waypoint is reached, then aim at goal.
    while (this.pathIndex < this.path.length) {
      const node = wp.get(this.path[this.pathIndex]);
      if (!node) {
        this.pathIndex++;
        continue;
      }
      const d = Math.hypot(node.x - ctx.self.position.x, node.z - ctx.self.position.z);
      const isLast = this.pathIndex === this.path.length - 1;
      const reach = isLast ? Math.min(D.lookAhead, 2.2) : D.lookAhead;
      if (d <= reach) {
        this.pathIndex++;
        continue;
      }
      return { x: node.x, z: node.z };
    }
    return { x: this.goalX, z: this.goalZ };
  }

  private nearestWaypoint(waypoints: Map<string, MapWaypointData>, x: number, z: number): MapWaypointData {
    let best: MapWaypointData | null = null;
    let bestD = Infinity;
    for (const wp of waypoints.values()) {
      const d = (wp.x - x) * (wp.x - x) + (wp.z - z) * (wp.z - z);
      if (d < bestD) {
        bestD = d;
        best = wp;
      }
    }
    if (!best) throw new Error('Waypoint graph is empty');
    return best;
  }

  private teleportToWaypoint(ctx: AiContext): void {
    const self = ctx.self;
    const wp = this.nearestWaypoint(ctx.waypoints, self.position.x, self.position.z);
    // Face toward the next route node (or goal) so it doesn't immediately re-stick.
    let tx = this.goalX;
    let tz = this.goalZ;
    if (this.pathIndex < this.path.length) {
      const next = ctx.waypoints.get(this.path[this.pathIndex]);
      if (next) {
        tx = next.x;
        tz = next.z;
      }
    }
    const yaw = Math.atan2(tx - wp.x, tz - wp.z);
    self.teleportTo(wp.x, wp.z, yaw);
    this.recoverCount = 0;
    this.stuckTimer = 0;
    this.recoverTimer = 0;
    this.replanTimer = 0;
    this.state = self.steamers === 0 || self.steamers <= this.difficultyConfig.restockAt ? 'restock' : 'deliver';
    this.actions.clear();
  }
}
