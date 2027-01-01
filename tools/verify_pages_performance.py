"""Check cold startup and foreground WebGL frame delivery in the Pages game."""

import argparse
import json
import math
import os
from pathlib import Path
import platform

from playwright.sync_api import Error, sync_playwright

from verify_pages import label, press, site, start_story, wait


# Observe actual draws to the game's canvas without reading pixels back or
# counting browser heartbeats, offscreen passes, or fixed simulation ticks.
PROBE = r"""
(() => {
    const bindings = new WeakMap();
    const gl = WebGL2RenderingContext.prototype;
    let renderer = null, sample = false, painted = false, readyAt = null, contextLost = false;
    const canvas = () => document.getElementById("canvas");
    const getContext = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (...args) {
        const ctx = getContext.apply(this, args);
        if (this.id === "canvas" && ctx instanceof WebGL2RenderingContext && renderer === null) {
            const debug = ctx.getExtension("WEBGL_debug_renderer_info");
            renderer = ctx.getParameter(debug ? debug.UNMASKED_RENDERER_WEBGL : ctx.RENDERER);
            this.addEventListener("webglcontextlost", () => { contextLost = true; }, {once: true});
        }
        return ctx;
    };
    const bind = gl.bindFramebuffer;
    gl.bindFramebuffer = function (target, buffer) {
        if (this.canvas.id === "canvas" && target !== this.READ_FRAMEBUFFER) {
            bindings.set(this, buffer);
        }
        return bind.call(this, target, buffer);
    };
    for (const method of ["drawArrays", "drawElements", "drawArraysInstanced",
                          "drawElementsInstanced", "drawRangeElements", "blitFramebuffer"]) {
        const draw = gl[method];
        gl[method] = function (...args) {
            const result = draw.apply(this, args);
            if ((!sample && readyAt !== null) || (sample && painted) ||
                this.canvas.id !== "canvas" || bindings.get(this)) return result;
            const count = method === "drawRangeElements" ? args[3] :
                (method.startsWith("drawArrays") ? args[2] : args[1]);
            const nonempty = method === "blitFramebuffer" ?
                (args[8] & this.COLOR_BUFFER_BIT) && args[0] !== args[2] && args[1] !== args[3] &&
                    args[4] !== args[6] && args[5] !== args[7] :
                count > 0 && (!method.endsWith("Instanced") || args.at(-1) > 0);
            if (nonempty) {
                if (sample) painted = true;
                if (readyAt === null && this.canvas.dataset.screen === "menu" && !document.getElementById("status")) {
                    readyAt = performance.now();
                }
            }
            return result;
        };
    }

    window.pagesPerformanceProbe = {
        info() {
            const node = canvas();
            return {renderer, readyAt, pixelRatio: devicePixelRatio, resolution: [node.width, node.height],
                    logicalCpus: navigator.hardwareConcurrency, isolated: crossOriginIsolated};
        },
        measure({duration, screen}) {
            if (sample) throw new Error("An FPS sample is already running");
            const start = performance.now(), frames = [];
            let handle;
            const interruptions = new Set();
            return new Promise(resolve => {
                const inspect = () => {
                    const actual = canvas().dataset.screen;
                    if (actual !== screen) interruptions.add(actual || "loading");
                    if (document.visibilityState !== "visible" || !document.hasFocus()) interruptions.add("unfocused");
                    if (contextLost) interruptions.add("webgl context lost");
                };
                const tick = () => {
                    inspect();
                    if (painted) frames.push(performance.now() - start);
                    painted = false;
                    handle = requestAnimationFrame(tick);
                };
                sample = true;
                painted = false;
                handle = requestAnimationFrame(tick);
                setTimeout(() => {
                    cancelAnimationFrame(handle);
                    sample = false;
                    inspect();
                    resolve({duration: performance.now() - start, frames, interruptions: [...interruptions]});
                }, duration);
            });
        }
    };
})();
"""

DEVICES = {
    "desktop": {"viewport": {"width": 1024, "height": 640}, "device_scale_factor": 1},
    "phone": {"viewport": {"width": 390, "height": 844}, "device_scale_factor": 2,
              "is_mobile": True, "has_touch": True},
}
SOFTWARE_GL = ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"]


def measure(page, screen, duration):
    data = page.evaluate("args => pagesPerformanceProbe.measure(args)", {"duration": duration, "screen": screen})
    frames, elapsed = data["frames"], data["duration"]
    # Include leading and trailing stalls, even if the canvas never drew at all.
    stamps = [0, *frames, elapsed]
    gaps = sorted(b - a for a, b in zip(stamps, stamps[1:]))
    return {
        "scene": screen, "durationMs": round(elapsed, 2), "frames": len(frames),
        "fps": len(frames) * 1000 / elapsed,
        "p95FrameMs": round(gaps[math.ceil(.95 * len(gaps)) - 1], 2),
        "longestFrameMs": round(gaps[-1], 2),
        "over50ms": sum(gap > 50 for gap in gaps),
        "interruptions": data["interruptions"],
    }


def exercise(browser, url, mode, result):
    touch = mode == "phone"
    errors = []
    result["browserErrors"] = errors
    context = browser.new_context(**DEVICES[mode], service_workers="block")
    page = context.new_page()
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("console", lambda msg: errors.append(msg.text[:400]) if msg.type == "error" else None)
    page.add_init_script(PROBE)
    try:
        page.goto(url + "?mode=" + mode, wait_until="domcontentloaded")
        wait(page, "menu", mode)
        result["environment"] = page.evaluate("pagesPerformanceProbe.info()")
        result["transferBytes"] = page.evaluate("""() => performance.getEntriesByType('resource')
            .reduce((sum, entry) => sum + entry.transferSize, 0)""")
        if not result["environment"]["renderer"] or result["environment"]["readyAt"] is None:
            raise AssertionError("WebGL renderer or startup timing not observed")
        assert result["environment"]["pixelRatio"] == DEVICES[mode]["device_scale_factor"], "unexpected DPR"
        expected = DEVICES[mode]["viewport"]
        assert page.locator("#canvas").evaluate("(c) => [c.clientWidth, c.clientHeight]") \
            == [expected["width"], expected["height"]], "unexpected visible canvas size"
        result["samples"].append(measure(page, "menu", 4000))
        start_story(page, mode, touch)
        for attempt in range(2):
            box = wait(page, "ready", mode)
            # Move the real controls but deliberately leave this bridge on its hook.
            press(page, box, box["width"] * .28, box["height"] * .25, touch)
            page.locator('canvas[data-screen="running"]').wait_for(timeout=5000)
            result["samples"].append(measure(page, "running", 2200))
            wait(page, "rescue", mode)
            remaining = 2 - attempt
            assert f"{remaining} crane {'rescues' if remaining == 2 else 'rescue'} left." in label(page)
            wait(page, "ready", mode)
        if errors:
            raise AssertionError("; ".join(errors))
    finally:
        context.close()


def report(args, record, errors):
    (args.out / "performance.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    lines = ["### Blindfold Platformer: Pages performance", "",
             f"Minimum **{args.min_fps:g} FPS** in each sample. Cold boot budget **{args.startup_ms / 1000:g} s**.",
             f"Maximum single frame gap **{args.max_frame_gap_ms:g} ms**.",
             "FPS counts foreground WebGL submissions, not physical display refresh.", "",
             "| Layout | Scene | FPS | p95 gap | Longest gap | Cold boot | Backing canvas |",
             "| --- | --- | ---: | ---: | ---: | ---: | ---: |"]
    for run in record["runs"]:
        info = run.get("environment", {})
        boot = info.get("readyAt")
        resolution = "x".join(map(str, info.get("resolution", [])))
        for sample in run["samples"]:
            lines.append(f"| {run['mode']} | {sample['scene']} | {sample['fps']:.1f} | "
                         f"{sample['p95FrameMs']:.1f} ms | {sample['longestFrameMs']:.1f} ms | "
                         f"{boot / 1000:.2f} s | {resolution} |")
    lines.append("")
    for run in record["runs"]:
        if renderer := run.get("environment", {}).get("renderer"):
            lines.append(f"- {run['mode']}: `{renderer}`")
    lines.extend(["", *["- " + error for error in errors]])
    summary = "\n".join(lines) + "\n"
    print(summary)
    if target := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(target, "a", encoding="utf-8") as output:
            output.write(summary)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    location = parser.add_mutually_exclusive_group(required=True)
    location.add_argument("--web-root", type=Path)
    location.add_argument("--live", action="store_true")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--browser", choices=("chromium", "chrome", "msedge"), default="chromium")
    parser.add_argument("--software-gl", action="store_true")
    parser.add_argument("--revision", help="require this exact build.json revision")
    parser.add_argument("--min-fps", type=float, default=30)
    parser.add_argument("--startup-ms", type=float, default=20000)
    parser.add_argument("--max-frame-gap-ms", type=float, default=250)
    args = parser.parse_args()
    if not all(math.isfinite(limit) and limit > 0 for limit in
               (args.min_fps, args.startup_ms, args.max_frame_gap_ms)):
        parser.error("performance limits must be positive and finite")
    args.out.mkdir(parents=True, exist_ok=True)
    errors = []
    record = {"minFps": args.min_fps, "maxStartupMs": args.startup_ms, "platform": platform.platform(),
              "maxFrameGapMs": args.max_frame_gap_ms, "softwareGl": args.software_gl, "runs": []}
    try:
        with site(args.web_root) as url, sync_playwright() as pw:
            record["url"] = url
            request = pw.request.new_context()
            try:
                response = request.get(url + "build.json")
                if not response.ok:
                    raise AssertionError(f"build.json returned HTTP {response.status}")
                record["build"] = response.json()
                if args.revision and record["build"]["revision"] != args.revision:
                    raise AssertionError("The benchmark did not receive the expected Pages revision")
            finally:
                request.dispose()
            browser = pw.chromium.launch(channel=None if args.browser == "chromium" else args.browser,
                                         chromium_sandbox=True, args=SOFTWARE_GL if args.software_gl else [])
            try:
                record["browser"] = {"name": args.browser, "version": browser.version}
                for mode in DEVICES:
                    result = {"mode": mode, "samples": []}
                    record["runs"].append(result)
                    try:
                        exercise(browser, url, mode, result)
                    except (Error, AssertionError) as error:
                        errors.append(f"{mode}: {error}")
                    if len(result["samples"]) != 3:
                        errors.append(f"{mode}: missing FPS samples")
                    info = result.get("environment", {})
                    boot = info.get("readyAt")
                    if args.software_gl and "SwiftShader" not in info.get("renderer", ""):
                        errors.append(f"{mode}: requested SwiftShader was not observed")
                    if boot is not None and boot > args.startup_ms:
                        errors.append(f"{mode}: bedroom took {boot / 1000:.2f} s to load")
                    for index, sample in enumerate(result["samples"], 1):
                        if (sample["fps"] < args.min_fps or sample["interruptions"]
                                or sample["longestFrameMs"] > args.max_frame_gap_ms):
                            errors.append(f"{mode} {sample['scene']} #{index}: {sample['fps']:.1f} FPS, "
                                          f"longest gap {sample['longestFrameMs']} ms, "
                                          f"interruptions {sample['interruptions']}")
            finally:
                browser.close()
    except (Error, AssertionError, OSError, ValueError, KeyError) as error:
        errors.append(str(error))
    record["errors"] = errors
    report(args, record, errors)
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
