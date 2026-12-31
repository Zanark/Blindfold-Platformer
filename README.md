# Blindfold-Platformer

**[Play Blindfold Platformer in your browser](https://zanark.github.io/Blindfold-Platformer/)** · [Desktop](https://zanark.github.io/Blindfold-Platformer/?mode=desktop) · [Vertical phone](https://zanark.github.io/Blindfold-Platformer/?mode=phone)

Milo walks out of the bedroom in a VR headset. With his earphones in
he can't hear his older brother. Kai can see the next move, but the
drawbridge is up. Steer the crane, lift your finger to drop a bridge
and get him home through 30 rooms.

Choose **Phone mode** or **Desktop mode** on the bedroom menu to change
courses. The layouts have separate saves. Try the robot tutorial first.
Each level has eight desktop bays or eight tower floors. On the tower,
take the belt to a second hook on the same floor. Both bridges come
before the ladder, pulley or lift. The last door takes you straight
through. **Endless** adds five run-only powers with three ranks each.

[Controls and build guide](docs/19-pages/README.md) · [Pages builds](https://github.com/Zanark/Blindfold-Platformer/actions/workflows/pages.yml)

## Original jam

*Game entry for Ludum Dare 46*

**Theme: Keep It Alive**

## Idea

To make a platformer where the player has to save a character from falling to their death.

## Original story

The main character to be saved is actually a kid who just got his new VR headsets and is playing a VR game. Unbeknowst to him, he has actually left his room and headed outside while playing the game. So technically he is blind now and cant hear anything because his headphones have 100% noise cancelation. You are his best friend and your job is to save this guy from dying.

## Assets

**Background and Tile Map** : [Industrial platformer asset pack - Just A Cookie](https://just-a-cookie.itch.io/idnustrial-platformer-asset-pack)

**Character Assets** : [RCXNO](https://rcxno.itch.io/pixel-character-animations-and-more)

## Game design

[Vision board](docs/Vision-Board.pdf) · [One Step Left: the story](docs/00-story/README.md) · [Design book](docs/Game-Design.pdf) · [All design notes](docs/README.md)

These are proposals for a return to the game, not changes to the original jam build.

## Creative pass

The [creative pass](AlphaAssets/README.md) includes original pixel art, music,
sound effects and interface studies. The public checkout includes the five
character sheets for the game, not the reference downloads or full art kit.
The media set is not a playable build.

## Development

**Current game:** use the [Pages builder](tools/build_pages.py) to prepare
the runnable `MachineGame` snapshot. It uses the existing character
sprites and needs no private asset folder.

**Earlier Godot campaign:** [Read the 30-room guide and run the source checks](docs/10-thirty-rooms/README.md).
`AlphaGame` takes the original VR kid through Lantern Market, Rooftop Relay
and Quiet Conservatory on his way home. Both layouts use the same rooms,
original clean pixels, runtime [CRT display](docs/09-picture-tube/README.md)
and sound. The separate YouTube Playables preset is source-only; no campaign
Web package was created. A public clone has the campaign source and tests,
but needs separately held animation resources to run that earlier edition.

The [first four-room playtest](docs/08-first-rescue/README.md), [20-room design handoff](docs/alpha/handoff.json)
and [design research](docs/research/report.json) are earlier milestones.
The printed design book is the earlier 12-room pitch.

See the [workstream index](TODO/00_INDEX.todo) and [contributor guide](AGENTS.md). The [paper playtest](TODO/03_PAPER_RESCUES.todo) and [asset rights review](TODO/04_ASSET_RIGHTS.todo) are still open.

`GodotSrc` is the original game. `HTML`, `executables` and `release_files` are historical exports, not proof that the proposed game is playable or published.
