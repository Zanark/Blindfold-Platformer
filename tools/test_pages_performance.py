"""Smoke-test the Pages performance probe on real WebGL2 without a game build."""

import argparse

from playwright.sync_api import sync_playwright

from verify_pages_performance import PROBE, SOFTWARE_GL, measure


FIXTURE = r"""
() => {
    const canvas = document.querySelector("#canvas");
    const gl = canvas.getContext("webgl2", {antialias: false});
    if (!gl) throw new Error("WebGL2 is unavailable");
    const program = gl.createProgram();
    for (const [type, source] of [
        [gl.VERTEX_SHADER, `#version 300 es
            void main() {
                vec2 p = vec2((gl_VertexID == 1) ? 3.0 : -1.0, (gl_VertexID == 2) ? 3.0 : -1.0);
                gl_Position = vec4(p, 0.0, 1.0);
            }`],
        [gl.FRAGMENT_SHADER, `#version 300 es
            precision mediump float;
            out vec4 color;
            void main() { color = vec4(1.0, 0.5, 0.0, 1.0); }`]
    ]) {
        const shader = gl.createShader(type);
        gl.shaderSource(shader, source);
        gl.compileShader(shader);
        if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader));
        gl.attachShader(program, shader);
    }
    gl.linkProgram(program);
    if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program));
    gl.useProgram(program);

    const buffer = gl.createRenderbuffer();
    gl.bindRenderbuffer(gl.RENDERBUFFER, buffer);
    gl.renderbufferStorage(gl.RENDERBUFFER, gl.RGBA8, canvas.width, canvas.height);
    const offscreen = gl.createFramebuffer();
    const target = gl.DRAW_FRAMEBUFFER;
    gl.bindFramebuffer(target, offscreen);
    gl.framebufferRenderbuffer(target, gl.COLOR_ATTACHMENT0, gl.RENDERBUFFER, buffer);
    if (gl.checkFramebufferStatus(target) !== gl.FRAMEBUFFER_COMPLETE) throw new Error("Incomplete fixture FBO");
    gl.bindFramebuffer(target, null);

    const draw = count => gl.drawArrays(gl.TRIANGLES, 0, count);
    const readyAt = () => pagesPerformanceProbe.info().readyAt;
    draw(3);
    const loading = readyAt();
    canvas.dataset.screen = "menu";
    const status = document.body.appendChild(document.createElement("div"));
    status.id = "status";
    draw(3);
    const obscured = readyAt();
    status.remove();

    let handle, ticks, drawnTicks, firstReadyAt;
    window.fixture = {
        start(mode) {
            ticks = drawnTicks = 0;
            firstReadyAt = null;
            let previous = -Infinity;
            const tick = now => {
                ticks++;
                if (mode === "ignored") {
                    gl.bindFramebuffer(target, offscreen);
                    draw(3);
                    gl.bindFramebuffer(target, null);
                    draw(0);
                } else if (mode === "fast" || now - previous >= 100) {
                    draw(3);
                    if (++drawnTicks === 1) firstReadyAt = readyAt();
                    if (mode === "fast") draw(3); // Multiple submissions still count as one frame.
                    previous = now;
                }
                handle = requestAnimationFrame(tick);
            };
            handle = requestAnimationFrame(tick);
        },
        stop() {
            cancelAnimationFrame(handle);
            const error = gl.getError();
            if (error !== gl.NO_ERROR) throw new Error(`Fixture WebGL error: ${error}`);
            return [ticks, drawnTicks, firstReadyAt, readyAt()];
        }
    };
    return [loading, obscured];
}
"""


def smoke(page):
    page.add_init_script(PROBE)
    page.goto("about:blank")
    page.set_content('<canvas id="canvas" data-screen="loading" width="16" height="16"></canvas>')
    page.bring_to_front()
    premature = page.evaluate(FIXTURE)
    assert premature == [None, None], ("startup before unobscured menu draw", premature)
    renderer = page.evaluate("pagesPerformanceProbe.info().renderer")
    assert renderer, "probe did not observe the real WebGL2 context"
    print(renderer)

    for mode in ("ignored", "fast", "slow"):
        page.evaluate("mode => fixture.start(mode)", mode)
        sample = measure(page, "menu", 1200)
        ticks, drawn_ticks, first_ready_at, ready_at = page.evaluate("fixture.stop()")
        assert ticks >= 10 and not sample["interruptions"], (mode, ticks, sample)
        # Allow for browser round trips at the sample boundaries, not a fixed refresh rate.
        assert .8 * drawn_ticks <= sample["frames"] <= drawn_ticks, (mode, drawn_ticks, sample)
        if mode == "ignored":
            assert ready_at is None, "offscreen or empty draws ended startup"
        elif mode == "fast":
            assert ready_at is not None and ready_at == first_ready_at, "startup missed the first menu draw"
            assert sample["fps"] >= 30, sample
            first_menu_draw = ready_at
        else:
            assert 0 < sample["fps"] < 30 and ready_at == first_menu_draw, sample
        print(f"{mode}: {sample['fps']:.2f} FPS ({sample['frames']} counted / {ticks} rAF callbacks)")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--browser", choices=("chromium", "chrome", "msedge"), default="chromium")
    parser.add_argument("--software-gl", action="store_true")
    args = parser.parse_args()
    with sync_playwright() as pw:
        browser = pw.chromium.launch(channel=None if args.browser == "chromium" else args.browser,
                                     chromium_sandbox=True, args=SOFTWARE_GL if args.software_gl else [])
        try:
            print(f"{args.browser} {browser.version}")
            smoke(browser.new_page())
        finally:
            browser.close()


if __name__ == "__main__":
    main()
