# One Step Left | Art, animation and sound for Blindfold Platformer

**Public checkout:** this is a partial media set, not a playable build. Start with the [score](audio.json), [UI study](review/ui/select.png) or [waiting-room clip](review/story/C13.mp4). The file lists, counts and [checks](review/checks.json) describe the complete local set. Do not import the public subset as a complete campaign.

**Pages update, 1 January 2027.** The game creator confirmed redistribution rights for the existing character sprites. The [Pages edition](../docs/19-pages/README.md) uses the same `milo`, `act`, `offer`, `friend` and `foreman` PNGs as the native game. This supersedes the earlier exclusion of those sheets only.

The [pack author's reply](https://itch.io/post/1170948) covers commercial project use, not expressly redistribution of the source pack. Pending [BP-04](../TODO/04_ASSET_RIGHTS.todo), the original reference downloads and the following parts of the local delivery are not included in the public checkout:

- The `verge` sheet, the held layered masters and dependent animation resources.
- Scenes and clean plates containing those drawings. The public scenes are C08, C09, C13, C13-bin, C14, C15, C16 and C17.
- The full gallery and reel, the poster, actor and contact sheets, all stage and motion studies, the title and gameplay UI examples, and the C06-direct and C18 review clips.

In the complete local set, open `index.html` or play `review\story\One-Step-Left.mp4`. The reel contains spoilers.

**For Sol:** start with [handoff.json](handoff.json), [the native resource map](game/bindings.json) and [the first rescue](#the-first-rescue). Keep the jam untouched. No need to generate a new protagonist or reacquire assets. The [earlier handoff](../docs/alpha/handoff.json) still owns the proposed gameplay. The creator's later direction to use their actual hero and supplied art references supersedes the replacement-character and placeholder-palette assumptions in the earlier art brief.

In the local `review\hero.png` comparison, ten drawings from the original strip appear above the matching delivered cells. Below them are new upper-body gestures over the original legs, the full-body visor lift and the first look left.

## What to take into Godot

Only after implementation is authorized, **copy the contents of `AlphaAssets\game` into `AlphaGame\assets\parcel`**. The resulting path must be `res://assets/parcel/art/milo.png`, not `res://assets/parcel/game/art/milo.png`. Keep the folder names and case. The native resources already point to that root. In catalogue paths replace the leading `game/` exactly once with `res://assets/parcel/`.

| Need | Source | Usage |
|---|---|---|
| Art | [art.json](art.json), `game\art` | 67 PNG sheets, 324 cells including 96 glyphs. Exact indexed rectangles, pivots, ink bounds and names. |
| Motion | [motion.json](motion.json), `game\animations` | 45 Godot SpriteFrames resources, 31 named sequences and individual held drawings. |
| Controls | [ui.json](ui.json), `game\styles` | Ten layout studies and ten native StyleBoxTexture resources. Bind real controls and labels separately. |
| Staging | [levels.jsonl](levels.jsonl), [placement studies](review/placements.jsonl) | One row per L ID, named skins, visual cues, stems and quiet windows. Study placements are a **single art frame**, not starting positions. |
| Audio | [audio.json](audio.json), `game\audio` | Five loop arrangements, four musical tags, ten effects families. Pick the named variant; never play an entire cue list at room entry. |
| Story | [cinema.json](cinema.json), `game\cinema` | 26 individual scored OGV clips. Select by event, not filename order. |
| Edit | `source\art`, `source\audio`, `source\score`, `source\picture`, `source\cinema`, `source\captions`, `source\foley` | Layered OpenRaster, lossless 24-bit FLAC, MIDI, caption-free animated PNG, cinematic stems, VTT and individual Foley. Do not put this tree in the Web package. |

`game\bindings.json` describes the native files; the other catalogues and this viewer are for authors. Build a reviewed runtime catalogue from the needed fields. Do not read documentation or the review directories at runtime. Keep the separately supplied `AssetPack` and any private voice review out of release packaging.

## The first rescue

1. Work in a separate 320 x 180 world with a fixed camera. Use lossless textures, nearest sampling, no trimming and no mipmaps. Keep display UI outside the logical stage. The background `home` already fills the stage.
2. Load `animations/milo.tres` into an `AnimatedSprite2D`. Put the node at the **foot center**. Set `centered = false` and offset `(-16, -32)` for the 32 x 32 cell. Alternatively, if centered, use `(0, -16)`. Do not apply both adjustments. A centered 16 x 16 box has zero offset. Keep model positions exact and round only the presented pose.
3. Hold `ready` or play `seq_idle`. After Go or the first legal pickup, select `seq_stride`, pause its autonomous playback and set the frame from `floor(supported_distance_px / 3) % 4`. Reset distance on landing. At the normal half-pixel step, each pose lasts six simulation ticks, not six display frames.
4. Keep `aim.held` hollow while selected. A committed release produces one solid `seven.packed`. In the [L01 example](../docs/alpha/witnesses.jsonl) placing at `(112,104)` on tick 100 does **not** launch the walker. Tick 164 does: a toe meets the case at the lower corner. Show `milo.seq_jump` and `seven.split` together; continue with `wood.open` and `wood.chips`. Make the first notch touch the actual toe, not the pointer. Spend the box once, before playing any sound.
5. `seq_descent` follows the apex; `seq_step_off` is an ordinary fall. `seq_recover` starts only on a confirmed landing. A new contact can interrupt recovery. The illustrated first landing is at tick 324, but the safe exit is at 576. Neither `animation_finished` nor a music cue earns a clear.

For timing, `motion.json` uses a 60 Hz authoring grid. A `null` duration means hold until the named event, even if a resource has reached its last frame. Only idle and the optional garden wind loop automatically. Apply the practice rate to world-linked animation as well as movement. Pause and resume at the held frame; reject old callbacks by attempt ID.

### Acting without changing the kid

The [source map](hero-source.json) gives the original frame, offset and redraw boundary. Do **not** use both full sheets on top of one another. In the `act` poses, replace rows 0 through 25 and retain only rows 26 through 31 from the current `milo` stride. Two cropped regions on the same foot root work: upper region at `(-16,-32)` and leg region at `(-16,-6)`, both uncentered. The `offer` sheet, by contrast, replaces the whole actor. Never mirror the hero before the final look left.

- The friend's mitten seam is local `(30,21)`; Milo's reach is `(2,21)`. With equal sole height, roots 29 pixels apart miss by one; 28 align. Use the joined drawing only after the successful lift.
- Draw the paddle behind `rat.present`, at root offset `(+6,-7)`. Turn the ten toward the player only after L12 is safe.
- `foreman` is a supporting worker derived from the supplied knight. Helmet, vest, flag, lever and return signal are new. `seq_signal` is a first-clear beat, not another input.
- `dust.seq_puff` and `twinkle.seq_glint` are optional accents. Remove them before sacrificing visibility. Neither belongs over a reclaimable case.

## Let the machine be wrong, never the controls

Use [the authored layout](../docs/alpha/layouts.jsonl) to draw `[start,end)` deck spans. Cut the last steel tile to the real edge. A facing is not support. The pane's first column is the hand boundary, not a wall for the walker. Pipes are center-registered: the straight goes west-east, the bend joins west-south and an inlet opens north; rotate clockwise in quarter turns. Show real wood inside a holding gate.

For a load center `(cx,cy)`, put the tray lips at `(cx-16,cy+8)` and `(cx,cy+8)`. The rail starts at `(pad_x-8,cy+11)`. Keep wood, mesh and ticket independent. The pending chute is a ghost; anchor it at `(cx,cy+12)`. Put the locker front above the arriving tray. The paper slip takes ink from row 2. On L06:

| Visible outcome | Show | Do not do |
|---|---|---|
| Early delivery reaches the locker intact | Enclosed wood, loaded bell and `PARCEL SAFE` | Mistake the receipt for a clear or lock Retry |
| Moving catch or regrab | Punched ticket, empty continuing tray, dry stamp at real arrival | Reverse the tray or issue another ticket |
| Direct catch before boarding | Unused mechanism, same full clear | Invent wheels, a stamp or a lesser win |

Compare the local `review\studies\L06.png` and `L06-save.png` in a browser with animated PNG support. On the early trip, `x=231.5` at tick 215 is reachable; `x=232` at 216 is not. The drawing may round them to the same column. Test the unrounded model, not texture overlap. The same rule permits reclaiming the L11 bait and posting it again.

## UI, audio and cutscene routing

![UI level selection composition](review/ui/select.png)

*Level selection at the eleventh room. The check, diamond and lock distinguish completed, available and locked choices. This is a layout reference, not a functioning menu.*

Use native `Button`, `Panel` and focus controls. Assign `ui_button-normal`, `-hover`, `-pressed`, `-disabled`, `-primary` and the matching panel and focus resources from `styles`. Keep six source pixels on each nine-slice border; allow the focus rim four pixels outside. Use `art/letters.fnt` beside `letters.png` with a dark tint on light faces and cream on night faces. The font covers printable ASCII and em dash only. Use a separately cleared fallback before localization.

Leave rack slots stable. Draw the exposed identity inside the clear 20 x 20 center, not over the lock symbol. Set the visual slider axis at y8 and cursor hotspot to `(0,0)`; neither changes the world-space drop point. Follow [controls.json](../docs/alpha/controls.json) for 48 CSS-pixel targets, 8-pixel gaps, tap-place, drag offset and keyboard focus. After disruption, Resume and confirmation of reserved wood are different actions. Show current storage status, not the example's dummy progress.

Start zone stems in phase. Play `bed-first` and `line-first` once, then switch to their matching `-loop` files at the declared sample boundary. Keep an inaudible line in phase. Do not assume pre-roll tails or imported loop flags. Rotate the three left and right shoe variants independently. Empty wheels already have the level reduction baked in. Suppress the set sound on a same-tick break. Use [the mix rules](../docs/alpha/sound.json) for overlaps, mute and silence. Check Web latency before relying on queued transitions.

Use `VideoStreamPlayer` with the individual `.ogv` files, **not** the MP4 reel. Fit the 640 x 360 video at 16:9, preserving its 320 x 180 pixel composition. Each clip already has stereo music, Foley, character sounds and English on-screen narration. Suppress the matching live events during playback. Deduplicate by attempt and event. Keep skip, mute, pause, reduced motion and accessible captions available. When a cut is skipped, resolve to its intended pose without replaying the sounds. Do not wait on a film to make Retry available.

| Story beat | Selection rule |
|---|---|
| Start | C00 once, then L01 ready. Do not replay the greeting on Retry. |
| L01-L19 | Default Cnn on the matching safe exit. Preserve progress first. Let the player skip or disable story repeats. |
| L06 | `C06-filed` is an optional miss replay. `C06` is for an actual empty arrival. `C06-direct` is for the other legal clear. |
| L13 / L18 | Only use the `-bin` editions on real returns. Withholding the case is enough to win. |
| L19 | C19's `PERFECT SOLO RUN` belongs to the headset. The real first-clear card still says 19/20 and offers Next. |
| L20 | C20 opens the offer. Both completion and skip must return to a stationary, interactive wait. A miss restores the case. **No timer or movie callback may call C21.** |
| Gift | Only acceptance inside `[36,108) x [128,168)` snaps the box to `(72,136)` and earns the last clear. Then C21: heart, remove SOLO, split, inhale, whistle, farewell. |

The five `R` inserts in the review edit are illustrative performances, not scenes for automatic completion. The 26 clean picture masters let editors retime or relocalize a cut. Each scene's 48 kHz stems are phase-aligned. Use the gain and sample counts in `cinema.json`; do not mix a new voice over an unducked full mix. The exact text and cue sheets live under `source/captions`.

## Evidence and scope

[Review receipt](review/checks.json) · [Exact generated bytes](manifest.json) · [Source and rights record](provenance.json) · [Godot animation reference](https://docs.godotengine.org/en/4.5/classes/class_spriteframes.html) · [Godot video reference](https://docs.godotengine.org/en/4.5/tutorials/animation/playing_videos.html)

This pack was checked in a disposable headless Godot project, not installed into the jam. A full shared-cabinet check separately found an extra generated Python cache under `godot-cpp`. The declared file hashes matched. Leave the shared installation alone and resolve the inventory exception before release work. No browser game, playtest, artistic approval, listening approval or permission for public redistribution is implied. In particular, review the creator-supplied derivatives before publishing the pack or any containing film.
