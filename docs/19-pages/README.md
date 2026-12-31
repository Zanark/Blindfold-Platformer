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

## The first crossing

Start **Tutorial** to practice with two robots. Hold the beam or hook,
drag to move the trolley and winch, then lift the same finger to release.
Or tap an empty spot to aim and tap the rig to drop. Look for the yellow
takeoff marks: Milo may jump over the gap you were going to cover.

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

Kai's words follow his cab. Watch L11 with the sound off: three little
marks by the shoes, then two by the controls. Kai is following Milo,
not the other way around. The earlier echo belongs to a pipe. Only
once the headset is up does Milo speak, with his own bubble back on
the rug. The small numbers at the top record duets, not lives.

## A second hook, then a climb

On the tower, start by reading across. The next hook belongs to this
height, even if you can see a platform above. The belt carries Milo to
the second opening. Drop another beam there. Now read up or down:
some shafts have rungs, some a counterweight and some a lift car.
The cabin stays in view while the camera follows his shoes.

**Try changing your mind.** Miss the second bridge. With a life left,
watch the reaction and let the checkpoint bring you back. You keep the
first beam and its duet. The gaps stay put but Milo changes his steps.
Read the visor again. Neither a checkpoint nor a voluntary Retry
refunds a life. After the last life, story restarts the current room.
The first five robot exercises teach individual moves; the last phone
lesson lets you practice a pair on either side of a climb for free.

### Where does the next hook go?

```mermaid
flowchart TB
  A["First bridge on this row"] -->|Sideways belt| B["Second beam, new hook"]
  B -->|Across safely| decision{"More rows?"}
  decision -->|Yes| shaft["Climb a ladder or take a pulley or lift"]
  shaft -->|Reverse direction| A
  decision -->|No| clear["Walk through the lit door"]
  B -->|Fall with lives left| retry["Keep the first beam"]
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

The first room starts with three lives and no powers. After a clear,
choose one of up to three cards. On a keyboard, Tab moves the highlight
and Enter takes the card. There is no second confirmation. A card says
which rank you will get, **not** how many charges are left.

| Power | Rank I | Rank II | Rank III |
| --- | --- | --- | --- |
| Safety Net | Protect the first fall each room | First two | First three |
| Breather | Up to 1 second to read a new hook | 2 seconds | 3 seconds |
| Scout | Show 1 extra move on the visor | 2 moves | 3 moves |
| Beat Pad | Allow 1 extra tick either side | 2 ticks | 3 ticks |
| Patch Kit | Heal 1 life every 5 duets | Every 4 | Every 3 |

Breather ends as soon as you steer. Scout's **LATER** strip leaves
room for the note lane when you drop the beam. Beat Pad widens the
ordinary tap window from nine ticks on either side to at most twelve
at 60 ticks a second. It doesn't widen the three-tick perfect band.
Patch Kit needs completed phrases **and** safe crossings. Three lives
is still the limit. Pause shows the ranks you've collected.

**A choice worth trying.** With one life and a gusty room coming up,
Safety Net protects a miss right away. Beat Pad helps a player who has
already taken Patch Kit, but the life comes back only on a safe duet.
What if you restart the room after using the net?
[Check the answer](#net-answer).

Ranks stop at III. Maxed cards leave the pool. With all fifteen upgrades
earned, the door continues automatically instead of offering a useless
card. Losing the last life starts a fresh run with a new harbor and no
powers. Returning to the bedroom also ends the run. Personal bests stay
in the selected course's save; upgrades never carry into the story.

<a id="net-answer"></a>
**Answer:** Retry changes Milo's moves but doesn't recharge a spent
net. The next room does. A duetted hook can't be farmed for a second
repair by replaying it either. [Back to the choice](#build-an-endless-run).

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

**Try it.** Lose a life in the tower, return to the menu and select
desktop. The first desktop visit still starts with three lives. Switch
back to the tower and there should be two. The two sets of progress,
settings and personal bests stay separate on that browser and origin.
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
| Art | The five character sheets used by [People](../../MachineGame/art/People.gd) are the same bytes used for native play. The builder checks their hashes, with no redrawing or fallback. It needs no reference downloads, jam background pack, old font or review recordings. See [credits](../../Pages/credits.txt). |
| Movement | [Dance](../../MachineGame/campaign/Dance.gd) rolls an opening. [Attempt](../../MachineGame/simulation/Attempt.gd) retains the landed prefix on a fall. [Stage](../../MachineGame/world/Stage.gd) draws the final threshold. [Doorway](../../MachineGame/ui/Doorway.gd) closes and opens around the actual actor. |
| Speech | [Bedroom](../../MachineGame/cinema/Bedroom.gd) projects the two faces. [Route](../../MachineGame/campaign/Route.gd) and [Mix](../../MachineGame/campaign/Mix.gd) keep the rescue one-way. [Audio](../../MachineGame/audio/BrothersAudio.gd) places the three heel beats before Kai's two. |
| Run | [PowerDeck](../../MachineGame/campaign/PowerDeck.gd) draws without replacement from nonmaxed cards. The controller spends charges, waits at the hook and credits each repair once. [Duet](../../MachineGame/simulation/Duet.gd) judges the beats. [VisorFeed](../../MachineGame/ui/VisorFeed.gd) shows the extra cues and time. |
| Package | [Builder](../../tools/build_pages.py) freezes named sources only. It imports a fresh project, runs the [course checks](../../MachineGame/tests/verify_director.gd), [power checks](../../MachineGame/tests/verify_powers.gd), [layout checks](../../MachineGame/tests/verify_results.gd) and [controller smoke](../../MachineGame/tests/verify_brothers.gd), exports `index.html` and checks the flat ZIP against the site. `build.json` records the engine, source revision on Actions and content hashes. |
| Deployment | [GitHub Actions](../../.github/workflows/pages.yml) runs for relevant pushes to `master` or **Run workflow** on `master`. A read-only build job prepares the pinned editor and templates. Only the separate deployment job gets Pages and identity-token write permissions. |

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

## Eight-floor release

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
