(() => {
    "use strict";

    const stage = document.getElementById("stage");
    const canvas = document.getElementById("canvas");
    const status = document.getElementById("status");
    const message = document.getElementById("status-message");
    const progress = document.getElementById("status-progress");
    const preview = document.getElementById("preview");
    const sdk = typeof ytgame !== "undefined" && ytgame?.IN_PLAYABLES_ENV === true ? ytgame : null;
    const loopback = ["localhost", "127.0.0.1", "[::1]"].includes(location.hostname);
    const previewMode = !sdk && loopback && ["http:", "https:"].includes(location.protocol);
    const audioWorklets = ["index.audio.worklet.js", "index.audio.position.worklet.js"];
    const maxSaveBytes = 64 * 1024;
    const cloudTimeoutMs = 8_000;

    let receiver;
    let bound = false;
    let paused = false;
    let audioEnabled = !sdk;
    let loadResult = sdk ? null : { type: "loaded", ok: false, data: "" };
    let cloudRequested = false;
    let cloudRemaining = cloudTimeoutMs;
    let cloudStarted;
    let cloudTimer;
    let loadDelivered = false;
    let saving = false;
    let pauseFlush = false;
    let preparation;
    let wasmResponse;
    let engine;
    let engineStarted = false;
    let interactive = false;
    let shown = false;
    let failed = false;
    let revealFrame = 0;
    let fitFrame = 0;
    const waiting = [];
    const saveResults = [];

    function fail(error) {
        failed = true;
        stopCloudTimer();
        canvas.inert = true;
        status.hidden = false;
        progress.hidden = true;
        message.textContent = error instanceof Error ? error.message : "The game could not start.";
    }

    if (!sdk && !previewMode) {
        fail(new Error("Open this game in YouTube Playables, or serve it over localhost for a session-only preview."));
        return;
    }
    if (previewMode) {
        document.title += " | Session-only preview";
        preview.hidden = false;
    }

    function fit() {
        if (paused) return;
        if (fitFrame) {
            cancelAnimationFrame(fitFrame);
            fitFrame = 0;
        }
        // One portrait course at every size; a short landscape host can use a wider stage.
        const availableWidth = window.innerWidth || 280;
        const height = Math.max(1, (window.innerHeight || 300) - (previewMode ? preview.offsetHeight : 0));
        const width = Math.min(availableWidth, Math.max(Math.round(height * 9 / 16), Math.min(320, height)));
        const scale = Math.min(window.devicePixelRatio || 1, Math.sqrt(600_000 / (width * height)));
        const pixelsX = Math.max(1, Math.round(width * scale));
        const pixelsY = Math.max(1, Math.round(height * scale));
        function apply() {
            fitFrame = 0;
            if (paused) return;
            canvas.style.width = `${width}px`;
            canvas.style.height = `${height}px`;
            if (canvas.width !== pixelsX) canvas.width = pixelsX;
            if (canvas.height !== pixelsY) canvas.height = pixelsY;
        }
        if (engineStarted && stage.clientWidth && stage.clientHeight) fitFrame = requestAnimationFrame(apply);
        else apply();
    }

    function emit(event) {
        receiver?.(JSON.stringify(event));
    }

    function deliverLoad() {
        if (!receiver || paused || !loadResult || loadDelivered) return;
        loadDelivered = true;
        emit(loadResult);
    }

    function stopCloudTimer() {
        if (cloudTimer === undefined) return;
        clearTimeout(cloudTimer);
        cloudTimer = undefined;
        cloudRemaining -= performance.now() - cloudStarted;
        cloudStarted = undefined;
    }

    function finishLoad(data) {
        if (loadResult) return;
        stopCloudTimer();
        const ok = typeof data === "string";
        loadResult = { type: "loaded", ok, data: ok ? data : "" };
        deliverLoad();
    }

    function startCloudTimer() {
        if (paused || !cloudRequested || loadResult || cloudTimer !== undefined) return;
        cloudStarted = performance.now();
        cloudTimer = setTimeout(() => finishLoad(), Math.max(0, cloudRemaining));
    }

    async function loadCloud() {
        cloudRequested = true;
        startCloudTimer();
        try {
            finishLoad(await sdk.game.loadData());
        } catch {
            finishLoad();
        }
    }

    async function save(data, request) {
        if (!Number.isSafeInteger(request)) return;
        let ok = false;
        if (sdk && receiver && loadDelivered && loadResult.ok && (!paused || pauseFlush) &&
            !saving && typeof data === "string" && data.length < maxSaveBytes &&
            (typeof data.isWellFormed !== "function" || data.isWellFormed()) &&
            new TextEncoder().encode(data).byteLength < maxSaveBytes) {
            saving = true;
            try {
                await sdk.game.saveData(data);
                ok = true;
            } catch {
                // An SDK error never authorizes a different progress store.
            } finally {
                saving = false;
            }
        }
        queueMicrotask(() => {
            const result = { type: "saved", ok, request };
            if (paused) saveResults.push(result);
            else emit(result);
        });
    }

    function reveal() {
        if (failed || shown || paused || !engineStarted || !interactive || revealFrame) return;
        function show() {
            revealFrame = 0;
            if (paused || failed) return;
            shown = true;
            status.hidden = true;
            canvas.inert = false;
            try {
                sdk?.game.gameReady();
            } catch {
                fail(new Error("Could not notify YouTube that the game is ready."));
            }
        }
        if (stage.clientWidth && stage.clientHeight) revealFrame = requestAnimationFrame(show);
        else show();
    }

    window.PlayablesEndless = Object.freeze({
        describe(screen, title, detail) {
            canvas.dataset.screen = screen;
            const label = `${title}, vertical phone mode, ${screen.replaceAll("_", " ")}`;
            canvas.setAttribute("aria-label", detail ? `${label}. ${detail}` : label);
        },
        controls(json) {
            if (typeof json === "string") canvas.dataset.controls = json;
        },
        takeWasm(path) {
            if ((path !== "index.wasm" && path !== "./index.wasm") || !wasmResponse || paused) {
                throw new Error("The engine requested WASM outside its preparation step.");
            }
            const response = wasmResponse;
            wasmResponse = null;
            return Promise.resolve(response);
        },
    });

    window.ParcelPlayables = Object.freeze({
        get mode() { return sdk ? "youtube" : "preview"; },
        get paused() { return paused; },
        bind(callback) {
            if (bound || typeof callback !== "function") return;
            bound = true;
            // Godot receives one JSON string in args[0]; don't reenter the GDScript bind call.
            queueMicrotask(() => {
                receiver = callback;
                if (paused) emit({ type: "paused" });
                else {
                    emit({ type: "audio", enabled: audioEnabled });
                    deliverLoad();
                }
            });
        },
        ready() {
            interactive = true;
            reveal();
        },
        save,
    });

    function registerHost() {
        audioEnabled = sdk.system.isAudioEnabled() === true;
        sdk.system.onAudioEnabledChange(value => {
            if (typeof value !== "boolean" || audioEnabled === value) return;
            audioEnabled = value;
            if (!paused) emit({ type: "audio", enabled: audioEnabled });
        });
        sdk.system.onPause(() => {
            if (paused) return;
            paused = true;
            preparation?.abort();
            stopCloudTimer();
            cancelAnimationFrame(revealFrame);
            revealFrame = 0;
            cancelAnimationFrame(fitFrame);
            fitFrame = 0;
            canvas.inert = true;
            pauseFlush = true;
            try {
                emit({ type: "paused" });
            } finally {
                pauseFlush = false;
                if (engineStarted) engine.rtenv.pauseMainLoop();
            }
        });
        sdk.system.onResume(() => {
            if (!paused) return;
            paused = false;
            if (!failed) {
                startCloudTimer();
                fit();
                emit({ type: "audio", enabled: audioEnabled });
                emit({ type: "resumed" });
                if (engineStarted) engine.rtenv.resumeMainLoop();
                canvas.inert = !shown;
                deliverLoad();
                for (const event of saveResults.splice(0)) emit(event);
                reveal();
            }
            for (const resolve of waiting.splice(0)) resolve();
        });
    }

    function gateInput(e) {
        if (paused) e.stopImmediatePropagation();
    }

    if (sdk) {
        // Godot also registers mouse release and pointer motion outside the inert canvas.
        for (const event of ["mouseup", "pointermove", "gamepadconnected", "gamepaddisconnected"]) {
            window.addEventListener(event, gateInput, { capture: true, passive: true });
        }
        for (const event of ["mousedown", "touchstart", "touchmove", "touchend", "touchcancel"]) {
            canvas.addEventListener(event, gateInput, { capture: true, passive: true });
        }
        for (const event of ["keydown", "keyup"]) {
            canvas.addEventListener(event, e => { if (e.key !== "Escape") gateInput(e); }, true);
        }
    }

    async function whenActive() {
        while (paused) await new Promise(resolve => waiting.push(resolve));
    }

    async function download(path, signal) {
        const response = await fetch(path, { signal, mode: "same-origin", redirect: "error" });
        if (!response.ok) throw new Error(`Could not load ${path} (${response.status}).`);
        return response.arrayBuffer();
    }

    async function prepare(executable, pack) {
        for (;;) {
            await whenActive();
            const controller = new AbortController();
            preparation = controller;
            const signal = controller.signal;
            try {
                const [script, response, contents, ...worklets] = await Promise.all([
                    download(executable, signal),
                    window.PlayablesWasm.load("index.wasm", { signal }),
                    download(pack, signal),
                    ...audioWorklets.map(path => download(path, signal)),
                ]);
                signal.throwIfAborted();
                return { script, response, contents, worklets };
            } catch (error) {
                const interrupted = signal.aborted;
                controller.abort();
                if (!interrupted) throw error;
            } finally {
                preparation = undefined;
            }
        }
    }

    function loadEngine(bytes) {
        // Execute the already-fetched stock script without a second request.
        const script = document.createElement("script");
        const nonce = document.querySelector("script[nonce]")?.nonce;
        if (nonce) script.nonce = nonce;
        script.textContent = new TextDecoder().decode(bytes);
        document.head.appendChild(script);
        script.remove();
        if (typeof window.Engine !== "function") {
            throw new Error("Could not start the game engine.");
        }
    }

    function configureModule(worklets) {
        // Resolve only the pinned, pre-fetched worklets; audio setup cannot start another download.
        const urls = new Map(audioWorklets.map((path, i) =>
            [path, URL.createObjectURL(new Blob([worklets[i]], { type: "text/javascript" }))]));
        const getModuleConfig = engine.config.getModuleConfig.bind(engine.config);
        engine.config.getModuleConfig = (...args) => {
            const moduleConfig = getModuleConfig(...args);
            // Canceling the last scheduled frame otherwise lets Emscripten exit the runtime.
            moduleConfig.noExitRuntime = true;
            const locateFile = moduleConfig.locateFile;
            moduleConfig.locateFile = path => {
                const file = locateFile(path);
                return urls.get(file) || file;
            };
            return moduleConfig;
        };
        return () => {
            for (const url of urls.values()) URL.revokeObjectURL(url);
        };
    }

    async function start() {
        if (stage.dataset.threads !== "false") throw new Error("This edition requires a non-threaded Godot export.");
        const config = JSON.parse(document.getElementById("godot-config").textContent);
        const pack = config.mainPack || `${config.executable}.pck`;
        if (stage.dataset.engine !== "index.js" || config.executable !== "index" || pack !== "index.pck") {
            throw new Error("This edition must be exported as index.html.");
        }
        if (typeof window.PlayablesWasm?.load !== "function") throw new Error("The WASM loader is missing.");
        if (sdk) registerHost();
        fit();
        // A hidden Android WebView can have no animation frame yet; the loading screen is already in the DOM.
        await whenActive();
        if (sdk) {
            sdk.game.firstFrameReady();
            await whenActive();
            void loadCloud();
        }
        const assets = await prepare(stage.dataset.engine, pack);
        await whenActive();
        loadEngine(assets.script);

        const missing = window.Engine.getMissingFeatures({ threads: false });
        if (missing.length) throw new Error(missing.join("; "));
        let releaseWorklets;
        engine = new window.Engine({
            ...config,
            canvas,
            canvasResizePolicy: 0,
            persistentPaths: [],
            locale: "en",
            focusCanvas: false,
            onExit() {
                releaseWorklets?.();
                if (!failed) fail(new Error("The game stopped. Reopen it to play again."));
            },
        });
        releaseWorklets = configureModule(assets.worklets);
        wasmResponse = assets.response;
        try {
            await Promise.all([engine.init(config.executable), engine.preloadFile(assets.contents, pack)]);
            // These main-loop hooks are on the pinned Godot 4.5.1 Emscripten module.
            if (typeof engine.rtenv?.pauseMainLoop !== "function" || typeof engine.rtenv?.resumeMainLoop !== "function") {
                throw new Error("This engine does not support the Playables pause lifecycle.");
            }
            await whenActive();
            await engine.start({ args: ["--main-pack", pack, ...(config.args || [])] });
            engineStarted = true;
            if (paused) engine.rtenv.pauseMainLoop();
            reveal();
        } catch (error) {
            releaseWorklets();
            throw error;
        }
    }

    window.addEventListener("resize", fit);
    start().catch(fail);
})();
