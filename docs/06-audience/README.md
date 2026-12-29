# How does a square do a double take?

**Pixel art, with cute, funny chibi acting.** Keep the large head, tiny stride, red hair, purple shirt and yellow flash. That black bar is the VR headset. Don't put eyes on it to explain the joke. Give the work to the knees.

![Original idle, walk and jump sheet](../../GodotSrc/assets/sprites/player/sprite%20sheets/PlayerSpriteSheet.png)

*06A / Existing poses, not new animation. Read the head against the stretched stride and the small tuck at the right. The following beats are direction for later.*

### Give Milo impeccable manners

| Beat | Before | Hold | Payoff |
| --- | --- | --- | --- |
| Front door | Three jaunty steps. | Squash into the purple shirt. | Shuffle under a door twice his height. Stay small outside. |
| Construction | Spring straight up. | A distant girder lines up with his head. | A hat the width of a street slides off without a reaction. |
| Sewer | Duck under a pipe. | Keep waddling past the joint. | Grow one pixel taller. See the next joint. Fold immediately. |
| Press | Bow. It rises. | Straighten. It bows. | Stay tiny for one more step and win the argument. |
| Bedroom | The headset lifts. | Break the rightward pose. | The first look left is for the friend, not a hazard. |

### Save the stillness

Keep the headset a solid, steady mass. Let the hair lead a launch and the little legs catch up. Hold the funniest silhouette for a breath, never the player's controls. A bow is acting, not a new duck command. One readable change is enough. Do not spend the entire game bouncing every prop.

---

## A sunset you can get back to

The player should know roughly how far from home they are even with the room number covered. Keep the same character colors while changing what surrounds them.

![Sunset](../../GodotSrc/assets/sprites/background/sky.png) ![Steel crate](../../GodotSrc/assets/sprites/background/metal_crate.png) ![Green pipes, canisters, striped platforms and signs](../../GodotSrc/assets/sprites/background/prop%20pack.png)

*06B / Existing color and shape references. These are not pictures of completed new locations.*

### The outward walk

**House.** A broad stripe of peach light, a door big enough for the exaggerated bow, a single crooked star. Let the two half-hearts almost meet before anything else asks for attention.

**Construction.** Cut holes in that warm sky with blue-grey steel. Read the bright top edge before the scaffolding beneath. A little red mesh lip enters the picture in profile. Once the player knows it, that much is enough to cause suspicion.

**Sewer.** Compress the space overhead, not around the hand. Isolate the green pipe against dark walls. Show its bends and collars, not just its color. Give the rat a tiny, serious pose that contrasts with Milo's big, loose steps. Let the comedy go quiet across the two peak decisions.

### The return

**Recovery plant.** The windows get bigger. The machinery gets more intimidating. The jobs it performs get sillier. A moving saw belongs behind the pane; a box for the hand has a full outline in front of it.

**Bedroom.** Bring back the opening peach rectangle, reversed. Replace all the noise with a single outstretched mitten. Give the fist bump more room on the screen than any score.

---

## What makes a save feel good?

Give the player three pleasures at different times: the snap of contact now, a better idea on the next attempt, and the private satisfaction of seeing a friend get home.

### A silent performance first

| Moment | What the eye follows | Optional sound direction |
| --- | --- | --- |
| Approach | A flash of yellow on each stride. The last stripe is easy to pick out. | Two light shoe taps. |
| Commitment | The outline becomes solid wood at the chosen point. | A hollow knock. |
| Rescue | Hold the tuck for a breath; the crate splits at the feet, not at the pointer. | One dry crack. Cut the machinery for a beat. |
| Wrong rescue | The intact square glides behind glass. A receipt comes out. | A beautifully polite ding. |
| Landing | The soles meet the stripe. His jaunty walk resumes too soon for gratitude. | The two taps return. |

Make the comedy work with the device muted. The noise-cancelling headphones explain why **he** cannot hear you; they are not a reason to deny the player visual information. Keep the important movement in a single steady view. No compulsory screen shake or flashing failure.

### The quiet half of the rhythm

After a miss, keep the last useful clue visible until the player acts. One press restores this room and its supplies; no menu tour, forced replay, lost rooms or surprise skip. Offer a deliberate restart while the outcome is obvious but still unfolding. Do not make someone sit through a perfect joke eight times.

The department's words should be short enough to ignore. If the player cannot tell what happened until the receipt is translated, restage the scene. Let Milo drop out of frame unharmed; the indignity belongs to the machine.

---

## The return trip is voluntary

A useful test of replay value is to spoil the trick. Would somebody still want the controller to show you how neatly they could do it?

### Give a win two readings

The first win asks only "Did he get there?" A later attempt lets the player decide **how**. Leave the room open for another turn without asking them to defend a streak. Keep the lid on a good joke until after the first clear.

| Optional invitation after a win | What changes in the player's hands |
| --- | --- |
| 04 / Intercepted | Rescue the parcel from the moving tray and make a freehand catch. Deliberately take the risky route. |
| 06 / Round trip | Send the spare back to yourself on purpose before making the winning delivery. |
| 08 / No, thank you | Catch the free sample before it touches steel and put it in the return bay. |

Offer these as little notes on a room card. No grade below a clear, currency, random reward, expiry or gate on the ending. Keep cleared rooms available. Let a player stop on a good laugh and come back to the same spot.

### Let people choose the kind of difficulty

Keep a no-hold option, slower stride and an optional stronger shoe marker within reach from the start. Slow the whole dance together, including dispatch and tray travel. Slowing the kid alone would turn a learned rescue into a miss. Let a player rehearse the dispatch path without committing a run.

The [W3C's dragging guidance](https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements.html) explains why a keyboard shortcut alone does not help someone who can tap but not drag. [Refai, Bateman and Fleming](https://doi.org/10.3389/fcomp.2020.00017) distinguish assistance for a specific task from changing everything about a game. Here, help someone **see the soles** without telling them when to betray the tray.

---

## A game for a small window

**Design for itch.io first.** Someone should be able to follow a link, understand the bad situation and make a rescue without installing anything, turning on sound or reading the backstory.

### The invitation

> Your best friend's VR tutorial asked him to find more space. He's on a crane now. Put boxes under his feet. The city has other plans.

On a browser page, show the visor, the approaching edge and one crate. Do not show the locker yet. Let the first deliberate action start play. The [itch.io guide](https://itch.io/docs/creators/html5) allows embedded or fullscreen play. Compose for the smaller view first. Keep the rescue away from the bottom-right fullscreen control.

### What carries to a phone

Keep the kid, the supply and the destination visible together. In a narrow view, use the space below the stage for a generous pickup area, pause and retry, rather than shrinking the box to the size of a crumb. A finger should never have to cover the feet at the decisive instant. Let the player resume deliberately after an interruption.

**YouTube Playables is a later possibility, not a promised upload.** The [official portal](https://developers.google.com/youtube/gaming/playables/developer_portal) describes invitation-only access. Its [design rules](https://developers.google.com/youtube/gaming/playables/certification/requirements_design) require mouse and touch, changing screen shapes and a clear end. Make the scene worth showing a friend without an in-game sharing prompt. Aim at a general audience, not a product specifically for children.

**An App Store edition has to earn its place.** A comfortable one-handed rescue, a proper interruption break and a complete arc are good reasons to take it along. A tiny desktop view in a wrapper is not. [Apple's review guidelines](https://developer.apple.com/app-store/review/guidelines/#minimum-functionality) are a separate consideration. No platform acceptance or device performance is assumed.

---

## Which jokes deserve to stay?

For the first creative review, try **01, 03, 04 and 05** as paper beats. Use a folded note for the visor, a coin for wood and a finger for the tray. A second person can walk the note. Do not explain the tray before 04.

### Listen for a new plan

Start with a few people who like short puzzle games, a few who seek out rage games, and someone who would rather tap than drag. Let each narrate a prediction, play out the choice and point to the thing that changed. Then let them choose whether to try again. A paper exercise tests a reading, not reflexes.

| What happens | What it suggests | Change to try |
| --- | --- | --- |
| They keep trying to steer. | The role is invisible. | Stage a reachable box before the first step. |
| They laugh, then repeat the identical move. | The joke read; the response did not. | Hold the tray in view longer. |
| They know what to do but blame the grip. | Execution is hiding the answer. | Try a bigger target or two taps. Keep the answer. |
| A spectator laughs; the player wants out. | A clip is working at the player's expense. | Shorten the setback. Give back an interception. |
| They clear it and ask for another turn. | There may be a skill worth mastering. | Let them demonstrate a different rescue. |

### A decision, not a score

Later, compare the same approach with and without the tray. Ask first-time players to order the rooms by effort. If 08–12 feel harder than the sewer pair, remove a demand rather than making the crest crueler. If nobody understands the final handoff, replay the opening pose, not a paragraph of instructions. These are review questions, not test results.

[Back to the design desk](../README.md) · [Check sources and credits](../07-sources/README.md)
