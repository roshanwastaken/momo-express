import * as THREE from 'three';

// Small procedural canvas textures: mortar lines, brick variation, tile ribs,
// painted signage. Everything is generated once and shared.

export function makeRng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 4294967296;
  };
}

function hexToRgb(hex: number): [number, number, number] {
  return [(hex >> 16) & 255, (hex >> 8) & 255, hex & 255];
}

export function shade(hex: number, delta: number, alpha = 1): string {
  const [r, g, b] = hexToRgb(hex);
  const c = (v: number) => Math.max(0, Math.min(255, Math.round(v + delta)));
  return `rgba(${c(r)},${c(g)},${c(b)},${alpha})`;
}

function canvas2d(w: number, h: number): [HTMLCanvasElement, CanvasRenderingContext2D] {
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('2D canvas context unavailable');
  return [canvas, ctx];
}

function finish(canvas: HTMLCanvasElement, repeat = true): THREE.CanvasTexture {
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = repeat ? THREE.RepeatWrapping : THREE.ClampToEdgeWrapping;
  tex.wrapT = repeat ? THREE.RepeatWrapping : THREE.ClampToEdgeWrapping;
  tex.anisotropy = 4;
  tex.needsUpdate = true;
  return tex;
}

const rawCache = new Map<string, THREE.CanvasTexture>();

function raw(key: string, make: () => THREE.CanvasTexture): THREE.CanvasTexture {
  let t = rawCache.get(key);
  if (!t) {
    t = make();
    rawCache.set(key, t);
  }
  return t;
}

export function brickTexture(base: number, mortar: number, seed = 1): THREE.CanvasTexture {
  return raw(`brick:${base}:${mortar}:${seed}`, () => {
    const [c, g] = canvas2d(256, 256);
    const rnd = makeRng(seed * 977 + base);
    g.fillStyle = shade(mortar, 0);
    g.fillRect(0, 0, 256, 256);
    const rows = 10;
    const cols = 4;
    const bh = 256 / rows;
    const bw = 256 / cols;
    for (let r = 0; r < rows; r++) {
      const off = (r % 2) * bw * 0.5;
      for (let k = -1; k < cols + 1; k++) {
        const x = k * bw + off;
        const y = r * bh;
        const delta = (rnd() - 0.5) * 34;
        g.fillStyle = shade(base, delta);
        g.fillRect(x + 1.5, y + 1.5, bw - 3, bh - 3);
        g.fillStyle = shade(base, 26, 0.35);
        g.fillRect(x + 1.5, y + 1.5, bw - 3, 2);
        g.fillStyle = shade(base, -30, 0.35);
        g.fillRect(x + 1.5, y + bh - 3.5, bw - 3, 2);
        if (rnd() > 0.7) {
          g.fillStyle = shade(base, 42, 0.28);
          g.fillRect(x + 5 + rnd() * (bw - 22), y + 6 + rnd() * (bh - 15), 6 + rnd() * 10, 3);
        }
      }
    }
    return finish(c);
  });
}

export function plasterTexture(base: number, seed = 1): THREE.CanvasTexture {
  return raw(`plaster:${base}:${seed}`, () => {
    const [c, g] = canvas2d(256, 256);
    const rnd = makeRng(seed * 613 + base);
    g.fillStyle = shade(base, 0);
    g.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 150; i++) {
      const x = rnd() * 256;
      const y = rnd() * 256;
      const rad = 8 + rnd() * 34;
      const grd = g.createRadialGradient(x, y, 0, x, y, rad);
      const d = rnd() > 0.5 ? 16 : -16;
      grd.addColorStop(0, shade(base, d, 0.16));
      grd.addColorStop(1, shade(base, d, 0));
      g.fillStyle = grd;
      g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
    }
    for (let i = 0; i < 26; i++) {
      const x = rnd() * 256;
      const y = rnd() * 100;
      g.fillStyle = shade(base, -46, 0.05 + rnd() * 0.06);
      g.fillRect(x, y, 2 + rnd() * 6, 80 + rnd() * 120);
    }
    for (let i = 0; i < 300; i++) {
      g.fillStyle = shade(base, rnd() > 0.5 ? 36 : -36, 0.13);
      g.fillRect(rnd() * 256, rnd() * 256, 2, 2);
    }
    return finish(c);
  });
}

export function roofTexture(base: number, dark: number, seed = 1): THREE.CanvasTexture {
  return raw(`roof:${base}:${dark}:${seed}`, () => {
    const [c, g] = canvas2d(256, 256);
    const rnd = makeRng(seed * 271 + base);
    g.fillStyle = shade(dark, 0);
    g.fillRect(0, 0, 256, 256);
    // Vertical ribs run down the slope; horizontal courses run along the eave.
    const cols = 8;
    const rows = 6;
    const cw = 256 / cols;
    const rh = 256 / rows;
    for (let k = 0; k < cols; k++) {
      const x = k * cw;
      const delta = (rnd() - 0.5) * 22;
      g.fillStyle = shade(base, delta);
      g.fillRect(x + 2, 0, cw - 4, 256);
      g.fillStyle = shade(base, 34, 0.55);
      g.fillRect(x + 3, 0, 4, 256);
      g.fillStyle = shade(dark, -8, 0.65);
      g.fillRect(x + cw - 5, 0, 5, 256);
    }
    for (let r = 0; r < rows; r++) {
      const y = r * rh;
      g.fillStyle = shade(dark, -18, 0.55);
      g.fillRect(0, y + rh - 5, 256, 5);
      g.fillStyle = shade(base, 46, 0.28);
      g.fillRect(0, y + 2, 256, 3);
      for (let k = 0; k < cols; k++) {
        g.fillStyle = shade(base, (rnd() - 0.5) * 36, 0.35);
        g.fillRect(k * cw + 6, y + 5, cw - 12, rh - 11);
      }
    }
    return finish(c);
  });
}

export function asphaltTexture(): THREE.CanvasTexture {
  return raw('asphalt', () => {
    const [c, g] = canvas2d(256, 256);
    const rnd = makeRng(4242);
    g.fillStyle = '#79737b';
    g.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 3200; i++) {
      const v = rnd();
      g.fillStyle = v > 0.5 ? `rgba(255,238,220,${0.04 + rnd() * 0.1})` : `rgba(20,14,24,${0.05 + rnd() * 0.14})`;
      const s = 1 + (rnd() > 0.9 ? 1 : 0);
      g.fillRect(rnd() * 256, rnd() * 256, s, s);
    }
    for (let i = 0; i < 9; i++) {
      let x = rnd() * 256;
      let y = rnd() * 256;
      g.strokeStyle = `rgba(30,22,28,${0.18 + rnd() * 0.12})`;
      g.lineWidth = 1.4;
      g.beginPath();
      g.moveTo(x, y);
      for (let k = 0; k < 4; k++) {
        x += (rnd() - 0.5) * 40;
        y += 10 + rnd() * 30;
        g.lineTo(x, y);
      }
      g.stroke();
    }
    return finish(c);
  });
}

export function pavingTexture(base: number, dark: number, seed = 1): THREE.CanvasTexture {
  return raw(`paving:${base}:${dark}:${seed}`, () => {
    const [c, g] = canvas2d(256, 256);
    const rnd = makeRng(seed * 317 + base);
    g.fillStyle = shade(dark, -10);
    g.fillRect(0, 0, 256, 256);
    const rows = 4;
    const cols = 3;
    const h = 256 / rows;
    const w = 256 / cols;
    for (let r = 0; r < rows; r++) {
      const off = (r % 2) * w * 0.5;
      for (let k = -1; k < cols + 1; k++) {
        const x = k * w + off;
        const y = r * h;
        g.fillStyle = shade(base, (rnd() - 0.5) * 30);
        g.fillRect(x + 3, y + 3, w - 6, h - 6);
        g.fillStyle = shade(base, 24, 0.35);
        g.fillRect(x + 3, y + 3, w - 6, 3);
        g.fillStyle = shade(dark, 8, 0.4);
        g.fillRect(x + 3, y + h - 6, w - 6, 3);
      }
    }
    for (let i = 0; i < 180; i++) {
      g.fillStyle = `rgba(40,28,30,${0.06 + rnd() * 0.1})`;
      g.fillRect(rnd() * 256, rnd() * 256, 2 + rnd() * 3, 2 + rnd() * 3);
    }
    return finish(c);
  });
}

export function woodTexture(base: number, dark: number, seed = 1): THREE.CanvasTexture {
  return raw(`wood:${base}:${dark}:${seed}`, () => {
    const [c, g] = canvas2d(256, 128);
    const rnd = makeRng(seed * 113 + base);
    g.fillStyle = shade(base, 0);
    g.fillRect(0, 0, 256, 128);
    for (let i = 0; i < 90; i++) {
      const y = rnd() * 128;
      g.strokeStyle = shade(rnd() > 0.45 ? dark : base, rnd() > 0.5 ? 28 : -26, 0.22 + rnd() * 0.25);
      g.lineWidth = 0.8 + rnd() * 1.6;
      g.beginPath();
      g.moveTo(0, y);
      g.bezierCurveTo(70, y + (rnd() - 0.5) * 10, 160, y + (rnd() - 0.5) * 12, 256, y + (rnd() - 0.5) * 6);
      g.stroke();
    }
    for (let k = 0; k < 4; k++) {
      const x = k * 64;
      g.fillStyle = shade(dark, -18, 0.65);
      g.fillRect(x, 0, 3, 128);
      g.fillStyle = shade(base, 30, 0.25);
      g.fillRect(x + 3, 0, 2, 128);
    }
    return finish(c);
  });
}

export function stripedTexture(a: number, b: number): THREE.CanvasTexture {
  return raw(`stripe:${a}:${b}`, () => {
    const [c, g] = canvas2d(128, 128);
    g.fillStyle = shade(a, 0);
    g.fillRect(0, 0, 128, 128);
    for (let k = 0; k < 4; k++) {
      g.fillStyle = shade(b, 0);
      g.fillRect(k * 32 + 16, 0, 16, 128);
      g.fillStyle = shade(a, -20, 0.25);
      g.fillRect(k * 32, 0, 2, 128);
    }
    g.fillStyle = 'rgba(40,20,20,0.12)';
    for (let k = 0; k < 4; k++) g.fillRect(k * 32 + 14, 0, 2, 128);
    return finish(c);
  });
}

export function steelTexture(): THREE.CanvasTexture {
  return raw('steel', () => {
    const [c, g] = canvas2d(64, 64);
    g.fillStyle = '#b9b6b8';
    g.fillRect(0, 0, 64, 64);
    for (let i = 0; i < 4; i++) {
      g.fillStyle = 'rgba(60,55,62,0.35)';
      g.fillRect(i * 16 + 12, 0, 2, 64);
      g.fillStyle = 'rgba(255,250,240,0.25)';
      g.fillRect(i * 16 + 3, 0, 2, 64);
    }
    return finish(c);
  });
}

export function isCachedTexture(tex: THREE.Texture): boolean {
  for (const t of rawCache.values()) if (t === tex) return true;
  return false;
}

// Painted signboard: Devanagari headline with an optional Latin subline.
export function signTexture(
  text: string,
  bg: number,
  fg: number,
  sub?: string,
  border?: number,
): THREE.CanvasTexture {
  return raw(`sign:${text}:${bg}:${fg}:${sub ?? ''}:${border ?? 0}`, () => {
    const [c, g] = canvas2d(512, 160);
    g.fillStyle = shade(bg, 0);
    g.fillRect(0, 0, 512, 160);
    const grd = g.createLinearGradient(0, 0, 0, 160);
    grd.addColorStop(0, 'rgba(255,230,180,0.16)');
    grd.addColorStop(0.5, 'rgba(255,255,255,0)');
    grd.addColorStop(1, 'rgba(40,10,10,0.22)');
    g.fillStyle = grd;
    g.fillRect(0, 0, 512, 160);
    const edge = border ?? fg;
    g.strokeStyle = shade(edge, 0);
    g.lineWidth = 8;
    g.strokeRect(8, 8, 496, 144);
    g.strokeStyle = shade(fg, 0, 0.7);
    g.lineWidth = 2;
    g.strokeRect(18, 18, 476, 124);
    for (let i = 0; i < 12; i++) {
      g.fillStyle = 'rgba(30,15,15,0.08)';
      g.fillRect(i * 46 + (i % 3) * 7, 0, 3, 160);
    }
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillStyle = shade(fg, 0);
    const mainY = sub ? 72 : 84;
    let px = 86;
    g.font = `900 ${px}px "Noto Sans Devanagari", "Noto Sans", sans-serif`;
    while (g.measureText(text).width > 452 && px > 34) {
      px -= 4;
      g.font = `900 ${px}px "Noto Sans Devanagari", "Noto Sans", sans-serif`;
    }
    g.shadowColor = 'rgba(30,12,10,0.4)';
    g.shadowOffsetY = 4;
    g.shadowBlur = 2;
    g.fillText(text, 256, mainY);
    g.shadowColor = 'transparent';
    if (sub) {
      g.fillStyle = shade(fg, 20, 0.9);
      g.font = `700 29px Georgia, "Times New Roman", serif`;
      g.fillText(sub, 256, 131);
    }
    // A few cracks and chips for a hand-painted board.
    const rnd = makeRng(text.length * 97 + bg);
    g.fillStyle = shade(bg, 24, 0.4);
    for (let i = 0; i < 18; i++) {
      g.fillRect(rnd() * 500, rnd() > 0.6 ? 4 + rnd() * 8 : 140 + rnd() * 14, 3 + rnd() * 10, 2 + rnd() * 3);
    }
    return finish(c, false);
  });
}

// Wisdom eyes on the harmika of the stupa.
export function buddhaEyesTexture(): THREE.CanvasTexture {
  return raw('buddha-eyes', () => {
    const [c, g] = canvas2d(256, 256);
    g.fillStyle = '#f4ead6';
    g.fillRect(0, 0, 256, 256);
    const rnd = makeRng(99);
    for (let i = 0; i < 90; i++) {
      g.fillStyle = `rgba(150,120,90,${0.03 + rnd() * 0.05})`;
      g.fillRect(rnd() * 256, rnd() * 256, 3 + rnd() * 9, 2 + rnd() * 4);
    }
    g.strokeStyle = '#2c1d22';
    g.lineCap = 'round';
    const eye = (cx: number, dir: number) => {
      // eyebrow
      g.lineWidth = 8;
      g.beginPath();
      g.moveTo(cx - 44 * dir, 96);
      g.quadraticCurveTo(cx, 54, cx + 44 * dir, 86);
      g.stroke();
      // upper lid
      g.lineWidth = 9;
      g.beginPath();
      g.moveTo(cx - 42 * dir, 132);
      g.quadraticCurveTo(cx, 92, cx + 42 * dir, 128);
      g.stroke();
      // lower lid
      g.lineWidth = 5;
      g.beginPath();
      g.moveTo(cx - 39 * dir, 134);
      g.quadraticCurveTo(cx, 168, cx + 39 * dir, 130);
      g.stroke();
      // sclera
      g.save();
      g.beginPath();
      g.moveTo(cx - 34 * dir, 130);
      g.quadraticCurveTo(cx, 104, cx + 34 * dir, 128);
      g.quadraticCurveTo(cx, 158, cx - 34 * dir, 130);
      g.closePath();
      g.fillStyle = '#fff8ea';
      g.fill();
      g.clip();
      g.fillStyle = '#3c7da4';
      g.beginPath();
      g.arc(cx - 2 * dir, 130, 16, 0, Math.PI * 2);
      g.fill();
      g.fillStyle = '#15202a';
      g.beginPath();
      g.arc(cx - 2 * dir, 130, 9, 0, Math.PI * 2);
      g.fill();
      g.fillStyle = 'rgba(255,255,255,0.85)';
      g.beginPath();
      g.arc(cx - 6 * dir, 125, 3.5, 0, Math.PI * 2);
      g.fill();
      g.restore();
    };
    eye(80, 1);
    eye(176, -1);
    // Curled nose
    g.lineWidth = 7;
    g.beginPath();
    g.moveTo(128, 92);
    g.quadraticCurveTo(116, 128, 130, 156);
    g.quadraticCurveTo(140, 166, 146, 152);
    g.stroke();
    g.lineWidth = 5;
    g.beginPath();
    g.moveTo(122, 154);
    g.quadraticCurveTo(128, 162, 134, 154);
    g.stroke();
    return finish(c, false);
  });
}

export function steamTexture(): THREE.CanvasTexture {
  return raw('steam', () => {
    const [c, g] = canvas2d(64, 64);
    const grd = g.createRadialGradient(32, 32, 2, 32, 32, 31);
    grd.addColorStop(0, 'rgba(255,250,238,1)');
    grd.addColorStop(0.4, 'rgba(255,246,228,0.62)');
    grd.addColorStop(0.78, 'rgba(255,244,224,0.16)');
    grd.addColorStop(1, 'rgba(255,244,224,0)');
    g.fillStyle = grd;
    g.fillRect(0, 0, 64, 64);
    return finish(c, false);
  });
}

// A soft radial petal shape for drifting marigolds.
export function petalTexture(): THREE.CanvasTexture {
  return raw('petal', () => {
    const [c, g] = canvas2d(64, 64);
    g.translate(32, 32);
    g.fillStyle = '#f5a12b';
    g.beginPath();
    g.ellipse(0, 0, 24, 14, 0.5, 0, Math.PI * 2);
    g.fill();
    g.fillStyle = '#ffcb4d';
    g.beginPath();
    g.ellipse(-4, -3, 14, 6, 0.5, 0, Math.PI * 2);
    g.fill();
    return finish(c, false);
  });
}
