# One address, two walks

[Play on GitHub Pages](https://zanark.github.io/Blindfold-Platformer/) · [Desktop](https://zanark.github.io/Blindfold-Platformer/?mode=desktop) · [Vertical phone](https://zanark.github.io/Blindfold-Platformer/?mode=phone) · [Build history](https://github.com/Zanark/Blindfold-Platformer/actions/workflows/pages.yml)

Milo is dancing in a VR headset. Kai can see the next move but cannot
reach his little brother across the water. You run the crane. Get Milo
home through 30 rooms, or play **Endless** on the brothers' handheld.

Open the link in a browser with WebAssembly and WebGL 2. The first visit
uses the shape of the window. On the bedroom menu choose **Phone mode**
to climb the tower or **Desktop mode** to cross the wide bays. The button
names the destination. Both options run on a computer or a phone.

The first room has two crossings on desktop and three on the tower.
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
just watch. Only a real fall costs a life. **Retry here** keeps earlier
crossings. **Shuffle** lets Milo change the dance. On a keyboard use
arrows or WASD, release Space to drop, press Space for notes, and P to
pause. Settings includes a slower pace, reduced motion and separate
controls for music and effects.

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
| Gameplay | [Director](../../MachineGame/campaign/Director.gd) admits a playable route. [Attempt](../../MachineGame/simulation/Attempt.gd) handles the transfers. [RescueProgress](../../MachineGame/campaign/RescueProgress.gd) separates the saves. |
| Art | The five character sheets used by [People](../../MachineGame/art/People.gd) are the same bytes used for native play. The builder checks their hashes, with no redrawing or fallback. It needs no reference downloads, jam background pack, old font or review recordings. See [credits](../../Pages/credits.txt). |
| Package | [Builder](../../tools/build_pages.py) freezes named sources only. It imports a fresh project, runs a controller smoke test, exports `index.html` and checks the flat ZIP against the site. `build.json` records the engine, source revision on Actions and content hashes. |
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
