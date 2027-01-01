import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import test from "node:test";

if (process.argv.length !== 3) throw new Error("Usage: node tools/test_playables_wasm.mjs <index.wasm.zip>");
const archive = await readFile(process.argv[2]);
globalThis.window = {};
await import("../YouTubePlayables/wasm.js");
const { load } = window.PlayablesWasm;

test("fetches only the adjacent ZIP and produces the exact stock Wasm response", async (t) => {
  const fetch = t.mock.method(globalThis, "fetch", async () => new Response(archive));
  const response = await load("./index.wasm");
  assert.equal(response.headers.get("Content-Type"), "application/wasm");
  assert.equal(response.headers.get("Content-Length"), "38034280");
  const copy = new Response(response.clone().body, { headers: { "Content-Type": "application/wasm" } });
  const bytes = Buffer.from(await copy.arrayBuffer());
  await response.body.cancel();
  assert.equal(createHash("sha256").update(bytes).digest("hex"),
    "6498359ba889796a0d95a2f71113ac184badc0f2d84cf28f4103c7e399d2d547");
  assert.deepEqual(fetch.mock.calls.map((call) => call.arguments), [
    ["./index.wasm.zip", { signal: undefined, mode: "same-origin", redirect: "error" }],
  ]);
  for (const path of ["index.pck", "../index.wasm", "/index.wasm", "//example.invalid/index.wasm", "index.wasm?x"]) {
    await assert.rejects(load(path), /Unexpected Godot WASM path/);
  }
  assert.equal(fetch.mock.callCount(), 1);
});

test("rejects oversized, truncated, noncanonical or damaged payloads", async (t) => {
  const malformed = Buffer.from(archive);
  malformed[6] = 8; // The builder never uses a data descriptor.
  const corrupted = Buffer.from(archive);
  corrupted[90] ^= 64;
  for (const [payload, error] of [
    [Buffer.alloc(10 * 1024 * 1024 + 1), /exceeds its size bound/],
    [archive.subarray(0, -1), /Unexpected WASM ZIP layout/],
    [malformed, /Unexpected WASM ZIP layout/],
    [corrupted, /Unexpected decompressed WASM bytes|WASM ZIP decompression failed/],
  ]) {
    const fetch = t.mock.method(globalThis, "fetch", async () => new Response(payload));
    await assert.rejects(load("index.wasm"), error);
    fetch.mock.restore();
  }
});

test("aborting an old transfer cancels its stream without blocking a fresh preload", async (t) => {
  let cancel;
  const cancelled = new Promise((resolve) => { cancel = resolve; });
  const transfer = new ReadableStream({ cancel });
  const fetch = t.mock.method(globalThis, "fetch", async () => new Response(transfer));
  const controller = new AbortController();
  const old = load("index.wasm", { signal: controller.signal });
  controller.abort();
  await assert.rejects(old, { name: "AbortError" });
  await cancelled;
  fetch.mock.restore();
  t.mock.method(globalThis, "fetch", async () => new Response(archive));
  const ready = await load("index.wasm");
  assert.equal(ready.ok, true);
  await ready.body.cancel();
});
