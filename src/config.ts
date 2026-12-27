// Every tuning number for Momo Express lives here.
export const CONFIG = {
  physics: {
    fixedDt: 1 / 60,
    gravity: 9.81,
  },

  world: {
    groundSize: 140,
    yardHalf: 25, // inner half-width of the main street barrier square
    // Drivable envelope for the scooter centre, as a union of rectangles.
    // Rectangles overlap at junctions so the scooter can move between areas;
    // building colliders and perimeter barriers do the fine-grained blocking.
    playBounds: [
      { minX: -24.45, maxX: 24.45, minZ: -24.45, maxZ: 24.45 }, // main street block
      { minX: 4.4, maxX: 38.45, minZ: 24.0, maxZ: 34.25 }, // bazaar lane + north square
      { minX: 21.55, maxX: 38.45, minZ: 16.55, maxZ: 24.5 }, // bazaar chowk south bay
    ],
    barrierThickness: 0.5,
    barrierHeight: 0.9,
    roadWidth: 9,
    roadLength: 62,
    ramps: [
      // Ramp rises from z toward z + length. Approach from the -z side.
      { x: 0, z: 1, width: 3.4, length: 8, height: 1.5 },
      { x: -2.9, z: 11, width: 2.2, length: 5.5, height: 1.0 },
    ],
    // Golden-hour lighting: warm low sun ahead-left, cool sky fill.
    hemiIntensity: 0.92,
    ambientIntensity: 0.34,
    sunIntensity: 2.9,
    sunOffset: { x: -11, y: 15, z: 20 },
    shadowHalfExtent: 27,
    shadowMapSize: 2048,
    fogNear: 34,
    fogFar: 165,
    colors: {
      sky: 0xf3bd92,
      fog: 0xefb48f,
      ground: 0x9c8a62,
      groundDark: 0x786a4c,
      road: 0x4c474f,
      roadLight: 0x5d5760,
      roadLine: 0xf0d7a4,
      ramp: 0xe8b06a,
      rampDark: 0xb57a42,
      barrier: 0xd8d0c0,
      hemiSky: 0xbdd4ee,
      hemiGround: 0xc68e67,
      ambient: 0x7f8fb5,
      sun: 0xffd1a0,
    },
  },

  scooter: {
    spawn: { x: 0, y: 0, z: -12, yaw: 0 },
    maxSpeed: 13,
    reverseMaxSpeed: 5,
    accel: 4.5, // keeps the momo tower upright on throttle
    reverseAccel: 4.5,
    brakeDecel: 6.5, // normal braking: big lean, no loss
    handbrakeDecel: 22, // handbrake at speed throws the stack
    coastDecel: 2.5,
    steerRate: 1.5, // max yaw rate (rad/s) at full steer
    steerFullSpeed: 5, // speed at which steering reaches full rate
    highSpeedSteerStart: 8,
    highSpeedSteerFactor: 0.55, // steering authority kept at max speed
    slopeSlowdown: 1, // fraction of gravity applied along slopes
    airGravity: 9.81,
    knockDamping: 3.4, // how fast kick/ram knockback bleeds off (1/s)
    maxKnockSpeed: 11,
    groundRayStart: 0.8,
    groundSnapDown: 0.45,
    groundScanDistance: 80,
    maxClimbStep: 0.4, // taller steps act as walls
    landingHardImpact: 7.5,
    hardLandingSpeedKeep: 0.55,
    wallBounce: 0.12,
    chaseRadius: 0.55,
    groundTiltSmooth: 12,
    airTiltSmooth: 4,
    tray: {
      floorTopY: 0.9,
      centerZ: -0.8,
      innerHalfWidth: 0.34,
      innerHalfLength: 0.34,
      floorThickness: 0.08,
      rimHeight: 0.11,
      rimThickness: 0.05,
      friction: 1.1,
    },
    colors: {
      body: 0xd94f3d,
      deck: 0x3a3f47,
      seat: 0x3b2d26,
      metal: 0x9aa1a8,
      tire: 0x24262b,
      hub: 0xb8bec6,
      tray: 0x9a6b3f,
      light: 0xffe08a,
    },
  },

  // Top steamers ride as a leaning tower driven by these numbers; once one
  // tips past detachAngle it becomes a free Rapier body and tumbles away.
  stack: {
    count: 5,
    radius: 0.24,
    height: 0.2,
    gap: 0.003,
    friction: 1.0,
    restitution: 0.05,
    density: 140,
    linearDamping: 0.04,
    angularDamping: 0.5,
    colors: {
      basket: 0xd9aa5e,
      lid: 0xb57f3c,
    },
    sway: {
      stiffness: 45, // restoring strength (1/s^2); natural frequency = sqrt(stiffness)
      damping: 3.4, // 1/s
      thetaCrit: 0.64, // rad; past this tilt the lean runs away
      detachAngle: 0.82, // rad; top steamer tips off at this lean
      tiltGain: 1.3, // angular drive per m/s^2 of pseudo-acceleration
      accelClamp: 26, // m/s^2 cap on pseudo-acceleration per axis
      detachDamp: 0.55, // tilt/velocity kept after one steamer tips off
      joltGain: 0.4, // rad/s per m/s of sudden speed loss (crashes)
      landingJoltGain: 0.18, // rad/s per m/s of vertical landing speed
    },
  },

  camera: {
    fov: 60,
    // C cycles through these views in order.
    modes: {
      chase: { distance: 7.5, height: 3.4, lookHeight: 1.35, lookAhead: 2.0, fov: 60, fovKick: 1.0, rollScale: 1.0 },
      close: { distance: 4.3, height: 2.35, lookHeight: 1.2, lookAhead: 1.4, fov: 63, fovKick: 0.85, rollScale: 0.9 },
      top: { distance: 7.0, height: 24, lookHeight: 0.5, lookAhead: 0, fov: 52, fovKick: 0.15, rollScale: 0.25 },
    },
    positionSmooth: 5.5,
    targetSmooth: 8,
    // Ball-swept collision from the scooter's head to the camera.
    collisionRadius: 0.34,
    collisionMargin: 0.06,
    // Speed widens the lens a little; turns roll the horizon.
    fovSpeedGain: 10,
    fovSmooth: 4.5,
    rollGain: 0.007, // radians per m/s^2 of lateral acceleration
    rollMax: 0.085,
    rollSmooth: 5.5,
    // Buildings between camera and scooter fade back to an x-ray ghost.
    fadeOpacity: 0.14,
    fadeSmooth: 9,
  },

  // Ooo Shabji race karega mein — all Vs AI gameplay tuning.
  vsAi: {
    duration: 120, // seconds per match
    maxSteamers: 5,
    restock: {
      radius: 2.7, // restock apron around the central momo shop
      maxSpeed: 2.4, // must be rolling slowly to grab fresh steamers
      interval: 0.5, // seconds per steamer while parked in the apron
    },
    delivery: {
      radius: 2.8,
      interval: 0.85, // seconds per steamer handed over
      score: 3, // points per delivery
    },
    scoring: {
      kick: 1, // points for a landed kick
      momoHit: 1, // points for a thrown-momo hit
    },
    combat: {
      kick: {
        range: 2.9, // centre-to-centre reach
        sideDot: 0.15, // which half-plane of the attacker the victim must be on
        forwardReach: 2.4, // max forward distance where a side kick still lands
        cooldown: 0.85,
        knockSpeed: 9.5,
        steamersLost: 1,
      },
      throw: {
        cooldown: 1.35,
        speed: 16.5, // horizontal launch speed
        lift: 4.2, // vertical launch speed
        inherit: 0.35, // share of scooter velocity carried by the momo
        life: 1.8, // seconds a thrown steamer stays live as a projectile
        hitRadius: 1.25,
        hitHeight: 2.4,
        steamersLost: 1,
      },
      horn: {
        cooldown: 0.8,
      },
      feel: {
        hitStop: 0.065, // seconds the whole simulation freezes on impact
        slowMoScale: 0.35, // simulation time scale during slow-mo
        slowMoDuration: 0.34, // seconds of slow-mo on big hits
        shake: 0.42, // camera shake amplitude in metres
      },
    },
    ai: {
      // Same physics for both riders; difficulty changes restraint, reaction
      // and how often the rival commits to kicks and throws.
      easy: {
        speedScale: 0.78,
        steerGain: 1.25,
        throttle: 0.78,
        restockAt: 1, // restock once this many steamers or fewer remain
        kickEvery: 3.2,
        throwEvery: 4.8,
        aggression: 0.3,
        stuckTime: 2.4,
        lookAhead: 2.4,
      },
      normal: {
        speedScale: 0.92,
        steerGain: 1.65,
        throttle: 0.92,
        restockAt: 1,
        kickEvery: 2.1,
        throwEvery: 3.4,
        aggression: 0.6,
        stuckTime: 1.6,
        lookAhead: 3.0,
      },
      hard: {
        speedScale: 1.0,
        steerGain: 2.05,
        throttle: 1.0,
        restockAt: 2,
        kickEvery: 1.3,
        throwEvery: 2.2,
        aggression: 0.95,
        stuckTime: 1.15,
        lookAhead: 3.6,
      },
    },
    projectileMarker: {
      pulseSpeed: 2.6,
    },
  },

  // Quality tiers drive chunk render distance, LOD switch distance, pixel
  // ratio, bloom and shadow map resolution. "auto" picks a tier on boot and
  // steps down if the frame rate stays low.
  quality: {
    low: {
      renderDistance: 40,
      lodDistance: 19,
      pixelRatio: 1,
      bloom: false,
      shadows: 1024,
      fogNear: 26,
      fogFar: 74,
    },
    medium: {
      renderDistance: 62,
      lodDistance: 31,
      pixelRatio: 1.5,
      bloom: true,
      shadows: 1536,
      fogNear: 32,
      fogFar: 104,
    },
    high: {
      renderDistance: 110,
      lodDistance: 46,
      pixelRatio: 2,
      bloom: true,
      shadows: 2048,
      fogNear: 36,
      fogFar: 150,
    },
  },
};
