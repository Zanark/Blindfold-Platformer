# What survived the jam?

The premise is already unusually good. The 2020 README makes you the best friend of a kid who has wandered outside in a VR headset and noise-cancelling headphones. **The kid is blind to the street. The person playing is not.**

### Read one attempt

| In the project | What that means for the player |
| --- | --- |
| Title and Start Game | The animated kid and title introduce a beta. Start goes straight to Level 1. The friendship is explained in the README, not on the title screen. |
| Player | He gains speed to the right and falls under gravity. There is no steer or jump command in his movement. The start is precious thinking time. |
| Dragable | Mouse input picks up a crate. It follows the pointer; loose crates fall. A narrow strip at his feet triggers a jump on entering a crate. The wood plays its break sequence and is removed. |
| NextLevel | His arrival at the goal region advances 1, 2, 3, then **THANX FOR PLAYING**. The arrow points the way. |
| DeathArea | A fall into this region takes him to **GAME OVER**. The available button leads to Main Menu. Starting again means Level 1, even after a late miss. |

The surprise in the files is that the box is not masonry. It is a **jump you can carry**. The contact check does not require a release or a standing surface. Catching him over empty air is a natural design reading, not a demonstrated optimal route.

### The expensive part of a miss

Imagine missing the last catch in room three. The player now knows something useful about that room. The game asks for the first room again. Before adding a single trick, give that new idea somewhere to go: the same room, ready for a different catch.

---

## Read the old rooftops

These are the three existing layouts, not the proposed replacements. Each has two crate instances, a goal to the right and a fall region below. The sketches compress distance and show exposed surfaces, not safe routes.

```text
  1   high start     post           low shelf / high exit
      ==          |  ==          |  ===        ==

  2   short lip      low shelf + step        higher exit
      =           |  ===== ^_             |  ==

  3   ledge          narrow post             high exit
      ===         |  ==                   |  ===
          spare starts far above the left gap
```

*02A / Bars divide the main spans. The actual gaps below are measured between tile edges in the 320 by 180 scene, not from a screenshot.*

### 01 / The first room is already asking a lot

There are gaps of about 64 and 128 scene pixels, then a low shelf with an exit ledge 80 pixels higher. Both boxes start away from the kid. A new player has to discover the gesture, choose an object and judge a difficult climb at once. Keep the rooftop silhouette. Give the first save one obvious target.

### 02 / The floor makes a doubtful promise

Two gaps of about 80 flank a stepped middle section. Its lower shelf begins at height 160 from the top, inside a fall region starting around 156. A strip that looks like floor could read as safety and still lose the attempt. That risk is visible in the layout, not a confirmed playtest failure. Reserve solid stripes for real support.

### 03 / A delivery from nowhere

Gaps of about 112 and 96 frame a narrow post. One crate starts there. The other starts at **(50, -800)**, far above the view. The difference between a missing tool and a great reveal is anticipation. Give the player a visible dispatch cue before the drop.

---

## A face you cannot read

![Twelve-frame character sheet, from idle to walk to jump](../../GodotSrc/assets/sprites/player/sprite%20sheets/PlayerSpriteSheet.png)

*02B / PlayerSpriteSheet.png, 384 by 32. Twelve cells, eleven distinct images. The repeated low idle pose is a return beat, not a missing costume.*

The red hair and purple top make the kid recognizable in a few pixels. **The black bar across his face is the VR headset**, as the creator confirmed. It is not a cloth blindfold or a censor strip. He cannot glance towards the danger for us. The little yellow stretch below his shirt and the dark soles are much better clocks than a countdown in a corner.

| What exists | What it says |
| --- | --- |
| Idle, cells 0 to 3 | A tiny bob. Cells 1 and 3 match. The player scene defines the loop; the walking logic does not call it. |
| Walk, cells 4 to 7 | A long, jaunty step tucked back into a small silhouette. This is the attitude to protect. |
| Jump, cells 8 to 11 | The legs tuck. The jump track ends on cell 7, a walk pose, not a distinct landing reaction. |

![First menu idle](../../GodotSrc/assets/sprites/player/idle/idle1.png) ![Second idle](../../GodotSrc/assets/sprites/player/idle/idle2.png) ![Third idle](../../GodotSrc/assets/sprites/player/idle/idle3.png) ![Fourth idle](../../GodotSrc/assets/sprites/player/idle/idle4.png) ![Application icon](../../GodotSrc/icon.png)

*02C / The four menu PNGs run at five frames per second. They sit one pixel left and down from the sheet poses. The icon at right enlarges the first idle.*

There is no separate friend sprite, scared face, rescue celebration or headset-removal pose here. Keep the friend's presence in the moving box. Save the first visible gaze for the moment he finally notices who helped.

---

## The factory is in the drawer

![Dithered sunset](../../GodotSrc/assets/sprites/background/sky.png) ![Repeated skyline](../../GodotSrc/assets/sprites/background/background2.png) ![Alternate skyline](../../GodotSrc/assets/sprites/background/background1.png)

*02D / Sky, foreground roof silhouette and an alternate city. Background uses sky.png and two copies of background2.png. The darker background1.png is not wired into that scene.*

The 320 by 180 sky already gives us a time of day. Against it the roofs are quiet and flat. Keep the kid and his rescue in that uncluttered band. Do not fill it with scenery just because the sheet has more props.

![Break strip from intact box to fragments](../../GodotSrc/assets/sprites/background/wooden_crate-SpriteSheet.png)

*02E / Four different 16 by 16 frames. The clean diagonal plank first splits, then opens into space. This is the clearest confirmation that a jump has been spent.*

The separate wooden square matches the intact frame. The active crate uses the strip. A red bar and a silver box also exist as separate pictures, but the three levels do not give them individual jobs. The amber sign is a separate picture tied to the goal.

**Cast before commissioning.** The bar already looks like a parcel tray. The silver square reads as heavier, bolted equipment: keep it fixed, not a second kind of jump. These are possible roles, not existing behavior.

---

## A much bigger prop cupboard

![Industrial prop atlas with crates, pipes, canisters, arrows and steel edges](../../GodotSrc/assets/sprites/background/prop%20pack.png)

*02F / The complete prop pack. The 9 by 12 grid has 97 nonempty cells. Only 21 distinct source cells are placed as platform tiles across these three rooms.*

Look at the difference between an outlined wooden square, a green elbow and a striped steel lip. Even without color one reads as portable, one implies a route and one gives the eye a place to land. That is a more useful starting vocabulary than a dozen new hazards.

The **Platforms** set supplies the rooms. The **Pipes** scene exists separately; it is not placed in the three levels. The signs, canisters and pipes in the picture are not evidence of working switches, hazards or transport. A green returns line would be a new idea made legible by familiar shapes.

![Original Blindfold Platformer title lettering](../../GodotSrc/assets/sprites/titlescreen/Title.png)

*02G / The black title is a 160 by 45 image. It is not the font used by the menu labels.*

The archive also contains the menu font, an environment resource, an icon import record, a browser export, two desktop builds and an Android package. There is no tracked soundtrack or effects library. This reading covers source and art, not a run of the old exports. See [evidence and permissions](../07-sources/README.md).

[Back to the design desk](../README.md) · [Study the two references](../03-references/README.md)
