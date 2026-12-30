# GitHub tracking: adoption preview

**Local only, 29 December 2026.** The [index](../TODO/00_INDEX.todo) owns the queue. This document describes a proposed one-way mirror, not an installed synchronizer. A public issue would disclose its contents even if the Project were private.

## What is known

The read-only GitHub inventory confirmed owner `Zanark`, public repository [Zanark/Blindfold-Platformer](https://github.com/Zanark/Blindfold-Platformer), issues enabled, `master` at `422c71e`, zero open or closed issues and zero linked Projects. No matching game title was found among the 24 visible owner Projects. An unrelated board is not a default destination.

The repository node ID is `MDEwOlJlcG9zaXRvcnkyNTY2OTIyODg=`. Pair it with each permanent `BP-NN` ID, never a mutable title or filename. No board, Status field, options, item IDs or issue URLs have been assigned. **Pending** is not a backlink.

## Initial inventory and mapping

The initial preview covered BP-01 through BP-10. BP-12 adds research, BP-13 the twenty-level handoff, BP-14 the separate asset kit and BP-15 the story films: **14 workstreams** in the local preview as of 30 December. Include one issue per workstream and one Project item containing that issue. Exclude `00_INDEX.todo` and `11_DEVELOPMENT_LEDGER.todo`; they are navigation and ongoing history. Do not create separate cards for findings, checklist lines or room numbers. Do not mirror spoilers, local voice guides, source packs or uncleared artwork.

| Local condition | Issue | Project stage to match after discovery |
| --- | --- | --- |
| NOT_STARTED | Open | Backlog |
| READY | Open | Ready |
| IN_PROGRESS | Open | In progress |
| BLOCKED | Open; keep the reason | Retain the agreed stage and surface the blocker |
| DONE with acceptance evidence | Closed as completed | Done |

Proposed stage names are not verified GitHub options. Stop on a missing mapping. Reopening requires restoring the same issue and item. Cancellation or supersession requires an explicit decision; it is not completion.

## Before any write

1. Confirm authorization for public issue text and the Project destination. Review descriptions, spoilers, credits and evidence. Keep credentials, private paths, session records, correspondence and raw playtest notes out. The local design PDFs are not part of the mirror.
2. Recheck the owner with the development manual's `with_github_token.py` runner and trusted GitHub CLI. Confirm the repository ID, visibility, complete issue inventory, selected Project association, field and option IDs. Never copy credential configuration here. A failed read is not an empty inventory.
3. Pilot **BP-02** only. Use a stable repository/workstream marker and a bounded managed section for the approved eight fields. Preserve other prose and comments. Do not turn local paths into links to unpushed files.
4. Read back the body, issue state and reason, linked Project item and Status. Save the verified URL in the workstream's `GitHub issue` field and record item identity, field values and last managed-body digest in the adoption receipt. Repeat the pilot with no duplication before importing other approved workstreams.

On interruption, record the last confirmed step and resolve the marker and existing issue/item before retrying. Stop on conflicting edits, missing items, duplicate identities or manual closure. Never silently delete, recreate or overwrite them. Board edits do not change local files.

No scheduled job, Actions workflow, reverse synchronization or auto-commit is enabled. Approval to mirror work does not authorize a push, release or deployment.
