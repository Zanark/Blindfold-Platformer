# What belongs to the TV, and what belongs to the game?

[Design desk](../README.md) | [The first rescue](../08-first-rescue/README.md) | [Current campaign](../10-thirty-rooms/README.md)

The four references make two different points. The wood-framed set shows an
object: rounded glass, recessed edges, a metal control face, tuners and a speaker.
The three CRT-vs-pixel comparisons show a picture: vertical red/green/blue
phosphors, small gaps between lit rows, and light mixing along formerly square
edges. A horizontal dark overlay alone does not capture either. The first is a
Godot cabinet around the stage. The second is a Godot material on the stage
texture. None of the reference photographs or comparison images is in the game.

## What the sources support

| Evidence | Decision for this playtest |
|---|---|
| Creator-supplied woodgrain TV photograph and three CRT/pixel comparisons, 30 December 2026 | Borrow the proportions and display traits, not the artwork, games, or branding. Keep the creator's original Milo. |
| [Zenith cabinet patent (1977)](https://patents.google.com/patent/US4017129A/en) and [NEC slot-mask patent](https://patents.google.com/patent/US6570310B1/en) | Cabinet materials and trim form a separate object from the tube; its slotted mask can stagger adjacent rows. These references don't identify the exact mask or model in the supplied photographs. |
| [Libretro CRT overview](https://docs.libretro.com/shader/crt/) | Treat scanlines, mask, screen curvature, edge blending and glow as distinct effects. Attenuate fine patterns when the output cannot resolve them. |
| [CRT-Royale documentation](https://docs.libretro.com/shader/crt_royale/#customizable-parameters) | A mask can be a grille, slots, or dots. Use a consumer-style staggered RGB slot mask in an original compact shader, not a port or a claim of exact tube calibration. Keep light spill bounded. |
| [Godot 4.5: Using Viewports](https://docs.godotengine.org/en/4.5/tutorials/rendering/viewports.html) and [CanvasItem Shaders](https://docs.godotengine.org/en/4.5/tutorials/shaders/shader_reference/canvas_item_shader.html) | Feed the existing low-resolution SubViewport to the texture-backed shader. Draw the cabinet and native controls separately; use normalized texture coordinates and output derivatives for the picture. |
| [Godot 4.5 Web export](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_web.html#webgl-version) | Keep the local build on Compatibility/WebGL 2.0 and verify the actual export. Native parsing does not prove browser shader rendering or low-end performance. |

## One source, two views

```mermaid
flowchart TD
    A["Clean sprites, tiles and backgrounds"]
    B["320 x 180 Godot SubViewport"]
    C["CRT On: curved glass, beam, phosphors, light spread"]
    D["CRT Off: nearest-neighbor texture"]
    E["Native controls and cabinet (no picture filter)"]
    P["Screen pointer mapped back into world coordinates"]
    R["Existing rescue and contact rules"]
    A --> B
    B --> C
    B --> D
    C --> E
    D --> E
    C --> P
    D --> P
    P --> R
```

*09A / The picture treatment changes a texture's sampling, not world state.
The arrow back from the picture means inverse coordinates, not collision code
or a filter affecting the native controls.*

The compositor is `Flow._ready` and its `TextureRect`. The experimental tube
is `CrtScreen.gdshader`; `TubeGeometry.from_display` uses the shader's geometry
constants and curve to turn the same physical position into a world point.
`RescueInput._aim_pointer` checks the mapped point before rounding. For a held
finger drag, the 16-pixel lift is applied in the world, not in CSS pixels. A
release into the cabinet is not a request to place on the nearest valid edge.
Keyboard aim already lives in logical pixels and does not go through the lens.

The original stage is widescreen and stays widescreen. The rounded corners
and guard do not stretch it to 4:3 or cut off the landings. The generated signal
is 180 lines, not a reconstruction of a specific 240p console or analog
transmission chain. The shader uses a fixed local sampling kernel instead of
adding a full-screen bloom pass or importing an emulator shader.

The two sets of coordinates also explain an early failure. The first cold
Web draw compiled the shader after Play and took long enough to trip the pause
guard at tick zero. The menu now covers the first draw so the tube can prepare
before the first input. An untouched Ready screen resets the update baseline
without counting a tick; a held input or running game still pauses on a
discontinuity. On the Web readback, header geometry is cached when the layout
changes, while consequential input and collision events carry their exact
simulation tick. This keeps browser measurement from standing in for game time.

A second trap is that a browser reporting **DPR 3** does not mean Godot drew
three physical pixels per CSS pixel. With HiDPI disabled the Web canvas still
backed a 320 x 740 window with only 320 x 740 pixels. Its large screenshot
merely enlarged the old signal. The game now requests native HiDPI output,
while the control fit uses actual CSS sizes. To verify the difference, read
both the CSS rectangle and the canvas backing dimensions before checking the
physical pitch of the mask.

The tube uses a small guard region made by extending edge samples **at render
time**. It catches the curved rim and leaves every original world corner inside
the glass. There is no padding, matte, RGB stripe or warp in any PNG. Choose
**Settings > CRT** to compare raw and filtered views. The cabinet stays in place,
and in a paused attempt the selected box and clock do not change.

## Draw for the tube, not with the tube baked in

- Keep character, terrain, lettering and case sheets plain and separately
  editable at their authoring resolution. Overlay any CRT proof only in a live
  review or capture, never in the deliverable sprites. Keep a raw PNG proof.
- Use clear silhouettes and a step of value contrast around soles, case corners,
  active drop marks and platform lips. Treat one-pixel likeness details as art,
  but do not make a one-pixel saturated mark the only way to distinguish a
  legal move. If an essential cue fails, adjust contrast or grouping instead of
  drawing a compensating RGB fringe into the atlas.
- Compare raw and CRT in the actual game at native logical size and at the smallest
  expected window; then examine a native-pixel enlargement to see the mask.
  Staggered phosphors may be obvious in a macro and quieter at normal play scale.
  That is not a reason to amplify the whole picture or put a mask over menus.
- Use a steady display. No flicker, timing-dependent scan, or automatic gain
  affects play. Keep human legibility, preference, slow GPU performance and
  storefront compatibility separate from automated image and input checks.

<a id="bp09-q01"></a>
### Predict the cursor

With CRT on, the same percentage along the fitted rectangle does not always
mean the same world location. If the crate at `(112,104)` is under your pointer
and you toggle the filter while paused, what should remain fixed, and what may
move? [Check the explanation](#bp09-a01).

<a id="bp09-a01"></a>
### The picture can move; the decision cannot

The displayed crate and aim outline can move with the glass. The logical
coordinates, clock, box identity and contact rules must stay fixed. A *new*
pointer sample gets the transform for the newly selected mode. A stale release
cannot commit during settings. Compare a paused on/off frame, then clear the
same level using real input. This separates optics from game state.
[Back to the prediction](#bp09-q01).

## Implementation sources

| Mechanism | Source and what to check |
|---|---|
| Rendering rather than baking | [`Flow._ready`](../../AlphaGame/app/Flow.gd) creates the clean SubViewport and its separate picture material. [`CrtScreen.fragment`](../../AlphaGame/ui/CrtScreen.gdshader#L44) reads the original texture; `slot_mask` computes color and slot phase. |
| Cabinet and fit | [`TubeCabinet.paint`](../../AlphaGame/ui/TubeCabinet.gd#L14) uses Godot drawing, not a loaded TV image. [`SliceHUD.fit`](../../AlphaGame/ui/SliceHUD.gd) allocates native control space and preserves the 16:9 picture. |
| Mapped input | [`TubeGeometry.from_display`](../../AlphaGame/ui/TubeGeometry.gd#L7) removes the optical transform. [`RescueInput._aim_pointer`](../../AlphaGame/input/RescueInput.gd#L267) applies lift for a drag, checks bounds and records the aim before placing. |
| Independent checks | [`verify_tube.gd`](../../AlphaGame/tests/verify_tube.gd) covers the exact native mapping and input lifecycle. [`verify_alpha_web.py`](../../tools/verify_alpha_web.py) drives the extracted build with browser inputs and uses screenshots to check visible curvature and the color pattern. |

## What ran

These are the earlier four-room BP-17 receipts. See [chapter 10](../10-thirty-rooms/README.md#evidence-and-limits)
for the native campaign checks; no new Web proof is implied.

The local `bp17-crt-82a3bce0a34e` export passed all 26 Edge cases, including
all four rooms and moving-tray alternatives. The native tests separately
passed four mouse/touch and CRT on/off profiles, six UI sections, the shell
flow and 19 rule attempts. The source and staged hashes of all 45 runtime art
files match the previous build. The engine's renderer is the only source of
the phosphor pattern.

At DPR 3, Edge captured a 960 x 2220 backing for 320 x 740 portrait and a
1920 x 1080 backing for 640 x 360 landscape. The sampled sky had a 5-pixel
RGB period and staggered slots only with CRT on. Compact landscape's sampled
glass insets varied from 12 to 37 device pixels; bypass was rectangular.
When the same held frame was captured twice it was identical. The outside
controls and cabinet strip did not change across modes. Real browser input
landed on the intended logical point before and after the CRT switch.

Local gallery and report: `AlphaBuilds/bp17-crt-82a3bce0a34e/browser-crt-qualified`.
ZIP SHA-256: `a01471600ecf4a864274f1bae5641b5e98cb8454096c7f463f6eb20919e8607f`.
Stock Firefox 162.0.2 separately reached L01 and accepted the intended CRT-on
mouse drop; its automation timed out waiting for the terminal verdict. Touch
was emulated, and this work did not benchmark real-device frame rates.
