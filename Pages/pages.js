"use strict";

// The Pages preset leaves sizing to the page. The engine reads these actual
// backing dimensions, not a CSS transform of a landscape render.
window.BlindfoldPages = (() => {
    const url = new URL(location.href);
    const requested = url.searchParams.get("mode");
    let phone = requested === "phone" || (requested !== "desktop" && innerHeight > innerWidth);

    function fit() {
        const canvas = document.getElementById("canvas");
        if (!canvas) return;
        const w = Math.max(innerWidth, 1);
        const h = Math.max(innerHeight, 1);
        // Keep the reverse orientation usable even on a short, rotated phone.
        const width = phone ? Math.min(w, Math.round(Math.max(h * 9 / 16, Math.min(320, h * 2 / 3)))) : w;
        const height = phone ? h : Math.min(h, Math.round(Math.max(w * 5 / 8, Math.min(360, w * .92))));
        const scale = window.devicePixelRatio || 1;
        const pixelsX = Math.max(1, Math.round(width * scale));
        const pixelsY = Math.max(1, Math.round(height * scale));
        canvas.style.width = `${width}px`;
        canvas.style.height = `${height}px`;
        if (canvas.width !== pixelsX) canvas.width = pixelsX;
        if (canvas.height !== pixelsY) canvas.height = pixelsY;
    }

    document.addEventListener("DOMContentLoaded", fit, {once: true});
    window.addEventListener("resize", fit);
    return {
        get phone() { return phone; },
        describe(screen, title, detail) {
            const canvas = document.getElementById("canvas");
            canvas.dataset.screen = screen;
            const layout = phone ? "vertical phone" : "desktop";
            const label = `${title}, ${layout} mode, ${screen.replaceAll("_", " ")}`;
            canvas.setAttribute("aria-label", detail ? `${label}. ${detail}` : label);
        },
        setMode(vertical) {
            phone = vertical;
            fit();
            url.searchParams.set("mode", phone ? "phone" : "desktop");
            history.replaceState(history.state, "", url);
        },
    };
})();
