# One more mix

The YouTube edition opens straight to Endless. Choose Easy, Normal, or
Hard, then **Play Endless**. Every mix has eight rows, two crossings per
row, and a choice of available power upgrades after a clear. There is
no Story, level picker, quit button, or competing overall mute switch.
The course stays the same when a host window changes shape.

Move the hook, rather than moving Milo. He can step onto the timber
while it hangs from the cable. Move it under his feet or drop it to
leave a bridge. If his hands reach the lip of a ledge, he climbs up
automatically. That is not a second jump or a free rescue across a gap.

## Where a run goes

```mermaid
flowchart TB
  shell["Loading screen and YouTube SDK"] --> readiness["Load the game and cloud records"]
  readiness --> menu["Difficulty and Play Endless"]
  menu --> mix["First mix: move the timber, then get Milo through the door"]
  mix -->|Safe clear| best["Save new personal best if earned"]
  best --> rank["Pick a power rank"]
  rank --> mix
  mix -->|Fall| rescue["Use the current difficulty's rescue or life rule"]
  rescue --> mix
```

*The host can suspend any stage. Resume returns to the same game
screen; it does not open another pause menu or reapply held input.*

**Try the separation.** Clear a Normal mix, then switch to Hard in
the bedroom. Hard's best is independent. Returning to Normal shows
its record again. Closing the host does not preserve the random run
or a half-used power deck. It preserves confirmed personal bests and
preferences. A failed or unidentified cloud record leaves this session
playable without replacing the original data. No leaderboard is sent.

## Build and inspect the exact package

- [Export and allowlist](../../tools/build_youtube_playables.py) — uses the pinned, single-thread Godot runtime and the five exact approved game sprites.
- [Host shell](../../YouTubePlayables/endless_shell.html) and [adapter](../../YouTubePlayables/host.js) — official SDK first, then prepared engine, pause/resume, host audio, and local preview without persistence.
- [Endless cloud records](../../MachineGame/campaign/PlayablesProgress.gd) — versioned schema, bounded preferences and mode-specific personal bests. Pages progress is unchanged.
- [Official requirements](https://developers.google.com/youtube/gaming/playables/certification/requirements) and [SDK Test Suite](https://developers.google.com/youtube/gaming/playables/test_suite) — a normal page load is not portal or phone qualification.

The raw Godot WebAssembly module is over 30 MiB. The upload contains
one standard ZIP-compressed WebAssembly member instead of depending
on a custom HTTP content-encoding header. The exporter checks the
original bytes; the local loader decodes just that entry. Neither
the raw module nor the other game's upload is bundled alongside it.

The upload's entry point is the root `index.html`. Serve a fresh
extraction on loopback HTTP to inspect it. Listing images, source
receipts, staff/test data, and native builds are separate. The
[Developer Portal](https://developers.google.com/youtube/gaming/playables/developer_portal)
requires an invited, signed-in channel. Only that portal can qualify
the actual YouTube Android/iOS previews, IARC rating, and review.

### What the candidate passed

The [Endless Playables ZIP on GitHub Releases](https://github.com/Zanark/Blindfold-Platformer/releases/tag/v2.0.0-alpha.2)
is separate from the standalone Web ZIP. The 11-file Playables ZIP is
9,789,825 bytes. Its SHA-256 is
`ff5ae43ff2e0a1f6fe5ff81fe65d6a776972416c246d4bb7497b916ea6754179`.
An extracted browser run passed cross-origin CSP, startup cancellation,
host pause, audio, touch and fail-closed cloud cases. A real native
16-hook clear earned a best and a power draft.

The official SDK Test Suite reported five passing MUST checks under
Edge with a disposable single-port loopback test setting. It restored
a saved difficulty after reload and resumed the same run three times.
First load took 5.469 s, missing the five-second recommendation;
refresh took 3.322 s. These are simulator results, not YouTube device
measurements or a portal submission.
