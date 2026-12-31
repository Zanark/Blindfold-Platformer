<h1 align="center">
  <a href="https://zanark.github.io/Blindfold-Platformer/">
    <picture>
      <source media="(prefers-reduced-motion: reduce)" srcset="docs/showcase/bedroom.png">
      <img src="docs/showcase/bedroom.gif" width="960" alt="Blindfold Platformer — Kai watches Milo dance in VR in their bedroom above the harbor">
    </picture>
  </a>
</h1>

<p align="center">
  <strong>Milo plays the platformer. You build it under his feet.</strong>
</p>
<p align="center">
  <a href="https://zanark.github.io/Blindfold-Platformer/"><strong>Play in your browser</strong></a>
  &nbsp; · &nbsp; <a href="https://zanark.github.io/Blindfold-Platformer/?mode=desktop">Desktop</a>
  &nbsp; · &nbsp; <a href="https://zanark.github.io/Blindfold-Platformer/?mode=phone">Phone</a>
</p>

Milo thinks he's still dancing on the rug. He's halfway across the harbor.
The drawbridge is up, his earphones are in, and his big brother Kai has a
crane and a tiny spectator feed. Get him home through **30 rooms**.

## Which gap gets the beam?

<p align="center">
  <a href="https://zanark.github.io/Blindfold-Platformer/?mode=desktop">
    <picture>
      <source media="(prefers-reduced-motion: reduce)" srcset="docs/showcase/jump.png">
      <img src="docs/showcase/jump.gif" width="800" alt="Kai swings a wooden beam over the second gap. Milo jumps the first gap and runs across the beam.">
    </picture>
  </a>
</p>

*One Hop Out · Desktop.* Watch the yellow shoes. Milo clears the first
gap himself this time. On a retry, he might need the beam there instead.

**Drag the hook or beam, then let go to drop it.** On a keyboard, steer
with the arrows or WASD and release Space. After the drop, tap along
with the music or hold to hurry. Try **Tutorial** for a risk-free run
with two robots.

## Two bridges and a safety net

<p align="center">
  <a href="https://zanark.github.io/Blindfold-Platformer/?mode=phone">
    <picture>
      <source media="(prefers-reduced-motion: reduce)" srcset="docs/showcase/tower.png">
      <img src="docs/showcase/tower.gif" width="360" alt="On the tower, Milo crosses a beam, rides a belt to another crane, doubles back and climbs a ladder after the second crossing.">
    </picture>
  </a>
  <a href="docs/19-pages/README.md#build-an-endless-run">
    <picture>
      <source media="(prefers-reduced-motion: reduce)" srcset="docs/showcase/endless.png">
      <img src="docs/showcase/endless.gif" width="360" alt="In Endless, Milo reaches the lit door. Kai picks Safety Net II and the next room opens with two shields.">
    </picture>
  </a>
</p>

**The tower · Room 7.** The belt goes sideways. The ladder goes up.
Between them is another gap and a fresh hook. Each room has eight
two-bridge floors on phone or eight connected bays on desktop.

**Endless · Mix 8.** Safety Net II catches the first two falls in each
room. It's one of [five powers with three ranks each](docs/19-pages/README.md#build-an-endless-run).
Pick one after a clear. Lose the run and the powers go with it.

Switch courses in the bedroom. Each has its own save. The lit door takes
Milo straight through, no **Next** button required.

[Controls and build guide](docs/19-pages/README.md) · [Pages builds](https://github.com/Zanark/Blindfold-Platformer/actions/workflows/pages.yml)

<sub>Silent clips from scripted play in the <a href="https://github.com/Zanark/Blindfold-Platformer/commit/ddfaa13182a1bff0f46b31f43fbac31c296a3a16">current Godot build</a>, edited for timing. Still frames: <a href="docs/showcase/bedroom.png">Bedroom</a> · <a href="docs/showcase/jump.png">Jump</a> · <a href="docs/showcase/tower.png">Tower</a> · <a href="docs/showcase/endless.png">Endless</a>.</sub>

---

<details>
<summary><strong>Original jam entry and asset credits</strong></summary>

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

</details>

<details>
<summary><strong>Design book, creative pass and earlier prototypes</strong></summary>

## Game design

[Vision board](docs/Vision-Board.pdf) · [One Step Left: the story](docs/00-story/README.md) · [Design book](docs/Game-Design.pdf) · [All design notes](docs/README.md)

These are proposals for a return to the game, not changes to the original jam build.

## Creative pass

The [creative pass](AlphaAssets/README.md) includes original pixel art, music,
sound effects and interface studies. The public checkout includes the five
character sheets for the game, not the reference downloads or full art kit.
The media set is not a playable build.

</details>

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
