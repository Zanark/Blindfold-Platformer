# Blindfold Platformer / Watch My Feet

**[Play the current game](https://zanark.github.io/Blindfold-Platformer/)** ·
[One address, two walks](19-pages/README.md) explains the desktop and
vertical courses, eight floors, automatic doors, [three difficulties](19-pages/README.md#choose-a-difficulty),
[crane and ledge practice](19-pages/README.md#ride-the-beam-before-dropping-it),
[Endless powers](19-pages/README.md#build-an-endless-run) and the Pages build.

[Watch the rescue](../README.md) · [Desktop jump](showcase/jump.gif) · [Tower climb](showcase/tower.gif) · [Endless draft](showcase/endless.gif)

## Earlier design / The perfect solo run

**He thinks he's playing solo.** Your best friend has walked out of his house in VR. You keep putting boxes under his feet to save him. The city keeps saving the boxes.

**[Vision board](Vision-Board.pdf)** · **[One Step Left: the story](00-story/README.md)** · **[Game design book](Game-Design.pdf)** · [Project diary](journal/Development-Journal-03.pdf)

**AI-first research:** [Decision report](research/report.json) · [Evidence index](research/index.json) · [Room records](research/rooms.jsonl) · [Trial plan](research/trial-plan.json). This research supplement is not in the frozen PDFs.

**Twenty-level proposal:** [Start here](alpha/handoff.json) · [Route](alpha/route.jsonl) · [Teaching sequence](alpha/lessons.jsonl) · [Paper predictions and limits](alpha/verification.json) · [Snapshot](alpha/manifest.json). This is the frozen pre-production contract.

**Local Godot playtest:** [Play the 30-room campaign](10-thirty-rooms/README.md)
in landscape or portrait. This source milestone adds ten rooms, three biomes and
a real handoff ending. The [first rescue](08-first-rescue/README.md) documents
the earlier four-room slice.

**Creative pass 01 · 30 December 2026:** [Public and local asset inventory](../AlphaAssets/README.md) · [Story sample](../AlphaAssets/review/story/C13.mp4) · [Source map](../AlphaAssets/provenance.json). The full offline gallery and story film are local pending redistribution clearance. These are not a revision to the old books or an in-game recording.

![The original character's idle, walking and jumping poses](../GodotSrc/assets/sprites/player/sprite%20sheets/PlayerSpriteSheet.png)

*The existing twelve-frame strip. The black bar is his VR headset. With his eyes hidden, the clearest clue to the next rescue is the little flash of yellow in his stride.*

## The walk home

House → construction site → sewers → a hazardous wood-recovery plant → home. **The sewers are the hardest part.** After that, the machines get bigger and more ridiculous while the rescues get easier. The final move is a favor, not a boss fight.

The house, construction site, sewer progression, later danger, bell-shaped difficulty, pixel art and cute, funny chibi animation are the creator's direction. Milo, the Department of Box Safety, the plant and the specific ending are story proposals. *One Step Left* is a working story title, not a rename.

## Three ways in

- **One minute:** the [board](Vision-Board.pdf) and the [first save](01-vision/README.md).
- **One room:** [Handle With Care](04-the-save/README.md). Read the setup, predict the rescue, then turn the page.
- **A full design read:** follow the chapters below. If returning after a long break, start with [what survived](02-archive/README.md) and the [diary](journal/README.md).

| Chapter | Question |
| --- | --- |
| [00 / One Step Left](00-story/README.md) | How can the very last jump tell the whole story? |
| [01 / The friend](01-vision/README.md) | What makes this different from a platformer with surprise pits? |
| [02 / The archive](02-archive/README.md) | What do the three rooms, the art and the old exports actually contain? |
| [03 / The references](03-references/README.md) | What do Level Devil and Trees Hate You teach, and where should we disagree? |
| [04 / The signature room](04-the-save/README.md) | Can the player turn the punchline into the solution? |
| [05 / The route](05-rooms/README.md) | How do three reworked rooms and nine new ones climb to a peak and come back down? |
| [06 / Acting and audience](06-audience/README.md) | How do tiny pixels, movement and sound sell the joke, even on a phone? |
| [07 / The evidence](07-sources/README.md) | Which observations, credits and outside sources support the choices? |
| [08 / The first rescue](08-first-rescue/README.md) | What actually spends the box in the Godot playtest? |
| [09 / The picture tube](09-picture-tube/README.md) | Which parts belong to the CRT, and how does the curved picture keep its aim? |
| [10 / Thirty rooms, one board](10-thirty-rooms/README.md) | How can a phone and a TV tell the same joke without changing the timing or losing the held case? |
| [19 / One address, two walks](19-pages/README.md) | How can one static game switch between two courses without mixing up their saves? |
| [20 / One more mix](20-youtube-playables/README.md) | How does the Endless-only edition fit inside the YouTube game host? |

**First creative edition · 29 December 2026.** The original game is the Ludum Dare 46 project at `422c71e`. This is a design proposal, not a new build. The board arranges existing pixels; later staging, sounds, captions and room layouts are described on paper. No new game art, playtest results or distribution approvals are implied.

## From the book to twenty levels

Keep three numbers separate. The jam's `Level3` is its last room. The book's `03` is the helpful delivery. The proposed `L03` is a new doorstep photograph. Use [the crosswalk](alpha/playtest.json) or `route.from`, not the digits. The current plan gives home three rooms, construction four, the sewers five, the recovery plant four, the return three and the bedroom one. `L10` asks for execution, `L11` for planning. That is a target, not a measured peak.

**Try one change on paper.** Read line 6 of [the layout](alpha/layouts.jsonl) and [the example actions](alpha/witnesses.jsonl). If you dispatch at tick 120, can you still take the parcel at tick 215? What about one tick later?

The tray moves half a pixel per tick from x184. At tick 215 its cargo center is x231.5. At 216 it reaches the glass at x232. Only the first grab works, even if the drawings look identical. Now skip the tray: a well-placed freehand catch can still save Milo. The [expected events](alpha/paper-results.jsonl) describe examples, not a list of permitted solutions.

For that same room, line 6 also connects [acting and copy](alpha/staging.jsonl), [art calls](alpha/art-calls.jsonl) and [sound calls](alpha/sound-calls.jsonl). The [gameplay](alpha/gameplay-qa.json), [visual](alpha/visual-qa.json) and [player](alpha/playtest.json) plans require different evidence. The [local playtest chapter](08-first-rescue/README.md) covers the implementation; it is not evidence that the campaign or human reviews ran.

## The clerk's third ending

What does a clerk stamp if the tray never moves? In the miss study, the clerk has an intact parcel. In the moving rescue, the clerk receives air. In a third, legal rescue the player never uses the machine. That clerk waits. The [three cases](../AlphaAssets/README.md#let-the-machine-be-wrong-never-the-controls) show why a clear alone cannot tell the animator which ending to use.

The [media guide](../AlphaAssets/README.md) works through the first foot contact, the two halves of the greeting, the mixer and the original proposal's gap between 19/20 and the real ending. The [twenty-room calls](../AlphaAssets/levels.jsonl) and [cutscene triggers](../AlphaAssets/cinema.json) belong to that creative pass. In the [runtime campaign](10-thirty-rooms/README.md), L19 and L29 are ordinary clears, and only the untimed gift in L30 completes the run. The separate story films remain outside the game.

## Maintaining the editions

For current work, use the [index](../TODO/00_INDEX.todo), [ledger](../TODO/11_DEVELOPMENT_LEDGER.todo) and [contributor guide](../AGENTS.md). [GitHub tracking](GITHUB-TRACKING.md) is a preview, not a second backlog.

| Source | Reviewed reading copy | Update when |
| --- | --- | --- |
| Chapters 00–10 above | [Design book, edition 01](Game-Design.pdf), 38 pages; predates the runtime chapters | A design decision or observed behavior changes. Keep chapters 02 and 07 explicit about what is implemented. |
| Original pixels and chapters 01, 05, 06 | [Vision board, edition 01](Vision-Board.pdf), 3 plates | The premise, effort curve or acting direction changes. Preserve the original sprites and attribution. |
| [Living diary and evidence map](journal/README.md) | [Project diary, edition 03](journal/Development-Journal-03.pdf), 8 pages | A significant decision, failed attempt, correction or capability changes the story. [Edition 02](Development-Journal.pdf) preserves the earlier design cutoff. |

Diary edition 03, print `the-friend-03b`, includes the planning milestone through 29 December 2026, 20:02:59 UTC+05:30. The editable diary continues through the first rescue, CRT and thirty-room portrait milestone. The printed design book and board retain the twelve-room creative edition. No refreshed PDF is claimed.

Chapters 08-10 follow the runtime from four rooms to the complete local
campaign. They belong in the next reviewed reading edition and do not rewrite
the jam or the older pitch.

Keep editable sources current and render a new numbered edition at a meaningful handoff. Preserve older copies, record the exact source cutoff, inspect native pages and navigation, and keep private production receipts out of the public mirror. Editorial review, a player's reaction, permission to redistribute and a live release require different evidence.
