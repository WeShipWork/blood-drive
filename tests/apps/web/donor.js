// The test page writes the same log as the native app. README.md explains the lines.
"use strict";
const query = new URLSearchParams(location.search);
const app = query.get("app") || "Donor page";
const frame = query.get("frame");          // "frame" or "cross" inside an iframe, "window" in the extra window
const $ = (id) => document.getElementById(id);

/// Writes one line. The request waits for the server, so the line is in the file before the page goes on.
function note(kind, event, fields = {}) {
  const line = { time_ms: Date.now(), app, active: document.hasFocus(), kind, event, window: document.title, frame: frame ?? undefined, ...fields };
  const r = new XMLHttpRequest();
  try { r.open("POST", "/log", false); r.send(JSON.stringify([line])); } catch { $("status").textContent = "The log server does not answer"; return; }
  if (kind === "control" && event !== "focus") $("status").textContent = `${event} ${fields.control}` + (fields.value === undefined ? "" : ` ${JSON.stringify(fields.value)}`);
}

// ---- Names and places

/// The nearest element with an id, through open shadow roots.
function idOf(e) {
  for (const n of e.composedPath()) if (n.id && n !== document.body) return n.id;
}
const round = (n) => Math.round(n * 100) / 100;

function modifiers(e) {
  return [["command", e.metaKey], ["shift", e.shiftKey], ["option", e.altKey], ["control", e.ctrlKey]].filter((m) => m[1]).map((m) => m[0]);
}
// The page counts the middle button as 1 and the right one as 2. The log uses the native numbers: right 1, middle 2.
const nativeButton = (b) => [0, 2, 1][b] ?? b;
const heldButtons = (mask) => [0, 1, 2, 3, 4].filter((b) => mask & (1 << b));

function pointer(e) {
  return {
    x: round(e.screenX - window.screenX), y: round(e.screenY - window.screenY), page_x: round(e.clientX), page_y: round(e.clientY),
    screen_x: round(e.screenX), screen_y: round(e.screenY), modifiers: modifiers(e), trusted: e.isTrusted,
  };
}

function everywhere(root = document) {
  const found = [...root.querySelectorAll("[id]")];
  return found.concat(found.filter((n) => n.shadowRoot).flatMap((n) => everywhere(n.shadowRoot)));
}

/// The part of a control that no scroll area, no status line and no edge of the page cuts off, or undefined.
function visiblePart(n) {
  let { left, top, right, bottom } = n.getBoundingClientRect();
  const cut = (l, t, w, h) => { left = Math.max(left, l); top = Math.max(top, t); right = Math.min(right, l + w); bottom = Math.min(bottom, t + h); };
  // A shadow root has no parent, only a host.
  for (let up = n.parentNode ?? n.host; up; up = up.parentNode ?? up.host) {
    if (up.nodeType !== Node.ELEMENT_NODE || up === document.documentElement || getComputedStyle(up).overflow === "visible") continue;
    const r = up.getBoundingClientRect();
    cut(r.left + up.clientLeft, r.top + up.clientTop, up.clientWidth, up.clientHeight);
  }
  const { clientWidth, clientHeight } = document.documentElement, bar = n === $("status") ? 0 : $("status").offsetHeight;
  cut(0, bar, clientWidth, clientHeight - bar);
  if (right > left && bottom > top) return { left, top, width: right - left, height: bottom - top };
}

/// Where each control is now: [left, top, width, height] of its visible part. A control that something covers
/// at the center of that part is not in the list.
function places() {
  // The extra window has a title bar of its own. A frame has none.
  const inside = self !== self.top, left = inside ? 0 : (outerWidth - innerWidth) / 2, top = inside ? 0 : outerHeight - innerHeight, controls = {};
  for (const n of everywhere()) {
    const r = visiblePart(n), hit = r && n.getRootNode().elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
    if (hit && (n === hit || n.contains(hit))) controls[n.id] = [round(r.left + left), round(r.top + top), round(r.width), round(r.height)];
  }
  note("app", "places", { controls, ...(inside ? {} : sizes()) });
}
let placesTimer;
const placesSoon = () => { clearTimeout(placesTimer); placesTimer = setTimeout(places, 150); };

// ---- Values: "change" is a real difference, "input" and "commit" are what the browser told the page

const watches = [];
function watch(node, read) { watches.push({ node, read, last: JSON.stringify(read()) }); }
function look(cause = {}) {
  for (const w of watches) {
    const value = w.read(), text = JSON.stringify(value);
    if (text === w.last) continue;
    w.last = text;
    note("control", "change", { control: w.node.id, value, ...cause });
  }
}
// A browser slows the timers of a covered page down to one each second. The timer of a worker keeps its speed.
new Worker(URL.createObjectURL(new Blob(["setInterval(() => postMessage(0), 50)"], { type: "text/javascript" }))).onmessage = () => look();
const valueOf = (id) => watches.find((w) => w.node.id === id)?.read();

// ---- Raw input, before any control sees it

function raw(type, event, fields) {
  addEventListener(type, (e) => note("input", typeof event === "function" ? event(e) : event, { control: idOf(e), ...fields(e) }), { capture: true, passive: true });
}
const mouse = (e) => ({ ...pointer(e), button: nativeButton(e.button), buttons: heldButtons(e.buttons), clicks: e.detail });
const key = (e) => ({ key: e.key, code: e.code, repeat: e.repeat, modifiers: modifiers(e), trusted: e.isTrusted });
raw("mousedown", "mouse_down", mouse);
raw("mouseup", "mouse_up", mouse);
raw("mousemove", (e) => (e.buttons ? "mouse_drag" : "mouse_move"), (e) => ({ ...pointer(e), buttons: heldButtons(e.buttons) }));
raw("contextmenu", "context_menu", pointer);
// The signs match the native log: a positive dy shows what is above.
raw("wheel", "scroll", (e) => ({ ...pointer(e), dx: -e.deltaX, dy: -e.deltaY, unit: ["pixel", "line", "page"][e.deltaMode] }));
raw("keydown", "key_down", key);
raw("keyup", "key_up", key);

// ---- What the controls do

addEventListener("click", (e) => {
  const n = e.composedPath().find((n) => n.matches?.("button, a, [role=button], [role=menuitem], [role=option]"));
  // A press from a key or from accessibility has no click count. "clicks" is 0 then.
  if (n?.id) note("control", "press", { control: n.id, ...pointer(e), clicks: e.detail });
}, true);
addEventListener("dblclick", (e) => note("control", "double_click", { control: idOf(e), ...pointer(e) }), true);
for (const [type, event] of [["input", "input"], ["change", "commit"]]) {
  addEventListener(type, (e) => { const id = idOf(e); look({ trusted: e.isTrusted }); note("control", event, { control: id, value: valueOf(id), trusted: e.isTrusted }); }, true);
}
let focused;
const noteFocus = (id) => { if (id !== focused) { focused = id; note("control", "focus", { control: id }); } };
addEventListener("focusin", (e) => noteFocus(idOf(e) ?? "none"), true);
addEventListener("focusout", (e) => { if (!e.relatedTarget && document.hasFocus()) noteFocus("none"); }, true);
addEventListener("focus", (e) => { if (e.target === window) note("window", "key"); });
addEventListener("blur", (e) => { if (e.target === window) note("window", "resign_key"); });
document.addEventListener("visibilitychange", () => note("window", document.hidden ? "hidden" : "visible"));
// Scroll events do not bubble, but the capture phase sees them all.
addEventListener("scroll", (e) => {
  const n = e.target === document ? document.scrollingElement : e.target;
  note("control", "scroll", { control: e.target === document ? "page" : n.id, value: [round(n.scrollLeft), round(n.scrollTop)] });
  placesSoon();
}, true);
const sizes = () => ({ inner: [innerWidth, innerHeight], outer: [outerWidth, outerHeight], scale: devicePixelRatio });
addEventListener("resize", () => { note("window", "resize", sizes()); placesSoon(); });
// Chromium in Wayland counts the shadow of its window at first, and takes it away later without a word.
let shape = `${outerWidth} ${outerHeight}`;
if (self === self.top) setInterval(() => { const now = `${outerWidth} ${outerHeight}`; if (now !== shape) { shape = now; placesSoon(); } }, 100);

/// An input that behaves like one from React: the state is the truth.
/// React remembers the last value that it knows. An "input" event that brings the same value is ignored,
/// so a script or a driver that writes .value directly changes the screen but not the state.
function controlled(id, accept) {
  const node = $(id), shown = $(`${id}-state`);
  const real = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value");
  let state = "", known = "";
  Object.defineProperty(node, "value", { configurable: true, get() { return real.get.call(this); }, set(v) { known = String(v); real.set.call(this, v); } });
  const render = () => { if (node.value !== state) node.value = state; known = state; shown.textContent = `State: ${state}`; };
  node.addEventListener("input", () => {
    const now = real.get.call(node);
    if (now === known) return;
    known = now; state = accept(now);
    render();
    note("control", "state", { control: id, value: state });
    look();
  });
  watch(node, () => real.get.call(node));
  render();
}

function mainPage() {
  const wanted = (query.get("page") || "all").split(",");
  for (const s of document.querySelectorAll("section")) if (!wanted.includes("all") && !wanted.includes(s.dataset.page)) s.remove();
  const on = (id, type, run) => $(id)?.addEventListener(type, run);

  // Buttons
  on("role-button", "keydown", (e) => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); e.target.click(); } });
  on("hover-box", "mouseenter", () => note("control", "enter", { control: "hover-box" }));
  on("hover-box", "mouseleave", () => note("control", "leave", { control: "hover-box" }));
  on("context-box", "contextmenu", (e) => {
    e.preventDefault();
    const m = $("context-menu"); m.hidden = false; m.style.left = `${e.pageX}px`; m.style.top = `${e.pageY}px`;
    note("menu", "open", { menu: "Context menu" });
  });
  addEventListener("click", (e) => {
    const m = $("context-menu"); if (!m || m.hidden) return;
    const pick = e.target.closest?.("[role=menuitem]"); m.hidden = true;
    if (pick) note("menu", "pick", { path: [pick.textContent] });
    note("menu", "close", { menu: "Context menu" });
  });
  on("show-later", "click", () => setTimeout(() => {
    if ($("late")) return;
    const b = document.createElement("button"); b.id = "late"; b.textContent = "Late"; $("late-place").append(b);
    note("control", "appear", { control: "late" }); placesSoon();
  }, Number(query.get("delay") || 2) * 1000));
  on("hang", "click", () => {
    const seconds = Math.min(Math.max(Number($("hang-seconds").value) || 0, 0), 600);
    note("app", "hang", { seconds });
    const end = performance.now() + seconds * 1000; while (performance.now() < end);
    note("app", "hang_end", { seconds });
  });
  on("show-alert", "click", () => { alert("Discard this bag?"); note("control", "answer", { control: "show-alert", value: "OK" }); });
  on("open-window", "click", () => window.open(`frame.html?app=${encodeURIComponent(app)}&frame=window`, "donor-window", "width=360,height=200"));

  // Fields
  for (const id of ["hang-seconds", "full-name", "passcode", "email", "amount", "search", "donation-date", "volume", "attach", "read-only", "disabled-field", "notes", "rh-factor", "bag-count", "rtl-field", "sleepy-name"]) {
    if ($(id)) watch($(id), () => $(id).value);
  }
  // stall=SECONDS: the page stops once in the middle of a long note, as a page with much work does.
  let stall = Number(query.get("stall")) || 0;
  $("notes")?.addEventListener("input", () => {
    if (!stall || $("notes").value.length < (Number(query.get("stall_at")) || 200)) return;
    const end = Date.now() + stall * 1000;
    stall = 0;
    while (Date.now() < end);
  });
  if ($("story")) watch($("story"), () => $("story").innerText.replace(/\n$/, ""));
  // A page that is busy when the keyboard comes loses the first letter, once.
  if ($("sleepy-name")) $("sleepy-name").addEventListener("beforeinput", (e) => { if (e.data) e.preventDefault(); }, { once: true });
  if ($("controlled-name")) { controlled("controlled-name", (v) => v); controlled("controlled-code", (v) => v.toUpperCase().slice(0, 6)); }

  // Choices
  if ($("refrigerated")) {
    watch($("refrigerated"), () => $("refrigerated").checked);
    watch($("blood-type"), () => document.querySelector("input[name=type]:checked").value);
    watch($("allergies"), () => [...$("allergies").selectedOptions].map((o) => o.value));
    const list = $("city-list"), open = (yes) => { list.hidden = !yes; $("city").setAttribute("aria-expanded", yes); placesSoon(); };
    for (const name of ["Austin", "Berlin", "Cairo", "Delhi", "Osaka"]) {
      const li = document.createElement("li"); li.id = `city-${name.toLowerCase()}`; li.role = "option"; li.textContent = name; li.setAttribute("aria-selected", name === "Austin");
      li.onclick = () => { $("city").textContent = name; for (const o of list.children) o.setAttribute("aria-selected", o === li); open(false); look(); };
      list.append(li);
    }
    $("city").onclick = () => open(list.hidden);
    watch($("city"), () => $("city").textContent);
  }

  // Letters: an open letter takes the place of the list
  if ($("letters")) {
    const open = (yes) => { $("letters").hidden = yes; $("letter").hidden = !yes; placesSoon(); };
    for (const n of $("letters").children) n.onclick = () => open(true);
    $("find-letter").onkeydown = (e) => { if (e.key === "Enter") open(true); };
    $("close-letter").onclick = () => open(false);
  }

  // Scroll
  if ($("tall")) {
    for (let i = 1; i <= 100; i++) { const p = document.createElement("p"); p.textContent = `Line ${i}`; $("tall").append(p); }
    for (let i = 1; i <= 40; i++) { const s = document.createElement("span"); s.textContent = `Column ${i}`; $("wide").firstElementChild.append(s); }
  }

  // Drag: two lists with the drag and drop of HTML, a file target, and a knob that follows the pointer
  if ($("shelf")) {
    const lists = { shelf: ["Bag A", "Bag B", "Bag C", "Bag D", "Bag E"], fridge: ["Bag Z"] };
    for (const [id, names] of Object.entries(lists)) {
      const ul = $(id);
      for (const name of names) {
        const li = document.createElement("li"); li.id = name.toLowerCase().replace(" ", "-"); li.textContent = name; li.draggable = true;
        li.ondragstart = (e) => { e.dataTransfer.setData("text/plain", li.id); e.dataTransfer.effectAllowed = "move"; note("control", "drag_start", { control: li.parentNode.id, value: [name], trusted: e.isTrusted }); };
        li.ondragend = (e) => note("control", "drag_end", { control: li.parentNode.id, value: e.dataTransfer.dropEffect === "none" ? "none" : "moved", trusted: e.isTrusted });
        ul.append(li);
      }
      ul.ondragover = (e) => e.preventDefault();
      ul.ondrop = (e) => {
        e.preventDefault();
        const li = $(e.dataTransfer.getData("text/plain")), from = li?.parentNode; if (!li || li.tagName !== "LI") return;
        const before = [...ul.children].find((o) => o !== li && e.clientY < o.getBoundingClientRect().top + o.offsetHeight / 2);
        ul.insertBefore(li, before ?? null);
        look();
        note("control", "drop", { control: id, value: li.textContent, from: from.id, row: [...ul.children].indexOf(li), trusted: e.isTrusted });
        placesSoon();
      };
      watch(ul, () => [...ul.children].map((o) => o.textContent));
    }
    const drop = $("file-drop");
    drop.ondragenter = (e) => { e.preventDefault(); note("control", "drag_enter", { control: "file-drop" }); };
    drop.ondragleave = () => note("control", "drag_leave", { control: "file-drop" });
    drop.ondragover = (e) => e.preventDefault();
    // A page never gets the folder of a file, only its name.
    drop.ondrop = (e) => { e.preventDefault(); note("control", "drop", { control: "file-drop", value: [...e.dataTransfer.files].map((f) => f.name), trusted: e.isTrusted }); };
    const knob = $("knob"); let grab = null;
    const move = (x) => { const v = Math.min(200, Math.max(0, Math.round(x))); knob.style.left = `${v}px`; knob.setAttribute("aria-valuenow", v); look(); };
    knob.onpointerdown = (e) => { knob.setPointerCapture(e.pointerId); grab = e.clientX - knob.offsetLeft; };
    knob.onpointermove = (e) => { if (grab !== null) move(e.clientX - grab); };
    knob.onpointerup = knob.onpointercancel = () => { grab = null; };
    knob.onkeydown = (e) => { const d = { ArrowRight: 10, ArrowLeft: -10 }[e.key]; if (d) move(knob.offsetLeft + d); };
    watch(knob, () => Number(knob.getAttribute("aria-valuenow")));
  }

  // Canvas: it has no elements inside, so only pixels can work here
  const canvas = $("canvas");
  if (canvas) {
    const g = canvas.getContext("2d");
    const spot = (e) => ({ local_x: round(e.offsetX), local_y: round(e.offsetY) });
    const own = (type, event, more) => canvas.addEventListener(type, (e) => note("control", event, { control: "canvas", ...more(e) }));
    own("mousedown", "down", (e) => { g.fillRect(e.offsetX - 3, e.offsetY - 3, 6, 6); return { ...spot(e), ...mouse(e) }; });
    own("mouseup", "up", (e) => ({ ...spot(e), ...mouse(e) }));
    own("mousemove", "move", (e) => ({ ...spot(e), ...pointer(e), buttons: heldButtons(e.buttons) }));
    own("wheel", "scroll", (e) => { e.preventDefault(); return { ...spot(e), dx: -e.deltaX, dy: -e.deltaY, ...pointer(e) }; });
    own("keydown", "key_down", key);
    own("keyup", "key_up", key);
  }

  // Frames: one from this site, and one from another site, which gets its own process in Chromium
  if ($("frame")) {
    const other = location.hostname === "localhost" ? "127.0.0.1" : "localhost";
    const where = (which) => `frame.html?app=${encodeURIComponent(app)}&frame=${which}`;
    $("frame").src = where("frame");
    $("cross-frame").src = `http://${other}:${location.port}/${where("cross")}`;
  }

  // Shadow DOM
  customElements.define("donor-card", class extends HTMLElement {
    connectedCallback() {
      this.attachShadow({ mode: "open" }).innerHTML = `<button id="shadow-donate">Shadow donate</button> <label>Shadow name <input id="shadow-name"></label>`;
      const f = this.shadowRoot.getElementById("shadow-name"); watch(f, () => f.value);
      // "change" stays inside a shadow root, so the page listens for it here.
      f.addEventListener("change", (e) => note("control", "commit", { control: f.id, value: f.value, trusted: e.isTrusted }));
    }
  });
}

function framePage() {
  const word = { frame: "Frame", cross: "Cross", window: "Window" }[frame] ?? "Frame", id = word.toLowerCase();
  $("frame-body").innerHTML = `<p><button id="${id}-donate">${word} donate</button></p><p><label>${word} name <input id="${id}-name"></label></p>`;
  watch($(`${id}-name`), () => $(`${id}-name`).value);
}

if ($("frame-body")) framePage(); else mainPage();
addEventListener("load", () => { note("app", "ready", { page: query.get("page") || "all", ...sizes() }); places(); });
