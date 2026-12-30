# Who decides whether Milo jumps?

[Design desk](../README.md) · [The tray on paper](../04-the-save/README.md) · [Current 30-room campaign](../10-thirty-rooms/README.md)

Milo takes his first step when you say Go or pick up an exposed box. The outline
you hold cannot catch him. When you let go, the wood goes into the world. The
surprise comes later, when the soles actually reach it. This chapter explains the
original four-room Godot playtest, not the three-room jam or the later campaign.

## How the slice worked

Launching `AlphaGame` now opens the [current campaign](../10-thirty-rooms/README.md#play-locally).
The controls and four-room evidence below describe the original milestone.

Select **Play**. Drag the case and release, or pick it up and tap the destination
separately. On the keyboard, use **1** or **2** to take, the arrows to aim
(**Shift** for larger steps), and **Enter** to place. **Space** starts an empty
hand, **Esc** cancels the aim without spending the wood, **P** pauses, and **R**
retries. Select **75%** before starting if you want more time. The slice is
silent, with progress in memory only. Neither Retry nor Next starts walking.
The playtest orders **L01 -> L04 -> L05 -> L06**. These are selected rooms,
not the first four entries in the planned twenty-room campaign.

**Level Select** shows the next available room and lets you replay any room
already cleared in this session. **Settings** changes pace, optional motion,
and the CRT screen treatment. Change pace during a pause and it takes effect
on the next try, not during the current walk. The CRT switch changes the
picture immediately; it doesn't move the controls.

If reviewing an existing local four-room `verify` extraction, serve only that
directory, not the checkout or the ZIP. A new export would be the current
campaign, not a reproduction of these four-room results.

```powershell
python -I -m http.server 8765 --bind 127.0.0.1 --directory "<printed verify directory>"
```

Open `http://127.0.0.1:8765/index.html`. Do not open the file directly. Stop the
loopback server with **Ctrl+C** when finished. To check a fresh extraction
end-to-end, run `python -B .\tools\verify_alpha_web.py --pair --ui --web-root "<printed verify directory>"`
with local Playwright, Pillow and Edge installed.

The staging script copies an explicit art allowlist from the complete local
creative kit, not from `GodotSrc`. The public partial kit is not enough to build
it. Do not redistribute a playtest ZIP or publish this branch; [BP-04](../../TODO/04_ASSET_RIGHTS.todo)
is still open.

The menu's bitmap font and the stage's letter sprites use separate paths for
the same artwork. Godot claims a bitmap font's page for font import and marks
that PNG as skipped for texture import. Staging copies the exact original font
and page into `assets/parcel/art/display/`, so the in-world `PARCEL SAFE`
letters still load from their own texture. Neither copy modifies the source kit.

## One clock, two coordinate systems

The screen has a fitted 320 x 180 world and separate controls. Pointer positions
are converted through the fitted rectangle; touching a point on screen isn't
the same as setting a box center. Only a touch drag raises the aim above the
finger. The input adapter sends intent in order to the simulation. The stage
draws the latest decision, with the original sprite anchored at its soles.

```mermaid
flowchart TD
    P["Pointer and keys in the fitted frame"]
    I["Input: take, aim, release or cancel"]
    F["Flow: suspend/retry first; then admit intents at a fixed tick"]
    A["Attempt: advance motion, resolve intent, test contact"]
    V["Stage and HUD: show only the resolved decision"]
    P --> I --> F --> A --> V
```

*08A / The same release reaches the same rule whether it began on a mouse,
touchscreen or keyboard. Drawing never feeds a contact back into the model.*

The [runtime CRT and cabinet](../09-picture-tube/README.md) respect that
boundary. The Godot shader bowls the picture into curved glass, models RGB
slots and light spill, and fades fine detail at small scales. The controller
maps mouse and touch back through the same curvature. **Settings > CRT**
bypasses the material for a raw, nearest-neighbor picture. Compare the same
frozen catch with or without the glass; no art or control is filtered in the
menu or changed on disk.

The room register draws locked and cleared tickets from Flow's current room
options. The engine guards those choices as well as disabling their buttons;
placing wood or causing a jump does not unlock a room. Open Settings from a
pause and the previous attempt stays frozen. On return, **Resume** reopens the
decision without making a placement. If a box was held, its slot still needs a
second, distinct **Continue** action.

The model advances at 60 ticks per second at full speed. It calculates the foot
from the tick and the current arc rather than accumulating render-frame
velocity. The carrier, wood and walker all share that clock. At 75%, Flow adds
three quarters of a tick per update instead of four; a tick consumes four.
The small remainder carries across updates, not across Retry. That gives the
player more time without changing any shoe-to-wood position at a particular
tick. Pause does not use up the remainder or the selected box.

<a id="bp08-q01"></a>
### Predict the first split

In L01, take B1 at tick zero and put it at `(112,104)` at tick 100. The box is
16 pixels square and the soles are at `x = 16 + t/2`, on the deck at `y=112`.
The box can fire when the horizontal separation is at most 14 pixels and the
sole is within its vertical interval, including the edges. Does it break at the
release or farther along? [Check the explanation](#bp08-a01).

## What goes first on a crowded tick?

On each running tick the model advances the runner, the existing tray and wood,
then admits scheduled supplies. It processes input in order. A grounded exit
wins before a jump. Otherwise a valid sole contact spends one identity before
an unused tray can take the wood. That order is why a released box can launch
Milo *or* start a ride on the same tick, never both. The empty tray may keep
moving after a split or a regrab. Its arrival is not a room clear.

There are at most three decks and two wood identities in these rooms. Each tick
does a bounded scan of those small sets, not a path search or a rigid-body
solve. The model tests unrounded coordinates. The renderer is free to draw two
different model positions in the same pixel column without changing the rule.

<a id="bp08-q02"></a>
### Retry with the glass one tick closer

In L06 the tray leaves x184 at tick 120 and travels 0.5 px per tick. The glass
blocks a hand at x232 and beyond. Try to pull the box back at tick 215, then
with otherwise identical input at 216. Which attempt still has the parcel?
What happens to the empty tray? [Check the explanation](#bp08-a02).

## Read the evidence separately

- [Attempt model](../../AlphaGame/simulation/Attempt.gd): `step`, `placement`,
  `_check_launch` and `_board_tray` own the rules.
- [Input](../../AlphaGame/input/RescueInput.gd), [Flow](../../AlphaGame/app/Flow.gd)
  and [Stage](../../AlphaGame/world/RescueStage.gd): receive, schedule and draw
  respectively. A post-interruption Resume and a reserved-box confirmation are
  separate actions.
- [Menu layout](../../AlphaGame/ui/DispatchMenu.gd), [HUD](../../AlphaGame/ui/SliceHUD.gd),
  [skin](../../AlphaGame/ui/ParcelSkin.gd), and [CRT shader](../../AlphaGame/ui/CrtScreen.gdshader)
  are presentation boundaries. They draw tickets and button faces; the same
  viewport fit and native button press/release ownership remain in use.
- [Slice data](../../AlphaGame/data/SliceCatalog.gd) deliberately projects four
  frozen [layout rows](../alpha/layouts.jsonl). That is not an implicit mapping
  to the old scene numbers.
- [Simulation replay tests](../../AlphaGame/tests/verify_slice.gd) and
  [shell tests](../../AlphaGame/tests/verify_flow.gd) run in Godot. A replay
  trace establishes exact outcomes; it cannot show that a person can make the
  same drop. [The Web probe](../../tools/verify_alpha_web.py) uses the exported
  game's actual controls and reads only the resulting state.

The slice did not yet include a complete route, persistence, sound or cutscenes.
See [chapter 10](../10-thirty-rooms/README.md) for what actually entered the
current game. The earlier design PDF remains a frozen twelve-room pitch.

### Observed local result

**Current runtime CRT (BP-17).** See [the exact build and evidence](../09-picture-tube/README.md#what-ran).
The following are historical comparison builds, not the current effect.

**First retro TV revision (BP-16).** `bp16-ui-ec21f9d58d05` passed all **23
automated Edge checks**: the four-room playthrough, mouse and keyboard,
emulated touch, room locks, replay, paused settings, and responsive title and
result surfaces. The Godot shell passed six UI/state sections, including
320 x 740 and 640 x 360 at device pixel ratio 3, 568 x 320 at 1, and a
too-small window. The existing model suite still passes its 19 attempts.
Comparing a frozen B1 selection with CRT on and off changed the stage
pixels, but not the same five exterior controls, the fit, the held crate,
the aim, or the simulation tick. Stock Firefox 162.0.2 separately completed
L01 by mouse with CRT on. The local Edge gallery and receipt are
under `AlphaBuilds/bp16-ui-ec21f9d58d05/browser-pair-ui`; the package hash is
`3989e635c69f1e285a6cfd7306a90348a33c7d26a178148c93abc53772a5db93`.

**Earlier shell, retained for comparison.** The following original tests used
the preceding prototype UI, not the retro TV revision.

On 30 December 2026, the pinned Godot 4.5.1 project passed **19 model attempts**
against the frozen layout and rule set. The native shell check separately
verified stationary entry, pause priority, reserved wood, Retry, 75% practice
pace and replay preserving a clear.

The unmodified extraction of `bp06-28fcd9b07ffd` passed **16 automated Edge
159.0.4402.78 checks** on Windows. The driver used actual browser pointer and key
events, not injected commands. L01 verified drag, separate taps, keyboard,
rejected and off-stage drops, blur and reflow. L04 verified taps, then drag
and keyboard at 75%. L05's second box arrived automatically. L06 preserved
the early filing, moving catch, reclaim and direct catch. The last of those
had no trip or stamp. A portrait DPR 3 run used emulated touch, not a phone.
The same extraction separately passed a cold L01 mouse rescue in stock
Firefox 162.0.2; the other rooms were not tested in Firefox. Neither run
recorded browser or HTTP errors. The Edge receipt directory
is `AlphaBuilds/bp06-28fcd9b07ffd/browser-quantized`; ZIP SHA-256:
`1326fceeba0bacfb60263cbf0f1ff06f584a03d45aafbd0b653658a8627a7c9b`.

The first Web title layout didn't allocate enough room for Godot's actual font:
the button and subtitle rendered but the title itself did not. The revised
layout sizes its rows from the font and the browser check verifies the visible
heading. One later L06 test asked the browser for a fractional pointer
coordinate after reflow. Its integer sample aimed one world pixel higher.
The corrected check chooses the nearest representable screen sample and still
requires the exact model placement; the candidate's geometry didn't change.
Neither correction is evidence of player understanding or human difficulty.

## Answers

<a id="bp08-a01"></a>
### At the lower corner, not at release

At tick 100 the soles are at x66: 46 px from the box center, too far to touch.
At tick 164 they reach x98, exactly 14 px away. The sole at y112 touches the
bottom of the wood, so that one identity spends and the arc starts. At tick 324
the sole lands on the far bank at x178. It doesn't reach the grounded exit at
x304 until tick 576. Compare Go without a drop: the first fall ends at tick 309.
[Back to the prediction](#bp08-q01).

<a id="bp08-a02"></a>
### One drawing can hide two different rules results

At 215 the center is `184 + 95/2 = 231.5`, still exposed. Reclaiming detaches
the parcel but not the mesh or ticket, so the mesh continues empty. At 216
the center is x232 and the hand is blocked. The two rendered positions can
look identical. Test the model and the real control separately before changing
the glass or moving the rack. [Back to the retry](#bp08-q02).
