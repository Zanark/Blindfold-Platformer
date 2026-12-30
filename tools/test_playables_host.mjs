// Run with: node --test tools\test_playables_host.mjs
// Runs the shipped shell with stubbed browser, Godot, and SDK APIs; does not test YouTube certification.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { createContext, runInContext } from "node:vm";

const shell = readFileSync(new URL("../AlphaGame/host/playables_shell.html", import.meta.url), "utf8");
const sections = readFileSync(new URL("../AlphaGame/export_presets.cfg", import.meta.url), "utf8")
    .split(/^\[([^\r\n\]]+)\]\r?$/m);
const sdkUrl = "https://www.youtube.com/game_api/v1";
const hostedPreload = [
    "firstFrameReady", "loadData", ["script", "index.js"], ["init", "index", []],
    ["preload", "index.pck", "index.pck"],
];
const hostedStart = ["start", "--main-pack", "index.pck"];
const settle = () => new Promise(resolve => setImmediate(resolve));

function presetValue(section, key) {
    const body = sections[sections.findIndex((value, i) => i % 2 === 1 && value === section) + 1];
    const row = body.split(/\r?\n/).find(line => line.startsWith(`${key}=`));
    assert.ok(row, `Missing ${section}.${key}`);
    return JSON.parse(row.slice(key.length + 1));
}

test("the three Godot presets separate landscape, SDK-free portrait and hosted portrait", () => {
    for (const [index, name] of ["Web", "Playables Portrait", "YouTube Playables Portrait"].entries()) {
        const preset = `preset.${index}`;
        assert.equal(presetValue(preset, "name"), name);
        assert.equal(presetValue(preset, "platform"), "Web");
        assert.equal(presetValue(preset, "custom_features"), index ? "parcel_portrait" : "");
        assert.equal(presetValue(`${preset}.options`, "html/custom_html_shell"),
            index ? "res://host/playables_shell.html" : "");
        assert.equal(presetValue(`${preset}.options`, "html/head_include"),
            index === 2 ? `<script src="${sdkUrl}"></script>` : "");
        assert.equal(presetValue(`${preset}.options`, "variant/thread_support"), false);
        assert.equal(presetValue(`${preset}.options`, "html/canvas_resize_policy"), 2);
    }
});

function deferred() {
    let resolve;
    let reject;
    const promise = new Promise((ok, error) => { resolve = ok; reject = error; });
    return { promise, resolve, reject };
}

function fixture({
    hosted,
    url = "https://local-fixture.example/index.html",
    load = () => "",
    save = () => {},
    holdPreload = false,
    loopHooks = true,
} = {}) {
    const html = shell
        .replace("$GODOT_PROJECT_NAME", "Test portrait build")
        .replace("$GODOT_HEAD_INCLUDE",
            presetValue(hosted === undefined ? "preset.1.options" : "preset.2.options", "html/head_include"))
        .replace("$GODOT_THREADS_ENABLED", "false")
        .replace("$GODOT_URL", "index.js")
        .replace("$GODOT_CONFIG", '{"executable":"index"}');
    const location = new URL(url);
    const calls = [];
    const frames = [];
    const listeners = {};
    const engine = deferred();
    const preload = deferred();
    if (!holdPreload) preload.resolve();
    const status = { hidden: false };
    const message = { textContent: html.match(/<p id="status-message">([^<]+)<\/p>/)[1] };
    const owner = {
        IN_PLAYABLES_ENV: hosted,
        game: {
            firstFrameReady() {
                assert.equal(status.hidden, false);
                assert.match(message.textContent, /Loading game/);
                calls.push("firstFrameReady");
            },
            gameReady() {
                assert.equal(status.hidden, true);
                calls.push("gameReady");
            },
            async loadData() {
                calls.push("loadData");
                return load();
            },
            saveData(value) {
                calls.push(["saveData", value]);
                return Promise.resolve(save(value));
            },
        },
        system: {
            isAudioEnabled() {
                calls.push("isAudioEnabled");
                return false;
            },
            onAudioEnabledChange: callback => { listeners.audio = callback; },
            onPause: callback => { listeners.pause = callback; },
            onResume: callback => { listeners.resume = callback; },
        },
    };
    const canvas = {};
    const context = createContext({
        URLSearchParams, location, queueMicrotask,
        requestAnimationFrame: callback => frames.push(callback),
        addEventListener: type => calls.push(["browserListener", type]),
        document: {
            title: "Test portrait build",
            addEventListener: type => calls.push(["browserListener", type]),
            getElementById: name => ({ canvas, status, "status-message": message, "status-progress": {} })[name],
            createElement: tag => (assert.equal(tag, "script"), {}),
            head: {
                appendChild(script) {
                    calls.push(["script", script.src]);
                    assert.equal(script.src, "index.js");
                    context.Engine = class {
                        static getMissingFeatures(features) {
                            assert.equal(features.threads, false);
                            return [];
                        }
                        constructor(config) {
                            assert.equal(config.executable, "index");
                            assert.equal(config.canvas, canvas);
                            assert.equal(config.locale, hosted === true ? "en" : undefined);
                            this.paths = config.persistentPaths === undefined
                                ? null : Array.from(config.persistentPaths);
                        }
                        init(executable) {
                            calls.push(["init", executable, this.paths]);
                            return preload.promise.then(() => {
                                this.rtenv = loopHooks ? {
                                    pauseMainLoop: () => calls.push("pauseMainLoop"),
                                    resumeMainLoop: () => calls.push("resumeMainLoop"),
                                } : {};
                            });
                        }
                        preloadFile(source, target) {
                            calls.push(["preload", source, target]);
                            return preload.promise;
                        }
                        start({ args }) {
                            calls.push(["start", ...args]);
                            return engine.promise;
                        }
                        startGame() {
                            calls.push(["startGame", this.paths]);
                            return engine.promise;
                        }
                    };
                    script.onload();
                },
            },
        },
    });
    context.window = context;
    for (const store of ["localStorage", "sessionStorage", "indexedDB"]) {
        Object.defineProperty(context, store, {
            get() {
                calls.push(["unexpectedStorage", store]);
                throw new Error("The shell must not use a local store.");
            },
        });
    }

    const scripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/g)];
    if (hosted !== undefined) assert.equal(scripts[0][1].trim(), `src="${sdkUrl}"`);
    for (const [, attributes, body] of scripts) {
        if (attributes) {
            assert.equal(attributes.trim(), `src="${sdkUrl}"`);
            calls.push("sdk-script");
            context.fixtureSdk = owner;
            runInContext("const ytgame = fixtureSdk;", context);
        } else {
            runInContext(body, context);
        }
    }

    async function frame() {
        for (const callback of frames.splice(0)) callback();
        await settle();
    }

    const events = [];
    return {
        bridge: context.ParcelPlayables,
        calls, canvas, status, message, listeners, events, engine, preload,
        bind(onEvent = () => {}) {
            context.ParcelPlayables.bind((...args) => {
                assert.equal(args.length, 1);
                assert.equal(typeof args[0], "string");
                const event = JSON.parse(args[0]);
                events.push(event);
                onEvent(event);
            });
        },
        frame,
        async paint() { await frame(); await frame(); },
    };
}

test("hosted HTML loads the SDK first and separates painted loader, engine start and interactive readiness", async () => {
    const cloud = deferred();
    const app = fixture({ hosted: true, url: "https://host.example/index.html?preview=1", load: () => cloud.promise });
    assert.equal(app.bridge.mode, "youtube");
    app.bind();
    app.bridge.save("too early", 1);
    await settle();
    assert.deepEqual(app.calls, ["sdk-script", "isAudioEnabled"]);
    assert.deepEqual(app.events, [{ type: "audio", enabled: false }, { type: "saved", ok: false, request: 1 }]);

    await app.frame();
    assert.deepEqual(app.calls, ["sdk-script", "isAudioEnabled"]);
    await app.frame();
    assert.deepEqual(app.calls.slice(2), [...hostedPreload, hostedStart]);
    assert.equal(app.status.hidden, false);

    const opaque = 'legacy:\n{"progress":"\u2605"}';
    cloud.resolve(opaque);
    app.engine.resolve();
    await app.paint();
    assert.equal(app.status.hidden, false);
    assert.deepEqual(app.events.at(-1), { type: "loaded", ok: true, data: opaque });
    app.bridge.ready();
    app.bridge.ready();
    await app.paint();
    app.bridge.ready();
    await app.paint();
    assert.equal(app.status.hidden, true);
    assert.deepEqual(app.calls.filter(call => typeof call === "string"),
        ["sdk-script", "isAudioEnabled", "firstFrameReady", "loadData", "gameReady"]);

    app.bridge.save(opaque, 2);
    await settle();
    assert.deepEqual(app.calls.at(-1), ["saveData", opaque]);
    assert.deepEqual(app.events.at(-1), { type: "saved", ok: true, request: 2 });
});

for (const [label, load] of [
    ["rejected", () => { throw new Error("Cloud unavailable"); }],
    ["malformed", () => ({})],
]) {
    test(`${label} cloud load cannot be overwritten or replaced with a local save`, async () => {
        const app = fixture({ hosted: true, load });
        await app.paint();
        app.bind();
        await settle();
        app.bridge.save("retain prior progress", 14);
        await settle();
        assert.deepEqual(app.events.slice(1), [
            { type: "loaded", ok: false, data: "" },
            { type: "saved", ok: false, request: 14 },
        ]);
        assert.deepEqual(app.calls.slice(2), [...hostedPreload, hostedStart]);
    });
}

test("SDK pause gates startup, readiness and network calls without losing in-flight results", async () => {
    const inFlight = deferred();
    const app = fixture({
        hosted: true,
        save(value) {
            return value === "checkpoint" ? inFlight.promise : Promise.reject(new Error("Flush failed"));
        },
    });
    app.listeners.pause();
    await app.paint();
    assert.deepEqual(app.calls, ["sdk-script", "isAudioEnabled"]);
    assert.equal(app.bridge.paused, true);
    app.listeners.resume();
    await settle();
    app.engine.resolve();
    await settle();
    app.bind(event => {
        if (event.type === "paused") {
            app.calls.push("godot-paused");
            app.bridge.save("exit flush", 21);
        }
        if (event.type === "resumed") app.calls.push("godot-resumed");
    });
    await settle();

    app.bridge.save("checkpoint", 20);
    app.bridge.ready();
    app.listeners.pause();
    app.listeners.pause();
    app.listeners.audio(true);
    app.bridge.save("blocked while paused", 22);
    inFlight.resolve();
    await app.paint();
    assert.equal(app.bridge.paused, true);
    assert.equal(app.canvas.inert, true);
    assert.equal(app.status.hidden, false);
    assert.deepEqual(app.events, [
        { type: "audio", enabled: false }, { type: "loaded", ok: true, data: "" }, { type: "paused" },
    ]);
    assert.deepEqual(app.calls.slice(2), [
        ...hostedPreload, hostedStart, ["saveData", "checkpoint"], "godot-paused",
        ["saveData", "exit flush"], "pauseMainLoop",
    ]);

    app.listeners.resume();
    app.listeners.resume();
    await app.paint();
    assert.equal(app.bridge.paused, false);
    assert.equal(app.canvas.inert, false);
    assert.deepEqual(app.events.slice(3, 5), [{ type: "audio", enabled: true }, { type: "resumed" }]);
    assert.deepEqual(app.events.slice(5).sort((a, b) => a.request - b.request), [
        { type: "saved", ok: true, request: 20 },
        { type: "saved", ok: false, request: 21 },
        { type: "saved", ok: false, request: 22 },
    ]);
    assert.deepEqual(app.calls.slice(-3), ["godot-resumed", "resumeMainLoop", "gameReady"]);
    app.listeners.audio(false);
    assert.deepEqual(app.events.at(-1), { type: "audio", enabled: false });
});

test("pause before Wasm preload completes defers entering Godot until the host resumes", async () => {
    const app = fixture({ hosted: true, holdPreload: true });
    await app.paint();
    app.listeners.pause();
    app.preload.resolve();
    await settle();
    assert.deepEqual(app.calls.slice(2), hostedPreload);
    app.listeners.resume();
    await settle();
    assert.equal(app.bridge.paused, false);
    assert.deepEqual(app.calls.slice(2), [...hostedPreload, hostedStart]);
});

test("hosted mode does not start on a template without runtime pause controls", async () => {
    const app = fixture({ hosted: true, loopHooks: false });
    await app.paint();
    assert.deepEqual(app.calls.slice(2), hostedPreload);
    assert.equal(app.status.hidden, false);
    assert.match(app.message.textContent, /does not support the Playables pause lifecycle/);
});

test("a local or explicitly flagged preview never uses SDK callbacks or progress storage in the shell", async () => {
    for (const [hosted, url] of [
        [undefined, "http://127.0.0.1:8000/index.html"],
        [undefined, "https://example.test/index.html?preview=1"],
        [false, "http://localhost:8000/index.html"],
    ]) {
        const app = fixture({ hosted, url });
        assert.equal(app.bridge.mode, "preview");
        assert.match(app.message.textContent, /Portrait preview/);
        app.bind();
        await app.paint();
        app.engine.resolve();
        app.bridge.save("parent owns preview saves", 30);
        await settle();
        await app.paint();
        assert.equal(app.status.hidden, true);
        assert.deepEqual(app.calls, [
            ...(hosted === false ? ["sdk-script"] : []),
            ["script", "index.js"], ["startGame", null],
        ]);
        assert.deepEqual(app.events, [
            { type: "audio", enabled: true },
            { type: "loaded", ok: true, data: "" },
            { type: "saved", ok: false, request: 30 },
        ]);
        assert.deepEqual(app.listeners, {});
    }
});

test("an unflagged non-hosted origin cannot start the portrait game", async () => {
    const app = fixture({ hosted: false });
    await app.paint();
    assert.equal(app.bridge, undefined);
    assert.match(app.message.textContent, /preview on localhost/);
    assert.deepEqual(app.calls, ["sdk-script"]);
});
