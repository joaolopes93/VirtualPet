// Bridge between Flutter and the phone's motion sensor (window.petSteps).
import { StepDetector } from './step_detector.js';

let detector = new StepDetector();
let listening = false;
let samples = 0;

function onMotion(e) {
  const a = e.accelerationIncludingGravity;
  if (!a || a.x === null) return;
  samples++;
  detector.add(a.x, a.y, a.z, performance.now());
}

// iPhone only grants the sensor from a tap on a real page button
function askPermission() {
  if (typeof DeviceMotionEvent.requestPermission !== 'function') return Promise.resolve(true);
  return new Promise((resolve) => {
    const root = document.createElement('div');
    root.style.cssText = 'position:fixed;inset:0;z-index:99999;background:#181425ee;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px';
    const make = (label, color, onclick) => {
      const b = document.createElement('button');
      b.textContent = label;
      b.style.cssText = `width:240px;padding:16px;border:4px solid #fff;background:${color};color:#fff;font:bold 18px monospace`;
      b.onclick = onclick;
      root.appendChild(b);
    };
    const done = (ok) => { root.remove(); resolve(ok); };
    make('ALLOW MOTION SENSOR', '#3e8948', () =>
      DeviceMotionEvent.requestPermission().then((r) => done(r === 'granted'), () => done(false)));
    make('CANCEL', '#3a4466', () => done(false));
    document.body.appendChild(root);
  });
}

// resolves false when there is no sensor or no permission
async function start() {
  if (typeof DeviceMotionEvent === 'undefined' || !(await askPermission())) return false;
  detector = new StepDetector();
  samples = 0;
  if (!listening) window.addEventListener('devicemotion', onMotion);
  listening = true;
  await new Promise((r) => setTimeout(r, 700));
  if (samples > 0) return true;
  stop();
  return false;
}

function stop() {
  window.removeEventListener('devicemotion', onMotion);
  listening = false;
}

window.petSteps = { start, stop, steps: () => detector.steps, cadence: () => detector.cadence(performance.now()) };
