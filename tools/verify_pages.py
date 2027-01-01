"""Drive the exported game via real browser input, with a fresh profile per device.

Use --crane-practice --revision <full SHA> for the focused lesson receipt.
For a build marked "local", pin the SHA-256 of its build.json with --build-sha256.
"""

import argparse
import base64
from contextlib import contextmanager
from datetime import datetime, timezone
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import math
from pathlib import Path
import platform
import re
from threading import Thread
from time import monotonic
from urllib.parse import urlsplit

from playwright.sync_api import Error, sync_playwright


PREFIX = "/Blindfold-Platformer/"
LIVE = "https://zanark.github.io" + PREFIX
MIME = {".html": "text/html", ".js": "text/javascript", ".css": "text/css",
        ".wasm": "application/wasm", ".svg": "image/svg+xml", ".png": "image/png"}
PRACTICE_FILES = ("index.html", "index.js", "index.pck", "index.wasm", "pages.js", "pages.css")
PRACTICE_TITLE = "Ride the beam"
RIDING = "Riding the attached beam"
GRABBING = "Grabbing the ledge"

# RescueHUD draws a cream (#fff1d2) outline with a dark rim, not a solid disk.
# Sample the browser screenshot, never the WebGL context or an internal hit map.
RING_PIXELS = """async ({png, x, y}) => {
    const bytes = Uint8Array.from(atob(png), c => c.charCodeAt(0));
    const image = await createImageBitmap(new Blob([bytes], {type: "image/png"}));
    const size = 29;
    const left = Math.floor(x) - 14, top = Math.floor(y) - 14;
    const patch = new OffscreenCanvas(size, size).getContext("2d");
    patch.drawImage(image, left, top, size, size, 0, 0, size, size);
    image.close();
    const data = patch.getImageData(0, 0, size, size).data;
    const sectors = new Set();
    let inside = 0, paleInside = 0;
    for (let i = 0; i < data.length; i += 4) {
        const dx = left + (i / 4) % size + 0.5 - x;
        const dy = top + Math.floor(i / (4 * size)) + 0.5 - y;
        const distance = Math.hypot(dx, dy);
        const [r, g, b] = [data[i], data[i + 1], data[i + 2]];
        const pale = r >= 147 && g >= 133 && b >= 110 &&
            r >= g && r - g <= 30 && g - b >= 7 && r - b <= 65;
        if (distance < 6) {
            inside++;
            if (pale) paleInside++;
        } else if (distance >= 7.5 && distance <= 12.5 && pale) {
            sectors.add(Math.floor((Math.atan2(dy, dx) + Math.PI) * 8 / Math.PI) % 16);
        }
    }
    return {paleSectors: sectors.size, paleCenterFraction: paleInside / inside};
}"""


@contextmanager
def site(root):
    if root is None:
        yield LIVE
        return
    root = root.resolve(strict=True)
    files = json.loads((root / "build.json").read_bytes())["sha256"]
    for name, sha in files.items():
        path = root / name
        assert path.resolve().parent == root and hashlib.sha256(path.read_bytes()).hexdigest() == sha, name

    class Static(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def do_GET(self):
            path = urlsplit(self.path).path
            name = path.removeprefix(PREFIX) or "index.html"
            if not path.startswith(PREFIX) or name not in {*files, "build.json"}:
                self.send_error(404)
                return
            data = (root / name).read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", MIME.get(Path(name).suffix, "application/octet-stream"))
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

    with ThreadingHTTPServer(("127.0.0.1", 0), Static) as http:
        thread = Thread(target=http.serve_forever)
        thread.start()
        try:
            yield f"http://127.0.0.1:{http.server_port}{PREFIX}"
        finally:
            http.shutdown()
            thread.join()


def wait(page, screen, mode):
    canvas = page.locator(f'canvas[data-screen="{screen}"][aria-label*="{mode} mode"]')
    canvas.wait_for(timeout=30000)
    page.wait_for_timeout(350)
    box = canvas.bounding_box()
    assert (box["height"] > box["width"]) == (mode == "phone"), (screen, mode, box)
    return box


def press(page, box, x, y, touch):
    click = page.touchscreen.tap if touch else page.mouse.click
    click(box["x"] + x, box["y"] + y)


def menu_point(box, action, continuing):
    w, h = box["width"], box["height"]
    margin = min(24, max(8, int(min(w, h) * .035)))
    count = 8 if continuing else 7
    width = w - 2 * margin
    if width >= count * 86:
        cols = count
        width = min(width, 940)
    else:
        cols = 4 if width >= 336 or h - 2 * margin < 350 else 3
    rows = math.ceil(count / cols)
    if action == "crane-practice":
        # RescueHUD puts practice above the existing rows, not in the button grid.
        return w / 2, h - margin - 24 - 56 * rows
    index = ["start", "endless", "levels", "tutorial", "settings", "exit", "switch"].index(action)
    index += int(continuing)
    row, col = divmod(index, cols)
    pitch = (width + 8) / cols
    span = cols - col if index == count - 1 else 1
    x = (w - width) / 2 + pitch * (col + span / 2) - 4
    return x, h - margin - 24 - 56 * (rows - row - 1)


def menu(page, mode, action, touch, continuing=False):
    box = wait(page, "menu", mode)
    press(page, box, *menu_point(box, action, continuing), touch)


def label(page):
    return page.locator("#canvas").get_attribute("aria-label")


def difficulty(page, mode, touch, current, wanted, continuing=False):
    menu(page, mode, "settings", touch, continuing)
    box = wait(page, "settings", mode)
    w, h = box["width"], box["height"]
    margin = min(24, max(8, int(min(w, h) * .035)))
    width, height = min(438, w - 2 * margin), min(376, h - 2 * margin)
    nav = (h + height) / 2 - 32
    stacked = height - 16 >= 5 * 56
    assert f"Difficulty: {current}." in label(page)
    choices = ("Easy", "Normal", "Hard")
    while current != wanted:
        press(page, box, w / 2 if stacked else (w / 2 - (width - 8) / 4),
              nav - 56 if stacked else nav, touch)
        current = choices[(choices.index(current) + 1) % len(choices)]
        page.locator(f'canvas[data-screen="settings"][aria-label*="Difficulty: {current}."]').wait_for(timeout=3000)
    press(page, box, w / 2 if stacked else (w / 2 + (width - 8) / 4), nav, touch)
    wait(page, "menu", mode)


def start_story(page, mode, touch, continuing=False):
    menu(page, mode, "start", touch, continuing)
    box = wait(page, "moving", mode)
    margin = min(24, max(8, int(min(box["width"], box["height"]) * .035)))
    press(page, box, box["width"] - margin - 35, margin + 24, touch)
    wait(page, "ready", mode)
    hooks = 16 if mode == "phone" else 8
    assert f"Hook 1 of {hooks}" in label(page)


def omit_bridge(page, mode, touch, result):
    box = wait(page, "ready", mode)
    # Aim in empty space, leaving the crane attached. No game API or seeded state.
    press(page, box, box["width"] * .28, box["height"] * .25, touch)
    wait(page, "running", mode)
    return wait(page, result, mode)


def to_menu(page, mode, touch, *, paused=False):
    if not paused:
        box = wait(page, "ready", mode)
        margin = min(24, max(8, int(min(box["width"], box["height"]) * .035)))
        press(page, box, box["width"] - margin - 24, margin + 24, touch)
    box = wait(page, "paused", mode)
    press(page, box, box["width"] / 2 + 53, box["height"] / 2 + 89, touch)
    wait(page, "menu", mode)


def tutorial(page, mode, touch, out, context):
    menu(page, mode, "tutorial", touch)
    box = wait(page, "ready", mode)
    # First lesson, aim at the middle of the gap and let the swing settle.
    if touch:
        # Hook and desired movement in the same world units as the mouse drill.
        w, h = box["width"], box["height"]
        scale = min(w / 214, h / 244)
        extent = (round(w / scale), round(h / scale))
        x = (109 + (extent[0] - 320) // 2) * w / extent[0]
        y = (round(extent[1] * .55) - 128 + 77) * h / extent[1]
        distance = 46 * w / extent[0]
        cdp = context.new_cdp_session(page)
        try:
            for step in range(5):
                cdp.send("Input.dispatchTouchEvent", {
                    "type": "touchStart" if step == 0 else "touchMove",
                    "touchPoints": [{"x": box["x"] + x + distance * step / 4,
                                     "y": box["y"] + y, "id": 1}],
                })
            page.wait_for_timeout(2350)
            cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
        finally:
            cdp.detach()
    else:
        page.mouse.move(box["x"] + 349, box["y"] + 282)
        page.mouse.down()
        page.mouse.move(box["x"] + 496, box["y"] + 282, steps=4)
        page.wait_for_timeout(2390)
        page.mouse.up()
    wait(page, "lesson_done", mode)
    assert "Milo:" not in label(page)
    page.screenshot(path=out / f"{mode}-result.png")
    # No Enter, tap, or Next button: leave the door entirely to the walker.
    wait(page, "ready", mode)
    assert "Clear the post" in label(page)
    to_menu(page, mode, touch)


def saved(page):
    return page.evaluate("""async () => {
      if (!(await indexedDB.databases()).some(db => db.name === 'blindfold-pages-v1')) return {};
      const db = await new Promise((ok, fail) => {
        const req = indexedDB.open('blindfold-pages-v1');
        req.onsuccess = () => ok(req.result);
        req.onerror = () => fail(req.error);
      });
      const result = {};
      for (const key of ['portrait', 'landscape']) {
        const value = await new Promise((ok, fail) => {
          const req = db.transaction('campaign').objectStore('campaign').get('bp23-brothers-v1:'+key);
          req.onsuccess = () => ok(req.result);
          req.onerror = () => fail(req.error);
        });
        if (value) {
          const data = JSON.parse(value.slice(value.indexOf(':') + 1));
          result[key] = { lives: data.lives, difficulty: data.difficulty || 'Normal', cleared: data.cleared };
        }
      }
      db.close();
      return result;
    }""")


def exercise(browser, url, out, touch):
    device = "touch" if touch else "mouse"
    mode, other = ("phone", "desktop") if touch else ("desktop", "phone")
    errors, responses = [], {}
    context = browser.new_context(viewport={"width": 390, "height": 844} if touch
                                  else {"width": 1024, "height": 640},
                                  has_touch=touch, is_mobile=touch, device_scale_factor=2 if touch else 1,
                                  service_workers="block")
    page = context.new_page()
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("console", lambda msg: errors.append(msg.text[:400]) if msg.type == "error" else None)
    page.on("response", lambda r: responses.update({urlsplit(r.url).path: r.status}))

    def capture(name):
        page.screenshot(path=out / f"{device}-{name}.png")

    try:
        page.goto(url, wait_until="domcontentloaded")
        wait(page, "menu", mode)
        assert "Difficulty: Normal." in label(page)
        assert not page.evaluate("crossOriginIsolated")
        capture("default")
        menu(page, mode, "switch", touch)
        wait(page, "menu", other)
        assert urlsplit(page.url).query == "mode=" + other
        capture("switched")
        page.reload(wait_until="domcontentloaded")
        wait(page, "menu", other)
        menu(page, other, "switch", touch)
        tutorial(page, mode, touch, out, context)
        key = "portrait" if touch else "landscape"
        start_story(page, mode, touch)
        for remaining in [2, 1, 0]:
            omit_bridge(page, mode, touch, "rescue")
            line = label(page)
            assert "Normal" in line and "3 lives." in line and f"{remaining} crane rescue" in line, line
            if remaining == 2:
                capture("normal-rescue")
            wait(page, "ready", mode)
            line = label(page)
            assert "Hook 1 of" in line and f"{remaining} crane rescue" in line, line
            if remaining == 2:
                to_menu(page, mode, touch)
                start_story(page, mode, touch)
                assert "2 crane rescues left." in label(page), label(page)
        omit_bridge(page, mode, touch, "death")
        assert "2 lives." in label(page) and "0 crane rescues left." in label(page), label(page)
        capture("normal-out-of-rescues")
        wait(page, "ready", mode)
        assert saved(page) == {key: {"lives": 2, "difficulty": "Normal", "cleared": []}}, saved(page)
        page.set_viewport_size({"width": 844, "height": 390} if touch else {"width": 1100, "height": 700})
        wait(page, "paused", mode)
        capture("paused")
        to_menu(page, mode, touch, paused=True)
        page.set_viewport_size({"width": 390, "height": 844} if touch else {"width": 1024, "height": 640})
        difficulty(page, mode, touch, "Normal", "Hard", continuing=True)
        start_story(page, mode, touch, continuing=True)
        omit_bridge(page, mode, touch, "death")
        assert "Difficulty: Hard. 2 lives." in label(page) and "crane rescues left" not in label(page), label(page)
        capture("hard-fall")
        wait(page, "ready", mode)
        to_menu(page, mode, touch)
        difficulty(page, mode, touch, "Hard", "Easy", continuing=True)
        # A reload restores the selected mode. An Easy start or fall must not refill or use the stored lives.
        page.reload(wait_until="domcontentloaded")
        wait(page, "menu", mode)
        assert "Difficulty: Easy." in label(page), label(page)
        start_story(page, mode, touch, continuing=True)
        omit_bridge(page, mode, touch, "rescue")
        assert "Unlimited crane rescues." in label(page) and "2 lives." not in label(page), label(page)
        capture("easy-rescue")
        wait(page, "ready", mode)
        to_menu(page, mode, touch)
        menu(page, mode, "switch", touch, continuing=True)
        wait(page, "menu", other)
        assert "Difficulty: Normal." in label(page), label(page)
        menu(page, other, "endless", touch)
        wait(page, "ready", other)
        line = label(page)
        assert "Bedroom Mix 1" in line and f"Hook 1 of {8 if touch else 16}" in line \
            and "3 crane rescues left." in line, line
        capture("endless")
        assert saved(page) == {key: {"lives": 2, "difficulty": "Easy", "cleared": []}}, saved(page)
        assert all(responses.get(PREFIX + f) == 200 for f in
                   ["index.wasm", "index.pck", "index.js", "pages.js", "pages.css"]), responses
        assert not errors, errors
        return {"input": device, "opened": mode, "endless": other, "saves": saved(page),
                "autoLesson": "Clear the post", "tutorialDrag": True, "autoRetry": True,
                "normalCatches": 3, "hardLifeLost": True, "easyLifePreserved": True}
    except Exception:
        capture("failure")
        print(device, page.url, page.locator("canvas").get_attribute("aria-label"), errors[:5], flush=True)
        raise
    finally:
        context.close()


def practice_build(pw, url, expected, expected_sha, receipt):
    request = pw.request.new_context(extra_http_headers={"Cache-Control": "no-cache"})
    try:
        response = request.get(url + "build.json", max_redirects=0)
        assert response.status == 200, f"build.json returned HTTP {response.status}"
        data = response.body()
    finally:
        request.dispose()
    sha = hashlib.sha256(data).hexdigest()
    build = json.loads(data)
    receipt["build"] = {**build, "manifestSha256": sha}
    assert build["revision"] == expected, f"Expected revision {expected}, received {build['revision']}"
    if expected_sha:
        assert sha == expected_sha, f"Expected build.json SHA-256 {expected_sha}, received {sha}"
    for name in PRACTICE_FILES:
        assert re.fullmatch(r"[a-f0-9]{64}", build["sha256"].get(name, "")), f"Missing hash for {name}"
    return build["sha256"]


def track_practice_assets(page, url, entry):
    paths = {url + name: name for name in PRACTICE_FILES if name != "index.html"}
    paths[entry] = "index.html"
    responses = {}
    page.on("response", lambda item: responses.update({paths[item.url]: item}) if item.url in paths else None)
    return responses


def check_practice_assets(responses, context, hashes, receipt):
    for name in PRACTICE_FILES:
        assert name in responses, f"The browser did not load {name}"
        response = responses[name]
        assert response.status == 200 and not response.from_service_worker, f"Unexpected response for {name}"
        # The inspector can evict or clip the 38 MB WASM response.
        proof = "browser-response"
        if name != "index.wasm":
            data = response.body()
        else:
            copy = context.request.get(response.url, headers={"Cache-Control": "no-cache", "Accept-Encoding": "identity"})
            try:
                assert copy.status == 200
                data = copy.body()
                proof = "independent-http-readback"
            finally:
                copy.dispose()
        sha = hashlib.sha256(data).hexdigest()
        receipt[name] = {"sha256": sha, "bytes": len(data), "http": response.status, "hashSource": proof}
        assert sha == hashes[name], f"{name} differs from build.json: {sha}"


def practice_trace(page):
    return page.evaluate_handle("""() => {
        const canvas = document.getElementById("canvas");
        const stages = [], pointers = [];
        const record = () => {
            const screen = canvas.dataset.screen, label = canvas.getAttribute("aria-label");
            const last = stages.at(-1);
            if (last?.screen === screen && last?.label === label) return;
            stages.push({index: stages.length, screen, label, atMs: performance.now()});
        };
        record();
        new MutationObserver(record).observe(canvas, {
            attributes: true, attributeFilter: ["data-screen", "aria-label"]
        });
        canvas.addEventListener("pointerdown", event => pointers.push({
            type: event.pointerType, trusted: event.isTrusted, x: event.clientX, y: event.clientY
        }), {passive: true});
        return {stages, pointers};
    }""")


def practice_stage(page, trace, mode, screen, text="", *, after=0):
    layout = "vertical phone" if mode == "phone" else "desktop"
    match = {"prefix": f"{PRACTICE_TITLE}, {layout} mode, {screen.replace('_', ' ')}.",
             "screen": screen, "text": text, "after": after}
    # A DOM-only observer retains the short ledge label even if the driver wakes a frame late.
    event = page.wait_for_function("""({trace, match}) => trace.stages.slice(match.after + 1).find(stage =>
        ["paused", "rescue", "death", "lesson_fall", "lesson_done"].includes(stage.screen) ||
        (stage.screen === match.screen && stage.label?.startsWith(match.prefix) &&
         stage.label.includes(match.text)))""", arg={"trace": trace, "match": match}, timeout=12000).json_value()
    assert event["screen"] == screen and event["label"].startswith(match["prefix"]) \
        and text in event["label"], f"Expected {screen} {text!r}, observed {event['label']!r}"
    return event["index"]


def practice_ring_point(box, backing, touch, transfer):
    # Stage.field_size/field_origin for the single-floor lesson, in backing then CSS units.
    minimum = (214, 244) if touch else (320, 200)
    scale = min(backing[0] / minimum[0], backing[1] / minimum[1])
    w, h = (math.floor(size / scale + .5) for size in backing)
    origin = ((w - 320) // 2, math.floor(h * (.55 if h > w else .62) + .5) - 128)
    # Brothers._cable_hint cancels portrait rail rise against extra cable.
    world = (195, 92) if transfer else (140, 96)
    return ((origin[0] + world[0]) * box["width"] / w,
            (origin[1] + world[1]) * box["height"] / h)


def practice_ring(page, out, box, point):
    x, y = box["x"] + point[0], box["y"] + point[1]
    deadline = monotonic() + 5
    while True:
        png = page.screenshot(scale="css", timeout=3000)
        evidence = page.evaluate(RING_PIXELS, {"png": base64.b64encode(png).decode("ascii"), "x": x, "y": y})
        if evidence["paleSectors"] >= 12 and evidence["paleCenterFraction"] < .65:
            out.write_bytes(png)
            return evidence
        if monotonic() >= deadline:
            out.write_bytes(png)
            raise AssertionError(f"No rendered pale ring at ({x:.1f}, {y:.1f}): {evidence}")
        page.wait_for_timeout(50)


def check_practice_input(planned, observed, device):
    assert len(observed) == len(planned), f"Unexpected {device} pointer trace: {observed}"
    for action, event in zip(planned, observed):
        assert event["type"] == device and event["trusted"] \
            and math.hypot(event["x"] - action["x"], event["y"] - action["y"]) <= 1.5, (action, event)


def exercise_crane(browser, url, out, touch, hashes, run):
    device, mode = ("touch", "phone") if touch else ("mouse", "desktop")
    viewport = {"width": 390, "height": 844} if touch else {"width": 1024, "height": 640}
    dpr = 2 if touch else 1
    errors, assets, inputs = [], {}, []
    run.update(input=device, mode=mode, viewport=viewport, deviceScaleFactor=dpr,
               resources=assets, browserErrors=errors, actions=inputs)
    context = browser.new_context(viewport=viewport, has_touch=touch, is_mobile=touch,
                                  device_scale_factor=dpr, service_workers="block")
    page = context.new_page()
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("console", lambda msg: errors.append(msg.text[:400]) if msg.type == "error" else None)
    trace = None

    def click(name, box, point, screenshot, **evidence):
        inputs.append({"target": name, "x": box["x"] + point[0], "y": box["y"] + point[1],
                       "screenshot": screenshot.name, **evidence})
        press(page, box, *point, touch)

    try:
        entry = url + "?mode=" + mode
        run["url"] = entry
        responses = track_practice_assets(page, url, entry)
        page.goto(entry, wait_until="domcontentloaded")
        assert page.url == entry, f"Unexpected navigation: {page.url}"
        menu_box = wait(page, "menu", mode)
        check_practice_assets(responses, context, hashes, assets)
        trace = practice_trace(page)
        menu_image = out / f"{device}-crane-menu.png"
        page.screenshot(path=menu_image, scale="css", timeout=3000)
        click("Crane & ledge practice", menu_box, menu_point(menu_box, "crane-practice", False), menu_image)
        cursor = practice_stage(page, trace, mode, "ready", "Ready.")
        canvas = page.locator("#canvas")
        box = canvas.bounding_box()
        assert box == menu_box, f"Canvas moved between menu and lesson: {menu_box} -> {box}"
        backing = canvas.evaluate("c => [c.width, c.height]")
        run["canvas"] = {"cssBox": box, "backing": backing}
        run["checkpoints"] = [cursor]
        for transfer, name in ((False, "start"), (True, "transfer")):
            point = practice_ring_point(box, backing, touch, transfer)
            screenshot = out / f"{device}-{name}-ring.png"
            evidence = practice_ring(page, screenshot, box, point)
            stage = label(page)
            assert ("Ready." if not transfer else RIDING + ".") in stage, stage
            click(name + " pale ring", box, point, screenshot, **evidence)
            cursor = practice_stage(page, trace, mode, "running", (GRABBING if transfer else RIDING) + ".",
                                    after=cursor)
            run["checkpoints"].append(cursor)
        run["checkpoints"].append(practice_stage(page, trace, mode, "lesson_done", after=cursor))
        result_image = out / f"{device}-crane-result.png"
        page.screenshot(path=result_image, scale="css", timeout=3000)
        run["resultScreenshot"] = result_image.name
        assert not errors, errors
        run.update(trace.json_value())
        check_practice_input(inputs, run["pointers"], device)
    except Exception:
        try:
            run["lastLabel"] = page.locator("#canvas").get_attribute("aria-label", timeout=1000)
            page.screenshot(path=out / f"{device}-crane-failure.png", scale="css", timeout=3000)
        except Error:
            pass
        raise
    finally:
        try:
            if trace is not None and "stages" not in run:
                try:
                    run.update(trace.json_value())
                except Error:
                    pass
        finally:
            context.close()


def focused_practice(args, url, pw, receipt):
    hashes = practice_build(pw, url, args.revision, args.build_sha256, receipt)
    browser = pw.chromium.launch(channel=args.browser if args.browser == "msedge" else None,
                                 headless=True, chromium_sandbox=True, args=["--mute-audio"])
    try:
        receipt["version"] = browser.version
        for touch, device in ((False, "mouse"), (True, "touch")):
            run = {"input": device}
            receipt["runs"].append(run)
            try:
                exercise_crane(browser, url, args.out, touch, hashes, run)
                run["status"] = "passed"
                print(f"{device}: both pale rings, {RIDING}, {GRABBING}, lesson_done", flush=True)
            except Exception as error:
                run.update(status="failed", error=str(error))
                print(f"{device}: {error}", flush=True)
        return all(run["status"] == "passed" for run in receipt["runs"])
    finally:
        browser.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    location = parser.add_mutually_exclusive_group(required=True)
    location.add_argument("--web-root", type=Path)
    location.add_argument("--live", action="store_true", help="use the published project URL")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--browser", choices=("msedge", "chromium"), default="msedge")
    parser.add_argument("--crane-practice", action="store_true",
                        help="only verify the rendered crane and ledge lesson using mouse and emulated touch")
    parser.add_argument("--revision", type=str.lower,
                        help="required for --crane-practice: exact 40-character Pages revision or local")
    parser.add_argument("--build-sha256", type=str.lower,
                        help="also pin the SHA-256 of build.json (required for revision local)")
    args = parser.parse_args()
    if args.crane_practice:
        if not __debug__:
            parser.error("--crane-practice requires Python assertions to be enabled")
        if args.revision == "local":
            if args.live or not args.build_sha256:
                parser.error("revision local requires --web-root and --build-sha256")
        elif not re.fullmatch(r"[a-f0-9]{40}", args.revision or ""):
            parser.error("--crane-practice requires an exact --revision")
        if args.build_sha256 and not re.fullmatch(r"[a-f0-9]{64}", args.build_sha256):
            parser.error("--build-sha256 must be a full SHA-256 digest")
    elif args.revision or args.build_sha256:
        parser.error("--revision and --build-sha256 require --crane-practice")
    args.out.mkdir(parents=True)
    if args.crane_practice:
        result = {"check": "crane-practice", "status": "failed", "browser": args.browser,
                  "startedAt": datetime.now(timezone.utc).isoformat(), "runs": [],
                  "target": "live" if args.live else "local", "expectedRevision": args.revision,
                  "platform": platform.platform(), "expectedManifestSha256": args.build_sha256}
        if args.web_root is not None:
            result["webRoot"] = str(args.web_root.resolve())
        try:
            with site(args.web_root) as url, sync_playwright() as pw:
                result["url"] = url
                if focused_practice(args, url, pw, result):
                    result["status"] = "passed"
        except Exception as error:
            result["error"] = str(error)
            print(error, flush=True)
        receipt = args.out / "result.json"
        result["finishedAt"] = datetime.now(timezone.utc).isoformat()
        receipt.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
        print(f"Crane practice {result['status']}: {receipt}", flush=True)
        if result["status"] != "passed":
            raise SystemExit(1)
        return
    with site(args.web_root) as url, sync_playwright() as pw:
        browser = pw.chromium.launch(channel=args.browser if args.browser == "msedge" else None,
                                     headless=True, chromium_sandbox=True, args=["--mute-audio"])
        try:
            result = {"url": url, "browser": args.browser, "version": browser.version, "runs": []}
            for touch in [False, True]:
                run = exercise(browser, url, args.out, touch)
                print(run, flush=True)
                result["runs"].append(run)
            (args.out / "result.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
        finally:
            browser.close()


if __name__ == "__main__":
    main()
