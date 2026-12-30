# What is evidence, what is invention?

**Scope / 29 December 2026.** This is a creative reading of the game at `422c71e8a300e93a66b93f94c07d145269c98e68`, not a playthrough. The chapters are editable design sources. The visual board and reading copies are local editions.

### The brief and the pitch

**Creator direction.** Revisit a time-constrained jam project as a mischievous platformer. Home leads to construction, then sewers, then further danger. Difficulty rises and falls. Pixel art leads; motion should be chibi, cute and funny. The black bar is the VR headset. Browser play on itch.io comes first; YouTube Playables and possibly the App Store are later ambitions.

**Proposed here.** Milo, the heart mittens, number seven, the municipal rat, the box hospital, the specific rescue rules and all twelve room cards. None is presented as recovered canon. No art production, implementation or release work is part of this edition.

### A reading map for the old game

Paths below are in `GodotSrc` unless noted. These are places to look, not instructions to change anything.

| ID | Evidence | Supports |
| --- | --- | --- |
| G1 | Root README; project.godot; TitleScreen and StartGame | Jam, best friend, 320 by 180 view and opening. |
| G2 | Player.gd, especially the crate contact; Player.tscn, tracks and foot strip | Automatic movement, jump and pose order. |
| G3 | Dragable.gd and Dragable.tscn | Mouse pickup, falling wood, break strip. |
| G4 | Level1–3.tscn; TileMaps; NextLevel and DeathArea scenes and scripts | Starts, platform spans, destinations and fall regions. |
| G5 | GameOver, End and BackToMainMenu | Menu path, replay cost and original farewell. |

---

## The pixels and their credits

**A1 / Character.** Under `assets/sprites/player`, the sheet in `sprite sheets` and the four `idle` pictures account for the poses shown. The application icon is separate. The board crops and enlarges existing frames; the different sizes are editorial, not proposed in-game scale.

The README credits [RCXNO](https://rcxno.itch.io/pixel-character-animations-and-more), now displayed as COLEVID-19. A [reply from the creator](https://itch.io/post/1170948) permits commercial projects and welcomes credit. The current pack lists more characters and actions than this checkout. Do not assume that the old sheet includes them or that the reply licenses redistribution of raw sprite files.

**A2 / Place and props.** `Background.tscn` and `assets/sprites/background` supply the sunset, both skylines, wooden and metal squares, break strip, red bar, goal sign and prop pack. The board's colors are sampled from those pictures and the player. The old scenes place 52, 33 and 50 platform cells respectively, including off-screen cells. This is not a count of unique drawings.

The README credits Just A Cookie. An [archived creator profile](https://web.archive.org/web/20210421121557/https://itch.io/profile/just-a-cookie) confirms the unusual spelling of the pack title. The old pack link returned 404. Its reuse terms remain unresolved.

**A3 / Lettering.** The logo is `assets/sprites/titlescreen/Title.png`. The separate menu font, `Minecraft-Regular.otf`, names Jacob Debono and says free for commercial use. Family listings in [2020](https://web.archive.org/web/20200929012131/https://www.fontspace.com/minecraft-font-f28180) and [2026](https://web.archive.org/web/20261215150831/https://www.fontspace.com/minecraft-font-f28180) give different terms. They do not establish the rights for this exact file.

### What the archive can and cannot show

The character had individual idle, walk and jump sheets in `735e15c`. The merged sheet arrived in `013e525`. The earlier GIFs and editable Aseprite files were removed in `182f431`; four idle PNGs returned for the menu in `3853399`. The board uses the present sheet, not a reconstruction of those old files.

`executables` contains Windows and Linux builds. `release_files` contains an Android package. `HTML` is the later web export. Their presence does not demonstrate playability today, matching behavior between editions or a public launch.

**Before publication:** retain credits and reconcile the actual files' use, modification, embedding and distribution permissions or choose cleared replacements. This local study is not clearance. No art from the reference games is included.

---

## Field reading

Public sources consulted 29 December 2026. The links in the chapters connect a claim to a decision. These notes distinguish versions and limits.

### L / Level Devil

[Apple's editorial](https://apps.apple.com/us/iphone/story/id1732098061) gives the creator's account. [Poki](https://poki.com/en/g/level-devil) describes the browser controls and examples. [Steam](https://store.steampowered.com/app/3242750/Level_Devil/) dates the PC release to 25 March 2025. No shared stage count, exact timing or cross-version behavior is assumed.

[Hooked Gamers, 7 April 2025](https://www.hookedgamers.com/pc/level_devil/review/article-2622.html) and [Pocket Gamer, 10 September 2024](https://www.pocketgamer.com/level-devil/review/) describe different editions. The former informs the waiting-cost argument; the latter raises replay and unwanted advancement.

### T / Trees Hate You

Tykenn's [itch demo and dated logs](https://tykenn.itch.io/trees-hate-you) distinguish the small game, its revival and the checkpoint change. The [Steam demo](https://store.steampowered.com/app/4307190/Trees_Hate_You_Demo/) dates to 24 April 2026 and lists two full levels plus a transition. The [full game listing](https://store.steampowered.com/app/4171850/Trees_Hate_You/) dates to 16 November 2026. The two Steam news links in chapter 03 point to the developer's actual demo notes.

[DualShockers](https://www.dualshockers.com/trees-hate-you-review/), [Explosion Network](https://explosionnetwork.com/trees-hate-you/) and [Hooked Gamers](https://hookedgamers.com/pc/trees_hate_you/review/article-2772.html) are critical accounts from November 2026. The contrast is more valuable than an average score. Tykenn's [answer about a sign](https://itch.io/post/15891507) is a useful warning: something perceived as random may have a cue the player missed.

There is an important boundary between a joke and a broken promise. In a [demo discussion](https://itch.io/post/15858388) a player selected a tree button inside a menu and got stuck. Tykenn acknowledged a level-specific issue. It does not mean simply pausing always caused a loss. For Milo, keep that sort of prank inside the fictional headset. The real pause must always be safe.

### P / Audience and craft

[The comedy interviews](https://www.avclub.com/how-to-make-games-funny-three-designers-discuss-co), [dragging guidance](https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements.html) and [assistance study](https://doi.org/10.3389/fcomp.2020.00017) inform creative choices, not predictions of enjoyment. [itch.io](https://itch.io/docs/creators/html5), [YouTube design](https://developers.google.com/youtube/gaming/playables/certification/requirements_design), [audience and rights](https://developers.google.com/youtube/gaming/playables/certification/requirements_trustsafety) and [Apple review](https://developer.apple.com/app-store/review/guidelines/#minimum-functionality) inform future presentation only.

### P18 / Portrait implementation follow-up (30 December 2026)

[Chapter 10](../10-thirty-rooms/README.md#make-the-phone-layout-not-a-smaller-tv)
records what came from Google's requirements versus best practices, what
the grip study actually measured, and why the separate two-tap pointer path
matters. Its [evidence table](../10-thirty-rooms/README.md#evidence-and-limits)
points to the changed source and executed native and SDK-stub checks. This
addendum does not change the creative edition's cutoff or supply browser,
human or publication evidence.

[Back to the design desk](../README.md) · [Return to number seven](../00-story/README.md)
