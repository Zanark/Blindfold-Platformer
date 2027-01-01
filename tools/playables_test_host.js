(() => {
    "use strict";
    if (!document.currentScript) {
        if (location.pathname !== "/game/index.html") return;
        const storage = [], violations = [], keys = [], inputs = [], hooks = [], lifecycle = [], orientation = [];
        const opened = new WeakSet(), framebuffers = new WeakMap(), analyserInputs = new WeakSet();
        const analysers = [];
        let firstDraw = null, lastDraw = null, renderer = null, lost = false, draws = 0, peakHeap = 0;
        const canvas = () => document.getElementById("canvas");
        const status = () => document.querySelector("#status[role=status]");

        function blocked(name) {
            storage.push(name);
            throw new DOMException(`Playables fixture forbids ${name}`, "SecurityError");
        }
        for (const name of ["indexedDB", "localStorage", "sessionStorage", "caches"]) {
            Object.defineProperty(window, name, {get: () => blocked(name)});
        }
        Object.defineProperty(document, "cookie", {
            get: () => blocked("cookie/read"), set: () => blocked("cookie/write"),
        });
        const forbid = (type, methods) => {
            for (const method of methods) {
                if (typeof type?.prototype[method] === "function") {
                    type.prototype[method] = () => blocked(`${type.name}.${method}`);
                }
            }
        };
        forbid(window.StorageManager, ["persist", "getDirectory"]);
        forbid(window.ServiceWorkerContainer, ["register"]);
        forbid(window.IDBFactory, ["open", "deleteDatabase"]);
        forbid(window.Storage, ["setItem", "getItem", "removeItem", "clear"]);
        forbid(window.CookieStore, ["get", "getAll", "set", "delete"]);
        if (typeof screen.orientation?.lock === "function") {
            screen.orientation.lock = (...args) => {
                orientation.push(args);
                return Promise.reject(new DOMException("Fixture forbids orientation lock", "NotSupportedError"));
            };
        }
        window.addEventListener("securitypolicyviolation", event => {
            violations.push({directive: event.effectiveDirective, blocked: event.blockedURI});
        });
        window.addEventListener("keydown", event => {
            if (event.key === "Escape") {
                setTimeout(() => keys.push({
                    key: event.key, trusted: event.isTrusted, prevented: event.defaultPrevented,
                    target: event.target.id,
                }), 0);
            }
        }, true);
        for (const type of ["mousedown", "mouseup", "touchstart", "touchend", "touchcancel"]) {
            window.addEventListener(type, event => {
                if (event.target === canvas()) inputs.push({type, trusted: event.isTrusted});
            }, {capture: true, passive: true});
        }

        // Count only nonempty default-framebuffer draws, not an animation-frame heartbeat.
        const getContext = HTMLCanvasElement.prototype.getContext;
        HTMLCanvasElement.prototype.getContext = function (...args) {
            const ctx = getContext.apply(this, args);
            if (this === canvas() && ctx instanceof WebGL2RenderingContext && !renderer) {
                const debug = ctx.getExtension("WEBGL_debug_renderer_info");
                renderer = ctx.getParameter(debug ? debug.UNMASKED_RENDERER_WEBGL : ctx.RENDERER);
                this.addEventListener("webglcontextlost", () => { lost = true; }, {once: true});
            }
            return ctx;
        };
        const gl = WebGL2RenderingContext.prototype;
        const bind = gl.bindFramebuffer;
        gl.bindFramebuffer = function (target, buffer) {
            if (this.canvas === canvas() && target !== this.READ_FRAMEBUFFER) framebuffers.set(this, buffer);
            return bind.call(this, target, buffer);
        };
        for (const method of ["drawArrays", "drawElements", "drawArraysInstanced",
                              "drawElementsInstanced", "drawRangeElements", "blitFramebuffer"]) {
            const draw = gl[method];
            gl[method] = function (...args) {
                const result = draw.apply(this, args);
                if (this.canvas.id !== "canvas" || framebuffers.get(this)) return result;
                const count = method === "drawRangeElements" ? args[3] :
                    (method.startsWith("drawArrays") ? args[2] : args[1]);
                const nonempty = method === "blitFramebuffer" ?
                    (args[8] & this.COLOR_BUFFER_BIT) && args[0] !== args[2] && args[1] !== args[3] &&
                    args[4] !== args[6] && args[5] !== args[7] :
                    count > 0 && (!method.endsWith("Instanced") || args.at(-1) > 0);
                if (nonempty) {
                    lastDraw = performance.now();
                    firstDraw ??= lastDraw;
                    draws++;
                }
                return result;
            };
        }

        // Observe the pinned Emscripten hooks without replacing the behavior or the ZIP bytes.
        const engines = new WeakSet();
        function observeEngine() {
            const engine = window.Engine;
            if (!engine || engines.has(engine)) return;
            engines.add(engine);
            window.Engine = new Proxy(engine, {construct(target, args) {
                const instance = Reflect.construct(target, args);
                const init = instance.init.bind(instance);
                instance.init = (...parameters) => init(...parameters).then(result => {
                    const runtime = instance.rtenv;
                    if (runtime && !opened.has(runtime)) {
                        opened.add(runtime);
                        for (const name of ["pauseMainLoop", "resumeMainLoop"]) {
                            const call = runtime[name];
                            if (typeof call !== "function") continue;
                            hooks.push({name, kind: "available"});
                            runtime[name] = function (...parameters) {
                                hooks.push({name, kind: "call", at: performance.now()});
                                return call.apply(this, parameters);
                            };
                        }
                    }
                    return result;
                });
                return instance;
            }});
            engines.add(window.Engine);
        }
        const append = Node.prototype.appendChild;
        Node.prototype.appendChild = function (child) {
            const result = append.call(this, child);
            if (child instanceof HTMLScriptElement) observeEngine();
            return result;
        };
        document.addEventListener("load", observeEngine, true);

        // A side branch on real destination inputs measures the game's final audio signal.
        // Do not supply sample audio, create a context, unmute, or connect another speaker output.
        const connect = AudioNode.prototype.connect;
        AudioNode.prototype.connect = function (...args) {
            const result = connect.apply(this, args);
            if (args[0] instanceof AudioDestinationNode && !analyserInputs.has(this)) {
                analyserInputs.add(this);
                const analyser = this.context.createAnalyser();
                analyser.fftSize = 1024;
                connect.call(this, analyser, args[1] ?? 0, 0);
                analysers.push(analyser);
            }
            return result;
        };
        function rms() {
            return Math.max(0, ...analysers.map(analyser => {
                const samples = new Float32Array(analyser.fftSize);
                analyser.getFloatTimeDomainData(samples);
                return Math.sqrt(samples.reduce((sum, x) => sum + x * x, 0) / samples.length);
            }));
        }
        function heap() {
            const result = performance.memory;
            if (!result) return null;
            peakHeap = Math.max(peakHeap, result.usedJSHeapSize);
            return {used: result.usedJSHeapSize, peakSampled: peakHeap, limit: result.jsHeapSizeLimit};
        }
        window.setInterval(heap, 100);
        function snapshot() {
            const node = canvas(), overlay = status();
            const rect = node?.getBoundingClientRect();
            const style = overlay && getComputedStyle(overlay);
            const gate = window.ParcelPlayables;
            return {
                at: performance.now(), screen: node?.dataset.screen ?? null, label: node?.ariaLabel ?? null,
                tick: node?.dataset.tick ?? null, inert: node?.inert ?? null,
                drawCount: draws, firstDraw, lastDraw, renderer, lost, heap: heap(),
                overlay: !!overlay && !overlay.hidden && style.visibility !== "hidden" &&
                    style.display !== "none" && !!overlay.getClientRects().length,
                statusText: overlay?.querySelector("#status-message")?.textContent?.trim(),
                progress: !!overlay?.querySelector("progress:not([hidden])"),
                paints: performance.getEntriesByType("paint").map(({name, startTime}) => ({name, startTime})),
                box: rect && [rect.x, rect.y, rect.width, rect.height],
                backing: node && [node.width, node.height],
                viewport: [innerWidth, innerHeight], document: [document.documentElement.scrollWidth,
                    document.documentElement.scrollHeight], pixelRatio: devicePixelRatio,
                isTop: window === window.top, isolated: crossOriginIsolated,
                audioNodes: analysers.length, mode: gate?.mode ?? null, paused: gate?.paused ?? null,
            };
        }
        window.bp37Probe = {
            storage, violations, keys, inputs, hooks, lifecycle, orientation, snapshot,
            timings() {
                return [...performance.getEntriesByType("navigation"), ...performance.getEntriesByType("resource")]
                    .map(e => ({url: e.name, requestStart: e.startTime, responseEnd: e.responseEnd,
                                transferBytes: e.transferSize, encodedBytes: e.encodedBodySize,
                                decodedBytes: e.decodedBodySize}));
            },
            async audioWindow(ms) {
                const end = performance.now() + ms;
                let maxRms = 0, samples = 0;
                do {
                    maxRms = Math.max(maxRms, rms());
                    samples++;
                    await new Promise(resolve => setTimeout(resolve, 25));
                } while (performance.now() < end);
                return {maxRms, samples, nodes: analysers.length};
            },
        };
        return;
    }

    const channel = "bp37-local-sdk-fixture";
    if (window === window.top) {
        const frame = document.querySelector("iframe");
        const events = [];
        let gameOrigin;
        const send = (call, args = {}) => {
            frame.contentWindow.postMessage({channel, call, args}, gameOrigin);
        };
        window.addEventListener("message", ({origin, source, data}) => {
            if (origin === gameOrigin && source === frame.contentWindow && data?.channel === channel) {
                events.push(data);
            }
        });
        window.bp37Host = {
            events, send,
            start(url, audio) {
                gameOrigin = new URL(url).origin;
                frame.name = audio ? "audio-on" : "audio-off";
                frame.src = url;
            },
        };
        return;
    }

    // This is served only by the Playwright route for the exact official SDK URL.
    const owner = new URL(document.referrer).origin;
    const emit = (name, detail = {}) => parent.postMessage({channel, name, ...detail}, owner);
    const pending = new Map(), listeners = {};
    let id = 0, audio = window.name === "audio-on", loadSucceeded = false;
    const enquire = (name, detail = {}) => new Promise((resolve, reject) => {
        const request = ++id;
        pending.set(request, {resolve, reject});
        emit(name, {request, ...detail});
    });
    window.addEventListener("message", ({source, origin, data}) => {
        if (source !== parent || origin !== owner || data?.channel !== channel) return;
        const {call, args} = data;
        if (call === "reply" && pending.has(args.request)) {
            const {resolve, reject} = pending.get(args.request);
            pending.delete(args.request);
            args.ok ? resolve(args.value) : reject(new Error("Fixture SDK read/write failed"));
        } else if (call === "audio") {
            audio = args.enabled;
            listeners.audio?.(audio);
        } else if (call === "pause" || call === "resume") {
            listeners[call]?.();
        }
        emit("host-command", {call});
    });
    function mark(name) {
        const state = window.bp37Probe.snapshot();
        window.bp37Probe.lifecycle.push({name, state});
        emit(name, {state, ...(name === "gameReady" ? {timings: window.bp37Probe.timings()} : {})});
    }
    window.ytgame = Object.freeze({
        IN_PLAYABLES_ENV: true,
        game: Object.freeze({
            firstFrameReady: () => mark("firstFrameReady"),
            gameReady: () => mark("gameReady"),
            async loadData() {
                const value = await enquire("loadData");
                loadSucceeded = true;
                return value;
            },
            saveData(value) {
                if (!loadSucceeded) {
                    emit("premature-save", {value});
                    return Promise.reject(new Error("No successful SDK load in this session"));
                }
                return enquire("saveData", {value});
            },
            sendScore(value) {
                emit("external-score", {value});
                return Promise.reject(new Error("This edition does not submit external scores"));
            },
        }),
        system: Object.freeze({
            isAudioEnabled() { emit("isAudioEnabled", {enabled: audio}); return audio; },
            onAudioEnabledChange(callback) { listeners.audio = callback; emit("subscribe", {type: "audio"}); },
            onPause(callback) { listeners.pause = callback; emit("subscribe", {type: "pause"}); },
            onResume(callback) { listeners.resume = callback; emit("subscribe", {type: "resume"}); },
        }),
    });
})();
