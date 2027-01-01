"""Drive the exported game via real browser input, with a fresh profile per device."""

import argparse
from contextlib import contextmanager
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import math
from pathlib import Path
from threading import Thread
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright


PREFIX = "/Blindfold-Platformer/"
LIVE = "https://zanark.github.io" + PREFIX
MIME = {".html": "text/html", ".js": "text/javascript", ".css": "text/css",
        ".wasm": "application/wasm", ".svg": "image/svg+xml", ".png": "image/png"}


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


def menu(page, mode, action, touch, continuing=False):
    box = wait(page, "menu", mode)
    w, h = box["width"], box["height"]
    margin = min(24, max(8, int(min(w, h) * .035)))
    count = 8 if continuing else 7
    index = ["start", "endless", "levels", "tutorial", "settings", "exit", "switch"].index(action)
    index += int(continuing)
    width = w - 2 * margin
    if width >= count * 86:
        cols = count
        width = min(width, 940)
    else:
        cols = 4 if width >= 336 or h - 2 * margin < 350 else 3
    row, col = divmod(index, cols)
    pitch = (width + 8) / cols
    span = cols - col if index == count - 1 else 1
    x = (w - width) / 2 + pitch * (col + span / 2) - 4
    y = h - margin - 24 - 56 * (math.ceil(count / cols) - row - 1)
    press(page, box, x, y, touch)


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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    location = parser.add_mutually_exclusive_group(required=True)
    location.add_argument("--web-root", type=Path)
    location.add_argument("--live", action="store_true", help="use the published project URL")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--browser", choices=("msedge", "chromium"), default="msedge")
    args = parser.parse_args()
    args.out.mkdir(parents=True)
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
