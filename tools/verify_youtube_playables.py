"""Qualify the exact Endless upload ZIP in a local Chromium SDK fixture (not certification)."""

import argparse
from contextlib import contextmanager
import gzip
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import io
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import stat
import sys
from threading import Event, Thread
from time import monotonic
from urllib.parse import urlsplit
from uuid import uuid4
from zipfile import ZIP_DEFLATED, BadZipFile, ZipFile

from playwright.sync_api import Error, sync_playwright

from verify_pages import MIME, label, press


# https://developers.google.com/youtube/gaming/playables/reference/test_suite_guide
CSP = (
    "default-src 'none'; script-src 'report-sample' 'self' 'unsafe-eval' 'unsafe-inline' blob: "
    "https://www.youtube.com/game_api/v0 https://www.youtube.com/game_api/v0/ "
    "https://www.youtube.com/game_api/v1 https://www.youtube.com/game_api/v1/; object-src 'none'; "
    "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; img-src 'self' blob: data:; "
    "media-src 'self' blob:; font-src 'self' data: https://fonts.googleapis.com https://fonts.gstatic.com; "
    "connect-src 'self' blob: data:; sandbox allow-pointer-lock allow-same-origin allow-scripts; "
    "base-uri 'self'; manifest-src 'self'; worker-src 'self' blob:"
)
SDK = "https://www.youtube.com/game_api/v1"
FILES = {"index.html", "host.js", "index.js", "index.pck", "index.audio.worklet.js",
         "index.audio.position.worklet.js", "GODOT-LICENSE.txt", "GODOT-COPYRIGHT.txt", "credits.txt"}
WASM = {"index.wasm", "index.wasm.gz", "index.wasm.zip"}
MIB = 1024 * 1024
SCHEMA = "bp37-endless-v1:"
SILENT_RMS = 0.00001
DEVICES = {
    "mouse": {"viewport": {"width": 1024, "height": 640}},
    "touch": {"viewport": {"width": 390, "height": 844}, "has_touch": True,
              "is_mobile": True, "device_scale_factor": 2},
}
MENU = ("Play Endless", "Settings")
WAIT_MS = 30000
HOST_PAGE = b"""<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Local Playables SDK fixture</title>
<style>html,body{width:100%;height:100%;margin:0;overflow:hidden;background:#000}
iframe{border:0;display:block;width:100%;height:100%}</style>
<iframe title="Game" sandbox="allow-pointer-lock allow-same-origin allow-scripts" allow="autoplay"></iframe>
<script src="/test-host.js"></script></html>"""


def wasm_memory(wasm):
    """Read declared linear memory, not resident or JS heap use."""
    assert wasm[:8] == b"\0asm\1\0\0\0", "WASM magic/version mismatch"
    index = 8

    def number(end):
        nonlocal index
        value = 0
        for shift in range(0, 35, 7):
            assert index < end, "truncated WASM integer"
            b = wasm[index]
            index += 1
            value |= (b & 127) << shift
            if b < 128:
                return value
        raise AssertionError("unsupported WASM integer")

    while index < len(wasm):
        section = wasm[index]
        index += 1
        length = number(len(wasm))
        end = index + length
        assert end <= len(wasm), "truncated WASM section"
        if section == 5:
            memories = []
            for _ in range(number(end)):
                flags = number(end)
                assert flags == 1, "expected non-shared bounded WASM32 linear memory"
                low, high = number(end), number(end)
                assert 0 < low <= high <= 65536, "invalid WASM32 page limits"
                memories.append({"minBytes": low * 65536, "maxBytes": high * 65536})
            assert index == end and len(memories) == 1, "expected one declared memory"
            return memories[0]
        index = end
    raise AssertionError("missing WASM memory declaration")


def extract(path, root):
    archive = path.read_bytes()
    with ZipFile(io.BytesIO(archive)) as zip_file:
        members = zip_file.infolist()
        names = {item.filename for item in members}
        wasm_names = names & WASM
        assert len(names) == len(members) and len(wasm_names) == 1, "duplicate members or ambiguous WASM"
        wasm_name = next(iter(wasm_names))
        expected = FILES | {wasm_name} | ({"wasm.js"} if wasm_name != "index.wasm" else set())
        assert names == expected, {"unexpected": sorted(names - expected), "missing": sorted(expected - names)}
        sizes = {}
        for item in members:
            name = item.filename
            kind = stat.S_IFMT(item.external_attr >> 16)
            assert re.fullmatch(r"[A-Za-z0-9_.-]+", name) and kind in (0, stat.S_IFREG), item
            assert not item.is_dir() and 0 < item.file_size < 30 * MIB, item
            (root / name).write_bytes(zip_file.read(item))
            sizes[name] = item.file_size
    assert (root / "index.pck").read_bytes()[:4] == b"GDPC", "invalid Godot pack header"
    wasm = (root / wasm_name).read_bytes()
    if wasm_name.endswith(".zip"):
        with ZipFile(io.BytesIO(wasm)) as inner:
            assert inner.namelist() == ["index.wasm"], "expected one inner WASM entry"
            member = inner.infolist()[0]
            assert member.compress_type == ZIP_DEFLATED and 8 < member.file_size < 128 * MIB, member
            wasm = inner.read(member)
    elif wasm_name.endswith(".gz"):
        with gzip.GzipFile(fileobj=io.BytesIO(wasm)) as inner:
            wasm = inner.read(128 * MIB + 1)
        assert len(wasm) <= 128 * MIB, "unreasonable decoded WASM size"
    assert sum(sizes.values()) < 250 * MIB, sizes
    return {"sha256": hashlib.sha256(archive).hexdigest(), "zipBytes": len(archive), "files": sizes,
            "wasm": {"file": wasm_name, "encodedBytes": sizes[wasm_name], "decodedBytes": len(wasm),
                     "linearMemoryDeclaration": wasm_memory(wasm)}}


@contextmanager
def server(handler):
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as http:
        thread = Thread(target=http.serve_forever)
        thread.start()
        try:
            yield f"http://127.0.0.1:{http.server_port}"
        finally:
            http.shutdown()
            thread.join()


@contextmanager
def sites(root, package, probe, headers_gzip):
    serve_assets = Event()
    serve_assets.set()
    gated = {"index.pck", package["wasm"]["file"]}
    files = package["files"]

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def payload(self, data, mime, headers=()):
            self.send_response(200)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "no-store")
            for name, value in headers:
                self.send_header(name, value)
            try:
                self.end_headers()
                self.wfile.write(data)
            except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                pass  # A deliberately suspended cold boot cancels pending transfers.

    class Host(Handler):
        def do_GET(self):
            if self.path == "/":
                self.payload(HOST_PAGE, "text/html; charset=utf-8")
            elif self.path == "/test-host.js":
                self.payload(probe, "text/javascript; charset=utf-8")
            else:
                self.send_error(404)

    class Game(Handler):
        def do_GET(self):
            name = self.path.removeprefix("/game/")
            if not self.path.startswith("/game/") or name not in files:
                self.send_error(404)
                return
            if name in gated and not serve_assets.wait(60):
                self.send_error(504)
                return
            suffix = Path(name).suffix
            mime = MIME.get(suffix, {".zip": "application/zip", ".gz": "application/gzip",
                                     ".txt": "text/plain"}.get(suffix, "application/octet-stream"))
            headers = [("Content-Security-Policy", CSP)] if name == "index.html" else []
            if name == "index.wasm.gz" and headers_gzip:
                headers.append(("Content-Encoding", "gzip"))
                mime = "application/wasm"
            self.payload((root / name).read_bytes(), mime, headers)

    with server(Host) as host, server(Game) as game:
        try:
            yield host + "/", game + "/game/index.html", serve_assets
        finally:
            serve_assets.set()


def until(page, lookup, description, timeout=WAIT_MS):
    deadline = monotonic() + timeout / 1000
    while monotonic() < deadline:
        value = lookup()
        if value:
            return value
        page.wait_for_timeout(40)
    raise AssertionError("Timed out waiting for " + description)


def decode(raw):
    assert isinstance(raw, str) and raw.startswith(SCHEMA), raw
    assert len(raw.encode()) < 3 * MIB, "oversize SDK save"
    return json.loads(raw[len(SCHEMA):])


class Hosted:
    def __init__(self, browser, site, game, package, probe, device, result):
        self.site, self.game, self.result, self.device = site, game, result, device
        self.probe = probe
        self.output = None
        self.context = browser.new_context(**DEVICES[device], service_workers="block")
        self.page = self.context.new_page()
        self.page.add_init_script(script=probe)
        self.frame = None
        self.sdk_available = True
        self.verbose = False
        self.allowed = {site, site + "test-host.js", SDK}
        self.allowed |= {game.removesuffix("index.html") + name for name in package["files"]}
        root = game.removesuffix("index.html")
        self.gated = {root + name for name in ("index.pck", package["wasm"]["file"])}
        self.preloads = self.gated | {root + name for name in
                                     ("index.js", "index.audio.worklet.js", "index.audio.position.worklet.js")}
        self.allowed_abort = set()
        self.requests, self.responses, self.failed, self.blocked, self.errors = [], [], [], [], []
        self.context.route("**/*", self.route)
        self.context.route_web_socket("**/*", self.block_socket)
        self.context.on("request", lambda req: self.requests.append(req.url))
        self.context.on("response", lambda res: self.responses.append((res.url, res.status)))
        self.context.on("requestfailed", lambda req: self.failed.append((req.url, req.failure)))
        self.page.on("pageerror", lambda error: self.errors.append(str(error)))
        self.page.on("console", lambda msg: self.errors.append(msg.text) if msg.type == "error" else None)
        self.result.update(requests=self.requests, responses=self.responses, failed=self.failed,
                           blocked=self.blocked, browserErrors=self.errors)

    def milestone(self, message):
        self.result["lastCheck"] = message
        if self.verbose:
            print(f"{self.result['case']}: {message}", file=sys.stderr, flush=True)

    def block_socket(self, socket):
        self.blocked.append(["websocket", socket.url])
        socket.close()

    def route(self, route):
        request = route.request
        if request.method != "GET" or request.url not in self.allowed:
            self.blocked.append([request.method, request.url])
            route.abort()
        elif request.url == SDK:
            route.fulfill(status=200, content_type="text/javascript",
                          body=self.probe if self.sdk_available else "/* SDK unavailable in preview */")
        else:
            route.continue_()

    def state(self):
        return self.frame.evaluate("bp37Probe.snapshot()")

    def capture(self, name):
        if self.output is not None:
            self.page.screenshot(path=self.output.with_name(f"{self.output.stem}-{self.result['case']}-{name}.png"),
                                 timeout=5000)

    def events(self, name=None):
        return self.page.evaluate(
            "name => bp37Host.events.filter(event => !name || event.name === name)", name)

    def event(self, name, count=1):
        def find():
            if name == "gameReady" and self.frame is not None:
                error = self.frame.locator("#status:not([hidden]) progress[hidden]")
                if error.count():
                    raise AssertionError(self.frame.locator("#status-message").inner_text())
            items = self.events(name)
            return items[count - 1] if len(items) >= count else None
        return until(self.page, find, name, timeout=60000 if name == "gameReady" else 30000)

    def send(self, call, args=None):
        before = len(self.events("host-command"))
        self.page.evaluate("([call, args]) => bp37Host.send(call, args)", [call, args or {}])
        acknowledgement = self.event("host-command", before + 1)
        assert acknowledgement["call"] == call, acknowledgement

    def reply(self, event, ok, value=None):
        self.send("reply", {"request": event["request"], "ok": ok, "value": value})

    def wait(self, screen, text="", timeout=WAIT_MS):
        condition = """([screen, text]) => {
          const c = document.getElementById("canvas");
          return c?.dataset.screen === screen && (c.getAttribute("aria-label") || "").includes(text);
        }"""
        try:
            self.frame.wait_for_function(condition, arg=[screen, text], timeout=timeout)
        except Error as error:
            raise AssertionError(f"Waiting for {screen!r} with {text!r}: {self.state()['label']}") from error
        return self.state()

    def boot(self, package, pause_gate=None, *, ok=True, value=""):
        self.milestone("open loopback host and cold iframe")
        if pause_gate is not None:
            pause_gate.clear()
        try:
            self.page.goto(self.site, wait_until="load")
            self.page.evaluate("url => bp37Host.start(url, false)", self.game)
            first = self.event("firstFrameReady")["state"]
            self.frame = self.page.frame(url=self.game)
            assert self.frame is not None
            assert not first["isTop"] and first["mode"] == "youtube" and not first["isolated"], first
            assert first["overlay"] and "loading" in first["statusText"].lower(), first
            assert first["inert"], first
            assert first["screen"] in (None, "loading") and not first["paused"], first
            events = self.events()
            subscriptions = {e["type"] for e in events if e["name"] == "subscribe"}
            assert subscriptions == {"pause", "resume", "audio"}, events
            assert [event["enabled"] for event in self.events("isAudioEnabled")] == [False], events
            load = self.event("loadData")
            if pause_gate is not None:
                until(self.page, lambda: self.gated.issubset(self.requests), "held WASM and pack requests")
                self.allowed_abort = self.preloads
                self.send("pause")
                until(self.page, lambda: self.gated.issubset({url for url, _ in self.failed}),
                      "both held transfers to abort")
                # Complete the SDK read while suspended; a result must not bypass the startup gate.
                self.reply(load, ok, value)
                request_count = len(self.requests)
                self.page.wait_for_timeout(450)
                held = self.state()
                assert held["overlay"] and held["paused"] and held["inert"], held
                assert held["drawCount"] == first["drawCount"] == 0 and not self.events("gameReady"), held
                assert len(self.requests) == request_count, self.requests
                assert any(paint["name"] == "first-contentful-paint" for paint in held["paints"]), held
                assert held["progress"], held
                self.capture("loading")
                pause_gate.set()
                self.send("resume")
                self.result["pauseBeforeReady"] = {"held": held, "aborted": list(self.failed)}
                self.milestone("held transfers aborted during startup pause")
            else:
                self.reply(load, ok, value)
            ready = self.event("gameReady")
            state = ready["state"]
            assert not state["overlay"] and not state["inert"] and state["screen"] == "menu", state
            assert state["firstDraw"] is not None and state["firstDraw"] <= state["at"], state
            assert state["drawCount"] > 0 and state["renderer"], state
            assert [event["name"] for event in self.events() if event["name"] in
                    ("firstFrameReady", "gameReady", "loadData")] == ["firstFrameReady", "loadData", "gameReady"]
            assert self.requests.index(SDK) < self.requests.index(self.game.removesuffix("index.html") + "host.js")
            self.record_transfer(package, ready)
            self.result.update(firstFrame=first, gameReady=state)
            self.check_fit(state)
            self.capture("menu")
            self.milestone("gameReady received with an interactive painted menu")
        finally:
            if pause_gate is not None:
                pause_gate.set()

    def record_transfer(self, package, ready):
        limit = ready["state"]["at"] + 1
        assets = [t for t in ready["timings"] if t["url"].startswith(self.game.removesuffix("index.html"))
                  and 0 < t["responseEnd"] <= limit and t["encodedBytes"] > 0]
        names = {urlsplit(t["url"]).path.split("/")[-1] for t in assets}
        required = {"index.html", "index.js", "index.pck", "host.js", "index.audio.worklet.js",
                    "index.audio.position.worklet.js", package["wasm"]["file"]}
        assert required <= names, assets
        encoded = sum(t["encodedBytes"] for t in assets)
        assert encoded < 30 * MIB, {"encoded": encoded, "resources": assets}
        self.result["initialDownload"] = {"gameEncodedBodyBytes": encoded, "targetUnder15MiB": encoded < 15 * MIB,
                                          "gameTransferBytes": sum(t["transferBytes"] for t in assets),
                                          "gameAssets": assets, "excludesLocalSDKStub": True,
                                          "navigationToReadyMs": limit - 1, "targetUnder5s": limit - 1 < 5000}

    def controls(self):
        raw = self.frame.locator("#canvas").get_attribute("data-controls")
        assert raw, "No passive control geometry was published by the game"
        data = json.loads(raw)
        assert isinstance(data, list) and all(isinstance(item, dict) for item in data), data
        controls = {item["label"]: [item[key] for key in ("x", "y", "width", "height")] for item in data}
        assert len(controls) == len(data), data
        return controls

    def rect(self, control):
        controls = self.controls()
        assert control in controls, controls
        rect = controls[control]
        assert len(rect) == 4 and all(math.isfinite(x) for x in rect), rect
        return rect

    def click(self, control):
        x, y, w, h = self.rect(control)
        assert 0 <= x < x + w <= 1.001 and 0 <= y < y + h <= 1.001, (control, x, y, w, h)
        box = self.frame.locator("#canvas").bounding_box()
        assert box["width"] * w >= 47.5 and box["height"] * h >= 47.5, (control, box, w, h)
        press(self.page, box, (x + w / 2) * box["width"], (y + h / 2) * box["height"], self.device == "touch")

    def check_fit(self, state=None, *, hosted=True):
        state = state or self.state()
        vw, vh = state["viewport"]
        x, y, w, h = state["box"]
        assert w > 0 and h >= w and x >= -1 and y >= -1 and x + w <= vw + 1 and y + h <= vh + 1, state
        assert abs((vw - w) / 2 - x) <= 2 and state["document"] == [vw, vh], state
        if state["screen"] == "menu":
            mode = re.search(r"Difficulty: (Easy|Normal|Hard)\.", state["label"])
            assert mode and set(self.controls()) == {*MENU, "Difficulty: " + mode[1]}, self.controls()
            for name, (left, top, width, height) in self.controls().items():
                assert 0 <= left < left + width <= 1.001 and 0 <= top < top + height <= 1.001, name
                assert min(w * width, h * height) >= 47.5, (name, w * width, h * height)
            assert self.frame.locator("#preview").is_visible() != hosted, "wrong preview badge visibility"
        if state["screen"] in ("ready", "running"):
            assert re.search(r"Hook \d+ of 16\b", state["label"]), state
        return {key: state[key] for key in ("viewport", "box", "backing", "label", "pixelRatio")}

    def resize(self, width, height):
        self.page.set_viewport_size({"width": width, "height": height})
        self.frame.wait_for_function(
            "size => innerWidth === size[0] && innerHeight === size[1] && bp37Probe.snapshot().box[3] === size[1]",
            arg=[width, height],
        )
        self.frame.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")

    def responsive_menu(self):
        original = self.page.viewport_size
        geometries = []
        for width, height in [(280, 995), (360, 360), (1056, 297)]:
            self.resize(width, height)
            geometries.append(self.check_fit(self.wait("menu")))
        self.resize(original["width"], original["height"])
        self.result["menuAspectProbes"] = geometries

    def difficulty(self, current, wanted, writable, *, accept_write=True):
        self.wait("menu", f"Difficulty: {current}.")
        count = len(self.events("saveData"))
        self.click("Difficulty: " + current)
        state = self.wait("menu", f"Difficulty: {wanted}.")
        assert "Best: 0 mixes." in state["label"], state
        if not writable:
            assert "session only" in state["label"].lower(), state
            self.page.wait_for_timeout(300)
            assert len(self.events("saveData")) == count and not self.events("premature-save"), self.events()
            self.milestone("real difficulty change remained session-only")
            return None
        save = self.event("saveData", count + 1)
        data = decode(save["value"])
        assert data["difficulty"] == wanted and data["bests"] == {}, data
        assert set(data) == {"difficulty", "bests", "settings", "music", "effects"}, data
        self.reply(save, accept_write)
        self.wait("menu", "Saved to YouTube" if accept_write else "this session only")
        self.milestone("real difficulty change sent to SDK")
        return save["value"]

    def settings(self):
        self.click("Settings")
        self.wait("settings")
        controls = self.controls()
        assert {"Music: 100%", "Effects: 100%", "Back"} <= controls.keys(), controls
        assert not any(c.lower().startswith(("sound", "mute", "audio")) for c in controls), controls
        assert not self.frame.locator("a[href], form, [role=link]").count(), "unexpected exit/link surface"
        self.result["settingsControls"] = controls
        self.capture("settings")
        self.click("Back")
        self.wait("menu")

    def escape(self):
        for _ in range(4):
            if self.frame.evaluate("document.activeElement?.id") == "canvas":
                break
            self.page.keyboard.press("Tab")
        assert self.frame.evaluate("document.activeElement?.id") == "canvas", "canvas not reachable by keyboard"
        before = len(self.frame.evaluate("bp37Probe.keys"))
        self.page.keyboard.press("Escape")
        self.frame.wait_for_function("n => bp37Probe.keys.length > n", arg=before)
        event = self.frame.evaluate("bp37Probe.keys.at(-1)")
        assert event == {"key": "Escape", "trusted": True, "prevented": False, "target": "canvas"}, event
        assert self.state()["screen"] == "ready" and not self.state()["paused"], self.state()
        self.result["escape"] = event

    def audio(self, ms):
        return self.frame.evaluate("ms => bp37Probe.audioWindow(ms)", ms)

    def hold(self, screen, ms, *, resize=False):
        self.wait(screen)
        original = self.state()
        self.send("pause")
        paused = self.state()
        assert paused["paused"] and paused["inert"] and paused["screen"] == screen, paused
        keys = len(self.frame.evaluate("bp37Probe.inputs"))
        requests = len(self.requests)
        box = self.frame.locator("#canvas").bounding_box()
        press(self.page, box, box["width"] * .45, box["height"] * .45, self.device == "touch")
        if resize:
            viewport = self.page.viewport_size
            self.page.set_viewport_size({"width": viewport["width"] + 54, "height": viewport["height"] - 28})
        self.page.wait_for_timeout(ms)
        still = self.state()
        assert len(self.frame.evaluate("bp37Probe.inputs")) == keys, "paused canvas accepted pointer input"
        assert len(self.requests) == requests, self.requests[requests:]
        assert (still["screen"], still["label"], still["drawCount"], still["tick"]) == (
            paused["screen"], paused["label"], paused["drawCount"], paused["tick"]), (paused, still)
        assert still["inert"] and still["paused"] and still["label"] == original["label"], still
        if resize:
            assert still["backing"] == paused["backing"] and still["viewport"] != paused["viewport"], still
        mute = self.audio(120)
        assert mute["maxRms"] <= SILENT_RMS, mute
        self.send("resume")
        after = self.state()
        assert not after["paused"] and not after["inert"], after
        self.frame.wait_for_function("draws => bp37Probe.snapshot().drawCount > draws",
                                     arg=still["drawCount"], timeout=5000)
        if resize:
            self.frame.wait_for_function("old => bp37Probe.snapshot().backing.join() !== old.join()",
                                         arg=paused["backing"], timeout=5000)
            self.check_fit()
            self.page.set_viewport_size(viewport)
        self.result.setdefault("suspends", []).append({
            "requestedWaitMs": ms, "before": original, "paused": paused, "still": still,
            "afterResume": after, "audio": mute, "resizedWhileSuspended": resize,
        })
        self.milestone(f"{screen} SDK suspend/resume kept rendering and input frozen")

    def drag(self, points):
        box = self.frame.locator("#canvas").bounding_box()
        points = [(box["x"] + x * box["width"], box["y"] + y * box["height"], delay)
                  for x, y, delay in points]
        if self.device == "touch":
            cdp = self.context.new_cdp_session(self.page)
            try:
                for i, (x, y, delay) in enumerate(points):
                    cdp.send("Input.dispatchTouchEvent", {
                        "type": "touchStart" if i == 0 else "touchMove",
                        "touchPoints": [{"x": x, "y": y, "id": 1}],
                    })
                    self.page.wait_for_timeout(delay)
                cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
            finally:
                cdp.detach()
        else:
            for i, (x, y, delay) in enumerate(points):
                self.page.mouse.move(x, y)
                if i == 0:
                    self.page.mouse.down()
                self.page.wait_for_timeout(delay)
            self.page.mouse.up()

    def play(self, *, audio=False):
        if audio:
            self.hold("menu", 650, resize=True)
        self.click("Play Endless")
        self.wait("ready", "Bedroom Mix 1")
        self.check_fit()
        self.escape()
        self.click("Pause")
        self.wait("paused")
        assert "Menu" in self.controls() and "Exit" not in self.controls(), self.controls()
        self.capture("paused")
        self.click("Resume")
        self.wait("ready", "Bedroom Mix 1")
        original = self.page.viewport_size
        alternate = {"width": 844, "height": 390} if self.device == "touch" else {"width": 390, "height": 700}
        self.resize(alternate["width"], alternate["height"])
        rotated = self.wait("ready", "Hook 1 of 16")
        self.result["reflow"] = self.check_fit(rotated)
        self.capture("reflow")
        self.resize(original["width"], original["height"])
        self.drag([(0.28, 0.20, 45), (0.32, 0.21, 45), (0.37, 0.22, 0)])
        self.wait("running")
        self.resize(alternate["width"], alternate["height"])
        self.result["reflowWhileRunning"] = self.check_fit(self.wait("running", "Hook 1 of 16"))
        self.resize(original["width"], original["height"])
        if audio:
            self.hold("running", 2600)
            initial = self.audio(150)
            self.result["audio"] = {"initialHostMuted": initial}
            assert initial["maxRms"] <= SILENT_RMS, initial
            self.send("audio", {"enabled": True})
            active = self.audio(410)
            self.result["audio"]["hostEnabledWhileRunning"] = active
            assert active["maxRms"] > SILENT_RMS * 10, active
            self.send("audio", {"enabled": False})
            self.page.wait_for_timeout(110)
            muted = self.audio(160)
            assert muted["maxRms"] <= SILENT_RMS and muted["nodes"] > 0, muted
            self.result["audio"]["hostMutedWhileRunning"] = muted
        terminal = "death" if "Difficulty: Hard." in label(self.frame) else "rescue"
        result = self.wait(terminal)
        assert "Bedroom Mix 1" in result["label"], result
        if terminal == "death":
            assert "2 lives." in result["label"] and "rescues left" not in result["label"], result
        else:
            assert "Easy" in result["label"] or "Rescue" in result["label"] or "Kai:" in result["label"], result
        self.result["realOmission"] = result["label"]
        self.milestone(f"{self.device} gesture reached {terminal} through real simulation")
        self.capture("omission")
        if audio:
            self.hold(terminal, 2600)
            self.wait("ready", "Bedroom Mix 1")
        trusted = self.frame.evaluate("bp37Probe.inputs")
        wanted = ("touchstart", "touchend") if self.device == "touch" else ("mousedown", "mouseup")
        assert set(wanted) <= {i["type"] for i in trusted if i["trusted"]}, trusted
        self.result["trustedPointerEvents"] = trusted

    def finish(self, inspect=True):
        try:
            if self.frame is not None:
                if not inspect and (self.frame.is_detached() or self.page.is_closed()):
                    return
                snapshot = self.state()
                self.result["final"] = snapshot
                diagnostics = self.frame.evaluate("({storage: bp37Probe.storage, csp: bp37Probe.violations, "
                                                  "hooks: bp37Probe.hooks, orientation: bp37Probe.orientation})")
                self.result.update(diagnostics, sdkEvents=self.events())
                if inspect:
                    assert not any(diagnostics[key] for key in ("storage", "csp", "orientation")) \
                        and not snapshot["lost"], diagnostics
                    assert not self.events("premature-save") and not self.events("external-score"), self.events()
                    if self.sdk_available:
                        assert all(len(self.events(event)) == 1 for event in
                                   ("firstFrameReady", "loadData", "gameReady")), self.events()
                    calls = [h["name"] for h in diagnostics["hooks"] if h["kind"] == "call"]
                    if "suspends" in self.result:
                        assert calls == ["pauseMainLoop", "resumeMainLoop"] * len(self.result["suspends"]), diagnostics
                    if snapshot["heap"] is not None:
                        assert snapshot["heap"]["peakSampled"] < 512_000_000, snapshot["heap"]
            if inspect:
                unexpected = [(url, reason) for url, reason in self.failed
                              if url not in self.allowed_abort or reason != "net::ERR_ABORTED"]
                assert not self.blocked and not self.errors and not unexpected and len(self.context.pages) == 1, self.result
                assert all(status == 200 for _, status in self.responses), self.responses
        finally:
            self.context.close()

    def preview(self):
        self.sdk_available = False
        self.page.goto(self.site, wait_until="load")
        self.page.evaluate("url => bp37Host.start(url, false)", self.game)
        self.frame = until(self.page, lambda: self.page.frame(url=self.game), "preview iframe")
        before = self.wait("menu", "Difficulty: Normal.", timeout=60000)
        self.frame.locator("#preview").wait_for(state="visible")
        assert "Session-only preview" in self.frame.locator("#preview").inner_text()
        assert before["mode"] == "preview", before
        self.frame.wait_for_function("() => !bp37Probe.snapshot().inert && !bp37Probe.snapshot().overlay")
        self.check_fit(hosted=False)
        self.difficulty("Normal", "Hard", writable=False)
        self.frame.locator("#preview").wait_for(state="visible")
        assert not self.frame.evaluate("bp37Probe.storage.length || bp37Probe.violations.length")
        self.page.evaluate("url => bp37Host.start(url, false)", self.game)
        self.wait("menu", "Difficulty: Normal.", timeout=60000)
        self.frame.wait_for_function("() => !bp37Probe.snapshot().inert && !bp37Probe.snapshot().overlay")
        assert not self.events("firstFrameReady") and not self.events("saveData"), self.events()
        self.result["previewBadge"] = self.frame.locator("#preview").inner_text()
        self.milestone("session-only preference reverted on iframe reload")


TEST_HOST = Path(__file__).with_name("playables_test_host.js")


@contextmanager
def scenario(browser, sites_, package, probe, record, name, device, output, verbose):
    host, url, _ = sites_
    result = {"case": name, "input": device}
    record["runs"].append(result)
    test = Hosted(browser, host, url, package, probe, device, result)
    test.output = output if name in ("paused-cold-start", "restore-real-difficulty") else None
    test.verbose = verbose
    try:
        yield test
    except Exception:
        try:
            test.capture("failure")
        except Error:
            pass
        test.finish(inspect=False)
        raise
    else:
        test.finish()


def exercise(browser, endpoints, package, probe, record, output=None, verbose=False):
    def case(name, device="mouse"):
        return scenario(browser, endpoints, package, probe, record, name, device, output, verbose)

    with case("paused-cold-start") as app:
        app.boot(package, pause_gate=endpoints[2])
        app.wait("menu", "Best: 0 mixes.")
        app.responsive_menu()
        app.settings()
        saved = app.difficulty("Normal", "Hard", writable=True)
        app.play(audio=True)
    for name, ok, data in (
        ("failed-read", False, None),
        ("malformed-save", True, SCHEMA + '{"difficulty":"Hard","bests":{"Hard":[99,0]}}'),
        ("malformed-sdk-type", True, {"unexpected": "not an opaque string"}),
    ):
        with case(name) as app:
            app.boot(package, ok=ok, value=data)
            app.wait("menu", "Best: 0 mixes.")
            app.difficulty("Normal", "Hard", writable=False)
    with case("failed-write") as app:
        app.boot(package)
        app.difficulty("Normal", "Hard", writable=True, accept_write=False)
        app.page.wait_for_timeout(300)
        assert len(app.events("saveData")) == 1, app.events()
    with case("restore-real-difficulty", "touch") as app:
        app.boot(package, ok=True, value=saved)
        app.wait("menu", "Difficulty: Hard.")
        app.wait("menu", "Saved to YouTube")
        assert not app.events("saveData"), app.events()
        app.settings()
        app.play()
    with case("session-only-loopback") as app:
        app.preview()
    record["realCloudProgress"] = {"kind": "selected difficulty", "value": decode(saved),
                                   "browserBest": "not tested; no verified real clear replay provided"}


@contextmanager
def workspace():
    work = Path.cwd() / "AlphaBuilds"
    work.mkdir(exist_ok=True)
    root = work / (".bp37-browser-" + uuid4().hex)
    root.mkdir()
    saved_env = {key: os.environ.get(key) for key in ("TMP", "TEMP", "TMPDIR")}
    try:
        payload, scratch = root / "zip", root / "browser-state"
        payload.mkdir()
        scratch.mkdir()
        for key in saved_env:
            os.environ[key] = str(scratch)
        yield payload
    finally:
        for key, value in saved_env.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        shutil.rmtree(root)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path, required=True, help="flat upload archive; always freshly extracted")
    parser.add_argument("--out", type=Path, help="optional JSON receipt path (default: stdout)")
    parser.add_argument("--screenshots", action="store_true", help="save selected evidence beside --out")
    parser.add_argument("--verbose", action="store_true", help="print completed milestones on stderr")
    parser.add_argument("--browser", choices=("msedge", "chromium", "chrome"), default="msedge")
    parser.add_argument("--sha256", help="require this exact SHA-256 of the upload ZIP")
    parser.add_argument("--gzip-content-encoding", action="store_true",
                        help="serve a .wasm.gz entry with Content-Encoding: gzip instead of opaque bytes")
    args = parser.parse_args()
    if args.screenshots and not args.out:
        parser.error("--screenshots requires --out")
    if args.out and not args.out.parent.is_dir():
        parser.error("--out's parent directory must already exist")
    record = {"platform": platform.platform(), "browser": args.browser,
              "scope": "local SDK stub over a cross-origin iframe; not the official suite or a handset",
              "recommendedCsp": CSP,
              "heapMeasurement": "Chromium performance.memory snapshots at 100 ms (when available); "
                                 "not an aggregate process/RSS, GPU, WASM linear memory, or iOS result",
              "runs": []}
    try:
        with workspace() as root:
            package = extract(args.zip, root)
            record["package"] = package
            assert not args.sha256 or args.sha256.lower() == package["sha256"], "upload SHA-256 mismatch"
            probe = TEST_HOST.read_bytes()
            with sites(root, package, probe, args.gzip_content_encoding) as endpoints, sync_playwright() as pw:
                browser = pw.chromium.launch(channel=None if args.browser == "chromium" else args.browser,
                                             chromium_sandbox=True, args=["--enable-precise-memory-info"])
                try:
                    record["browserVersion"] = browser.version
                    exercise(browser, endpoints, package, probe.decode("utf-8"), record,
                             output=args.out if args.screenshots else None, verbose=args.verbose)
                finally:
                    browser.close()
        record["passed"] = True
    except (AssertionError, BadZipFile, Error, OSError, ValueError, KeyError, TypeError) as error:
        record.update(passed=False, error=str(error) or f"{type(error).__name__}: see the last run")
    result = json.dumps(record, indent=2) + "\n"
    if args.out:
        args.out.write_text(result, encoding="utf-8")
        print(f"{'PASS' if record['passed'] else record['error']}: {args.out}")
    else:
        sys.stdout.write(result)
    return 0 if record["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
