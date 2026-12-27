// Detects steps in accelerometer samples. No DOM, so it can be tested with node.
export class StepDetector {
  constructor() {
    this.steps = 0;
    this.gravity = null;
    this.smooth = 0;
    this.above = false;
    this.peaks = []; // times of the current rhythmic burst
    this.last = -Infinity;
  }

  // x, y, z in m/s² including gravity; t in ms
  add(x, y, z, t) {
    const size = Math.hypot(x, y, z);
    this.gravity = this.gravity === null ? size : this.gravity * 0.96 + size * 0.04;
    this.smooth = this.smooth * 0.6 + (size - this.gravity) * 0.4;
    if (!this.above && this.smooth > 1.1) {
      this.above = true;
      this._peak(t);
    } else if (this.above && this.smooth < 0.2) {
      this.above = false;
    }
  }

  _peak(t) {
    const gap = t - this.last;
    if (gap < 270) return; // faster than anyone can step
    this.last = t;
    if (gap > 1500) this.peaks = [];
    this.peaks.push(t);
    // only count after 4 regular peaks, so shakes and bumps are ignored
    if (this.peaks.length === 4) this.steps += 4;
    else if (this.peaks.length > 4) this.steps += 1;
    if (this.peaks.length > 8) this.peaks.shift();
  }

  // steps per minute, 0 when standing still
  cadence(t) {
    if (this.peaks.length < 4 || t - this.last > 1500) return 0;
    const recent = this.peaks.slice(-4);
    return Math.round((60000 * (recent.length - 1)) / (recent[recent.length - 1] - recent[0]));
  }
}
