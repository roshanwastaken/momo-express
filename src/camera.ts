import * as THREE from 'three';
import { CONFIG } from './config';
import type { Scooter } from './scooter';

export class FollowCamera {
  private readonly pos = new THREE.Vector3();
  private readonly look = new THREE.Vector3();
  private readonly desiredPos = new THREE.Vector3();
  private readonly desiredLook = new THREE.Vector3();

  constructor(private camera: THREE.PerspectiveCamera, private scooter: Scooter) {
    camera.fov = CONFIG.camera.fov;
    camera.updateProjectionMatrix();
    this.snap();
  }

  // Jump straight to the resting chase view (spawn / reset).
  snap(): void {
    this.computeDesired();
    this.pos.copy(this.desiredPos);
    this.look.copy(this.desiredLook);
    this.apply();
  }

  update(dt: number): void {
    const C = CONFIG.camera;
    this.computeDesired();
    this.pos.lerp(this.desiredPos, 1 - Math.exp(-C.positionSmooth * dt));
    this.look.lerp(this.desiredLook, 1 - Math.exp(-C.targetSmooth * dt));
    this.apply();
  }

  private computeDesired(): void {
    const C = CONFIG.camera;
    const s = this.scooter;
    const fx = Math.sin(s.yaw);
    const fz = Math.cos(s.yaw);
    this.desiredPos.set(
      s.position.x - fx * C.distance,
      s.position.y + C.height,
      s.position.z - fz * C.distance,
    );
    this.desiredLook.set(
      s.position.x + fx * C.lookAhead,
      s.position.y + C.lookHeight,
      s.position.z + fz * C.lookAhead,
    );
  }

  private apply(): void {
    this.camera.position.copy(this.pos);
    this.camera.lookAt(this.look);
  }
}
