// Full-screen camera trainer. Flutter calls window.petTrainer.start('squat' | 'pushup'),
// which resolves with the number of reps. Video never leaves the phone.
import { RepCounter } from './rep_counter.js';

const CDN = 'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.14';
const MODEL = 'https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task';
const BONES = [[11, 12], [11, 13], [13, 15], [12, 14], [14, 16], [11, 23], [12, 24], [23, 24], [23, 25], [25, 27], [24, 26], [26, 28]];

let landmarker;

async function loadModel() {
  if (landmarker) return landmarker;
  const vision = await import(`${CDN}/vision_bundle.mjs`);
  const files = await vision.FilesetResolver.forVisionTasks(`${CDN}/wasm`);
  const options = (delegate) => ({ baseOptions: { modelAssetPath: MODEL, delegate }, runningMode: 'VIDEO', numPoses: 1 });
  try {
    landmarker = await vision.PoseLandmarker.createFromOptions(files, options('GPU'));
  } catch {
    landmarker = await vision.PoseLandmarker.createFromOptions(files, options('CPU'));
  }
  return landmarker;
}

function el(tag, css, parent, text) {
  const node = document.createElement(tag);
  node.style.cssText = css;
  if (text) node.textContent = text;
  parent.appendChild(node);
  return node;
}

function start(exercise) {
  return new Promise((resolve) => {
    const counter = new RepCounter(exercise);
    const title = exercise === 'squat' ? 'SQUATS' : 'PUSH-UPS';
    const root = el('div', 'position:fixed;inset:0;z-index:99999;background:#0b1026;color:#fff;font-family:system-ui,sans-serif;display:flex;flex-direction:column;touch-action:none', document.body);
    const stage = el('div', 'position:relative;flex:1;min-height:0', root);
    const video = el('video', 'position:absolute;inset:0;width:100%;height:100%;object-fit:contain', stage);
    video.playsInline = true;
    video.muted = true;
    const canvas = el('canvas', 'position:absolute;inset:0;width:100%;height:100%;object-fit:contain', stage);
    const big = el('div', 'position:absolute;top:12px;left:0;right:0;text-align:center;font-size:96px;font-weight:900;text-shadow:0 0 12px #000', stage, '0');
    el('div', 'position:absolute;top:120px;left:0;right:0;text-align:center;letter-spacing:4px;color:#2bd4ff;text-shadow:0 0 6px #000', stage, title);
    const hint = el('div', 'padding:12px;text-align:center;font-size:18px', root, 'Loading camera and body model...');
    const bar = el('div', 'display:flex;gap:10px;padding:0 12px calc(16px + env(safe-area-inset-bottom))', root);
    const button = (label, color) => el('button', `flex:1;padding:16px;border:0;border-radius:14px;font-size:17px;font-weight:700;color:#fff;background:${color}`, bar, label);
    const cancel = button('Cancel', '#3a4266');
    const flip = button('Flip camera', '#3a4266');
    const done = button('Finish', '#ff7a1a');

    let stream, frame, closed = false, facing = 'user', lock, spoken = 0;

    const stopCamera = () => stream?.getTracks().forEach((t) => t.stop());
    const close = (result) => {
      if (closed) return;
      closed = true;
      cancelAnimationFrame(frame);
      stopCamera();
      lock?.release().catch(() => {});
      root.remove();
      resolve(result);
    };

    async function openCamera() {
      stopCamera();
      const next = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: facing, width: { ideal: 640 }, height: { ideal: 480 } } });
      if (closed) return next.getTracks().forEach((t) => t.stop());
      stream = next;
      video.srcObject = stream;
      const mirror = facing === 'user' ? 'scaleX(-1)' : 'none';
      video.style.transform = canvas.style.transform = mirror;
      await video.play();
    }

    function draw(points) {
      const ctx = canvas.getContext('2d');
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      if (!points) return;
      const xy = (i) => [points[i].x * canvas.width, points[i].y * canvas.height];
      ctx.lineWidth = 4;
      ctx.strokeStyle = '#2bd4ff';
      for (const [a, b] of BONES) {
        ctx.beginPath();
        ctx.moveTo(...xy(a));
        ctx.lineTo(...xy(b));
        ctx.stroke();
      }
      ctx.fillStyle = '#ff7a1a';
      for (const i of new Set(BONES.flat())) {
        ctx.beginPath();
        ctx.arc(...xy(i), 6, 0, 2 * Math.PI);
        ctx.fill();
      }
    }

    cancel.onclick = () => close(0);
    done.onclick = () => close(counter.count);
    flip.onclick = async () => {
      facing = facing === 'user' ? 'environment' : 'user';
      try { await openCamera(); } catch (e) { hint.textContent = 'Could not switch camera: ' + e.message; }
    };

    (async () => {
      try {
        await openCamera();
        const model = await loadModel();
        lock = await navigator.wakeLock?.request('screen').catch(() => undefined);
        let last = -1;
        const loop = () => {
          if (closed) return;
          if (video.readyState >= 2 && video.currentTime !== last) {
            last = video.currentTime;
            const now = performance.now();
            const out = model.detectForVideo(video, now);
            draw(out.landmarks[0]);
            const count = counter.update(out.landmarks[0], out.worldLandmarks[0], video.videoWidth / video.videoHeight, now);
            big.textContent = count;
            hint.textContent = counter.hint;
            if (count > spoken) {
              spoken = count;
              window.speechSynthesis?.speak(new SpeechSynthesisUtterance(String(count)));
            }
          }
          frame = requestAnimationFrame(loop);
        };
        loop();
      } catch (e) {
        hint.textContent = 'Camera or model failed: ' + e.message + '. Allow camera access and check your connection.';
      }
    })();
  });
}

window.petTrainer = { start };
