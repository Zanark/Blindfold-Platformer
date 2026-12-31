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


def story_drop(page, mode, touch):
    menu(page, mode, "start", touch)
    box = wait(page, "moving", mode)
    press(page, box, box["width"] - 54, 37, touch)
    box = wait(page, "ready", mode)
    hooks = 16 if mode == "phone" else 8
    assert f"Hook 1 of {hooks}" in page.locator("#canvas").get_attribute("aria-label")
    w, h = box["width"], box["height"]
    # The first release is deliberately too early. Use the actual hook, not a game API.
    if mode == "phone":
        height = math.ceil((78 + 274 + 24) / (1 - .35 * w / h))
        scale = min(w / 214, h / height)
        width, height = round(w / scale), round(h / scale)
        x = (105 + (width - 320) // 2) * w / width
        y = (min(352, height - math.ceil(width * .35) - 24) - 128 + 92) * h / height
    else:
        x, y = 109 * w / 320, 88 * h / 200
    press(page, box, x, y, touch)
    wait(page, "running", mode)
    return wait(page, "death", mode)


def tutorial(page, mode, touch, out):
    menu(page, mode, "tutorial", touch)
    wait(page, "ready", mode)
    # First lesson, aim at the middle of the gap and let the swing settle.
    if touch:
        page.touchscreen.tap(186, 399)
        page.wait_for_timeout(2490)
        page.touchscreen.tap(186, 399)
    else:
        page.mouse.move(349, 282)
        page.mouse.down()
        page.mouse.move(496, 282, steps=4)
        page.wait_for_timeout(2390)
        page.mouse.up()
    wait(page, "lesson_done", mode)
    assert "Milo:" not in page.locator("#canvas").get_attribute("aria-label")
    page.screenshot(path=out / f"{mode}-result.png")
    # No Enter, tap, or Next button: leave the door entirely to the walker.
    wait(page, "ready", mode)
    assert "Clear the post" in page.locator("#canvas").get_attribute("aria-label")
    page.keyboard.press("p")
    box = wait(page, "paused", mode)
    press(page, box, box["width"] / 2 + 53, box["height"] / 2 + 89, touch)
    wait(page, "menu", mode)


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
        if (value) result[key] = JSON.parse(value.slice(value.indexOf(':') + 1)).lives;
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
        assert not page.evaluate("crossOriginIsolated")
        capture("default")
        menu(page, mode, "switch", touch)
        wait(page, "menu", other)
        assert urlsplit(page.url).query == "mode=" + other
        capture("switched")
        page.reload(wait_until="domcontentloaded")
        wait(page, "menu", other)
        menu(page, other, "switch", touch)
        tutorial(page, mode, touch, out)
        story_drop(page, mode, touch)
        capture("fall")
        key = "portrait" if touch else "landscape"
        assert saved(page) == {key: 2}, saved(page)
        # The reaction scene spends one life and returns to a rerolled hook.
        wait(page, "ready", mode)
        capture("retry")
        assert saved(page) == {key: 2}
        page.set_viewport_size({"width": 844, "height": 390} if touch else {"width": 1100, "height": 700})
        box = wait(page, "paused", mode)
        capture("paused")
        press(page, box, box["width"] / 2 + 53, box["height"] / 2 + 89, touch)
        wait(page, "menu", mode)
        page.set_viewport_size({"width": 390, "height": 844} if touch else {"width": 1024, "height": 640})
        menu(page, mode, "switch", touch, continuing=True)
        wait(page, "menu", other)
        menu(page, other, "endless", touch)
        wait(page, "ready", other)
        label = page.locator("#canvas").get_attribute("aria-label")
        assert "Bedroom Mix 1" in label and f"Hook 1 of {8 if touch else 16}" in label, label
        capture("endless")
        assert saved(page) == {key: 2}
        assert all(responses.get(PREFIX + f) == 200 for f in
                   ["index.wasm", "index.pck", "index.js", "pages.js", "pages.css"]), responses
        assert not errors, errors
        return {"input": device, "opened": mode, "endless": other, "savedLives": saved(page),
                "autoLesson": "Clear the post", "autoRetry": True}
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
