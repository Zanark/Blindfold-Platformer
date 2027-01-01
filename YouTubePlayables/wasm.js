(() => {
  "use strict";

  const WASM_BYTES = 38_034_280;
  const WASM_CRC = 0xdfd3ae5f;
  const MAX_ZIP_BYTES = 10 * 1024 * 1024;
  const ENTRY = "index.wasm";
  const WASM_HEADER = [0, 97, 115, 109, 1, 0, 0, 0];
  const CHUNK = 64 * 1024;

  async function readInto(stream, bytes, signal) {
    const reader = stream.getReader();
    const cancel = () => { reader.cancel(signal.reason).catch(() => {}); };
    signal?.addEventListener("abort", cancel, { once: true });
    let offset = 0;
    try {
      for (;;) {
        signal?.throwIfAborted();
        const { value, done } = await reader.read();
        signal?.throwIfAborted();
        if (done) return offset;
        if (value.byteLength > bytes.length - offset) {
          throw new Error("WASM stream exceeds its size bound.");
        }
        bytes.set(value, offset);
        offset += value.byteLength;
      }
    } catch (error) {
      reader.cancel().catch(() => {});
      throw error;
    } finally {
      signal?.removeEventListener("abort", cancel);
      reader.releaseLock();
    }
  }

  function chunks(bytes) {
    let offset = 0;
    return new ReadableStream({
      pull(controller) {
        const end = Math.min(offset + CHUNK, bytes.length);
        controller.enqueue(bytes.subarray(offset, end));
        offset = end;
        if (end === bytes.length) controller.close();
      }
    });
  }

  function extract(zip) {
    // The builder emits a local header, one DEFLATE entry, a central header,
    // and the end record: no descriptor, ZIP64, extras, comments, or other files.
    const nameAt = (start) => [...ENTRY].every((ch, i) => zip[start + i] === ch.charCodeAt(0));
    const data = 30 + ENTRY.length;
    const end = zip.length - 22;
    const central = end - 46 - ENTRY.length;
    const compressed = central - data;
    const view = new DataView(zip.buffer, zip.byteOffset, zip.byteLength);
    const u16 = (offset) => view.getUint16(offset, true);
    const u32 = (offset) => view.getUint32(offset, true);
    if (compressed <= 0 ||
        u32(0) !== 0x04034b50 || u16(4) !== 20 || u16(6) !== 0 || u16(8) !== 8 ||
        u32(14) !== WASM_CRC || u32(18) !== compressed || u32(22) !== WASM_BYTES ||
        u16(26) !== ENTRY.length || u16(28) !== 0 || !nameAt(30) ||
        u32(central) !== 0x02014b50 || u16(central + 6) !== 20 ||
        u16(central + 8) !== 0 || u16(central + 10) !== 8 ||
        u32(central + 16) !== WASM_CRC || u32(central + 20) !== compressed ||
        u32(central + 24) !== WASM_BYTES || u16(central + 28) !== ENTRY.length ||
        u16(central + 30) !== 0 || u16(central + 32) !== 0 ||
        u16(central + 34) !== 0 || u32(central + 42) !== 0 || !nameAt(central + 46) ||
        u32(end) !== 0x06054b50 || u32(end + 4) !== 0 ||
        u16(end + 8) !== 1 || u16(end + 10) !== 1 || u32(end + 12) !== end - central ||
        u32(end + 16) !== central || u16(end + 20) !== 0) {
      throw new Error("Unexpected WASM ZIP layout.");
    }
    return zip.subarray(data, central);
  }

  function crc32(bytes) {
    const table = Uint32Array.from({ length: 256 }, (_, value) => {
      for (let bit = 0; bit < 8; bit++) {
        value = (value >>> 1) ^ ((value & 1) ? 0xedb88320 : 0);
      }
      return value;
    });
    let crc = -1;
    for (let i = 0; i < bytes.length; i++) {
      crc = (crc >>> 8) ^ table[(crc ^ bytes[i]) & 255];
    }
    return (crc ^ -1) >>> 0;
  }

  async function load(path, { signal } = {}) {
    if (path !== ENTRY && path !== `./${ENTRY}`) {
      throw new Error("Unexpected Godot WASM path.");
    }
    signal?.throwIfAborted();
    const inflater = new DecompressionStream("deflate-raw");
    const response = await fetch(`${path}.zip`, { signal, mode: "same-origin", redirect: "error" });
    if (!response.ok || !response.body) {
      response.body?.cancel().catch(() => {});
      throw new Error(`WASM ZIP request failed (${response.status}).`);
    }
    const zip = new Uint8Array(MAX_ZIP_BYTES);
    const length = await readInto(response.body, zip, signal);
    const input = extract(zip.subarray(0, length));
    const bytes = new Uint8Array(WASM_BYTES);
    const inflated = chunks(input).pipeThrough(inflater);
    const rawLength = await readInto(inflated, bytes, signal).catch((error) => {
      signal?.throwIfAborted();
      throw new Error("WASM ZIP decompression failed.", { cause: error });
    });
    if (rawLength !== WASM_BYTES || !WASM_HEADER.every((value, i) => bytes[i] === value) ||
        crc32(bytes) !== WASM_CRC) {
      throw new Error("Unexpected decompressed WASM bytes.");
    }
    // Godot clones this Response. A stream of subarrays would repeatedly
    // clone their shared 38 MiB backing buffer; a byte body is cloned once.
    return new Response(bytes, {
      headers: { "Content-Type": "application/wasm", "Content-Length": String(WASM_BYTES) }
    });
  }

  window.PlayablesWasm = Object.freeze({ load });
})();
