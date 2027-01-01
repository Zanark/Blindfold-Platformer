# One address, two walks

[Play on GitHub Pages](https://zanark.github.io/Blindfold-Platformer/) · [Desktop](https://zanark.github.io/Blindfold-Platformer/?mode=desktop) · [Vertical phone](https://zanark.github.io/Blindfold-Platformer/?mode=phone) · [Build history](https://github.com/Zanark/Blindfold-Platformer/actions/workflows/pages.yml)

Milo is dancing in a VR headset. With his earphones in, he can't hear
his older brother. Kai's spectator screen shows the next move but won't
let him stop it. You run the crane. Get Milo home through 30 rooms, or
build a run in **Endless** on the brothers' handheld.

Open the link in a browser with WebAssembly and WebGL 2. The first visit
uses the shape of the window. On the bedroom menu choose **Phone mode**
to climb the tower or **Desktop mode** to cross the wide bays. The button
names the destination. Both options run on a computer or a phone.

Each room has **eight bays** on desktop or **eight floors** on the tower.
On a phone, follow the rolling belt to a second hook on the same floor.
Only after crossing both bridges can Milo change height. The little marks
under Pause come in pairs. Two lit marks in the same row mean you have
reached its second crane, not that the floor is safe.

These are different routes, not a stretched picture. On a wide monitor
the phone course occupies a tall, centered strip. The margins aren't
controls. Resizing during play pauses the game without changing the route.
Go back to **Menu** to switch. The address remembers an explicit choice
on refresh. A fresh link without `mode` goes back to automatic selection.
Software WebGL uses a smaller backing canvas, while visible layout and
aim coordinates keep the same CSS size.

## The first crossing

Start **Tutorial** to practice with two robots. Hold the beam or hook,
drag to move the trolley and winch, then lift the same finger to release.
Or tap an empty spot to aim and tap the rig to drop. Look for the yellow
takeoff marks: Milo may jump over the gap you were going to cover.

On touch, the aim ring appears above the finger while you hold the hook.
The trolley and winch respond sooner, but the ring is not the beam.
Wood still swings under the cable; lift your finger once the landing
guide looks right. Another finger cannot drop what you are holding.

Milo has **100 ms of coyote time**: a scheduled jump can still launch
up to six simulation ticks after his shoes leave real support. It does
not let him jump again in midair.

### Ride the beam before dropping it

Choose **Crane & ledge practice** on the bedroom menu. Click or tap
the first pale ring. The robot jumps and waits on the timber with
the cable still attached. Use the ring on the right to carry it to
the raised platform. Its hand catches the lip; it pulls itself onto
the top without another input. The lesson returns you to the bedroom.

The same rules apply to Milo in Story and Endless. A correctly placed
beam can support him while it is hanging or moving. A drop is still
useful when he needs a bridge after you let go. When he leaves a moving
beam he keeps its momentum. An exposed ledge has to be within reach;
ordinary falls still cost a rescue or life according to the difficulty.
Grabbing an edge alone does not earn a beam contact or a duet.

**Predict the rescue.** With the robot standing on the beam, click an
empty spot instead of the second ring. Does the timber automatically
take him to the ledge? [Check the answer](#attached-answer).

<a id="attached-answer"></a>
**Answer:** An empty spot steers the crane, not the robot. His feet
follow the actual timber; the grip triggers only near the real edge.
The lesson rings are aim targets, not scripted transfers.
[Back to the exercise](#ride-the-beam-before-dropping-it).

Both inputs completed this practice on the exact deployed
[`1452297` build](https://github.com/Zanark/Blindfold-Platformer/actions/runs/53171893461).
The [Web ZIP](https://github.com/Zanark/Blindfold-Platformer/releases/tag/v2.0.0-alpha.2)
contains the same sixteen files. The 30 FPS gate measured 36.6 and
45.7 FPS in desktop play and 41.2 FPS in both phone-emulated samples;
the runner uses software WebGL, not a physical phone.

Once the beam is free, tap on the beat to play along, hold to hurry or
just watch. On a keyboard use arrows or WASD, release Space to drop,
press Space for notes, and P to pause. **Pause → Retry** or R restarts
the room with a new dance. Settings includes a slower pace, reduced
motion and separate controls for music and effects.

**Look for the light over the door.** At the last exit Milo steps inside.
The picture closes on the doorway and opens at the next landing. There
is no Next button. The first crane waits for your normal input. Robot
practice also advances by itself and returns to the bedroom after the
last lesson. A successful L30 brings the brothers home instead of
starting another level.

Kai's words follow his cab, including when the rescue crane is out.
There is no dialogue strip at the bottom. Robot instructions are
unboxed near the top. Watch L11 with the sound off: three little marks
by the shoes, then two by the controls. Kai is following Milo, not the
other way around. Only once the headset is up does Milo speak, with
his own bubble back on the rug.

## Choose a difficulty

In the bedroom, open **Settings → Difficulty**. It applies to Story,
Endless and the robot tutorial on both courses. Select it before you
play; a paused run keeps its rules. The game remembers the selection
with that layout's save. Existing saves begin on Normal.

| Setting | What happens when Milo falls |
| --- | --- |
| Easy | A separate crane carries him back every time. No lives to lose. |
| Normal | The rescue crane starts with three uses. When it runs out, a fall costs a life unless an Endless Safety Net catches it. |
| Hard | No rescue crane or Safety Net. Each fall costs a life. |

A small hook next to Pause shows the remaining rescues. Easy shows
infinity, Normal shows a number, and Hard has no hook. The gold life
pips and the Endless Safety Net shield stay separate.

A rescue does not clear a bridge for you. The crane lifts Milo back to
the same hook. Earlier bridges and their duets stay put; the missed
Story or Endless crossing gets a new dance. Normal's Story charges
stay spent across rooms, retries, and layout switches in the same
session. A page reload starts a new session. Endless gets a new supply
only when a new run begins, and Tutorial has its own practice supply
and lives.

**Predict the fourth fall.** Start on Normal. Use two rescues, return
to the bedroom, then continue Story. What happens on the next two
falls? [Check the answer](#crane-answer).

<a id="crane-answer"></a>
**Answer:** The first fall spends the last catch. The next costs one
life. Going back to the bedroom doesn't replenish Story's crane.
[Back to difficulty](#choose-a-difficulty).

## A second hook, then a climb

On the tower, start by reading across. The next hook belongs to this
height, even if you can see a platform above. The belt carries Milo to
the second opening. Drop another beam there. Now read up or down:
some shafts have rungs, some a counterweight and some a lift car.
The cabin stays in view while the camera follows his shoes.

**Try changing your mind.** Miss the second bridge. Let the rescue
crane or the checkpoint bring you back. You keep the
first beam and its duet. The gaps stay put but Milo changes his steps.
Read the visor again. Neither a checkpoint nor a voluntary Retry
refunds a life. After the last life, story restarts the current room.
The first five robot exercises teach individual moves; the sixth phone
lesson lets you practice a pair on either side of a climb without
spending Story lives or rescue charges. The final exercise is the
suspended-beam ride and lip climb, also available from the bedroom.

### Where does the next hook go?

```mermaid
flowchart TB
  A["First bridge on this row"] -->|Sideways belt| B["Second beam, new hook"]
  B -->|Across safely| decision{"More rows?"}
  decision -->|Yes| shaft["Climb a ladder or take a pulley or lift"]
  shaft -->|Reverse direction| A
  decision -->|No| clear["Walk through the lit door"]
  B -->|Rescue or life remaining| retry["Keep the first beam"]
  retry -->|New dance| B
```

*The short loop goes back to the second hook. It is not a second
chance to collect the first duet.*

The two cranes occupy adjacent bays. Number the hooks from zero.
The row is the hook number divided by two, rounded down. Across the first
six hooks the columns are **0, 1, 1, 0, 0, 1**. The tower can start towards
either bank. Each belt travels sideways for 68 simulation ticks. A shaft
takes 112. On a ladder Milo steps from rung to rung. On a pulley the
counterweight travels the other way. In every case his landing position
comes from the same coordinates as the drawing.

**Predict the camera.** L01 goes up 274 world pixels between rows. It
starts towards the right. At hook 1, how far up has the camera travelled?
What about hook 2? [Check the answer](#two-hooks-answer).

The director tests each beam, withholds it to check for a genuine fall
and finally replays the whole path. The linked test matters: both hooks
could work alone while the belt delivers Milo to the wrong side.
The rehearsed route demonstrates a solution, not the only legal one.

**Random does not mean changing his mind in midair.** At the same
gate Milo might shuffle backwards, stop short or do a little jump.
The movement roll considers the previous opening on retry. The director
rejects identical schedules, failed jumps and routes with no time to
play a note. It never rewrites a move after showing it. A fixed seed
can reproduce a test without making live retries identical.

<a id="two-hooks-answer"></a>
**Answer:** at hook 1, none. The camera has moved 208 pixels to the
right. Hook 2 is in the same column as hook 1, but 274 pixels higher.
The belt and climb are two different moves. [Back to the question](#where-does-the-next-hook-go).

## Build an Endless run

The first room starts with no powers and the usual lives and rescues
for its difficulty. After a clear, choose one of up to three cards.
On a keyboard, Tab moves the highlight
and Enter takes the card. There is no second confirmation. A card says
which rank you will get, **not** how many charges are left.

| Power | Rank I | Rank II | Rank III |
| --- | --- | --- | --- |
| Safety Net (Normal) | Protect the first fall each room after the crane runs out | First two | First three |
| Breather | Up to 1 second to read a new hook | 2 seconds | 3 seconds |
| Scout | Show 1 extra move on the visor | 2 moves | 3 moves |
| Beat Pad | Allow 1 extra tick either side | 2 ticks | 3 ticks |
| Patch Kit (Normal and Hard) | Heal 1 life every 5 duets | Every 4 | Every 3 |
| Spare Hook (Normal) | Add 1 rescue to this run | Add 1 more | Add 1 more |

Breather ends as soon as you steer. Scout's **LATER** strip leaves
room for the note lane when you drop the beam. Beat Pad widens the
ordinary tap window from nine ticks on either side to at most twelve
at 60 ticks a second. It doesn't widen the three-tick perfect band.
Patch Kit needs completed phrases **and** safe crossings. Three lives
is still the limit. Pause shows the ranks you've collected.

**A choice worth trying.** On Normal, with the crane out of uses and a
gusty room coming up, Spare Hook adds one catch for the whole run.
Safety Net instead covers a miss in each new room. What if you restart
the room after spending both?
[Check the answer](#net-answer).

Ranks stop at III. Maxed cards leave the pool. After all ranks available
on your difficulty are earned, the door continues automatically.
Losing the last life starts a fresh run with a new harbor and no
powers. Returning to the bedroom also ends the run. Personal bests stay
in the selected course's save; upgrades never carry into the story.

<a id="net-answer"></a>
**Answer:** Retry changes Milo's moves but doesn't recharge either.
The next room replenishes only the net. A duetted hook cannot earn a
second repair by replaying it. [Back to the choice](#build-an-endless-run).

## Which save comes back?

```mermaid
flowchart TB
  open["Open the project URL"] --> choice{"Explicit mode in the link?"}
  choice -->|Yes| mode["Use the requested mode"]
  choice -->|No| shape["Use the initial window shape"]
  shape --> menu["Bedroom menu"]
  mode --> menu
  menu -->|Switch| select["Change course, canvas and active save"]
  select --> menu
  menu -->|Play| route["Start the selected course"]
  route -->|Resize| pause["Pause on the same course"]
  pause -->|Resume| route
  pause -->|Menu| menu
```

*The layout choice belongs to the menu. The camera can move or resize
without selecting another set of floors.*

**Try it.** Choose Hard in the tower and lose a life. Return to the menu
and select desktop. The first desktop visit starts on Normal with three
lives. Switch back to the tower: Hard, two lives. Progress, settings and
personal bests stay separate on that browser and origin. Crane charges
are session state, not part of either save.
If storage is unavailable the game can play in memory, but a reload may
lose those changes. There is no account or cross-device sync.

**Why not just change a flag?** A write from the old course might still
be finishing. Each edition keeps its own progress object and IndexedDB
key. Only the active object updates the display. A new save loads before
its menu becomes interactive; the former one can finish its own write.
The game does not reload the engine or download another game pack.

## How the build works

| Boundary | Source and rule |
| --- | --- |
| Site only | [Pages preset](../../Pages/export_presets.cfg) adds `github_pages` and uses the non-threaded Web template. [The shell](../../Pages/pages.js) sizes the actual canvas, including pixel density. The browser does not need cross-origin isolation headers. |
| Game | [Brothers](../../MachineGame/app/Brothers.gd) binds the page bridge only for Web **and** the Pages feature. [RescueHUD](../../MachineGame/ui/RescueHUD.gd) places the switch only on the main menu. Other exports do not inherit it. |
| Gameplay | [PairedDeck](../../MachineGame/campaign/PairedDeck.gd) adds the second opening. [Director](../../MachineGame/campaign/Director.gd) rehearses both, then the connected run. [DeckPath](../../MachineGame/simulation/DeckPath.gd) gives the walker, camera and foreground one route. [RescueProgress](../../MachineGame/campaign/RescueProgress.gd) separates the saves. |
| Fall rules | [Flight](../../MachineGame/simulation/Flight.gd) gives a scheduled jump six ticks of grace after a step off actual support. [Brothers](../../MachineGame/app/Brothers.gd) handles a completed fall, not a predicted miss. It selects the rescue or life path, and [Stage](../../MachineGame/world/Stage.gd) draws the separate crane without moving the simulation. |
| Touch | [RescueHUD](../../MachineGame/ui/RescueHUD.gd) owns the finger, aim preview and release sample. [TowerRig](../../MachineGame/simulation/TowerRig.gd) briefly accelerates in response to a changed drag position, then returns to the regular ramp. Top speeds, limits, obstacle checks and real release momentum are unchanged. |
| Art | The five character sheets used by [People](../../MachineGame/art/People.gd) are the same bytes used for native play. The builder checks their hashes, with no redrawing or fallback. It needs no reference downloads, jam background pack, old font or review recordings. See [credits](../../Pages/credits.txt). |
| Movement | [Dance](../../MachineGame/campaign/Dance.gd) rolls an opening. [Attempt](../../MachineGame/simulation/Attempt.gd) retains the landed prefix on a fall. [Stage](../../MachineGame/world/Stage.gd) draws the final threshold. [Doorway](../../MachineGame/ui/Doorway.gd) closes and opens around the actual actor. |
| Speech | [Bedroom](../../MachineGame/cinema/Bedroom.gd) projects the two faces. [Route](../../MachineGame/campaign/Route.gd) and [Mix](../../MachineGame/campaign/Mix.gd) keep the rescue one-way. [Audio](../../MachineGame/audio/BrothersAudio.gd) places the three heel beats before Kai's two. |
| Run | [PowerDeck](../../MachineGame/campaign/PowerDeck.gd) draws without replacement from nonmaxed cards. The controller spends charges, waits at the hook and credits each repair once. [Duet](../../MachineGame/simulation/Duet.gd) judges the beats. [VisorFeed](../../MachineGame/ui/VisorFeed.gd) shows the extra cues and time. |
| Package | [Builder](../../tools/build_pages.py) freezes named sources only. In the fresh project it runs course, [feel](../../MachineGame/tests/verify_feel.gd), [touch](../../MachineGame/tests/verify_touch.gd), [difficulty](../../MachineGame/tests/verify_difficulty.gd), power, layout and controller checks. It exports `index.html` and compares the flat ZIP to the site. `build.json` records the engine, source revision on Actions and content hashes. |
| Deployment | [GitHub Actions](../../.github/workflows/pages.yml) checks relevant pull requests and pushes to `main` and `master`. A read-only build job prepares the pinned editor and templates. Only a passing `master` run deploys; the separate deployment job alone gets Pages and identity-token write permissions. |

The site uses relative URLs so the game works below `/Blindfold-Platformer/`.
The Pages publishing source is **GitHub Actions**, not a directory of the
source branch. Only `AlphaBuilds/pages/web` is uploaded. The historical
`HTML_Export` branch is separate; it is not the build input. A Pages
deployment is not a GitHub Release, an itch.io upload or a Playables build.

### Reproduce with the Windows Godot cabinet

With the prepared Godot 4.5.1 Standard cabinet beside the checkout, run
from the repository root in PowerShell. Pick a new output directory for
each build. The order matters: the builder supplies the runtime media and
shared scripts, so a source-only checkout should not be imported in place.

```powershell
$run = Join-Path $PWD ('AlphaBuilds\pages-' + [guid]::NewGuid())
python -B .\tools\build_pages.py --out $run
python -m http.server 8080 --bind 127.0.0.1 --directory "$run\web"
```

Open `http://127.0.0.1:8080/` and stop the server with Ctrl+C. Do not
double-click `index.html` or serve the repository. `pages.zip` contains
only the static files. The workflow shows the equivalent clean Linux
setup; no workstation profile or personal token is required.

### Verify a changed build

With Python Playwright and local Edge, the [browser check](../../tools/verify_pages.py)
uses a temporary server at the project subpath or the actual site. It uses
new isolated browser contexts, never your current save. Run each against a
new evidence folder. The local check starts its own bounded server.

```powershell
python -B .\tools\verify_pages.py --web-root "$run\web" --out "$run\browser"
python -B .\tools\verify_pages.py --live --out "$run\hosted"
```

**Diagnostic.** The workflow is green but the old title appears. Before
changing the game, compare the deployed `build.json` revision with the
exact Actions run, including the deployment job. Check the project prefix,
the `index.pck` response and the `application/wasm` type. A workflow file,
a successful upload and a running game are three different observations.
Browser touch emulation is not evidence about a particular physical phone.

### Measure browser performance

The Pages workflow benchmarks the exact static export before deploying
it. It loads a fresh, sandboxed Chrome profile for a 1024×640 desktop and a
390×844 emulated phone with DPR 2, opens Story with real browser input,
and samples the bedroom and two active attempts. It counts animation
frames that submit actual WebGL draws to the game canvas, not browser
callbacks with no game render. Each window must average **at least
30 FPS**. A 250 ms frame gap or a 20 s cold startup also fails the
check. The job summary and `pages-performance` artifact record the
renderer, backing size, frame pacing, and cold startup.

Pages keeps the canvas the same visible size while limiting backing
pixels on known software renderers. The harbor reuses its rendered
scenery as the camera moves; fixed tower decks and rails are cached
without caching the moving hardware. The flat CRT filter uses one
picture sample. The bedroom's pixel budget is independent of the
HUD. Physics and input keep their original timings and coordinates.

[Release run 53156599671](https://github.com/Zanark/Blindfold-Platformer/actions/runs/53156599671)
passed in Chrome 158 with SwiftShader: **37.4–37.7 FPS** during
desktop play and **42.2–42.4 FPS** during emulated phone play.
The export opened in 2.48 s and 1.63 s on the local runner host.
All 16 files on Pages matched its artifact. A separate test of the
live site in Edge 159 on Radeon 780M measured about 60 FPS in both
layouts. The earlier [28–29 FPS run](https://github.com/Zanark/Blindfold-Platformer/actions/runs/53154911608)
failed before deployment. These are controlled CI numbers, not
handset or display-compositor measurements; runner startup excludes
the public network.

```powershell
python -m pip install -r .\tools\pages-performance-requirements.txt
python -m playwright install --only-shell chromium
python -B .\tools\verify_pages_performance.py --web-root "$run\web" --software-gl --out "$run\performance"
python -B .\tools\verify_pages_performance.py --live --browser msedge --out "$run\hosted-performance"
```

## Three-difficulty release

[Run 53141571677](https://github.com/Zanark/Blindfold-Platformer/actions/runs/53141571677)
deployed [c6b14aa](https://github.com/Zanark/Blindfold-Platformer/commit/c6b14aadb7f48785e8368686401567bed5c3b508).
All 16 files on Pages matched its artifact. The native replay cleared
60 Story rooms and 62 Endless mixes across both courses. The director
also forced 400 falls by withholding the second tower bridge.
Edge 159 mouse and emulated touch both cleared the first robot lesson
with a drag, spent three Normal catches before a life, and confirmed
Hard's unassisted fall and Easy's saved setting. No handset was used.

The first touch ramp kept accelerating differently long after the
finger stopped. On the seventh hook of L22 both beams reached the deck,
but a shift of less than half a world pixel made one miss its landing
foot. The fixture keeps that exact dance and motor trace. The final
version boosts only the onset, for six 120 Hz motor steps. The
separate six-tick coyote window uses the 60 Hz simulation clock.

## Eight-floor release

The results below apply to the earlier eight-floor build, before the
difficulty selector and rescue crane.

[Run 53046205118](https://github.com/Zanark/Blindfold-Platformer/actions/runs/53046205118)
deployed [ddfaa13](https://github.com/Zanark/Blindfold-Platformer/commit/ddfaa13182a1bff0f46b31f43fbac31c296a3a16).
On 1 January 2027 all 16 hosted files matched its artifact. Edge 159
cleared the first robot exercise and entered the next without pressing
anything on the result. The same was true of a story fall and the
automatic retry. Separate mouse and emulated-touch runs checked both
menu directions, reload, the saved life balance, pause on resize and
entry to Endless.

The native run is a different kind of evidence. It cleared all 30
story rooms and 31 mixes per layout with scripted gestures. The
[duet run](../../MachineGame/tests/verify_duet.gd) also reached every
power rank, spent the three nets, recovered a life and continued
without a draft once all ranks were full. A separate director pass
admitted 100 routes with 1,200 crossings. Missing the second bridge on
all 400 tested tower rows led to a fall before the climb or exit.
Neither a human difficulty verdict nor a physical phone test is implied.

## First live cut

[Run 53030406222](https://github.com/Zanark/Blindfold-Platformer/actions/runs/53030406222)
built and deployed [f293ab4](https://github.com/Zanark/Blindfold-Platformer/commit/f293ab4e32eca01a88aed09ddc8cc13047108693).
At the 1 January 2027 check, all 16 hosted files matched its Pages
artifact. The 15 game and notice files matched the local Windows export
too. Only `build.json` differed: the hosted one records the commit.
Later documentation-only commits do not redeploy the game.

Windows Edge 159 opened the public project URL at 1024 by 640 with a
mouse and at 390 by 844 with touch emulation and a 2x backing surface.
Both switched in the bedroom, refreshed, entered the story, lost a life,
retried and paused on resize. Each entered Endless on the other course.
The first robot rescue also cleared on both direct links: drag and lift
on desktop, tap to aim and tap to release on the tower. These were
scripted browser inputs, not a full campaign run in a browser, a physical
phone test or a listening study.

[Godot Web export requirements](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_web.html) · [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)
