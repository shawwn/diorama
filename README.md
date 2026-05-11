# diorama

A thin WebSocket bridge from Common Lisp to [three.js](https://threejs.org/).
SBCL holds the scene; the browser draws it. You drive everything from a live REPL
(add objects, move them, animate them) and the browser updates in real time.

```
┌────────────┐      JSON over WebSocket     ┌────────────────┐
│  SBCL      │  ───────────────────────────▶│  browser       │
│  scene     │       add / update /          │  three.js      │
│  store     │       remove / snapshot       │  scene-graph   │
└────────────┘                               └────────────────┘
```

## Install

Quicklisp finds projects under `~/quicklisp/local-projects/`. Symlink the repo:

```sh
ln -s /path/to/diorama ~/quicklisp/local-projects/diorama
```

Then in a REPL:

```lisp
(ql:register-local-projects)
(ql:quickload :diorama)
(diorama:start)
;; -> diorama listening on http://127.0.0.1:7654/
```

Open <http://127.0.0.1:7654/>. The HUD in the top-left will flip from "connecting…"
to "connected" once the page is up. The REPL prompt stays available; the server
runs in its own thread.

## Hello, cube

```lisp
(diorama:add "cube"
             :geometry :box
             :color "#ff8800"
             :position '(0 0 0))

(diorama:update "cube" :rotation '(0 0.5 0))

(diorama:remove-object "cube")
(diorama:clear)
(diorama:stop)
```

## Example: spinning cube next to a sphere

The example builds a small scene and animates the cube on a background thread,
so your REPL stays interactive while it runs.

```lisp
(load "/path/to/diorama/examples/spin.lisp")
(diorama-spin:run)         ; cube starts rotating; REPL prompt returns immediately
```

With the spin loop running, you can keep poking at the scene live:

```lisp
;; Drop in more objects while the cube spins:
(diorama:add "torus"
             :geometry :torus
             :material :normal
             :position '(0 1.5 0))

;; Move the sphere over to the side:
(diorama:update "ball" :position '(2 0 -0.5))

;; Recolor the cube without stopping its animation
;; (the spin loop only writes :rotation, so :color sticks):
(diorama:update "cube" :color "#22ff88")

;; Spawn a row of little spheres:
(loop for i from 0 below 8 do
      (diorama:add (format nil "tiny-~d" i)
                   :geometry :sphere
                   :color "#ffffff"
                   :position (list (+ -3.5 i) -0.4 -2)
                   :scale 0.15))

(diorama-spin:stop)        ; halt animation; scene stays put
(diorama:clear)            ; or wipe everything
```

Tip: leave the browser window open and reload the page anytime. When a new client
connects, the server sends it a full snapshot, so it reconstructs whatever's
currently in the scene.

## API

| Form | Effect |
| --- | --- |
| `(diorama:start &key host port)` | Start HTTP + WebSocket server (default `127.0.0.1:7654`). |
| `(diorama:stop)` | Shut the server down. |
| `(diorama:running-p)` | Predicate. |
| `(diorama:add id &rest props)` | Add or replace an object. `id` is a string or symbol. |
| `(diorama:update id &rest props)` | Merge props into an existing object (creates it if absent). |
| `(diorama:remove-object id)` | Remove one object. |
| `(diorama:clear)` | Remove everything. |
| `(diorama:snapshot)` | Read-only list of all objects (for inspection from CL). |

Recognized props on `add` / `update`:

| Key | Values |
| --- | --- |
| `:geometry` | `:box` `:sphere` `:plane` `:cylinder` `:cone` `:torus` |
| `:material` | `:standard` `:basic` `:phong` `:normal` |
| `:color`    | CSS color string (`"#ff8800"`, `"red"`, …) |
| `:position` | `(x y z)` |
| `:rotation` | `(rx ry rz)` in radians, XYZ-Euler |
| `:scale`    | number or `(sx sy sz)` |
| `:visible`  | `t` / `:false` |

Unknown props are forwarded to the browser as-is. To make them do something, add
a case in `web/diorama.js`'s `applyTransform` / `makeGeometry` / `makeMaterial`.

## Wire protocol

Every message is a single JSON object on the WebSocket at `/ws`:

```json
{ "op": "snapshot", "objects": [ {"id": "cube", "geometry": "box", ...}, ... ] }
{ "op": "add",      "id": "cube", "geometry": "box", "color": "#ff8800", ... }
{ "op": "update",   "id": "cube", "rotation": [0, 1.5, 0] }
{ "op": "remove",   "id": "cube" }
{ "op": "clear" }
```

The server sends a `snapshot` to every newly-connected client. After that, every
mutation broadcasts a single message to all clients.

## Layout

```
diorama/
├── diorama.asd
├── src/
│   ├── package.lisp     ; exports
│   ├── json.lisp        ; hand-rolled encoder (plist -> object, list -> array)
│   ├── scene.lisp       ; id -> plist store, locked
│   ├── server.lisp      ; Hunchensocket on /ws; static files on /
│   └── api.lisp         ; add / update / remove-object / clear
├── web/
│   ├── index.html
│   └── diorama.js       ; three.js renderer + reconnecting WS client
└── examples/
    └── spin.lisp
```

## What it is and isn't

It's a productivity tool: scene-graph manipulation from a live REPL with a real-time
3D view. Realistic for turn-based games, simulations, art toys, scientific viz,
debug visualizers for other systems; anywhere you want "Lisp drives, three.js draws"
and you can tolerate localhost-WebSocket latency (sub-millisecond, well under a frame).

It's not realistic for input-twitchy or particle-heavy real-time games: every
browser input would gain a JS→CL roundtrip, and tens of thousands of dynamic
objects per frame will spend more time in JSON than in rendering. For those, move
the inner loop into the browser (Parenscript-compiled CL, say) and use the bridge
only for higher-level world-state events.

## License

MIT.
