// Counts push-ups and squats from MediaPipe pose landmarks. No DOM, so it can be tested with node.

// landmark indices: [left, right]
const JOINTS = {
  squat: { points: [[23, 24], [25, 26], [27, 28]], down: 105, up: 155 },   // hip, knee, ankle
  pushup: { points: [[11, 12], [13, 14], [15, 16]], down: 100, up: 150 },  // shoulder, elbow, wrist
};

export function angle(a, b, c) {
  const u = [a.x - b.x, a.y - b.y, (a.z || 0) - (b.z || 0)];
  const v = [c.x - b.x, c.y - b.y, (c.z || 0) - (b.z || 0)];
  const dot = u[0] * v[0] + u[1] * v[1] + u[2] * v[2];
  const len = Math.hypot(...u) * Math.hypot(...v);
  return len ? (Math.acos(Math.max(-1, Math.min(1, dot / len))) * 180) / Math.PI : 180;
}

export class RepCounter {
  constructor(exercise) {
    this.exercise = exercise;
    this.cfg = JOINTS[exercise];
    this.count = 0;
    this.phase = 'ready?';
    this.recent = [];
    this.lastRep = -Infinity;
    this.hint = 'Step back so your whole body is visible';
  }

  // image: normalised landmarks; world: 3D landmarks; aspect: width / height; now: ms
  update(image, world, aspect, now) {
    if (!image || !world) return this._lost();
    const sides = [0, 1].map((s) => {
      const ids = this.cfg.points.map((p) => p[s]);
      return { ids, seen: Math.min(...ids.map((i) => image[i].visibility ?? 1)) };
    });
    const best = sides[0].seen >= sides[1].seen ? sides[0] : sides[1];
    if (best.seen < 0.5) return this._lost();

    if (this.exercise === 'pushup') {
      // the torso must be roughly horizontal, so arm curls while standing do not count
      const s = best === sides[0] ? 0 : 1;
      const shoulder = image[11 + s], hip = image[23 + s];
      const tilt = (Math.atan2(Math.abs(hip.y - shoulder.y), Math.abs(hip.x - shoulder.x) * aspect) * 180) / Math.PI;
      if (tilt > 50) {
        this.phase = 'ready?';
        this.recent = [];
        this.hint = 'Get into push-up position, side on to the camera';
        return this.count;
      }
    }

    this.recent.push(angle(...best.ids.map((i) => world[i])));
    if (this.recent.length > 4) this.recent.shift();
    const a = this.recent.reduce((x, y) => x + y, 0) / this.recent.length;

    // a rep is: extended -> bent -> extended
    if (a > this.cfg.up) {
      if (this.phase === 'down' && now - this.lastRep > 600) {
        this.count++;
        this.lastRep = now;
      }
      this.phase = 'up';
      this.hint = 'Go down';
    } else if (a < this.cfg.down && this.phase !== 'ready?') {
      this.phase = 'down';
      this.hint = 'Now push up';
    } else if (this.phase === 'ready?') {
      this.hint = 'Start with straight ' + (this.exercise === 'squat' ? 'legs' : 'arms');
    }
    return this.count;
  }

  _lost() {
    this.phase = 'ready?';
    this.recent = [];
    this.hint = 'Step back so your whole body is visible';
    return this.count;
  }
}
