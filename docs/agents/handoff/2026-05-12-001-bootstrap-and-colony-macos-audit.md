# 2026-05-12-001: diorama bootstrap, plus a colony-on-macOS audit

## TL;DR

User wanted to run the colony game engine on Apple Silicon macOS. After hitting
a wall (macOS GL caps at 4.1, colony requires 4.3+ for SSBOs), we pivoted and
built **diorama**, a thin CL-to-three.js bridge that runs SBCL as the real
runtime and uses the browser purely as a renderer. Diorama is live at
github.com:shawwn/diorama (commit `8818ba3` on `main`).

## What was accomplished

### Part 1: trying to run colony on macOS arm64 (eventually abandoned)

Walked through a chain of setup blockers in `/Users/shawn/ml/colony`:

1. **Quicklisp not installed**; advised the standard
   `(quicklisp-quickstart:install)` + `(ql:add-to-init-file)` flow.
2. **cl-sdl2 lacked an aarch64-apple-darwin spec** in the 2023-10-21 Quicklisp
   dist, falling through to `c2ffi` (which Homebrew doesn't ship). Fix: cloned
   upstream `lispgames/cl-sdl2` to `~/ml/cl-sdl2` (which already ships
   `SDL2.aarch64-apple-darwin9.spec`) and symlinked it into
   `~/quicklisp/local-projects/cl-sdl2`. Then `rm -rf ~/.cache/common-lisp/*`
   so the stale FASLs from the failed compile don't get reused.
3. **SBCL macOS FP traps**: `FLOATING-POINT-INVALID-OPERATION` on engine startup.
   Mitigation: `(sb-int:set-floating-point-modes :traps nil)` before
   `colony:start`.
4. **GL 4.3 context request fails**: `Failed creating OpenGL context at version
   requested`. This is the actual wall: macOS Intel and Apple Silicon both cap
   at OpenGL 4.1 (Apple deprecated GL in 2018, never updated). The engine
   defaults to 4.3 in `src/core-early/config.lisp:64` and the per-shader default
   in `support/vshadow/src/glsl.lisp:29` is GLSL `:430`.
5. **Feature audit**: SSBOs are heavily used (`src/components/sprite.lisp`,
   `support/vumbra/src/sprite.lisp` uses `:ssbo :std-430`); compute shaders,
   debug output, and DSA are NOT used. SSBOs have no path on macOS GL, so the
   sprite system (and protect-the-planets, which depends on it) is dead on this
   platform without restructuring.

Conclusion: shader-art and gltf examples might run with three patches (drop
`:opengl-version` to `"4.1"`, drop `define-shader` default to `:410`, stub the
sprite component). User chose to pivot instead. **No colony source was modified.**

### Part 2: built diorama from scratch at `/Users/shawn/ml/diorama`

Created a new project: SBCL acts as authoritative scene store; browser is a
thin three.js renderer connected over a localhost WebSocket. Single port serves
both the static frontend and the `/ws` upgrade.

Layout:

```
diorama/
├── diorama.asd
├── src/{package,json,scene,server,api}.lisp
├── web/{index.html,diorama.js}
└── examples/spin.lisp
```

Public API (all exported from `:diorama`):

- `start &key host port` (default `127.0.0.1:7654`)
- `stop`, `running-p`
- `add id &rest props`, `update id &rest props`, `remove-object id`, `clear`
- `snapshot`

Recognized props: `:geometry` (box/sphere/plane/cylinder/cone/torus),
`:material` (standard/basic/phong/normal), `:color`, `:position`, `:rotation`
(radians, XYZ Euler), `:scale` (number or 3-list), `:visible`. Unknown props
are forwarded verbatim to the browser; extend `web/diorama.js`'s
`applyTransform` / `makeGeometry` / `makeMaterial` to make them visible.

Wire protocol: JSON messages over `/ws` with an `op` field of one of
`snapshot`, `add`, `update`, `remove`, `clear`. Server pushes a `snapshot` to
every newly-connected client (so reloading the browser fully recovers state).

Example `examples/spin.lisp` shows the intended idiom: animation runs on a
`bordeaux-threads` background thread, so the REPL stays interactive for ad-hoc
mutations while the loop runs. `(diorama-spin:run)` is idempotent (calls
`stop` internally before spawning a new thread).

### Part 3: tooling preference

User dislikes em-dashes and en-dashes in prose. Saved to
`~/.claude/CLAUDE.md` (global, not project-scoped):

> Never use em-dashes ("—") or en-dashes ("–") in user-facing text. Use parens,
> semicolons, colons, or commas instead.

A duplicate project-scoped memory under
`~/.claude/projects/-Users-shawn-ml-colony/memory/` was created and then
removed once the global rule was in place.

## Key decisions

- **Pivot away from colony on macOS**, rather than patch around GL 4.3. The
  audit makes clear the sprite system can't work, so even with patches you'd
  only get the non-sprite demos running, and the user wanted a path that didn't
  fight Apple's GL deprecation forever.
- **SBCL as the real runtime, browser as renderer**, rather than compile CL to
  JS via Parenscript/JSCL. Trade-off: keeps SBCL's strengths (threads, REPL,
  full CL runtime); cost is one localhost WebSocket roundtrip per update, fine
  at the scale this is for.
- **Hand-rolled JSON encoder** (`src/json.lisp`) instead of pulling in
  yason/jzon. The protocol is small enough that one file of code with no
  external dependency cost was a clearer win than fighting library quirks
  (yason's nil/list ambiguity, jzon's `stringify` ergonomics).
- **Hunchensocket via multiple inheritance** with `easy-acceptor`. Hunchensocket's
  `websocket-acceptor` extends plain `hunchentoot:acceptor` (not
  `easy-acceptor`), so it never consults `*dispatch-table*` on its own. The
  fix is `(defclass diorama-acceptor (hunchensocket:websocket-acceptor
  hunchentoot:easy-acceptor) ())`, which lets one port serve both `/ws` and
  static files. Worth noting if you ever add HTTP routes.
- **Explicit `/` dispatcher** for `index.html`. Hunchentoot's folder dispatcher
  does NOT auto-serve `index.html` for bare directory requests; an explicit
  regex dispatcher matches `^/$` and calls `handle-static-file`.
- **`define-shader` is at `:430` in colony**, so even a non-SSBO shader would
  fail to compile on macOS purely on the `#version 430` directive (macOS tops
  out at GLSL 4.10). Any future "run colony on macOS" attempt has to patch
  both the GL context request AND the GLSL version default.

## Important context for future sessions

### Repo / branch state

- **diorama**: github `git@github.com:shawwn/diorama.git`, branch `main`,
  latest `8818ba3` ("Add README and spinning cube example"). Pushed. Three
  commits total. Symlinked into `~/quicklisp/local-projects/diorama` so
  `(ql:quickload :diorama)` works.
- **colony**: working tree clean at session start; **untouched** during this
  session. Symlinked at `~/quicklisp/local-projects/colony`. Default branch is
  `develop`.
- **cl-sdl2 fork**: cloned at `~/ml/cl-sdl2` from `lispgames/cl-sdl2`,
  unmodified. Symlinked at `~/quicklisp/local-projects/cl-sdl2`. Used to
  override the stale Quicklisp dist's missing arm64 spec.

### Local-projects layout

```
~/quicklisp/local-projects/
├── cl-sdl2  -> /Users/shawn/ml/cl-sdl2     (newer, has arm64 darwin spec)
├── colony   -> /Users/shawn/ml/colony
└── diorama  -> /Users/shawn/ml/diorama
```

### Known pre-existing failures on this machine

- **colony does NOT run on macOS** because of GL 4.3 / SSBO requirements. See
  audit above. Estimated effort to get the non-sprite examples working: small
  (three localized patches). Effort to get sprite/PTP working: large (porting
  the sprite uniform path off SSBOs).
- **`~/.cache/common-lisp/`** may contain stale FASLs from the first failed
  cl-sdl2 build. If anything weird happens after dist swaps, nuke that dir.
- **SBCL needs `--dynamic-space-size 24000`** for colony per its README; not
  needed for diorama.

### Running diorama

```sh
sbcl
```

```lisp
(ql:register-local-projects)
(ql:quickload :diorama)
(diorama:start)                            ; http://127.0.0.1:7654
(load "/Users/shawn/ml/diorama/examples/spin.lisp")
(diorama-spin:run)                         ; spawns animation on bg thread
;; REPL stays usable; keep adding/updating objects live
```

### Things explicitly NOT done

- **No changes to colony source.** All patches discussed were proposals;
  nothing was modified.
- **No tests for diorama yet.** Project is minimal first-cut; no test system
  in the asd. Ship without unless asked.
- **No CI / Github Actions.** Repo is plain main branch with no automation.
- **WebGPU not used.** three.js was chosen for ubiquity. WebGPU would be the
  way to get SSBO equivalents in-browser later if the user ever wants to port
  more of colony's design.
- **No client to server messages.** `text-message-received` method exists but
  is a no-op; that's the wire-in point for picks/clicks/keys from the browser
  back to CL if needed.

### Style rules in effect (from ~/.claude/CLAUDE.md)

- No "Co-authored-by" lines on commits.
- No em-dashes ("—") or en-dashes ("–") in user-facing text. Use parens,
  semicolons, colons, or commas instead. (This rule landed during the session.)
