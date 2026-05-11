import * as THREE from "three";
import { OrbitControls } from "three/addons/controls/OrbitControls.js";

const statusEl = document.getElementById("status");
const countEl  = document.getElementById("count");

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x111111);

const camera = new THREE.PerspectiveCamera(60, innerWidth / innerHeight, 0.01, 1000);
camera.position.set(3, 2, 5);

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(devicePixelRatio);
renderer.setSize(innerWidth, innerHeight);
document.body.appendChild(renderer.domElement);

addEventListener("resize", () => {
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
});

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;

scene.add(new THREE.AmbientLight(0xffffff, 0.5));
const sun = new THREE.DirectionalLight(0xffffff, 1.0);
sun.position.set(5, 10, 7);
scene.add(sun);

const grid = new THREE.GridHelper(20, 20, 0x444444, 0x222222);
grid.position.y = -1;
scene.add(grid);

const objects = new Map();

function makeGeometry(spec) {
  switch (spec) {
    case "box":      return new THREE.BoxGeometry(1, 1, 1);
    case "sphere":   return new THREE.SphereGeometry(0.5, 32, 16);
    case "plane":    return new THREE.PlaneGeometry(1, 1);
    case "cylinder": return new THREE.CylinderGeometry(0.5, 0.5, 1, 32);
    case "cone":     return new THREE.ConeGeometry(0.5, 1, 32);
    case "torus":    return new THREE.TorusGeometry(0.5, 0.2, 16, 48);
    default:         return new THREE.BoxGeometry(1, 1, 1);
  }
}

function makeMaterial({ color = "#cccccc", material = "standard" } = {}) {
  switch (material) {
    case "basic":  return new THREE.MeshBasicMaterial({ color });
    case "phong":  return new THREE.MeshPhongMaterial({ color });
    case "normal": return new THREE.MeshNormalMaterial();
    case "standard":
    default:       return new THREE.MeshStandardMaterial({ color, roughness: 0.5 });
  }
}

function applyTransform(obj, props) {
  if (props.position) obj.position.fromArray(props.position);
  if (props.rotation) obj.rotation.set(...props.rotation);
  if (props.scale !== undefined) {
    const s = props.scale;
    if (Array.isArray(s)) obj.scale.fromArray(s);
    else                  obj.scale.setScalar(s);
  }
  if (props.color && obj.material?.color) obj.material.color.set(props.color);
  if (props.visible !== undefined) obj.visible = props.visible !== false && props.visible !== null;
}

function addObject(id, spec) {
  removeObject(id);
  const mesh = new THREE.Mesh(makeGeometry(spec.geometry ?? "box"), makeMaterial(spec));
  mesh.name = id;
  applyTransform(mesh, spec);
  scene.add(mesh);
  objects.set(id, mesh);
}

function updateObject(id, props) {
  const obj = objects.get(id);
  if (obj) applyTransform(obj, props);
}

function removeObject(id) {
  const obj = objects.get(id);
  if (!obj) return;
  scene.remove(obj);
  obj.geometry?.dispose();
  obj.material?.dispose();
  objects.delete(id);
}

function clearObjects() {
  for (const id of [...objects.keys()]) removeObject(id);
}

function refreshHUD() {
  countEl.textContent = `${objects.size} object${objects.size === 1 ? "" : "s"}`;
}

function setStatus(text, ok) {
  statusEl.textContent = text;
  statusEl.className = ok ? "ok" : "bad";
}

let ws, backoff = 250;
function connect() {
  const proto = location.protocol === "https:" ? "wss" : "ws";
  ws = new WebSocket(`${proto}://${location.host}/ws`);
  ws.addEventListener("open",  () => { setStatus("connected", true); backoff = 250; });
  ws.addEventListener("close", () => {
    setStatus("disconnected — reconnecting…", false);
    setTimeout(connect, backoff);
    backoff = Math.min(backoff * 2, 5000);
  });
  ws.addEventListener("message", (ev) => {
    let msg;
    try { msg = JSON.parse(ev.data); } catch { return; }
    switch (msg.op) {
      case "snapshot":
        clearObjects();
        for (const o of msg.objects ?? []) addObject(o.id, o);
        break;
      case "add":    addObject(msg.id, msg);    break;
      case "update": updateObject(msg.id, msg); break;
      case "remove": removeObject(msg.id);      break;
      case "clear":  clearObjects();            break;
    }
    refreshHUD();
  });
}
connect();

(function frame() {
  controls.update();
  renderer.render(scene, camera);
  requestAnimationFrame(frame);
})();
