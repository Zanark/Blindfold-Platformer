"""Qualify L01 in a fresh, already byte-compared Godot Web extraction.

Run from the checkout: python -B tools\\verify_alpha_web.py --web-root
AlphaBuilds\\<id>\\verify --evidence-dir AlphaBuilds\\<id>\\browser-smoke

Add --ui to also qualify native menus, progress, and the CRT picture and
pointer map at portrait and compact landscape sizes. It can run with --pair.

The only page-side reads are DOM geometry and the game's passive alphaState
presentation snapshot. It carries phase/room/pause/tick, focus, held/aim,
placement/launch readbacks (including event ticks when present), and viewport,
stage, and button bounds. The UI snapshot also describes the active screen,
enabled targets, pace/motion/CRT preferences, tube geometry and guard, and earned
clears. All gameplay and menu input goes through the browser.
"""

import argparse
import cmath
from contextlib import closing, contextmanager
from datetime import datetime, timezone
import hashlib
from html import escape
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
from itertools import combinations, product
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import stat
import sys
from threading import Thread
from time import monotonic
from urllib.parse import urlsplit


ROOT = Path(__file__).resolve().parents[1]
RACK = (72, 56)
CATCH = (112, 104)
LEFT_EDGE = (4, 90)
EXIT = (304, 112)
CRT_GEOMETRY = (0.030, 0.050, 0.085, 0.020)
CRT_GUARD = (10, 8)
MIME = {
    "index.html": "text/html",
    "index.js": "text/javascript",
    "index.wasm": "application/wasm",
    "index.pck": "application/octet-stream",
    "index.png": "image/png",
    "index.icon.png": "image/png",
    "index.apple-touch-icon.png": "image/png",
    "index.audio.worklet.js": "text/javascript",
    "index.audio.position.worklet.js": "text/javascript",
    "GODOT-LICENSE.txt": "text/plain",
    "GODOT-COPYRIGHT.txt": "text/plain",
}
REQUIRED = ("index.html", "index.js", "index.wasm", "index.pck", "index.png")
CASES = (
    "desktop-cold-load",
    "mouse-go-miss-retry",
    "mouse-release-drag",
    "mouse-two-taps",
    "keyboard-placement",
    "rejected-and-cancelled-drop",
    "blur-held-resume",
    "reflow-held-resume",
    "portrait-touch-multi-input",
    "network-and-payload",
)
PAIR_CASES = (
    "pair-l04-transfer",
    "pair-l05-automatic-delivery",
    "pair-l06-early-filed-miss",
    "pair-l06-late-delivery",
    "pair-l06-reclaim",
    "pair-l06-freehand",
)
UI_CASES = (
    "ui-title-and-room-locks",
    "ui-title-settings",
    "ui-visible-miss-and-retry",
    "ui-portrait-crt-stage-and-pointer",
    "ui-compact-resize-and-focus",
    "ui-crt-stage-only",
    "ui-paused-pace-and-resume",
    "ui-earned-unlock-and-replay",
    "ui-compact-crt-pointer",
    "ui-crt-native-slot-mask",
)

READ_CANVAS = """() => {
    const canvas = document.getElementById("canvas");
    const rect = canvas?.getBoundingClientRect();
    const notice = document.getElementById("status-notice");
    const status = document.getElementById("status");
    return {
        raw: canvas?.dataset.alphaState ?? null,
        canvas: rect ? [rect.x, rect.y, rect.width, rect.height] : null,
        backing: canvas ? [canvas.width, canvas.height] : null,
        viewport: [innerWidth, innerHeight],
        dpr: devicePixelRatio,
        zoom: visualViewport?.scale ?? 1,
        touchPoints: navigator.maxTouchPoints,
        visible: document.visibilityState === "visible",
        focused: document.hasFocus(),
        isolated: crossOriginIsolated,
        loading: status ? getComputedStyle(status).display !== "none" : false,
        notice: notice && getComputedStyle(notice).display !== "none"
            ? notice.textContent.trim() : "",
    };
}"""


class Blocked(RuntimeError):
    """A prerequisite for running or observing the smoke is unavailable."""


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def ordinary_path(path):
    path = path.absolute()
    for item in (path, *path.parents):
        try:
            info = item.lstat()
        except FileNotFoundError:
            continue
        if stat.S_ISLNK(info.st_mode) or (
            getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT
        ):
            raise Blocked(f"Links and reparse points are not allowed: {item}")
    return path.resolve()


def inventory(root):
    if not root.is_dir():
        raise Blocked(f"Extracted --web-root does not exist: {root}")
    entries = sorted(root.iterdir(), key=lambda entry: entry.name)
    if any(entry.name not in MIME or not ordinary_path(entry).is_file() for entry in entries):
        raise Blocked("--web-root must contain only the flat stock Web export and named Godot notices")
    result = {}
    for entry in entries:
        with entry.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
            size = os.fstat(stream.fileno()).st_size
        require(size > 0, f"Empty payload file: {entry.name}")
        result[entry.name] = {"bytes": size, "sha256": digest}
    missing = set(REQUIRED) - result.keys()
    require(not missing, f"Missing export files: {sorted(missing)}")
    html = (root / "index.html").read_text(encoding="utf-8")
    require(re.search(r"\bconst\s+GODOT_THREADS_ENABLED\s*=\s*false\s*;", html),
            "index.html does not declare the stock single-thread Godot shell")
    return result


@contextmanager
def payload_server(root, assets):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def serve(self, send_body):
            path = urlsplit(self.path).path
            name = path.removeprefix("/")
            if not path.startswith("/") or name not in assets:
                self.send_error(404)
                return
            try:
                stream = ordinary_path(root / name).open("rb")
            except (Blocked, OSError):
                self.send_error(404)
                return
            with stream:
                self.send_response(200)
                self.send_header("Content-Type", MIME[name])
                self.send_header("Content-Length", str(os.fstat(stream.fileno()).st_size))
                self.send_header("Cache-Control", "no-store")
                self.send_header("X-Content-Type-Options", "nosniff")
                self.end_headers()
                if send_body:
                    shutil.copyfileobj(stream, self.wfile)

        def do_GET(self):
            self.serve(True)

        def do_HEAD(self):
            self.serve(False)

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        worker = Thread(target=server.serve_forever, kwargs={"poll_interval": 0.1})
        worker.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            worker.join()


@contextmanager
def browser_workspace(path):
    path.mkdir()
    keys = ("TEMP", "TMP", "TMPDIR")
    previous = {key: os.environ.get(key) for key in keys}
    os.environ.update(dict.fromkeys(keys, str(path)))
    try:
        yield
    finally:
        for key, value in previous.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        shutil.rmtree(path)


def fit_stage(canvas, world, cabinet):
    """Expected physical picture, independent of the reported stage."""
    x, y, w, h = canvas
    world_w, world_h = world
    per_line = min(5, math.floor((min(w, h) + 8) / 56))
    require(per_line > 0, "Viewport has no room for controls")
    rail = 56 * math.ceil(5 / per_line)
    reserved_h = world_h + 32
    if w > h:
        extra = min(88, max(0, (w - 620) * 0.18)) if cabinet and per_line == 5 and h >= 320 else 0
        left = rail + (14 if cabinet else 0)
        usable_w = w - 2 * left - extra
        scale = min(usable_w / world_w, (h - (24 if cabinet else 0)) / reserved_h)
        sx = x + left + (usable_w - world_w * scale) / 2
    else:
        scale = min((w - (16 if cabinet else 0)) / world_w, (h - 2 * rail) / reserved_h)
        sx = x + (w - world_w * scale) / 2
    require(scale > 0, "Viewport has no room for the stage")
    sw, sh = world_w * scale, world_h * scale
    return [sx, y + (h - sh) / 2, sw, sh]


def tube_gain(p, geometry):
    bend_x, bend_y, _, inset = geometry
    edges = (1 - inset - bend_x * p[1] ** 2, 1 - inset - bend_y * p[0] ** 2)
    return tuple(1 + (1 / edge - 1) * abs(value) ** 6 for edge, value in zip(edges, p))


def display_point(stage, world, point, geometry, guard):
    half = tuple(side / 2 for side in world)
    extent = tuple(h + g for h, g in zip(half, guard))
    q = tuple((value - h) / e for value, h, e in zip(point, half, extent))
    p = q
    if geometry is not None:
        # Solve q = p * gain(p). The authored profile is near identity over the
        # visible screen and its small touch-clearance extension.
        for _ in range(60):
            estimate = tuple(value / gain for value, gain in zip(q, tube_gain(p, geometry)))
            if math.dist(p, estimate) < 1e-10:
                p = estimate
                break
            p = estimate
        else:
            raise AssertionError(f"Could not invert tube geometry for world aim {point}")
    return tuple(o + (value + 1) * s / 2 for o, s, value in zip(stage[:2], stage[2:], p))


def display_sample(stage, world, point, geometry=None, guard=(0, 0), lift=0):
    """Return a CSS event sample and its independently predicted integer world aim."""
    origin, size = stage[:2], stage[2:]
    half = tuple(side / 2 for side in world)
    extent = tuple(h + g for h, g in zip(half, guard))
    intended = display_point(stage, world, (point[0], point[1] + lift), geometry, guard)

    def aim(css):
        pp = tuple(2 * (value - o) / s - 1 for value, o, s in zip(css, origin, size))
        gains = tube_gain(pp, geometry) if geometry is not None else (1, 1)
        mapped = (h + value * gain * e for h, value, gain, e in zip(half, pp, gains, extent))
        return tuple(math.floor(value - offset + 0.5) for value, offset in zip(mapped, (0, lift)))

    # Browser/Godot may quantize CSS input. Check adjacent integer samples
    # rather than silently accepting a one-world-pixel error after reflow.
    candidates = sorted(product(*(range(math.floor(v), math.ceil(v) + 1) for v in intended)),
                        key=lambda candidate: math.dist(intended, candidate))
    for css in candidates:
        if aim(css) == point:
            return css, point
    css = candidates[0]
    return css, aim(css)


def pixel_rect(rect, ratio):
    x, y, w, h = rect
    return tuple(round(value * ratio) for value in (x, y, x + w, y + h))


def picture_edges(picture, bed):
    width, height = picture.size
    px = picture.load()
    result = []
    for band in (0.03, 0.20, 0.50, 0.80, 0.97):
        y = round((height - 1) * band)
        row = [max(abs(a - b) for a, b in zip(px[x, y], bed)) >= 8 for x in range(width)]
        require(any(row), f"No picture at glass band {band:.0%}")
        result.append((row.index(True), row[::-1].index(True)))
    return result


def mask_signature(picture):
    """Measure separate RGB phases and the staggered slot carrier at backing-pixel scale."""
    width, height = picture.size
    px = picture.load()

    def coefficient(period_x, period_y=None):
        x_wave = [cmath.exp(-math.tau * 1j * x / period_x) for x in range(width)]
        y_wave = [cmath.exp(-math.tau * 1j * y / period_y) if period_y else 1 for y in range(height)]
        sums = [0j, 0j, 0j]
        for y, wy in enumerate(y_wave):
            for x, wx in enumerate(x_wave):
                for channel, value in enumerate(px[x, y]):
                    sums[channel] += wx * wy * value
        return [total / (width * height) for total in sums]

    triad = coefficient(5)
    slot = coefficient(10, 6)
    amplitudes = [round(abs(value), 3) for value in triad]
    separations = [abs(math.remainder(cmath.phase(a) - cmath.phase(b), math.tau))
                   for a, b in combinations(triad, 2)]
    return {
        "rgb_5px_amplitude": amplitudes,
        "min_rgb_phase_separation_rad": round(min(separations), 3) if min(amplitudes) else None,
        "slot_10x6_amplitude": [round(abs(value), 3) for value in slot],
    }


class Probe:
    def __init__(self, browser, viewport, dpr, mobile, origin, output, report, world, image, *,
                 context_name=None):
        self.origin = origin
        self.output = output
        self.report = report
        self.world = world
        self.image = image
        self.last = {}
        self.started = monotonic()
        self.expected_viewport = viewport
        self.expected_dpr = dpr
        self.context = browser.new_context(
            viewport=viewport, device_scale_factor=dpr, is_mobile=mobile, has_touch=mobile,
            service_workers="block", accept_downloads=False,
            reduced_motion="reduce" if mobile else "no-preference",
        )
        self.network = {"responses": {}, "problems": [], "console": []}
        report["contexts"][context_name or ("portrait" if mobile else "desktop")] = self.network
        try:
            self.context.route("**/*", self.route)
            self.context.route_web_socket("**/*", self.reject_socket)
            self.context.on("response", self.response)
            self.context.on("requestfailed", lambda request: self.problem(
                f"{request.failure}: {request.url}"
            ))
            self.page = self.context.new_page()
            self.page.set_default_timeout(5000)
            self.page.on("pageerror", lambda error: self.problem(f"page error: {error}"))
            self.page.on("crash", lambda _: self.problem("Browser page crashed"))
            self.page.on("console", self.console)
            self.cdp = self.context.new_cdp_session(self.page)
            # Playwright emulates focus by default; measure real tab blur/visibility.
            self.cdp.send("Emulation.setFocusEmulationEnabled", {"enabled": False})
            if mobile:
                self.cdp.send("Emulation.setTouchEmulationEnabled",
                              {"enabled": True, "maxTouchPoints": 5})
        except BaseException:
            self.context.close()
            raise

    def close(self):
        self.context.close()

    def problem(self, message):
        if len(self.network["problems"]) < 30:
            self.network["problems"].append(str(message)[:600])

    def route(self, route):
        url = route.request.url
        if url.startswith(f"{self.origin}/") and route.request.method in ("GET", "HEAD"):
            route.continue_()
        else:
            self.problem(f"Blocked off-payload request: {route.request.method} {url}")
            route.abort()

    def reject_socket(self, socket):
        self.problem(f"Blocked WebSocket: {socket.url}")
        socket.close()

    def response(self, response):
        name = urlsplit(response.url).path.removeprefix("/")
        if name in MIME:
            self.network["responses"][name] = {
                "status": response.status,
                "type": response.headers.get("content-type", "").split(";")[0],
            }
        if response.status >= 400:
            self.problem(f"HTTP {response.status}: {response.url}")

    def console(self, message):
        if message.type in ("warning", "error") and len(self.network["console"]) < 30:
            self.network["console"].append({"type": message.type, "text": message.text[:600]})
        if message.type == "error" or (
            message.type == "warning"
            and re.search(r"context lost|sharedarraybuffer|cross-origin isolation", message.text, re.I)
        ):
            self.problem(f"Console {message.type}: {message.text}")

    def sample(self):
        self.last = self.page.evaluate(READ_CANVAS)
        raw = self.last.pop("raw")
        self.last["state"] = json.loads(raw) if raw is not None else {}
        require(isinstance(self.state, dict), "The canvas snapshot must be a JSON object")
        if ("features required to run Godot projects on the Web are missing" in self.last["notice"]
                and re.search(r"WebGL\s*2", self.last["notice"], re.I)):
            raise Blocked(f"Browser has no WebGL 2 support: {self.last['notice']}")
        require(not self.last["notice"], f"Godot startup notice: {self.last['notice']}")
        return self.state

    @property
    def state(self):
        return self.last.get("state", {})

    def wait(self, name, predicate, seconds=4):
        deadline = min(monotonic() + seconds, self.started + 135)
        while monotonic() < deadline:
            if predicate(self.sample()):
                return self.state
            if self.network["problems"]:
                raise AssertionError(f"Browser errors: {self.network['problems']}")
            self.page.wait_for_timeout(35)
        raise AssertionError(f"Timed out waiting for {name}; last state: {self.state}")

    def match(self, **expected):
        names = ", ".join(f"{key}={value!r}" for key, value in expected.items())
        return self.wait(names, lambda state: all(key in state and state[key] == value
                                                  for key, value in expected.items()))

    def photograph(self, label, stage=None, *, scale="css"):
        file = self.output / f"{label}.png"
        rendered = self.page.screenshot(path=file, scale=scale, timeout=5000)
        entry = self.report["screenshots"][label] = {"file": file.name, "observation": self.last}
        if stage or scale == "device":
            with self.image.open(BytesIO(rendered)) as image:
                ratio = self.last["dpr"] if scale == "device" else 1
                if scale == "device":
                    expected = [round(side * ratio) for side in self.last["viewport"]]
                    entry["pixels"] = list(image.size)
                    require(entry["pixels"] == expected,
                            f"Expected a {expected} device-pixel screenshot, saw {image.size}")
                if stage:
                    sample = image.crop(pixel_rect(stage, ratio))
                    require(len(sample.resize((40, 23)).getcolors(920)) > 8,
                            "Visible stage crop appears blank or unrendered")
        return file

    def check(self, name, operation):
        started = monotonic()
        try:
            details = operation()
            require(not self.network["problems"], f"Browser errors: {self.network['problems']}")
        except Exception as error:
            self.report["cases"][name] = {
                "status": "BLOCKED" if isinstance(error, Blocked) else "FAIL",
                "error": str(error),
                "observation": self.last,
            }
            try:
                scale = "device" if self.expected_dpr > 1 else "css"
                self.photograph(f"failed-{name}", scale=scale)
            except Exception:
                pass
            raise
        self.report["cases"][name] = {
            "status": "PASS", "seconds": round(monotonic() - started, 3),
            "observed": details if details is not None else self.state,
        }

    def css_rect(self, rect):
        cx, cy, cw, ch = self.last["canvas"]
        vw, vh = self.state["viewport"]
        x, y, w, h = rect
        return [cx + x * cw / vw, cy + y * ch / vh, w * cw / vw, h * ch / vh]

    def geometry(self):
        canvas = self.last["canvas"]
        vw, vh = self.last["viewport"]
        require([vw, vh] == [self.expected_viewport["width"], self.expected_viewport["height"]],
                f"Expected CSS viewport {self.expected_viewport}, saw {vw}x{vh}")
        require(self.last["dpr"] == self.expected_dpr, f"Unexpected DPR: {self.last['dpr']}")
        require(abs(self.last["zoom"] - 1) <= 0.01, f"Unexpected page scale: {self.last['zoom']}")
        require(canvas and all(abs(a - b) <= 1 for a, b in zip(canvas, [0, 0, vw, vh])),
                f"The Godot canvas does not occupy its viewport: {canvas}")
        actual = self.css_rect(self.state["stage"])
        expected = fit_stage(canvas, self.world, "crt_geometry" in self.state)
        require(all(abs(a - b) <= 1.5 for a, b in zip(actual, expected)),
                f"Expected stage {expected} in CSS pixels, saw {actual}")
        return actual

    def pointer_sample(self, point, *, lift=0):
        stage = self.geometry()
        if self.state.get("crt_enabled") and "crt_geometry" in self.state:
            return display_sample(stage, self.world, point, self.state["crt_geometry"],
                                  self.state["crt_guard"], lift)
        return display_sample(stage, self.world, point, lift=lift)

    def world_point(self, point, *, lift=0):
        css, aim = self.pointer_sample(point, lift=lift)
        require(aim == point, f"CSS sample {css} represents world {aim}, not requested {point}")
        return css

    def target(self, name):
        x, y, w, h = self.css_rect(self.state["buttons"][name])
        cx, cy, cw, ch = self.last["canvas"]
        require(w > 0 and h > 0 and cx - 1 <= x <= x + w <= cx + cw + 1
                and cy - 1 <= y <= y + h <= cy + ch + 1, f"Clipped {name} target: {[x, y, w, h]}")
        return (x + w / 2, y + h / 2)

    def rails(self):
        x, y, w, h = self.geometry()
        action = "resume" if self.state.get("pause") == "resume" else "go"
        shelf, action_center = self.target("b1"), self.target(action)
        for key in ("b1", action):
            require(min(self.css_rect(self.state["buttons"][key])[2:]) >= 48 - 0.001,
                    f"{key} hit area is smaller than the 48 CSS px rail contract")
        vw, vh = self.last["viewport"]
        if vw > vh:
            require(shelf[0] < x < x + w < action_center[0], "Landscape shelf/actions are not left/right")
        else:
            require(action_center[1] < y < y + h < shelf[1], "Portrait actions/shelf are not above/below")

    def open_title(self, touch):
        start = monotonic()
        self.page.bring_to_front()
        response = self.page.goto(f"{self.origin}/index.html", wait_until="load", timeout=22000)
        require(response and response.status == 200 and self.page.url == f"{self.origin}/index.html",
                "Expected a direct HTTP 200 navigation to the extracted index.html")
        try:
            self.wait("visible title", lambda s: s.get("phase") == "title" and not self.last["loading"],
                      seconds=22)
        except AssertionError:
            if not self.last.get("loading") and not self.last.get("notice") and not self.state:
                raise Blocked("Godot shell loaded without the read-only canvas.dataset.alphaState")
            raise
        require(not self.last["isolated"], "Unexpected dependency on a cross-origin isolated host")
        if "heading" in self.state:
            require(self.state["heading"] == "One Step Left", "The playtest title is not visible")
        if "reduced_motion" in self.state:
            require(self.state["reduced_motion"] is touch, "The browser motion preference was ignored")
        self.check_network()
        return start

    def load(self, touch=False):
        start = self.open_title(touch)
        title_seconds = monotonic() - start
        self.photograph("portrait-title" if touch else "desktop-title")
        if touch:
            require(self.last["touchPoints"] >= 2, "Portrait browser context lacks multitouch emulation")
            self.page.touchscreen.tap(*self.target("play"))
        else:
            for _ in range(5):
                if self.state.get("focus") == "play":
                    break
                self.page.keyboard.press("Tab")
                self.page.wait_for_timeout(50)
                self.sample()
            require(self.state.get("focus") == "play", "Tab did not reach visible title Play")
            self.page.keyboard.press("Enter")
        self.ready()
        stage_seconds = monotonic() - start
        self.rails()
        self.photograph("portrait-ready" if touch else "desktop-ready", self.geometry())
        return {
            "visible_title_seconds": round(title_seconds, 3),
            "visible_stage_seconds": round(stage_seconds, 3),
            "stage_css": self.geometry(), "dpr": self.last["dpr"],
        }

    def ready(self, room="L01"):
        expected = {
            "room": room, "phase": "ready", "pause": None, "tick": 0,
            "held": None, "placements": 0, "launches": 0, "focus": "stage",
        }
        self.match(**expected)
        self.page.wait_for_timeout(300)
        state = self.sample()
        require(all(state.get(key) == value for key, value in expected.items())
                and state.get("b1_state") == "rack",
                f"Ready {room} was not stationary with its rack supply: {state}")

    def button(self, name, touch=False):
        point = self.target(name)
        if touch:
            self.page.touchscreen.tap(*point)
        else:
            self.page.mouse.click(*point)

    def replay(self, touch=False, room="L01"):
        self.button("replay", touch)
        self.ready(room)

    def advance(self, room):
        if "next" not in self.state["buttons"]:
            raise Blocked(f"This candidate has no visible Next to {room}")
        self.button("next")
        self.ready(room)

    def check_network(self):
        responses = self.network["responses"]
        for name in REQUIRED[:4]:
            expected = {"status": 200, "type": MIME[name]}
            require(responses.get(name) == expected, f"Bad cold response for {name}: {responses.get(name)}")
        require(not self.network["problems"], f"Browser errors: {self.network['problems']}")

    def go_miss_retry(self):
        self.page.mouse.move(*self.target("go"))
        self.page.mouse.down()
        self.page.wait_for_timeout(80)
        require(self.sample().get("phase") == "ready", "Go fired on pointer down")
        self.page.mouse.up()
        miss = self.wait("unassisted L01 miss", lambda s: s.get("phase") == "miss", seconds=14)
        require(miss.get("placements") == miss.get("launches") == 0
                and miss.get("b1_state") == "rack", f"Go alone disturbed the supply: {miss}")
        self.photograph("desktop-go-miss")
        self.button("retry")
        self.ready()
        self.photograph("desktop-retry-ready", self.geometry())
        return {"miss_tick": miss["tick"], "retry": self.state}

    def hold_at(self, center):
        self.match(phase="running", held="B1", aim=list(center), placements=0, launches=0, pause=None)

    def finish_rescue(self, label, *, early=True):
        release = self.match(held=None, placements=1, last_place=list(CATCH))
        accepted = release.get("last_place_tick")
        if early:
            require(accepted is None or accepted < 164,
                    f"Expected an early fixture drop before contact tick 164, accepted at {accepted}")
            require(release["launches"] == 0 or release.get("last_launch_tick") == 164,
                    f"An early placement itself launched Milo: {release}")
        clear = self.clear("L01", label)
        launch = clear.get("last_launch_tick")
        if accepted is not None and launch is not None:
            require(accepted <= launch and (launch == 164 if early else launch >= 164),
                    f"Unexpected L01 launch at {launch} for placement at {accepted}")
        return {"release": release, "clear": clear}

    def clear(self, room, label, placements=1, launches=1, last_box="B1", tray=None):
        clear = self.verdict(room, "clear")
        require(clear.get("placements") == placements and clear.get("launches") == launches
                and clear.get("b1_state") == "spent" and clear.get("last_launch_box") == last_box,
                f"Unexpected placement/spend/launch evidence on clear: {clear}")
        if last_box == "B2":
            require(clear.get("b2_state") == "spent", f"Automatic B2 was not spent: {clear}")
        if tray is not None:
            self.check_tray(clear, *tray)
        self.photograph(label)
        return clear

    @staticmethod
    def check_tray(state, phase, loaded, board, dock, file=0, reclaim=0):
        require(state.get("tray_phase") == phase and state.get("tray_loaded") is loaded,
                f"Expected tray phase={phase}, loaded={loaded}; saw {state}")
        for event, total in (("board", board), ("dock", dock), ("file", file), ("reclaim", reclaim)):
            key = f"{event}_count"
            require(state.get(key, 0) == total, f"Expected {key}={total}; saw {state}")

    def verdict(self, room, expected):
        state = self.wait(f"{room} result", lambda s: s.get("phase") in ("clear", "miss"), seconds=17)
        require(state.get("room") == room and state.get("phase") == expected,
                f"Expected {room} {expected}, saw {state}")
        return state

    def mouse_drag(self):
        self.page.mouse.move(*self.world_point(RACK))
        started = monotonic()
        self.page.mouse.down()
        self.hold_at(RACK)
        pickup_ms = round(1000 * (monotonic() - started))
        self.page.mouse.move(*self.world_point(CATCH), steps=6)
        self.hold_at(CATCH)
        self.wait("held over the catch without committing",
                  lambda s: 45 <= s.get("tick", -1) < 150 and s.get("placements") == 0
                  and s.get("held") == "B1")
        self.page.mouse.up()
        return {"pickup_response_ms": pickup_ms} | self.finish_rescue("desktop-drag-clear")

    def two_taps(self, touch=False):
        self.replay(touch)
        tap = self.page.touchscreen.tap if touch else self.page.mouse.click
        tap(*self.world_point(RACK))
        self.hold_at(RACK)
        self.wait("first tap only selects",
                  lambda s: 20 <= s.get("tick", -1) < 150 and s.get("placements") == 0
                  and s.get("held") == "B1")
        tap(*self.world_point(CATCH))
        return self.finish_rescue("portrait-taps-clear" if touch else "desktop-taps-clear")

    def keyboard(self):
        self.replay()
        self.page.keyboard.press("1")
        self.hold_at(RACK)
        for key, steps in (("Shift+ArrowRight", 5), ("Shift+ArrowDown", 6)):
            for _ in range(steps):
                self.page.keyboard.press(key)
        self.hold_at(CATCH)
        self.page.keyboard.press("Enter")
        return self.finish_rescue("desktop-keyboard-clear")

    def rejected_and_cancelled_drop(self):
        self.replay()
        if self.state.get("speed") == 100:
            self.button("pace")
            self.match(speed=75)
        rack, invalid, catch = (self.world_point(point) for point in (RACK, (112, 111), CATCH))
        x, y, w, h = self.geometry()
        ticks = self.report["rejected_drop_ticks"] = {}
        self.page.mouse.click(*rack)
        self.hold_at(RACK)
        ticks["pickup"] = self.state["tick"]
        self.page.mouse.click(*invalid)
        self.hold_at((112, 111))
        ticks["invalid_drop"] = self.state["tick"]
        self.page.keyboard.press("Escape")
        self.hold_at(RACK)
        ticks["escape"] = self.state["tick"]
        self.page.mouse.move(*catch)
        self.page.mouse.down()
        self.page.mouse.move(x + w * 0.4, y + h + 4)
        self.page.mouse.up()
        self.hold_at(RACK)
        ticks["outside_release"] = self.state["tick"]
        self.page.mouse.click(*catch)
        result = self.finish_rescue("desktop-rejected-recovered", early=False)
        return result

    def frozen(self, tick, pause):
        self.page.wait_for_timeout(350)
        state = self.sample()
        require(state.get("pause") == pause and state.get("tick") == tick
                and state.get("held") == "B1" and state.get("placements") == state.get("launches") == 0,
                f"Suspension changed the frozen decision at tick {tick}: {state}")
        require(state.get("aim") == list(CATCH), f"Suspension displaced the held preview: {state}")

    def resume_held(self, tick, label):
        self.button("resume")
        self.match(pause="confirm", focus="b1", held="B1", placements=0, tick=tick)
        self.photograph(f"{label}-confirm")
        self.page.mouse.move(*self.target("b1"))
        self.page.mouse.down()
        self.frozen(tick, "confirm")
        started = monotonic()
        self.page.mouse.up()
        resumed = self.wait("clock restarted after shelf confirmation",
                            lambda s: s.get("pause") is None and s.get("phase") == "running"
                            and s.get("tick", -1) > tick)
        require(resumed.get("held") == "B1" and resumed.get("placements") == resumed.get("launches") == 0
                and resumed["tick"] - tick <= 6 + 60 * (monotonic() - started),
                f"Resume discarded the held box or caught up paused ticks: {resumed}")
        return {"frozen_tick": tick, "first_resumed_tick": resumed["tick"]}

    def blur(self):
        practice = self.state.get("speed") == 75
        self.replay()
        if practice:
            self.button("pace")
            self.match(speed=100)
        self.page.mouse.move(*self.world_point(RACK))
        self.page.mouse.down()
        self.hold_at(RACK)
        self.page.mouse.move(*self.world_point(CATCH))
        self.hold_at(CATCH)
        other = self.context.new_page()
        try:
            other.bring_to_front()
            paused = self.wait("actual browser tab blur", lambda _: not self.last["focused"]
                               or not self.last["visible"])
            require(paused.get("held") == "B1", "Browser blur lost the held supply")
            paused = self.match(pause="resume")
            self.frozen(paused["tick"], "resume")
        finally:
            self.page.bring_to_front()
            other.close()
        self.wait("original tab returned", lambda _: self.last["focused"] and self.last["visible"])
        self.page.mouse.up()
        self.frozen(paused["tick"], "resume")
        return self.resume_held(paused["tick"], "desktop-blur")

    def reflow(self):
        self.page.mouse.move(*self.world_point(CATCH))
        self.page.mouse.down()
        self.hold_at(CATCH)
        self.expected_viewport = {"width": 640, "height": 540}
        self.page.set_viewport_size(self.expected_viewport)
        paused = self.match(pause="resume")
        self.page.mouse.up()
        self.frozen(paused["tick"], "resume")
        self.rails()
        result = self.resume_held(paused["tick"], "desktop-reflow")
        self.page.mouse.click(*self.world_point(CATCH))
        return result | self.finish_rescue("desktop-reflow-clear")

    def touch(self):
        loaded = self.load(touch=True)

        def touch_sample(point, identity, lift=0):
            return dict(zip(("x", "y"), self.world_point(point, lift=lift)), id=identity)

        def dispatch(kind, *points):
            self.cdp.send("Input.dispatchTouchEvent", {"type": kind, "touchPoints": list(points)})

        dispatch("touchStart", touch_sample(RACK, 1))
        self.hold_at(RACK)
        raised = touch_sample(CATCH, 1, lift=16)
        dispatch("touchMove", raised)
        self.hold_at(CATCH)
        second = touch_sample((240, 150), 2)
        dispatch("touchStart", raised, second)
        dispatch("touchMove", raised, second | {"x": second["x"] - 24})
        self.page.keyboard.press("Enter")
        self.hold_at(CATCH)
        dispatch("touchEnd")
        drag = self.finish_rescue("portrait-multitouch-drag-clear")
        return {"load": loaded, "drag": drag, "two_taps": self.two_taps(touch=True)}

    def tick_window(self, start, end):
        def reached(state):
            tick = state.get("tick", -1)
            require(state.get("phase") == "running" and state.get("pause") is None and tick < end,
                    f"Decision window [{start}, {end}) was interrupted or missed: {state}")
            return tick >= start

        return self.wait(f"decision window [{start}, {end})", reached, seconds=4 + end / 60)

    def timed_place(self, point, window, n=1):
        css = self.world_point(point)
        # A second stationary press sets the preview but cannot commit until up.
        self.page.mouse.move(*css)
        self.page.mouse.down()
        self.match(phase="running", pause=None, held="B1", aim=list(point), placements=n - 1)
        return self.timed_release(point, window, n, "mouse-second-press-up", self.page.mouse.up, css)

    def timed_release(self, point, window, n, kind, release, css=None):
        observation = self.tick_window(*window)
        started = monotonic()
        release()
        timing = {
            "room": observation["room"], "input": kind, "requested_window": window, "css": css,
            "input_observed_tick": observation["tick"],
        }
        self.report.setdefault("timed_placements", []).append(timing)
        state = self.match(held=None, placements=n, last_place=list(point))
        accepted = state.get("last_place_tick")
        timing.update(placement_readback_tick=state["tick"], placement_world=state["last_place"],
                      placement_accepted_tick=accepted,
                      acceptance_after_observation_ticks=(accepted - observation["tick"]
                                                          if accepted is not None else None),
                      release_to_readback_ms=round(1000 * (monotonic() - started)))
        if accepted is not None:
            require(observation["tick"] <= accepted <= state["tick"] and window[0] <= accepted < window[1],
                    f"{kind} accepted outside the observed release window: {timing}")
        return {"input_observed_tick": observation["tick"], "placement": state}

    def take_rack(self, rack):
        self.page.mouse.click(*self.world_point(rack))
        self.hold_at(rack)

    def l04(self):
        self.advance("L04")
        self.take_rack((88, 56))
        release = self.timed_place((152, 112), (258, 272))
        tap_clear = self.clear("L04", "pair-l04-transfer-clear")

        self.replay(room="L04")
        self.button("pace")
        self.match(speed=75)
        self.page.mouse.move(*self.world_point((88, 56)))
        self.page.mouse.down()
        self.hold_at((88, 56))
        css = self.world_point((152, 112))
        self.page.mouse.move(*css, steps=6)
        self.hold_at((152, 112))
        self.timed_release((152, 112), (258, 272), 1, "mouse-up", self.page.mouse.up, css)
        drag_clear = self.clear("L04", "pair-l04-practice-drag-clear")

        self.replay(room="L04")
        self.page.keyboard.press("1")
        self.hold_at((88, 56))
        for key, steps in (("Shift+ArrowRight", 8), ("Shift+ArrowDown", 7)):
            for _ in range(steps):
                self.page.keyboard.press(key)
        self.hold_at((152, 112))
        self.timed_release((152, 112), (258, 272), 1, "keyboard",
                           lambda: self.page.keyboard.press("Enter"))
        return release | {"clear": tap_clear, "practice_drag": drag_clear,
                          "practice_keyboard": self.clear("L04", "pair-l04-practice-keyboard-clear")}

    def l05(self):
        self.advance("L05")
        if self.state.get("speed") == 75:
            self.button("pace")
            self.match(speed=100)
        self.take_rack((40, 48))
        release = self.timed_place((72, 88), (36, 54))
        return release | {
            "clear": self.clear("L05", "pair-l05-assisted-clear",
                                launches=2, last_box="B2", tray=("docked", False, 1, 1)),
        }

    def l06_file(self):
        self.advance("L06")
        self.take_rack((96, 48))
        release = self.timed_place((184, 116), (113, 127))
        self.match(b1_state="carried")
        miss = self.verdict("L06", "miss")
        require(miss.get("b1_state") == "filed" and miss.get("launches") == 0,
                f"The early tray delivery did not file untouched B1: {miss}")
        self.check_tray(miss, "docked", True, 1, 1, file=1)
        self.photograph("pair-l06-filed-miss")
        self.button("retry")
        self.ready("L06")
        return release | {"miss": miss, "retry": self.state}

    def l06_late(self):
        self.take_rack((96, 48))
        release = self.timed_place((184, 116), (316, 330))
        self.match(b1_state="carried")
        return release | {
            "clear": self.clear("L06", "pair-l06-late-clear", tray=("docked", False, 1, 1)),
        }

    def l06_reclaim(self):
        self.replay(room="L06")
        self.take_rack((96, 48))
        dispatch = self.timed_place((184, 116), (113, 127))
        self.match(b1_state="carried")
        self.tick_window(178, 191)
        self.button("b1")
        reclaimed = self.match(held="B1", b1_state="held", placements=1, launches=0)
        release = self.timed_place((206, 112), (349, 365), n=2)
        return {
            "dispatch": dispatch, "reclaimed": reclaimed, "release": release,
            "clear": self.clear("L06", "pair-l06-reclaim-clear",
                                placements=2, tray=("docked", False, 1, 1, 0, 1)),
        }

    def l06_freehand(self):
        self.replay(room="L06")
        self.take_rack((96, 48))
        release = self.timed_place((206, 112), (349, 365))
        return release | {
            "clear": self.clear("L06", "pair-l06-freehand-clear", tray=("idle", False, 0, 0)),
        }

    def pair(self):
        self.started = monotonic()
        self.page.bring_to_front()
        for name, operation in zip(PAIR_CASES, (
            self.l04, self.l05, self.l06_file, self.l06_late, self.l06_reclaim, self.l06_freehand,
        )):
            self.check(name, operation)


class UIProbe(Probe):
    def targets(self, screen, *required):
        state = self.match(screen=screen)
        sx, sy, sw, sh = self.geometry()
        buttons, enabled = state["buttons"], state["button_enabled"]
        require(isinstance(enabled, dict) and enabled.keys() == buttons.keys()
                and all(type(value) is bool for value in enabled.values()),
                f"{screen}: visible buttons and their enabled states disagree")
        targets = {name: self.css_rect(buttons[name]) for name, value in enabled.items() if value}
        require(set(required) <= targets.keys(),
                f"{screen}: expected enabled {required}, saw {list(targets)}")
        vw, vh = self.last["viewport"]
        tolerance = 0.001  # Allow floating-point roundoff, not a smaller rendered hit area.
        for name, (x, y, w, h) in targets.items():
            require(min(w, h) >= 48 - tolerance, f"{screen}: {name} is only {w:g} × {h:g} CSS px")
            require(x >= -tolerance and y >= -tolerance and x + w <= vw + tolerance
                    and y + h <= vh + tolerance, f"{screen}: clipped {name}: {targets[name]}")
            if screen in ("ready", "running", "paused", "miss", "clear"):
                require(x + w <= sx + tolerance or sx + sw <= x + tolerance
                        or y + h <= sy + tolerance or sy + sh <= y + tolerance,
                        f"{screen}: {name} overlaps the physical CRT picture")
        for (name, (x, y, w, h)), (other, (a, b, aw, bh)) in combinations(targets.items(), 2):
            require(min(x + w, a + aw) - max(x, a) <= tolerance
                    or min(y + h, b + bh) - max(y, b) <= tolerance,
                    f"{screen}: overlapping enabled targets {name} and {other}")
        return targets

    def capture(self, label, screen, *required):
        targets = self.targets(screen, *required)
        if screen in ("paused", "miss", "clear"):
            self.status_card()
        label = f"ui-{label}"
        stage = self.geometry() if screen in ("ready", "running", "paused", "miss", "clear") else None
        image = self.photograph(label, stage, scale="device")
        self.report["screenshots"][label]["enabled_targets_css"] = targets
        return image

    def status_card(self):
        header = self.state.get("header", {})
        require(header.get("paper") and len(header.get("status", ())) == 4,
                "The pause or result does not have a visible paper status card")
        x, y, w, h = self.css_rect(header["panel"])
        sx, sy, sw, sh = self.css_rect(header["status"])
        require(sx >= x + 3.9 and sy >= y + 3.9
                and sx + sw <= x + w - 3.9 and sy + sh <= y + h - 3.9,
                f"The status heading touches the paper border: {header}")
        require(re.fullmatch(r"\d/4 / (75|100)%", header.get("progress", "")),
                f"Room progress or pace disappeared from the status card: {header}")

    def tap(self, name):
        self.button(name, touch=True)

    def tab_to(self, name):
        for _ in range(len(self.state["buttons"]) + 2):
            if self.state.get("focus") == name:
                return
            self.page.keyboard.press("Tab")
            self.page.wait_for_timeout(40)
            state = self.sample()
            require(state["button_enabled"].get(state["focus"], True),
                    f"Tab focused disabled {state['focus']}")
        require(self.state.get("focus") == name, f"Tab did not reach {name}: {self.state['focus']}")

    def room_choices(self, expected):
        targets = self.targets("select", "back", *expected)
        require(self.state["heading"] == "Level Select", "The level register heading is not visible")
        options = {name for name in self.state["buttons"] if name.startswith("room_")}
        require({"room_l01", "room_l04", "room_l05", "room_l06"} <= options,
                f"Room selection is missing playable room cards: {sorted(options)}")
        require(options & targets.keys() == set(expected),
                f"Wrong rooms enabled: {sorted(options & targets.keys())}")
        return self.state

    def title_and_locks(self):
        self.open_title(touch=True)
        keys = {"screen", "button_enabled", "heading", "motion_mode", "configured_speed",
                "cleared_rooms", "crt_enabled", "crt_geometry", "crt_guard"}
        missing = keys - self.state.keys()
        if missing:
            raise Blocked(f"--ui needs a candidate with native UI diagnostics; missing {sorted(missing)}")
        require(self.last["touchPoints"] >= 2, "UI context lacks touch emulation")
        title = self.match(screen="title", heading="One Step Left", cleared_rooms=[])
        for key, expected in (("crt_geometry", CRT_GEOMETRY), ("crt_guard", CRT_GUARD)):
            actual = title[key]
            require(len(actual) == len(expected)
                    and all(abs(a - b) < 1e-6 for a, b in zip(actual, expected)),
                    f"Unexpected {key}: {actual}, expected {expected}")
        self.capture("portrait-title", "title", "play", "levels", "settings")
        self.tap("levels")
        locked = self.room_choices(("room_l01",))
        self.capture("portrait-select", "select", "room_l01", "back")
        self.tap("room_l04")
        self.page.wait_for_timeout(150)
        after = self.sample()
        require(after["screen"] == "select" and after["tick"] == 0 and after["cleared_rooms"] == [],
                f"Tapping locked L04 entered or changed a room: {after}")
        self.tap("back")
        self.match(screen="title")
        return {"initial_selection": locked, "after_locked_tap": after}

    def title_settings(self):
        self.tap("settings")
        self.match(screen="settings", heading="Settings", configured_speed=100, motion_mode="system",
                   reduced_motion=True, crt_enabled=True)
        self.capture("portrait-settings", "settings", "pace", "motion", "crt", "back")
        self.tap("pace")
        self.match(configured_speed=75)

        self.page.emulate_media(reduced_motion="no-preference")
        system = self.match(motion_mode="system", reduced_motion=False)
        self.tap("motion")
        reduced = self.match(motion_mode="reduced", reduced_motion=True)
        self.page.emulate_media(reduced_motion="reduce")
        self.tap("motion")
        full = self.match(motion_mode="full", reduced_motion=False)
        self.tap("motion")
        restored = self.match(motion_mode="system", reduced_motion=True)

        self.tap("back")
        self.match(screen="title", focus="play", configured_speed=75)
        self.tab_to("levels")
        self.page.keyboard.press("Enter")
        self.room_choices(("room_l01",))
        self.tab_to("room_l01")
        self.page.keyboard.press("Enter")
        self.ready()
        self.match(screen="ready", speed=75, configured_speed=75, motion_mode="system")
        self.capture("portrait-ready", "ready", "go", "b1", "pace")
        return {"system": system, "reduced": reduced, "full": full, "system_restored": restored,
                "ready": self.state}

    def visible_retry(self):
        self.tap("go")
        self.match(screen="running", speed=75)
        miss = self.verdict("L01", "miss")
        require(miss["placements"] == miss["launches"] == 0 and miss["cleared_rooms"] == [],
                f"An empty walk spent a box or earned progress: {miss}")
        self.capture("portrait-miss", "miss", "retry")
        self.tap("retry")
        self.ready()
        return {"miss": miss, "retry": self.match(screen="ready", speed=75, cleared_rooms=[])}

    def touch_event(self, kind, css=None):
        samples = [] if css is None else [{"x": css[0], "y": css[1], "id": 1}]
        self.cdp.send("Input.dispatchTouchEvent", {"type": kind, "touchPoints": samples})

    def pointer_map(self, curved, *, touch):
        self.match(screen="ready", phase="ready", crt_enabled=curved, speed=75, tick=0)
        tap = self.page.touchscreen.tap if touch else self.page.mouse.click
        rack = self.world_point(RACK)
        tap(*rack)
        picked_up = self.match(phase="running", held="B1", aim=list(RACK), b1_state="held",
                               placements=0, launches=0, speed=75)

        edge = self.world_point(LEFT_EDGE)
        exit_sample = self.world_point(EXIT, lift=16 if touch else 0)
        if touch:
            self.touch_event("touchStart", edge)
        else:
            self.page.mouse.move(*edge)
            self.page.mouse.down()
        self.hold_at(LEFT_EDGE)
        edge_aim = self.state["aim"]
        if touch:
            self.touch_event("touchMove", exit_sample)
        else:
            self.page.mouse.move(*exit_sample)
        self.hold_at(EXIT)
        exit_aim = self.state["aim"]

        drop = self.world_point(CATCH)
        if touch:
            # Use a direct tap for the exact catch; at 320 CSS px a lifted,
            # integer off-mode sample cannot express this particular row.
            self.page.keyboard.press("Escape")
            self.hold_at(RACK)
            self.touch_event("touchEnd")
            tap(*drop)
        else:
            self.page.mouse.move(*drop)
            self.hold_at(CATCH)
            self.page.mouse.up()
        release = self.match(held=None, placements=1, last_place=list(CATCH), launches=0, speed=75)
        accepted = release.get("last_place_tick")
        require(type(accepted) is int and 0 < accepted <= release["tick"],
                f"Missing or invalid passive placement event tick: {release}")
        return {
            "input": "touch" if touch else "mouse", "stage_css": self.geometry(),
            "rack": {"css": rack, "world": picked_up["aim"]},
            "left_edge": {"css": edge, "world": edge_aim},
            "exit": {"css": exit_sample, "world": exit_aim, "finger_lift": 16 if touch else 0},
            "placement": {"css": drop, "world": release["last_place"],
                          "readback_tick": release["tick"], "accepted_tick": accepted},
        }

    def retry_ready(self):
        self.tap("retry")
        self.ready()

    def portrait_crt(self):
        on = self.pointer_map(True, touch=True)
        self.retry_ready()
        self.tap("pause")
        self.match(screen="paused", phase="ready", pause="resume", focus="resume", tick=0, held=None)
        picture = self.crt_picture("portrait")
        self.set_crt(False)
        self.tap("resume")
        self.ready()
        off = self.pointer_map(False, touch=True)
        self.tap("pause")
        self.set_crt(True)
        self.retry_ready()
        return {"picture": picture, "pointer_on": on, "pointer_off": off}

    def compact_resize(self):
        self.tap("b1")
        self.hold_at(RACK)
        self.targets("running", "pause", "retry")
        self.touch_event("touchStart", self.world_point(CATCH))
        self.hold_at(CATCH)
        self.expected_viewport = {"width": 640, "height": 360}
        self.page.set_viewport_size(self.expected_viewport)

        def reflowed(state):
            w, h = state.get("viewport", (0, 0))
            return (state.get("screen") == "paused" and self.last["viewport"] == [640, 360]
                    and h > 0 and abs(w / h - 640 / 360) < 0.01)

        self.wait("paused compact landscape layout", reflowed)
        self.touch_event("touchEnd")
        paused = self.match(screen="paused", pause="resume", focus="resume", held="B1")
        self.frozen(paused["tick"], "resume")
        self.targets("paused", "resume", "settings", "retry")
        return paused

    def set_crt(self, enabled, settings_capture=None):
        paused = self.match(screen="paused", pause="resume")
        require(paused["crt_enabled"] is not enabled, f"CRT is already {enabled}")
        self.tap("settings")
        self.match(screen="settings", crt_enabled=not enabled)
        if settings_capture:
            self.capture(settings_capture, "settings", "pace", "motion", "crt", "back")
        self.tap("crt")
        self.match(screen="settings", crt_enabled=enabled)
        self.tap("back")
        return self.match(screen="paused", pause="resume", focus="resume", crt_enabled=enabled)

    def crt_pixels(self, layout, frames, stage, buttons):
        from PIL import ImageChops

        ratio = self.last["dpr"]
        require(ratio >= 3, f"CRT detail check needs DPR 3, saw {ratio}")
        expected = [round(side * ratio) for side in self.last["canvas"][2:]]
        backing = self.last["backing"]
        on_image, _ = frames["on"]
        off_image, _ = frames["off"]
        pixels = ImageChops.difference(on_image, off_image)
        changed = pixels.getbbox()
        x, y, w, h = stage
        require(changed, "CRT changed no rendered stage pixels at the same frozen decision")
        # A rounded canvas texel can cover several screenshot pixels when
        # the browser upscales the backing buffer. The native-mask gate rejects that separately.
        require(backing and min(backing) > 0, f"Missing or empty canvas backing: {backing}")
        fringe = max(1, math.ceil(expected[0] / backing[0]), math.ceil(expected[1] / backing[1]))
        require(math.floor(x * ratio) - fringe <= changed[0]
                and math.floor(y * ratio) - fringe <= changed[1]
                and changed[2] <= math.ceil((x + w) * ratio) + fringe
                and changed[3] <= math.ceil((y + h) * ratio) + fringe,
                f"CRT must change pixels only inside the physical picture, got {changed}")
        for name, rect in buttons.items():
            require(not pixels.crop(pixel_rect(rect, ratio)).getbbox(),
                    f"CRT changed pixels of the external {name} HUD button")
        strip = pixel_rect((x + w / 4, y - 4, w / 2, 2), ratio)
        trim_colors = on_image.crop(strip).getcolors(512)
        require(trim_colors is None or len(trim_colors) > 2, "Cabinet trim above the picture is flat")
        require(not pixels.crop(strip).getbbox(), "CRT affected the cabinet trim")

        inner = (math.ceil(x * ratio) + 1, math.ceil(y * ratio) + 1,
                 math.floor((x + w) * ratio) - 1, math.floor((y + h) * ratio) - 1)
        picture = on_image.crop(inner)
        bed = picture.getpixel((0, 0))
        curved, flat = picture_edges(picture, bed), picture_edges(off_image.crop(inner), bed)
        for side in range(2):
            corner_top, shoulder_top, center, shoulder_bottom, corner_bottom = (
                pair[side] for pair in curved
            )
            require(center >= 2 and min(shoulder_top, shoulder_bottom) >= center + 2
                    and min(corner_top - shoulder_top, corner_bottom - shoulder_bottom) >= 4
                    and max(pair[side] for pair in flat) <= 1,
                    f"No rolled glass edge versus the rectangular bypass: CRT on={curved}, off={flat}")

        mask = {}
        for mode, (image, observation) in frames.items():
            # The untouched L01 sky around world (160,42) is an opaque flat midtone.
            geometry, guard = (CRT_GEOMETRY, CRT_GUARD) if mode == "on" else (None, (0, 0))
            mx, my = display_point(stage, self.world, (160, 42), geometry, guard)
            u, v = round(mx * ratio), round(my * ratio)
            crop = (u - 25, v - 9, u + 25, v + 9)
            tile = image.crop(crop)
            mask[mode] = {"crop_px": crop} | mask_signature(tile)
            if mode == "off":
                require(tile.getcolors(1), "L01 off-mode reference patch is not flat")
            if backing == expected:
                label = f"ui-{layout}-slot-detail-{mode}"
                file = f"{label}.png"
                tile.resize((tile.width * 8, tile.height * 8), self.image.Resampling.NEAREST).save(
                    self.output / file
                )
                self.report["screenshots"][label] = {
                    "file": file, "observation": observation, "detail_px": tile.size,
                }
                mask[mode]["file"] = file
        return {"changed_picture_bounds_px": changed, "cabinet_strip_px": strip,
                "unchanged_external_buttons": list(buttons), "edge_insets_on_px": curved,
                "edge_insets_off_px": flat, "backing_px": backing,
                "expected_backing_px": expected, "slot_mask": mask}

    def crt_picture(self, layout):
        from PIL import ImageChops

        self.page.mouse.move(1, 1)
        before = self.match(screen="paused", focus="resume", pause="resume", crt_enabled=True)
        stage = self.geometry()
        names = ("resume", "settings", "retry")
        on = self.capture(f"{layout}-crt-on", "paused", *names)

        self.tab_to("settings")
        focused = self.capture(f"{layout}-settings-focus", "paused", *names)
        self.tab_to("resume")
        self.set_crt(False, "landscape-settings" if layout == "landscape" else None)
        self.page.mouse.move(1, 1)
        off = self.capture(f"{layout}-crt-off", "paused", *names)
        after = self.state
        self.page.wait_for_timeout(200)
        off_repeat = self.capture(f"{layout}-crt-off-repeat", "paused", *names)
        repeated = self.state
        self.set_crt(True)
        self.page.mouse.move(1, 1)
        on_repeat = self.capture(f"{layout}-crt-on-restored", "paused", *names)
        restored = self.state

        for state in (after, repeated, restored):
            require({key: value for key, value in state.items() if key != "crt_enabled"}
                    == {key: value for key, value in before.items() if key != "crt_enabled"},
                    f"CRT changed the frozen decision or layout: {before} -> {state}")
        buttons = {name: self.css_rect(rect) for name, rect in before["buttons"].items()}

        def rgb(path):
            with self.image.open(path) as image:
                return image.convert("RGB")

        on_image, off_image = rgb(on), rgb(off)
        require(not ImageChops.difference(on_image, rgb(on_repeat)).getbbox()
                and not ImageChops.difference(off_image, rgb(off_repeat)).getbbox(),
                "The frozen picture changed between captures in the same CRT mode")
        focus_diff = ImageChops.difference(on_image, rgb(focused))
        for name in ("resume", "settings"):
            x, y, w, h = buttons[name]
            envelope = (x - 5, y - 5, w + 10, h + 10)
            require(focus_diff.crop(pixel_rect(envelope, self.last["dpr"])).getbbox(),
                    f"Focus traversal did not visibly change the {name} ring")
        require(not focus_diff.crop(pixel_rect(stage, self.last["dpr"])).getbbox(),
                "Focusing an exterior button changed the paused picture")
        frames = {mode: (image, self.report["screenshots"][f"ui-{layout}-crt-{mode}"]["observation"])
                  for mode, image in (("on", on_image), ("off", off_image))}
        return {"on": before, "off": after, "identical_frozen_repeats": True,
                "visible_settings_focus": True} | self.crt_pixels(layout, frames, stage, buttons)

    def crt(self):
        return self.crt_picture("landscape")

    def paused_pace_and_resume(self):
        tick = self.state["tick"]
        self.tap("settings")
        self.match(screen="settings", held="B1", tick=tick, speed=75, configured_speed=75)
        self.tap("pace")
        settings = self.match(screen="settings", held="B1", tick=tick, speed=75, configured_speed=100)
        self.tap("back")
        self.match(screen="paused", pause="resume", focus="resume", speed=75, configured_speed=100)
        self.frozen(tick, "resume")

        # A held Enter must not activate either control until release, or reuse that release.
        self.page.keyboard.down("Enter")
        require(self.sample()["pause"] == "resume", "Resume fired on Enter down")
        started = monotonic()
        self.page.keyboard.up("Enter")
        confirm = self.match(screen="paused", pause="confirm", focus="b1", tick=tick, held="B1",
                             placements=0, launches=0, aim=list(CATCH), speed=75, configured_speed=100)
        resume_ms = round(1000 * (monotonic() - started))
        require(re.search(r"\bcontinue\b.*\bB1\b", confirm["heading"], re.I),
                f"Missing visible Continue with B1 heading: {confirm['heading']!r}")
        require(not confirm["button_enabled"].get("resume"), "Resume remained enabled at confirmation")
        self.capture("landscape-continue", "paused", "b1")

        self.page.keyboard.down("Enter")
        state = self.sample()
        require(state["pause"] == "confirm" and state["tick"] == tick, "Continue fired on Enter down")
        started = monotonic()
        self.page.keyboard.up("Enter")
        resumed = self.wait("clock restarted only after Continue with B1", lambda s:
                            s.get("screen") == "running" and s.get("pause") is None
                            and s.get("tick", -1) > tick)
        continue_ms = round(1000 * (monotonic() - started))
        require(resumed["focus"] == "stage" and resumed["held"] == "B1"
                and resumed["aim"] == list(CATCH) and resumed["placements"] == resumed["launches"] == 0
                and resumed["speed"] == 75 and resumed["configured_speed"] == 100
                and resumed["tick"] - tick <= 6 + 60 * (monotonic() - started),
                f"Continue changed the held decision, pace, or clock: {resumed}")
        self.page.touchscreen.tap(*self.world_point(CATCH))
        release = self.match(held=None, placements=1, last_place=list(CATCH), launches=0, speed=75)
        return {"pending": settings, "confirm": confirm, "resumed": resumed, "release": release,
                "resume_response_ms": resume_ms, "continue_response_ms": continue_ms}

    def unlock_and_replay(self):
        self.verdict("L01", "clear")
        clear = self.match(screen="clear", speed=75, configured_speed=100, cleared_rooms=["L01"],
                           placements=1, launches=1, b1_state="spent", last_launch_box="B1")
        self.capture("landscape-clear", "clear", "replay")
        self.replay(touch=True)
        replay = self.match(screen="ready", speed=100, configured_speed=100, cleared_rooms=["L01"])
        self.capture("landscape-replay", "ready", "go", "b1")
        self.tap("go")
        self.verdict("L01", "miss")
        self.match(screen="miss", cleared_rooms=["L01"])
        self.targets("miss", "retry", "title")
        self.tap("title")
        self.capture("landscape-title", "title", "play", "levels", "settings")
        self.tap("levels")
        unlocked = self.room_choices(("room_l01", "room_l04"))
        self.capture("landscape-select-earned", "select", "back", "room_l01", "room_l04")
        self.tap("room_l04")
        self.ready("L04")
        return {"clear": clear, "replay": replay, "earned_selection": unlocked,
                "unlocked_room": self.match(screen="ready", room="L04", cleared_rooms=["L01"])}

    def compact_pointer(self):
        self.tap("pause")
        self.targets("paused", "title")
        self.tap("title")
        self.match(screen="title")
        self.tap("levels")
        self.room_choices(("room_l01", "room_l04"))
        self.tap("room_l01")
        self.ready()
        self.tap("pace")
        on = self.pointer_map(True, touch=False)
        self.retry_ready()
        self.tap("pause")
        self.set_crt(False)
        self.tap("resume")
        self.ready()
        off = self.pointer_map(False, touch=False)
        self.tap("pause")
        self.set_crt(True)
        self.retry_ready()
        return {"pointer_on": on, "pointer_off": off}

    def native_slot_mask(self):
        cases = self.report["cases"]
        pictures = {
            "portrait": cases["ui-portrait-crt-stage-and-pointer"]["observed"]["picture"],
            "landscape": cases["ui-crt-stage-only"]["observed"],
        }
        details = {}
        failures = []
        for layout, picture in pictures.items():
            signature = picture["slot_mask"]["on"]
            actual, expected = picture["backing_px"], picture["expected_backing_px"]
            details[layout] = {"backing_px": actual, "expected_px": expected} | picture["slot_mask"]
            if actual != expected:
                failures.append(f"{layout}: expected a native DPR 3 canvas {expected}, saw {actual}")
            elif (min(signature["rgb_5px_amplitude"]) <= 3
                  or (signature["min_rgb_phase_separation_rad"] or 0) <= 1
                  or min(signature["slot_10x6_amplitude"]) <= 1):
                failures.append(f"{layout}: no staggered chromatic slot mask: {signature}")
        require(not failures, "; ".join(failures))
        return details

    def run(self):
        for name, operation in zip(UI_CASES, (
            self.title_and_locks, self.title_settings, self.visible_retry, self.portrait_crt,
            self.compact_resize, self.crt, self.paused_pace_and_resume, self.unlock_and_replay,
            self.compact_pointer, self.native_slot_mask,
        )):
            self.check(name, operation)
        self.check_network()


def ui_gallery(output, report):
    figures = []
    for label, item in report["screenshots"].items():
        if not label.startswith(("ui-", "failed-ui-")):
            continue
        w, h = item["observation"]["viewport"]
        dpr = item["observation"]["dpr"]
        title = escape(label.removeprefix("ui-").replace("-", " ").capitalize())
        file = escape(item["file"], quote=True)
        size = f"{w} × {h} CSS px · DPR {dpr}"
        if "detail_px" in item:
            a, b = item["detail_px"]
            size = f"{a} × {b} backing pixels · enlarged 8× (nearest neighbor)"
        figures.append(f'<figure><a href="{file}"><img src="{file}" alt="{title}"></a>'
                       f'<figcaption>{title} — {size}</figcaption></figure>')
    (output / "ui-review.html").write_text(
        '<!doctype html><html lang="en"><meta charset="utf-8"><title>Alpha UI review</title>'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        '<style>body{background:#21152d;color:#fff1cc;font:16px system-ui;margin:1.5rem}'
        'main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,290px),1fr));gap:1rem}'
        'figure{margin:0}img{width:100%;height:auto}figcaption{padding:.35rem 0}</style>'
        '<h1>Native UI evidence</h1><p>Open any frame at full device resolution.</p><main>'
        + "\n".join(figures) + "</main></html>\n", encoding="utf-8")
    report["ui_gallery"] = "ui-review.html"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--web-root", type=Path, required=True, help="exact, unpacked Web payload")
    parser.add_argument("--evidence-dir", type=Path, help="new local directory outside the web root")
    parser.add_argument("--browser", choices=("msedge", "chromium"), default="msedge",
                        help="use a locally installed Edge or Playwright Chromium; never installs")
    parser.add_argument("--headed", action="store_true", help="use a fresh visible browser window")
    parser.add_argument("--pair", action="store_true",
                        help="after L01, follow visible Next through L04 and the L05/L06 tray pair")
    parser.add_argument("--ui", action="store_true",
                        help="also drive native menus, CRT and pause at portrait and compact landscape sizes")
    args = parser.parse_args(argv)
    report = {
        "status": "BLOCKED", "started_utc": datetime.now(timezone.utc).isoformat(),
        "os": platform.platform(), "python": platform.python_version(),
        "mode": "headed" if args.headed else "headless", "browser_channel": args.browser,
        "scope": "L01 plus L04/L05/L06 local smoke" if args.pair else "L01 local smoke",
        "conditions": {"cache": "fresh contexts and no-store", "audio": "browser output muted",
                       "storage": "fresh; retention not tested", "service_workers": "blocked"},
        "cases": {name: {"status": "NOT RUN"} for name in (*CASES, *PAIR_CASES)},
        "contexts": {}, "screenshots": {},
        "out_of_scope": ["physical touch", "audio", "warm load", "storage retention/denial",
                         "full campaign", "hosted delivery"],
    }
    if args.ui:
        report["scope"] += " with native UI, CRT glass and pointer mapping, settings, and in-session progress"
        report["cases"].update({name: {"status": "NOT RUN"} for name in UI_CASES})
    output = None
    try:
        root = ordinary_path(args.web_root)
        evidence = ordinary_path(args.evidence_dir or root.with_name("browser-smoke"))
        if evidence.is_relative_to(root) or not evidence.is_relative_to(Path.cwd().resolve()):
            raise Blocked("--evidence-dir must be in the current checkout and outside --web-root")
        evidence.mkdir(parents=True, exist_ok=False)
        output = evidence
        initial = inventory(root)
        report["web_root"], report["files"] = str(root), initial
        controls = ROOT / "docs" / "alpha" / "controls.json"
        world = json.loads(controls.read_text(encoding="utf-8"))["frame"]["world_px"]
        from playwright.sync_api import Error as BrowserError, sync_playwright
        from PIL import Image

        with payload_server(root, initial) as origin, browser_workspace(output / ".runtime"):
            report["origin"] = origin
            with sync_playwright() as pw:
                try:
                    browser = pw.chromium.launch(
                        channel="msedge" if args.browser == "msedge" else None,
                        headless=not args.headed, chromium_sandbox=True, timeout=16000,
                        args=["--mute-audio"],
                    )
                except BrowserError as error:
                    raise Blocked(f"Cannot launch local {args.browser}: {error}") from error
                with closing(browser):
                    report["browser_version"] = browser.version
                    try:
                        browser_cdp = browser.new_browser_cdp_session()
                        try:
                            gpu = browser_cdp.send("SystemInfo.getInfo")["gpu"]
                            report["gpu"] = {
                                "devices": gpu.get("devices", []),
                                "webgl2": gpu.get("featureStatus", {}).get("webgl2"),
                            }
                        finally:
                            browser_cdp.detach()
                    except BrowserError as error:
                        report["gpu_unavailable"] = str(error)
                    with closing(Probe(browser, {"width": 960, "height": 600}, 1, False,
                                       origin, output, report, world, Image)) as desktop:
                        for name, operation in zip(CASES, (
                            desktop.load, desktop.go_miss_retry, desktop.mouse_drag,
                            desktop.two_taps, desktop.keyboard, desktop.rejected_and_cancelled_drop,
                            desktop.blur, desktop.reflow,
                        )):
                            desktop.check(name, operation)
                        desktop.check_network()
                        with closing(Probe(browser, {"width": 360, "height": 740}, 3, True,
                                           origin, output, report, world, Image)) as portrait:
                            portrait.check("portrait-touch-multi-input", portrait.touch)
                            portrait.check_network()
                        if args.pair:
                            desktop.pair()
                        def verify_payload():
                            desktop.check_network()
                            require(inventory(root) == initial, "Payload changed during qualification")

                        try:
                            if args.ui:
                                with closing(UIProbe(browser, {"width": 320, "height": 740}, 3, True,
                                                     origin, output, report, world, Image,
                                                     context_name="ui-touch")) as ui:
                                    ui.run()
                        finally:
                            if args.ui:
                                ui_gallery(output, report)
                            desktop.check("network-and-payload", verify_payload)
        report["status"] = "PASS"
    except (Blocked, ModuleNotFoundError, FileExistsError) as error:
        report["error"] = str(error)
    except KeyboardInterrupt:
        report["error"] = "Interrupted; no qualification claimed"
    except Exception as error:
        report["status"] = "FAIL"
        report["error"] = f"{type(error).__name__}: {error}"
    finally:
        if output:
            (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    result = report["status"]
    print(f"{result}: {report.get('error', report['scope'])}")
    if output:
        print(f"Evidence: {output / 'report.json'}")
    return {"PASS": 0, "FAIL": 1, "BLOCKED": 2}[result]


if __name__ == "__main__":
    sys.exit(main())
