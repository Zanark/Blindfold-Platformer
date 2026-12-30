"""Play L01-L30 through an exact local Web extraction using real browser input.

python -B tools\\verify_campaign_web.py --verify AlphaBuilds\\<build>\\verify

The matching archive defaults to web.zip beside the extraction. Use --archive
for a different name. Run a distinct portrait archive with --mode official-stub
to serve its exact SDK request from an in-memory local test double, or --mode
preview for the SDK-free portrait export. No YouTube service is contacted.
"""

import argparse
from contextlib import closing, contextmanager
from datetime import datetime, timezone
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import math
from pathlib import Path
import re
import sys
from threading import Thread
from time import monotonic
from urllib.parse import urlsplit
from zipfile import ZipFile

from verify_alpha_web import (
    MIME, REQUIRED, Blocked, Probe, browser_workspace, display_point,
    display_sample, fit_stage, ordinary_path, require,
)


ROOT = Path(__file__).resolve().parents[1]
WORLD = (320, 180)
ROOMS = [f"L{number:02d}" for number in range(1, 31)]
FIXTURES = ("base", "market", "roof", "garden")
LAYOUTS = {
    "landscape": (960, 600, 1, False),
    "portrait": (390, 844, 3, True),
    "embedded": (640, 360, 1, False),
}
SDK_URL = "https://www.youtube.com/game_api/v1"
SDK_STORE = "/__campaign_sdk_fixture__/save"
SAVE_PREFIX = "bp18-30-v1:"
SDK = f"""
(() => {{
    async function transact(data) {{
        const response = await fetch({json.dumps(SDK_STORE)}, data === undefined ? undefined : {{
            method: "POST", body: data,
        }});
        if (!response.ok) throw new Error("Local SDK fixture failed");
        return response.text();
    }}
    globalThis.ytgame = {{
        IN_PLAYABLES_ENV: true,
        game: {{
            firstFrameReady() {{}},
            gameReady() {{}},
            loadData: () => transact(),
            saveData: async data => {{ await transact(data); }},
        }},
        system: {{
            isAudioEnabled: () => false,
            onAudioEnabledChange() {{}},
            onPause() {{}},
            onResume() {{}},
        }},
    }};
}})();
"""
RELEASE_EVENTS = ("placements", "post_count", "bin_count", "return_count", "gift_count")
RESULT_KEYS = (
    "room", "screen", "phase", "tick", "cleared_rooms", "held", "boxes", "placements",
    "launches", "last_place", "last_place_tick", "last_launch_box", "last_launch_tick",
    "board_count", "dock_count", "file_count", "reclaim_count", "post_count", "deliver_count",
    "return_count", "bin_count", "gift_count", "save_status",
)


def describe(data):
    return {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}


def witness_commands(row):
    commands = row["commands"]
    require(type(commands) is list and commands and type(row["tick"]) is int,
            f"Missing commands or terminal tick in {row}")
    held = None
    previous = -1
    for tick, action, *args in commands:
        require(type(tick) is int and previous <= tick <= row["tick"] and tick >= 0,
                f"Invalid witness tick in {row}")
        if action == "GO":
            require(tick == 0 and previous < 0 and not args, f"Invalid Go witness: {row}")
        elif action == "TAKE":
            require(held is None and args in (["B1"], ["B2"]), f"Invalid take witness: {row}")
            held = args[0]
        elif action == "PLACE":
            require(held is not None and len(args) == 2 and
                    all(type(v) is int and 0 <= v < side for v, side in zip(args, WORLD)),
                    f"Invalid placement witness: {row}")
            held = None
        else:
            raise AssertionError(f"Unmapped visible action {action!r} in {row['id']}")
        previous = tick
    return commands


def read_witnesses(folder):
    selected, identities = {}, {}
    finale = None
    for zone in FIXTURES:
        name = f"campaign-{zone}.json"
        data = ordinary_path(folder / name).read_bytes()
        identities[name] = describe(data)
        rows = json.loads(data)
        require(isinstance(rows, list), f"Expected an array of witnesses in {name}")
        for row in rows:
            room = row["id"]
            require(room in ROOMS, f"Unexpected witness room {room} in {name}")
            if row["phase"] != "clear":
                continue
            if room == ROOMS[-1]:
                commands = row["commands"]
                if [command[1] for command in commands] == ["TAKE", "PLACE", "TAKE", "PLACE"]:
                    require(finale is None, "More than one L30 return-then-gift witness")
                    require(row["tick"] == 0 and all(command[0] == 0 for command in commands)
                            and commands[0] == commands[2] and commands[1] != commands[3],
                            "L30 needs two distinct gestures with the same box at tick zero")
                    finale = row | {"fixture": name, "commands": witness_commands(row)}
            elif room not in selected:
                selected[room] = row | {"fixture": name, "commands": witness_commands(row)}
    require(finale is not None, "Missing the authored L30 return-then-gift witness")
    selected[ROOMS[-1]] = finale
    require(set(selected) == set(ROOMS), f"Missing clears: {sorted(set(ROOMS) - selected.keys())}")
    return selected, identities


def archive_members(archive, filenames):
    names = archive.namelist()
    require(len(names) == len(set(names)) and set(names) == filenames,
            "The ZIP and flat extraction differ or the ZIP contains duplicate names")
    return {entry.filename: archive.read(entry) for entry in archive.infolist()}


def frozen_payload(root, archive_path, mode):
    if not root.is_dir() or not archive_path.is_file():
        raise Blocked("Supply the extracted build and its frozen ZIP")
    require(not archive_path.is_relative_to(root), "The ZIP must be outside the served extraction")
    paths = {path.name: ordinary_path(path) for path in root.iterdir()}
    require(set(REQUIRED) <= paths.keys() <= MIME.keys() and all(path.is_file() for path in paths.values()),
            "Expected only the flat Godot Web payload and optional named engine notices")
    with archive_path.open("rb") as stream:
        archive_identity = {"bytes": archive_path.stat().st_size,
                            "sha256": hashlib.file_digest(stream, "sha256").hexdigest()}
        with ZipFile(stream) as archive:
            payload = archive_members(archive, set(paths))
    for name, data in payload.items():
        require(data and data == paths[name].read_bytes(), f"Extracted file is empty or differs: {name}")
    html = payload["index.html"].decode("utf-8")
    require(bool(re.search(r"\bconst\s+GODOT_THREADS_ENABLED\s*=\s*false\s*;", html))
            or 'if (false) throw new Error("This edition requires single-threaded Web export.")' in html,
            "The archive does not declare a supported non-threaded Godot shell")
    require((SDK_URL in html) == (mode == "official-stub"),
            "Only the official-mode archive should reference the SDK")
    return payload, archive_identity


@contextmanager
def serve_payload(payload):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def serve(self, body):
            name = urlsplit(self.path).path.removeprefix("/")
            if name == "favicon.ico":
                self.send_response(204)
                self.end_headers()
                return
            if name not in payload:
                self.send_error(404)
                return
            data = payload[name]
            self.send_response(200)
            self.send_header("Content-Type", MIME[name])
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.end_headers()
            if body:
                self.wfile.write(data)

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


class HostFixture:
    """The SDK double starts empty and stores only data submitted by the game."""

    def __init__(self):
        self.data = ""
        self.receipt = {"intercepted_sdk": 0, "loads": 0, "saved_clear_counts": []}

    def receive(self, method, data=None):
        if method == "GET":
            self.receipt["loads"] += 1
            return self.data
        require(method == "POST" and isinstance(data, str) and data.startswith(SAVE_PREFIX)
                and len(data.encode("utf-8")) <= 2048, "Unexpected input to the SDK fixture")
        record = json.loads(data.removeprefix(SAVE_PREFIX))
        require(isinstance(record, dict), "The game's SDK save is not an object")
        cleared = record.get("cleared")
        counts = self.receipt["saved_clear_counts"]
        require(isinstance(cleared, list) and cleared == ROOMS[:len(cleared)]
                and (not counts or len(cleared) >= counts[-1]),
                "The game's SDK save is not an earned, monotonic room prefix")
        self.data = data
        counts.append(len(cleared))
        return ""


class CampaignProbe(Probe):
    def __init__(self, browser, layout, mode, origin, output, report, payload, image):
        width, height, dpr, self.touch = LAYOUTS[layout]
        self.portrait_edition = mode != "web"
        self.host = HostFixture() if mode == "official-stub" else None
        self.assets = set(payload) | {"favicon.ico"}
        super().__init__(browser, {"width": width, "height": height}, dpr, self.touch,
                         origin, output, report, WORLD, image, context_name=layout)

    def route(self, route):
        request = route.request
        url, method = request.url, request.method
        if self.host and url == SDK_URL and method == "GET":
            self.host.receipt["intercepted_sdk"] += 1
            route.fulfill(status=200, content_type="text/javascript", body=SDK,
                          headers={"cache-control": "no-store"})
            return
        if self.host and url == self.origin + SDK_STORE and method in ("GET", "POST"):
            try:
                body = self.host.receive(method, request.post_data)
            except (AssertionError, KeyError, ValueError) as error:
                self.problem(f"SDK fixture: {error}")
                route.abort()
            else:
                route.fulfill(status=200, content_type="text/plain", body=body,
                              headers={"cache-control": "no-store"})
            return
        if (url.startswith(self.origin + "/") and method in ("GET", "HEAD")
                and urlsplit(url).path.removeprefix("/") in self.assets):
            route.continue_()
        else:
            self.problem(f"Blocked off-payload request: {method} {url}")
            route.abort()

    def wait(self, name, predicate, seconds=4):
        deadline = monotonic() + seconds
        while monotonic() < deadline:
            state = self.sample()
            require(not self.network["problems"], f"Browser errors: {self.network['problems']}")
            if predicate(state):
                return state
            require(state.get("screen") not in ("miss", "error", "paused"),
                    f"{name}: unexpected {state.get('screen')} "
                    f"in {state.get('room')} at t{state.get('tick')}")
            self.page.wait_for_timeout(18)
        raise AssertionError(f"Timed out waiting for {name}; last state: {self.state}")

    def geometry(self):
        canvas = self.last["canvas"]
        vw, vh = self.last["viewport"]
        expected_width, expected_height = self.expected_viewport["width"], self.expected_viewport["height"]
        require((vw, vh) == (expected_width, expected_height) and self.last["zoom"] == 1
                and self.last["dpr"] == self.expected_dpr,
                f"Unexpected CSS viewport, zoom, or DPR: {self.last}")
        require(canvas and all(abs(a - b) <= 1 for a, b in zip(canvas, [0, 0, vw, vh])),
                f"Canvas is not fitted to the viewport: {canvas}")
        require(self.last["backing"] == [vw * self.expected_dpr, vh * self.expected_dpr]
                and self.state["viewport"] == self.last["backing"],
                f"The game is not rendering a native DPR {self.expected_dpr} backing: {self.last}")
        stage = self.css_rect(self.state["stage"])
        sx, sy, sw, sh = stage
        require(0 <= sx < sx + sw <= vw + 0.01 and 0 <= sy < sy + sh <= vh + 0.01
                and abs(sw - sh * WORLD[0] / WORLD[1]) < 1,
                f"Clipped or distorted stage: {stage}")
        if self.portrait_edition:
            stacked = vw <= vh
            require(self.state["portrait_layout"] is stacked, "Unexpected placement of the portrait controls")
            width = min(vw, max(WORLD[0], vh * 9 / 16)) if stacked else vw
            height = min(vh, width * 16 / 9) if stacked else vh
            expected = [(vw - width) / 2, (vh - height) / 2, width, height]
            x, y, w, h = self.css_rect(self.state["envelope"])
            require(all(abs(a - b) <= 1 for a, b in zip((x, y, w, h), expected))
                    and x <= sx < sx + sw <= x + w + 0.01 and y <= sy < sy + sh <= y + h + 0.01,
                    f"Stage is outside the centered portrait envelope: {stage}")
        else:
            expected = fit_stage(canvas, WORLD, cabinet=True)
            require(all(abs(a - b) <= 1.5 for a, b in zip(stage, expected)),
                    f"Unexpected cabinet picture: {stage}; expected {expected}")
        return stage

    def target(self, name):
        require(self.state["button_enabled"].get(name) is True,
                f"Expected enabled {name} on {self.state['screen']}; saw {self.state['button_enabled']}")
        point = super().target(name)
        x, y, w, h = self.css_rect(self.state["buttons"][name])
        require(min(w, h) >= 47.99, f"Visible {name} target is too small: {w} x {h} CSS px")
        if self.state["screen"] in ("ready", "running", "gift", "clear"):
            sx, sy, sw, sh = self.geometry()
            require(x + w <= sx + 0.01 or sx + sw <= x + 0.01
                    or y + h <= sy + 0.01 or sy + sh <= y + 0.01,
                    f"{name} overlaps the physical game picture")
            if self.portrait_edition and self.state["portrait_layout"]:
                require(y >= sy + sh + 7.99, f"{name} is not in the lower portrait shelf")
        return point

    def tap(self, point):
        tap = self.page.touchscreen.tap if self.touch else self.page.mouse.click
        tap(*point)

    def invoke(self, name):
        point = self.target(name)
        self.tap(point)
        return {"button": name, "css": point}

    def take_position(self, center):
        stage = self.geometry()
        profile = self.state["crt_geometry"] if self.state["crt_enabled"] else None
        guard = self.state["crt_guard"] if profile is not None else (0, 0)
        return tuple(round(value) for value in display_point(stage, WORLD, center, profile, guard))

    def press(self, point):
        if self.touch:
            self.cdp.send("Input.dispatchTouchEvent", {
                "type": "touchStart", "touchPoints": [{"x": point[0], "y": point[1], "id": 1}],
            })
        else:
            self.page.mouse.move(*point)
            self.page.mouse.down()

    def release(self):
        if self.touch:
            self.cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
        else:
            self.page.mouse.up()

    def title(self, *, cold_reload=False):
        url = f"{self.origin}/index.html"
        self.page.bring_to_front()
        self.network["responses"].clear()
        response = (self.page.reload(wait_until="load", timeout=30000) if cold_reload
                    else self.page.goto(url, wait_until="load", timeout=30000))
        require(response is not None and response.status == 200 and self.page.url == url,
                "Expected a direct HTTP 200 on the exact loopback extraction")
        state = self.wait("visible title", lambda s: s.get("screen") == "title"
                          and not self.last["loading"], seconds=30)
        require(self.last["visible"] and self.last["focused"] and not self.last["isolated"]
                and (self.last["touchPoints"] > 0) == self.touch,
                f"Unexpected browser visibility, focus, isolation, or pointer profile: {self.last}")
        require(state["portrait_edition"] is self.portrait_edition
                and state["hosted"] is (self.host is not None) and state["host_paused"] is False
                and (self.host is None or state["host_audio"] is False),
                f"The loaded package is not the expected edition/host mode: {state}")
        self.geometry()
        self.check_network()
        self.network.setdefault("boots", []).append(dict(self.network["responses"]))
        return state

    @staticmethod
    def progress(state, count):
        require(state["cleared_rooms"] == ROOMS[:count] and state["cleared"] == count,
                f"Expected exactly {count} ordered clears; saw {state['cleared_rooms']}")

    def entry(self, room, cleared):
        phase = "gift" if room == ROOMS[-1] else "ready"
        state = self.wait(f"{room} entry", lambda s: s.get("room") == room and s.get("screen") == phase)
        self.progress(state, cleared)
        require(state["phase"] == phase and state["tick"] == 0 and state["held"] is None
                and state["placements"] == state["launches"] == 0 and state["speed"] == 100
                and state["crt_enabled"] is True and "B1" in state["boxes"],
                f"{room} was not a fresh attempt with CRT on: {state}")
        self.geometry()
        return state

    def wait_tick(self, room, tick):
        deadline = monotonic() + max((tick - self.state["tick"]) / 40 + 4, 4)
        screen = "gift" if room == ROOMS[-1] else "running"
        while monotonic() < deadline:
            state = self.sample()
            require(not self.network["problems"], f"Browser errors: {self.network['problems']}")
            require(state["room"] == room and state["screen"] == screen,
                    f"{room}: can't play tick {tick} from {state['screen']} at {state['tick']}")
            now = state["tick"]
            if screen == "gift":
                require(now == 0, "The untimed gift tableau advanced its clock")
                return state
            # The passive panel can publish on alternate ticks. Input is consumed on a later tick.
            if now >= tick - 2:
                require(now <= tick + 3, f"{room}: missed t{tick} gesture window at t{now}")
                return state
            self.page.wait_for_timeout(4 if tick - now < 8 else 28)
        raise AssertionError(f"{room}: clock stopped before gesture at {tick}")

    def step(self, room, command, trace):
        tick, action, *args = command
        state = self.sample()
        receipt = {"witness": command}
        trace.append(receipt)
        if action == "GO":
            receipt.update(self.invoke("go"))
            after = self.wait("walker starts", lambda s: s.get("screen") == "running")
        elif action == "TAKE":
            box_id = args[0]
            if tick:
                state = self.wait_tick(room, tick)
            else:
                require(state["tick"] == 0 and state["screen"] in ("ready", "gift"),
                        f"{room}: the initial box was not at its untouched moment")
            receipt["box_before"] = state["boxes"][box_id]
            receipt["dispatch_tick"] = state["tick"]
            if tick:
                # The shelf targets the live identity without chasing moving wood.
                receipt.update(self.invoke(box_id.lower()))
            else:
                point = self.take_position(state["boxes"][box_id]["center"])
                receipt.update(css=point, target="visible box")
                self.tap(point)
            after = self.wait(f"{room} holds {box_id}", lambda s: s.get("held") == box_id)
            require(after["boxes"][box_id]["state"] == "held", f"No held-box evidence for {room} {box_id}")
        else:
            point = tuple(args)
            css, mapped = self.pointer_sample(point)
            require(mapped == point, f"{room} cannot target {point} exactly with sample {css}")
            held = state["held"]
            require(held is not None, f"{room}: no box to aim")
            before = {key: state.get(key, 0) for key in RELEASE_EVENTS}
            receipt.update(css=css, box=held)
            self.press(css)
            armed = self.wait(f"{room} visibly aims at {point}", lambda s: s.get("aim") == args,
                              seconds=1.5)
            receipt["aim_tick"] = armed["tick"]
            at_release = self.wait_tick(room, tick)
            for pending in (armed, at_release):
                require(pending["held"] == held and pending["aim"] == args
                        and pending["stage"] == state["stage"]
                        and pending["cleared_rooms"] == state["cleared_rooms"]
                        and all(pending.get(key, 0) == val for key, val in before.items()),
                        f"{room}: the press or hold changed placement or progress before release")
            receipt["dispatch_tick"] = at_release["tick"]
            self.release()
            after = self.wait(f"{room} accepts release at {point}", lambda s: s.get("held") is None)
            changed = [key for key, val in before.items() if after.get(key, 0) == val + 1]
            require(len(changed) == 1
                    and all(after.get(key, 0) == before[key] for key in before if key not in changed),
                    f"{room}: expected exactly one release event, saw {changed}: {after}")
            receipt["event"] = changed[0]
            if changed == ["placements"]:
                x, y = after["last_place"]
                actual_tick = after["last_place_tick"]
                require(x == point[0] and abs(y - point[1]) <= 6 and
                        type(actual_tick) is int and abs(actual_tick - tick) <= 5,
                        f"{room}: unexpected placement snap or timing: {(x, y)} at {actual_tick}")
                receipt.update(resolved=[x, y], accepted_tick=actual_tick)
        receipt["observed_tick"] = after["tick"]
        return after

    def stays(self, screen, count, seconds=0.25):
        deadline = monotonic() + seconds
        while monotonic() < deadline:
            state = self.sample()
            self.progress(state, count)
            require(state["screen"] == screen and (state["tick"] == 0 or screen != "gift"),
                    f"{screen} changed without its visible gesture: {state}")
            require(not self.network["problems"], f"Browser errors: {self.network['problems']}")
            self.page.wait_for_timeout(20)

    def run_room(self, row, count, result):
        room = row["id"]
        entry = self.entry(room, count - 1)
        result.update(status="RUNNING", witness=row, stage_css=self.geometry(),
                      initial_boxes=entry["boxes"], gestures=[])
        if room == ROOMS[-1]:
            self.stays("gift", count - 1)
            require(not any(self.state["button_enabled"].get(key) for key in ("go", "finish", "next")),
                    "The untouched finale had a bypass")
            for command in row["commands"][:2]:
                returned = self.step(room, command, result["gestures"])
            self.progress(returned, count - 1)
            require(returned["screen"] == returned["phase"] == "gift" and returned["tick"] == 0
                    and returned.get("return_count") == 1 and returned.get("gift_count", 0) == 0
                    and returned["boxes"] == entry["boxes"],
                    f"Outside the friend's gift area did not return the same box: {returned}")
            result["outside_gift"] = {key: returned[key] for key in RESULT_KEYS if key in returned}
            self.stays("gift", count - 1)
            commands = row["commands"][2:]
        else:
            commands = row["commands"]
        for command in commands:
            self.step(room, command, result["gestures"])
        clear = self.wait(f"{room} clear", lambda s: s.get("screen") == "clear", seconds=25)
        self.progress(clear, count)
        require(clear["room"] == room and clear["phase"] == "clear" and clear["tick"] == row["tick"],
                f"Clear does not match the authored room and terminal tick: {clear}")
        if clear["launches"]:
            require(clear["last_launch_box"] in clear["boxes"]
                    and type(clear["last_launch_tick"]) is int
                    and 0 < clear["last_launch_tick"] <= clear["tick"],
                    f"Missing shoe-contact evidence for {room}: {clear}")
        result["clear"] = {key: clear[key] for key in RESULT_KEYS if key in clear}
        if room == ROOMS[-1]:
            gift_box = commands[0][2]
            require(clear.get("gift_count") == 1 and clear.get("return_count") == 1
                    and clear["boxes"][gift_box]["state"] == "accepted"
                    and clear["placements"] == clear["launches"] == 0
                    and not clear["button_enabled"].get("next"),
                    f"The finale was not earned by an actual gift: {clear}")
            self.stays("clear", count)
            result["transition"] = self.invoke("finish")
            end = self.ending(count)
            result["end"] = {"screen": end["screen"], "heading": end["heading"],
                             "cleared_rooms": end["cleared_rooms"]}
        else:
            require(not clear["button_enabled"].get("finish"), f"{room} offered the final ending early")
            self.stays("clear", count, seconds=0.1)
            result["transition"] = self.invoke("next")
        result["status"] = "PASS"

    def ending(self, count):
        end = self.wait("visible ending", lambda s: s.get("screen") == "end")
        self.progress(end, count)
        self.target("replay_finale")
        return end

    def run(self, witnesses, receipt, layout):
        saved = "Saved to YouTube" if self.host else "Saved on this device"
        receipt.update(input="emulated touch" if self.touch else "mouse",
                       portrait_edition=self.portrait_edition, hosted=self.host is not None,
                       viewport=self.expected_viewport, dpr=self.expected_dpr, rooms={})
        if self.host:
            receipt["sdk_fixture"] = self.host.receipt
        initial = self.title()
        self.progress(initial, 0)
        require(initial["save_status"] == "Not yet saved", f"Fresh load storage unavailable: {initial}")
        receipt["fresh_title"] = {"backing": self.last["backing"], "cleared_rooms": initial["cleared_rooms"],
                                  "save_status": initial["save_status"]}
        if self.image:
            self.photograph(f"{layout}-title", scale="device")
        receipt["start"] = self.invoke("play")
        for count, room in enumerate(ROOMS, 1):
            room_receipt = receipt["rooms"][room] = {}
            try:
                self.run_room(witnesses[room], count, room_receipt)
            except Exception:
                room_receipt["status"] = "FAIL"
                raise
            print(f"{layout}: {room} clear {count}/30", flush=True)
        if self.image:
            self.photograph(f"{layout}-ending", scale="device")
        self.wait("confirmed final save", lambda s: s.get("save_status") == saved, seconds=12)
        reloaded = self.title(cold_reload=True)
        self.progress(reloaded, len(ROOMS))
        require(reloaded["save_status"] == saved, f"Cold reload did not restore confirmed save: {reloaded}")
        receipt["cold_reload"] = {"cleared_rooms": reloaded["cleared_rooms"], "save_status": saved}
        self.invoke("play")
        self.ending(len(ROOMS))
        self.invoke("replay_finale")
        replay = self.entry(ROOMS[-1], len(ROOMS))
        require(replay.get("gift_count", 0) == 0 and not replay["button_enabled"].get("finish"),
                "Replay pre-awarded a handoff")
        self.stays("gift", len(ROOMS))
        receipt["replay"] = {"room": replay["room"], "screen": replay["screen"], "tick": replay["tick"]}
        if self.host:
            host = self.host.receipt
            require(host["loads"] == host["intercepted_sdk"] == 2
                    and host["saved_clear_counts"] and host["saved_clear_counts"][-1] == len(ROOMS),
                    f"The official mode did not save and reload via the local SDK: {host}")
        self.check_network()


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", type=Path, required=True, help="byte-compared flat ZIP extraction")
    parser.add_argument("--archive", type=Path, help="frozen ZIP (default: web.zip beside the extraction)")
    parser.add_argument("--mode", choices=("web", "preview", "official-stub"), default="web")
    parser.add_argument("--layout", choices=(*LAYOUTS, "both"),
                        help="default: both for Web, portrait only for the separate portrait editions")
    parser.add_argument("--fixtures", type=Path, default=ROOT / "AlphaGame" / "tests" / "fixtures")
    parser.add_argument("--evidence-dir", type=Path, help="new directory outside the served extraction")
    parser.add_argument("--browser", choices=("msedge", "chromium"), default="msedge")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--screenshots", action="store_true", help="keep local title and ending images")
    args = parser.parse_args(argv)
    layout = args.layout or ("both" if args.mode == "web" else "portrait")
    if args.mode == "web" and layout == "embedded":
        parser.error("Embedded layout reflow applies to the separate portrait editions")
    if args.mode != "web" and layout not in ("portrait", "embedded"):
        parser.error("Use portrait or embedded when qualifying a separate portrait edition")
    layouts = ("landscape", "portrait") if layout == "both" else (layout,)
    report = {
        "status": "BLOCKED", "utc": datetime.now(timezone.utc).isoformat(),
        "mode": args.mode, "browser_channel": args.browser, "headed": args.headed,
        "scope": "Local byte-verified campaign, visible UI input only",
        "reload": "HTTP no-store and new game boot in the same browser context",
        "not_tested": ["physical touch", "human playtesting", "audio output",
                       "host pause/audio callbacks", "live YouTube or other hosting"],
        "runs": {name: {"status": "NOT RUN"} for name in layouts},
        "contexts": {}, "screenshots": {},
    }
    output = None
    try:
        root = ordinary_path(args.verify)
        archive = ordinary_path(args.archive or root.with_name("web.zip"))
        output_path = ordinary_path(args.evidence_dir or root.with_name(f"browser-campaign-{args.mode}"))
        if output_path.is_relative_to(root) or not output_path.is_relative_to(Path.cwd().resolve()):
            raise Blocked("Evidence must stay in the current checkout and outside the served extraction")
        output_path.mkdir(parents=True, exist_ok=False)
        output = output_path
        payload, identity = frozen_payload(root, archive, args.mode)
        witnesses, fixture_identities = read_witnesses(ordinary_path(args.fixtures))
        report.update(archive={"path": str(archive), **identity}, web_root=str(root),
                      files={name: describe(data) for name, data in payload.items()},
                      fixtures=fixture_identities)
        from playwright.sync_api import Error as BrowserError, sync_playwright
        image = None
        if args.screenshots:
            from PIL import Image
            image = Image
        with serve_payload(payload) as origin, browser_workspace(output / ".runtime"), sync_playwright() as pw:
            report["origin"] = origin
            try:
                browser = pw.chromium.launch(
                    channel="msedge" if args.browser == "msedge" else None,
                    headless=not args.headed, chromium_sandbox=True, timeout=16000,
                    args=["--mute-audio", "--disable-background-networking", "--no-proxy-server",
                          "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"],
                )
            except BrowserError as error:
                raise Blocked(f"Cannot launch local {args.browser}: {error}") from error
            with closing(browser):
                report["browser_version"] = browser.version
                for name in layouts:
                    run = report["runs"][name]
                    started = monotonic()
                    with closing(CampaignProbe(browser, name, args.mode, origin, output,
                                               report, payload, image)) as probe:
                        try:
                            probe.run(witnesses, run, name)
                        except Exception:
                            run.update(status="FAIL", observation=probe.last)
                            raise
                    run.update(status="PASS", seconds=round(monotonic() - started, 3))
        report["status"] = "PASS"
    except (Blocked, ModuleNotFoundError, FileExistsError, FileNotFoundError, KeyboardInterrupt) as error:
        report["error"] = str(error) or "Interrupted; no qualification claimed"
    except Exception as error:
        report.update(status="FAIL", error=f"{type(error).__name__}: {error}")
    finally:
        if output is not None:
            (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    status = report["status"]
    print(f"{status}: {report.get('error', report['scope'])}")
    if output is not None:
        print(f"Evidence: {output / 'report.json'}")
    return {"PASS": 0, "FAIL": 1, "BLOCKED": 2}[status]


if __name__ == "__main__":
    sys.exit(main())
