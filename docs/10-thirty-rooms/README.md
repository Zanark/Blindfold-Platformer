# Thirty rooms, one board

[Design desk](../README.md) | [The contact rule](../08-first-rescue/README.md) | [The picture tube](../09-picture-tube/README.md)

The joke can travel with Milo; the controls cannot be part of the prank. A sign
can send him toward the wrong roof. A paused game still owes you the exact crate
you were holding. The 30-room campaign uses one set of room rules for both
landscape and portrait. This chapter covers the local source milestone, not a
packaged or hosted build.

## Play locally

The public checkout has the campaign source but omits four required runtime
inputs pending [redistribution review](../../TODO/04_ASSET_RIGHTS.todo):
`AlphaAssets/game/art/milo.png`, `AlphaAssets/game/art/offer.png`,
`AlphaAssets/game/animations/milo.tres`, and `AlphaAssets/game/animations/offer.tres`.
The original jam is unaffected. Don't import or launch the new game's full
scene until these files are supplied from an authorized local kit.

From the checkout in PowerShell, with the shared Godot **4.5.1 Standard** toolkit
installed alongside it and the full local creative kit available:

```powershell
python -B .\tools\stage_alpha_media.py --verify
python -B ..\GodotTools\godot.py launch .\AlphaGame
```

In the second line, use this instead for a phone-shaped native window:

```powershell
python -B ..\GodotTools\godot.py launch .\AlphaGame -- --resolution 390x760 -- --portrait
```

If staging hasn't happened yet, run `python -B .\tools\stage_alpha_media.py`,
then import with `python -B ..\GodotTools\godot.py launch .\AlphaGame -- --headless --editor --import`
before launching. The partial public media set cannot substitute for the local
kit. Add `--transient` to the Godot user arguments to play without loading or
writing a real save.

**Play** starts L01 or **Continue** opens the next uncleared room. Take a crate
from the shelf, then tap where to set it; dragging from the rack or shelf also
works. Taking or pressing **Go** starts the walk. **Retry** stays in the room,
and **Next** waits for you. **Settings** offers 75% practice pace, motion,
CRT and local Sound. With a keyboard, **1/2** take, arrows aim (**Shift** takes
larger steps), **Enter** places, **Esc** cancels the aim, **P** pauses,
**R** retries and **Space** starts the walk.

### Check the public source without the art kit

These two checks don't load the game scene, import the art or create an export:

```powershell
python -B ..\GodotTools\godot.py launch .\AlphaGame -- --headless --script res://tests/verify_campaign.gd
node --test .\tools\test_playables_host.mjs
```

The Godot check exercises the model, not the playable shell. The Node check
exercises the preset and SDK contract with stubs, not the hosted game.

## The route home

| Rooms | Place | What the player learns to read |
| --- | --- | --- |
| L01-L03 | Home | Mind the Gap, Floor Sample, Porch Pickup. A hole painted on a floor isn't a break in the steel. |
| L04-L07 | Construction | Hard Hat Area, Special Delivery, Handle With Care, Signal Received. A late catch can work; some rooms punish a jump you didn't need. |
| L08-L12 | Sewers | Going Down, Local Mail, Express Service, Last Collection, Off Duty. Read the pipe outlets, the glass and the one-trip tray. L10/L11 are the intended timing and planning crest, not a measured ranking. |
| L13-L16 | Wood recovery | Free Sample, Splinter Surgery, Visiting Hours, A Pressing Matter. The giant machines make a bigger show than the route requires. |
| L17-L19 | Return | Across the Alley, Not Yours, Return to Sender. A shadow isn't a wall; a low route and an ordinary spare matter more than the marked parcel. |
| L20-L22 | **Lantern Market** | Downstairs Delivery, Counter Service, Last Lantern. The stairs are real, flat wood doesn't board, and discarding a bait crate can make room for a supply. |
| L23-L26 | **Rooftop Relay** | Mind the Awning, Observation Deck, Single Fare, Carry-On Only. A signed lookout isn't always the destination, and taking a crate back doesn't unpunch a shuttle ticket. |
| L27-L29 | **Quiet Conservatory** | Seed Library, Trellis Express, Window Box. Read the lower path through the glass and find the way to the lit window. L29 is still a room clear, not the ending. |
| L30 | Bedroom | One Step Left. The old proposal's L20 moves here, untimed, after the ten inserted rooms. The repaired case is finally for the friend. |

Scenery can tell the wrong story; the controls cannot. Steel, crate custody
and exit position drive the rule. In L06 an early
filing can still say **PARCEL SAFE** while Milo misses; a direct catch leaves
the tray idle. The clerk doesn't play the same reaction in both. The new
environments are ten clean, generated 320 x 180 compositions. The original
headset character, score and action sounds work in-engine; the separate
creative-pass story films and spoken guide aren't part of this playtest.

## Make the phone layout, not a smaller TV

```mermaid
flowchart TD
    V["Available viewport in CSS pixels"]
    H["Read the room, current state, objective and progress"]
    B["Aim on the undistorted 320 x 180 board"]
    K["Take, Go, Pause, Retry or Next on large controls below"]
    A["Send the same intent to the existing fixed-tick attempt"]
    V --> H --> B --> K
    B --> A
    K --> A
```

*10A / The portrait route from reading to acting. A wide viewport moves the
controls to the sides rather than squeezing the board into a narrow column.
The arrow into the attempt does not change with orientation.*

The CRT bends only the picture and uses [the same inverse pointer map](../09-picture-tube/README.md).
The room objective and real controls stay sharp. The portrait fit reserves the
header, stage, control rails and clearance together. The board keeps its 16:9
shape. Common actions stay in the lower shelf on narrow views; a wide, short
embed moves them to the sides. The compact embed is not a different set of
levels or a reason to require rotating the device.

The first native captures showed a comfortable-looking panel that actually cut
off the instructions and even the compact pause heading. The revision gives
the room name its own line, fits state and `N/30 cleared` on the next, then
reserves room to wrap the objective or receipt. The first room separately
teaches **tap crate, then tap board**. The touch drag offsets the aim above
the finger; the tap does not. Releasing outside the play area cancels the
aim without spending the held crate. Resize pauses the live attempt;
**Resume** and, if needed, **Keep** on the held slot are separate decisions.
Count the lines the label actually displays, not just the available slots.
The first resize pass still clipped L25's "ticket stays punched" cue at
320 x 568; the shorter wording keeps the consequence in view.

| Source | What it changed here |
| --- | --- |
| [Playables design requirements](https://developers.google.com/youtube/gaming/playables/certification/requirements_design) | Responsive canvas, no orientation lock, preserved state, touch and mouse, a clear ending and no in-game Quit. In hosted mode the game does not mark its Escape actions handled; the actual browser must still be checked. |
| [Playables design best practices](https://developers.google.com/youtube/gaming/playables/certification/best_practices_design) | Contextual first-room onboarding, prominent Resume and distinct button states. Google recommends 48 x 48 dp and 8 dp spacing; the game's measured target is 48 x 48 **CSS pixels** with 8 CSS pixels between targets, not a physical-size guarantee. |
| [WCAG 2.2: Dragging Movements](https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements.html) | A two-tap pointer path is separate from keyboard support. An uncommitted aim is not a world placement. This does not claim WCAG or assistive-technology conformance. |
| [Chiu and Chen: grip postures in portrait action games](https://doi.org/10.54941/ahfe1008055) | Reach depends on grip and target location. The study involved 30 convenience-sampled participants, not this game. The lower shelf is a design choice to verify with real hands, not a universal thumb map. |

<a id="bp10-q01"></a>
### Predict the interrupted rescue

At L01 tick 99 you have B1 aimed at `(112,104)`. The viewport changes while
your finger is down. Can the old release place it? When can the clock next
advance? [Check the explanation](#bp10-a01).

<a id="bp10-a01"></a>
The resize invalidates physical aim, not the held case. The live attempt and
its clock stop; a stale release does not apply. Resume and confirm the B1 slot,
then place using the new fit. Try it without holding a crate: Resume needs
no slot confirmation. This is a different action, not a different simulation.
[Back to the prediction](#bp10-q01).

## An ending has to be earned

The register offers five pages of six rooms and authorizes only cleared rooms
and the next uncleared one. The save records an ordered clear prefix and
preferences, not a live box or cursor. Replaying a room cannot erase progress.
The genuine handoff stays at tick zero until a placement reaches the friend's
marked spot. An in-stage drop elsewhere returns the same case to the rack.
The accepted drop records `30/30`, then **Finish** takes the player from the
receipt to **Rescue Complete**. The ending can be revisited from the completed
title or replayed as a new handoff.

The three [export presets](../../AlphaGame/export_presets.cfg) are source
configurations, not files to upload:

| Preset | View and storage contract |
| --- | --- |
| `Web` | Landscape presentation and its own IndexedDB key. No Playables SDK. |
| `Playables Portrait` | Responsive portrait presentation, a separate local IndexedDB key and no SDK. |
| `YouTube Playables Portrait` | Same portrait rules and controls; the shell loads the official SDK before Godot, uses host audio/pause events and reads/writes YouTube progress. A cloud error does not fall back to local saving. |

Native landscape and portrait also use separate files. The hosted shell
reports `firstFrameReady` after its loading frame and `gameReady` once the
game offers an interactive title after the initial load settles. Its main-loop
pause binding depends on the pinned 4.5.1 Web template; recheck it in the
actual candidate and [YouTube's SDK Test Suite](https://developers.google.com/youtube/gaming/playables/reference/test_suite_guide)
before making any host claim.

## Evidence and limits

| Claim | Implementation and executed check |
| --- | --- |
| Exactly L01-L30, with a real ending | [`CampaignCatalog._validate`](../../AlphaGame/data/CampaignCatalog.gd), [`Attempt._place`](../../AlphaGame/simulation/Attempt.gd) and [`Flow._physics_process`](../../AlphaGame/app/Flow.gd). [Campaign verification](../../AlphaGame/tests/verify_campaign.gd) passed 73 witnesses, 30 independent clears and 30 contrast misses. The integrated shell reached all 29 safe exits and the untimed gift, with explicit Next and Finish. |
| Readable responsive controls | [`SliceHUD._fit_portrait` and `_layout_portrait_status`](../../AlphaGame/ui/SliceHUD.gd), [`RescueInput._pointer_edge` and `_aim_pointer`](../../AlphaGame/input/RescueInput.gd), and [UI checks](../../AlphaGame/tests/verify_ui.gd). All 13 sections passed. Cases include 320 x 568 and 390 x 844 at DPR 3, 1:1, 9:32, 640 x 360 and 960 x 270. All 30 entry and clear labels and the first miss fit at the three primary review sizes. |
| Rules, save and picture regressions | [Slice replays](../../AlphaGame/tests/verify_slice.gd) passed 19 cases; [Flow](../../AlphaGame/tests/verify_flow.gd), [four CRT profiles](../../AlphaGame/tests/verify_tube.gd) and [progress](../../AlphaGame/tests/verify_campaign_progress.gd) passed. Local media verification matched 74 staged files. |
| Separate SDK and local modes | [`CampaignProgress._start_web`](../../AlphaGame/save/CampaignProgress.gd), [host shell](../../AlphaGame/host/playables_shell.html) and [source contract checks](../../tools/test_playables_host.mjs). Nine Node checks passed using stubs, including the actual preset settings. |

**Evidence cutoff: 30 December 2026, local BP-18 source.** Logs are in the
ignored `AlphaBuilds` directory. The local gallery compares 20 native frames
at four sizes and separately shows the corrected L25 copy. The gallery is a
scripted visual receipt, not a physical-device trial. No campaign Web export
was created; earlier four-room exports stay historical. The
[future real-input Web probe](../../tools/verify_campaign_web.py) was not run
against a campaign package. Human pacing, real-phone reach and legibility,
browser/host integration and [asset redistribution rights](../../TODO/04_ASSET_RIGHTS.todo)
are separate gates. There was no upload, release or certification.
