# Working on Blindfold Platformer

**Public source checkpoint.** The supplied reference pack and uncleared adapted artwork are held outside this branch under BP-04. Do not merge a private creative branch or its ancestry into this branch. Transfer reviewed source explicitly and keep the held assets and generated runtime media out of Git.

Read the [design desk](docs/README.md), [workstream index](TODO/00_INDEX.todo) and the relevant numbered workstream before starting. Read the [ledger](TODO/11_DEVELOPMENT_LEDGER.todo) for the last decision and its evidence. Check the current working tree and preserve unrelated edits.

For the twenty-level proposal, start with [the model handoff](docs/alpha/handoff.json). Verify the [snapshot](docs/alpha/manifest.json) against this working copy. For one level read the same numbered line in its eight JSONL tables, check the `id`, then follow only its contracts and QA cases. For the reasoning, use [the research report](docs/research/report.json) and [lookup index](docs/research/index.json). Research is not evidence that the game has been played or a change approved.

**Creative pass 01:** read [the public versus local inventory](AlphaAssets/README.md) before using [the media handoff](AlphaAssets/handoff.json). The catalogues and checks describe the complete local set, not a fresh public clone. The creator explicitly chose their own VR protagonist over a replacement. Keep the registered original artwork, its exact palette and the supplied pack's visual language. The foreman is a supporting character, not a replacement player. The historical design snapshot predates these decisions. Use its rules, not its zero-media inventory, for the next phase.

## Know which game you are looking at

- **Original:** `GodotSrc/project.godot` opens `TitleScreen.tscn`. The kid walks automatically. The friend moves crates. `Player.gd`, `Dragable.gd` and the three level scenes are the source of truth for the jam game. See the [archive reading](docs/02-archive/README.md). Do not edit generated exports as source.
- **Creator direction:** the black bar is the VR headset. Keep the pixel art and cute, funny chibi movement. The walk leaves home for construction, sewers and further danger. Difficulty rises and falls; the hardest challenge need not be the last.
- **Earlier pitch:** the [story](docs/00-story/README.md), [twelve room cards](docs/05-rooms/README.md) and BP-12 research use `01` through `12`. For example, book `03` becomes `L05`, not `L03`. Never renumber the older sources.
- **Proposed alpha:** use [route.from](docs/alpha/route.jsonl) to join the old pitch; null means new. The [rules](docs/alpha/rules.json), not an example solution, decide a win. Preserve legal improvisations. The [paper calculations](docs/alpha/verification.json) are neither engine results nor player evidence.

The [local campaign](docs/10-thirty-rooms/README.md) uses `AlphaGame/data/CampaignCatalog.gd`, not the frozen proposal or the four-room `SliceCatalog`. Keep L01-L19 as stable room identities, L20-L29 as the inserted route and L30 as the real stationary gift. Both layouts share the same model. Keep the creator's prepared hero in the local game, not a replacement. BP-03's human paper gate is deferred, not passed. For BP-18, verify natively and leave new exports deferred. When explicitly authorized later, use a frozen runtime source snapshot for Web checks; never migrate the jam in place. No player study, campaign release or public asset redistribution was authorized. Parallelize independent tasks with one writer per path and one integration/import owner per project tree.

Never package `AlphaReview`, `AssetPack`, private context, test profiles or the authoring/review trees with the game. The optional spoken guide is local-only. Source and derivative permissions remain a separate gate before publishing **any** pack or film. Check [provenance](AlphaAssets/provenance.json) and BP-04.

## Keep a change small and reviewable

1. Pick one outcome and its real prerequisites. Append a stable `BP-NN` workstream in `TODO` only for a new outcome. Never reuse a number or renumber the ledger. Keep this folder for `.todo` files.
2. Record Status, Milestone, Dependencies, Purpose, Tasks, Acceptance criteria, Completion evidence and Completion log. Keep an explicit GitHub issue field. Use the [tracking contract](docs/GITHUB-TRACKING.md) before mirroring anything.
3. Verify the outcome at the right boundary. A paper read can show whether someone sees the trick; only a playable attempt can show whether the catch feels fair. Browser evidence needs the exact build, input method and environment. No game run is required for a planning-only edit.
4. Reconcile the workstream, index and ledger together. Name what failed or remains unknown. Keep observed results, owner acceptance and publication separate. A blocker should name the missing condition, not just say "blocked".
5. For authorized commits, group coherent verified changes, check the staged diff and verify the intended author and committer. Commit, push, issue creation, automation and release are separate decisions.

## Keep the books useful

The [chapter sources and editions](docs/README.md#maintaining-the-editions) explain the game. The [development diary](docs/journal/README.md) explains how it got here. Use the development manual with its technical-book and development-journal companions. Update affected examples, figures, answers and sources when behavior changes; put the actual turning point in the diary.

Preserve reviewed editions. Never describe old exports as rebuilt, licensing notes as clearance, a passing check as human approval, or a successful upload as a playable release. Keep private notes, credentials, raw feedback and local machine paths out of shared documents and GitHub.
