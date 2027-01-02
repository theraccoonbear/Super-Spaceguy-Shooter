# The narrator faces

While the voice reads a crawl, a small 32x32 face shows in a corner of the screen: its eyes blink and its mouth follows the speech. Each face is a **character**, built from a few PNG layers in its own folder, `assets/narrators/<id>/`. Replace the PNGs and rebuild: no code changes are needed. Two characters ship as placeholders: `narrator` (a grey monitor with cyan LED eyes, bottom right) and `pilot` (an orange helmet around a face, bottom left). **The faces ship off**: nothing shows in normal play. `--narrator-dev` turns them on for a run (see below), or set `enabled=1` in `assets/config/narrator.ini` and rebuild.

## The layers

Each character folder holds these files:

| File | Required | Cells | What it holds |
|---|---|---|---|
| `base.png` | yes | 1 (32x32) | The blank face: head, outline, everything that never moves. No eyes, no mouth. |
| `eyes.png` | yes | 1 to 3 in a row (up to 96x32) | The eyes, one state per cell (below). |
| `mouth.png` | yes | 5 to 7 in a row (160x32 to 224x32) | The mouth, one shape per cell (below). |
| `overlay.png` | no | 1 (32x32) | Drawn last, over everything: a glass sheen, scanlines, a visor tint. Usually see-through. |

**The full-canvas rule.** Every cell of every layer is a **full 32x32 transparent canvas**, the same size as the base. Draw the eyes and the mouth *in place*, where they sit on the face, and leave the rest of the cell transparent. The game stacks the cells exactly on top of each other, so there are no offsets or anchors to set. The easiest way to work: draw the whole face in one file with a layer per part, then export each part's layer as its own PNG (a strip of cells for eyes and mouth).

- **Cell size.** 32x32. The game takes the cell size from `base.png`'s height; every layer must be as tall as the base, and the base and overlay must be one square cell. If the sizes don't agree (or a required file is missing, or `mouth.png` has fewer than 5 cells), the game prints a warning, `NARRATOR WARNING: assets/narrators/<id>/: ...`, to the terminal it was started from (on Windows, with `--debug`) and draws a plain built-in face for that character.
- **Strips.** Cells run left to right with no gaps or borders. The game counts them from the width (width / height); a part cell at the right and cells past the eighth are ignored.
- **PNG with alpha**, 32-bit colour, no palette limit. Transparent pixels show what is under them: the layers below, or the crawl behind the face. Partial alpha is fine in every layer. The face sits in a thin see-through panel frame, 2 px outside the cell, so it doesn't need its own border.
- **The overlay** is drawn over the eyes and mouth too, so keep it light (alpha 40 to 90 for scanlines or a sheen). The face is put together first and faded in and out as one picture, so a see-through overlay never shows the layers under it while the face fades.
- Drawn at whole-number sizes only (see [Size and position](#size-and-position)), nearest neighbour: paint it at 32x32, pixel for pixel.

### Eyes

| Cell | Name | Required | Used for |
|---|---|---|---|
| 0 | OPEN | yes | Always, except during a blink |
| 1 | HALF | no | Blinks: the first and last frame |
| 2 | CLOSED | no | Blinks: the middle two frames |

Every face blinks on its own fixed schedule, speaking or not: once every 150 frames (2.5 seconds), over 4 frames, HALF, CLOSED, CLOSED, HALF. Two faces on screen never blink together. **Missing cells:** without CLOSED the blink is HALF for all 4 frames; with only OPEN the eyes never blink. Cells after CLOSED are reserved for later (looking left and right) and are not drawn yet.

### Mouth

| Cell | Name | Required | What it shows | Used for | Example words (the cell's sound in capitals) |
|---|---|---|---|---|---|
| 0 | IDLE | yes | Mouth closed, neutral | Not speaking: before a line, after it, and while the other character speaks | (silence) |
| 1 | CLOSED | yes | Lips together | M B P, and short silences inside a line | Mother, Bay, sloP |
| 2 | NARROW | yes | Slightly open, teeth showing, an "ee" | Most consonants (T D N NG S Z SH ZH CH J K G H Y TH DH) and the close front vowels EE, IH, AY-as-in-"day" | Tea, Dog, Sea, sHip, CHain, Key, Go, Hat, Yes, THin, THis, sEE, sIt, dAY |
| 3 | OPEN | yes | Wide open | The open vowels AA AE AH AY AW EH ER | fAther, cAt, cUt, mY, nOW, bEd, hER |
| 4 | ROUND | yes | Pursed, an "oo" | OW UW UH AO OY and W | gO, fOOd, bOOk, lAW, bOY, Way |
| 5 | FV | no | Lower lip under the upper teeth | F V | Fire, Void |
| 6 | L | no | Tongue tip up behind the teeth | L R | Light, Run |
| 7 | (spare) | no | Not used | | |

**Missing optional cells.** Without cell 5, F and V use NARROW. Without cell 6, L uses NARROW and R uses ROUND. Because cells are counted from the left, a strip can't have cell 6 without cell 5: stop at 5, 6 or 7 cells. Blinking is the eyes' job, so no mouth cell is used for it.

### Every synth sound

The voice is a phoneme synthesizer with 40 sounds (`src/audio/speech.bas`, ARPAbet names). Stress (the 0, 1 and 2 on dictionary vowels) does not change the cell.

| Mouth cell | Sounds |
|---|---|
| 1 CLOSED | M B P, SIL (a pause inside a line) |
| 2 NARROW | T D N NG S Z SH ZH CH JH K G HH Y TH DH, IY IH EY |
| 3 OPEN | AA AE AH AY AW EH ER |
| 4 ROUND | OW UW UH AO OY W |
| 5 FV | F V |
| 6 L | L R |

## Size and position

`assets/config/narrator.ini` (embedded at build time; see [config files](config-files.md)) sets where the faces sit and how big they are. A bad value prints a `NARRATOR WARNING` and the default is used.

| Key | Values | Default | What it does |
|---|---|---|---|
| `enabled` | 0 or 1 | 0 | Master switch: 0 shows no faces and the crawl does no narrator work per frame; 1 shows them (rebuild after changing). `--narrator-dev` shows them regardless |
| `scale` | 1, 2 or 3 | 1 | Whole-number zoom: a 32 px face draws at 32, 64 or 96 px, nearest neighbour. A fraction (`1.5`) is rounded to the nearest whole number, with a warning; anything outside 1 to 3 is clamped |
| `corner` | `bottom_right`, `bottom_left`, `top_right`, `top_left` | `bottom_right` | The corner a face sits in (its screen slot) |
| `margin` | 2 to 100 | 4 | Pixels from the corner's two screen edges to the face; the 2 px frame sits inside this gap |
| `listener` | `hide`, `show` | `hide` | With two characters taking turns: `show` keeps one that has spoken on screen (mouth at IDLE, still blinking) while the other speaks, if they sit in different corners; `hide` shows only the speaker |
| `<id>.scale` | as `scale` | `scale` | That character's own scale |
| `<id>.corner` | as `corner` | `corner` | That character's own corner. The shipped file has `pilot.corner=bottom_left` |

At the defaults the face is at x 284-315, y 204-235 (bottom right) or x 4-35, y 204-235 (bottom left), each in a frame 2 px larger. The crawl text is centred and at most 34 characters (272 px) wide, x 24 to 295: a bottom face covers the last (or first) 1.5 characters of a full-width line and none of a line under 32 characters. Both bottom corners clear the fast-forward hint (x 83-236). The top left corner is where `--speech-dev` draws its readout, so avoid it when using that flag. A face is drawn over the crawl's bottom fade band, so the band never dims it.

## How it behaves

- A face fades in over 10 frames when the voice starts and stays while the crawl is read, through the short gaps between paragraphs. About 1.5 seconds after the voice stops, it fades out.
- One character speaks at a time and only the speaker's mouth moves. A crawl is read by `narrator` (the first character in the manifest).
- **Speaker change.** When the speaker changes, the old face fades out while the new one fades in, over the same 10 frames: a crossfade. In different corners this reads as the other character taking the line; in the same corner the two faces dissolve into each other in place. A crossfade was chosen over a swap because the new speaker's mouth is visible from its first sound (fading out first and then in would hide about 10 frames of speech), and over a hard cut because a cut in the corner of the eye reads as a glitch. With `listener=show` and different corners, both faces stay up and the switch is just the mouth moving over.
- With narration off in the settings, or on a crawl that is never narrated (the credits), no face shows.
- The mouth follows the game's speech clock, so a held fast-forward makes it move faster with the voice. The blinks and fades count the narrator's own frames, so screenshots and the scripted playthrough are the same on every run.

## Dropping in new art

1. Draw the layers at 32x32 and save them over the files in `assets/narrators/narrator/` (or `pilot/`): `base.png`, `eyes.png`, `mouth.png`, and `overlay.png` if the character has one.
2. Rebuild: `tools/dev build` (or `./tools/buildqb sss.bas` with a native QB64-PE). The PNGs are embedded into the game at build time.
3. Look at it:
   - `tools/dev run --scene crawl:stage1` plays the chapter 1 crawl with no face (the shipped default); set `enabled=1` in the ini and rebuild to see the `narrator` face alone (narration must be on in Settings).
   - `tools/dev run --narrator-dev --scene crawl:stage1` turns the faces on and plays it with the paragraphs read in turn by each character (`narrator`, `pilot`, `narrator`, ...): the way to see the second character and a speaker switch.
   - `tools/dev run --crawls` lists every crawl; ENTER plays one, and ←/→ picks the narration speed for the session. Add `--narrator-dev` to alternate the speakers there too.
4. The render tests take screenshots of the faces: `tests/render/scenes/crawl.txt` (the shipped default: no face) and `tests/render/scenes/narrator_dialogue.txt` (a speaker switch). New art changes them: re-bless with `tools/dev render --update crawl narrator_dialogue` and look at the new `tests/render/golden/crawl-*.png` and `narrator_dialogue-*.png` (see [testing](testing.md#render-tests)).

Adding or removing optional cells (HALF, CLOSED, FV, L) needs no code change either. Adding or removing a character's `overlay.png` does: its `$EMBED` line in `sss.bas` and its `NAR_LoadChar` line (see [Adding a character](#adding-a-character)), since the build fails on an embedded file that isn't there.

## Adding a character

The set of characters is fixed when the game is built (the PNGs are embedded), so a new one takes three small edits:

1. Make a folder `assets/narrators/<id>/` with `base.png`, `eyes.png`, `mouth.png` and, if wanted, `overlay.png`. The id is lowercase letters and digits (no underscores or spaces): it is the folder name, the key prefix in the ini, and part of the embed handles.
2. In `sss.bas`, next to the other `NAR...` lines, embed each file, the handle being `NAR` + the id in capitals + the layer:
   ```
   $EMBED:'assets/narrators/<id>/base.png':'NAR<ID>BASE'
   $EMBED:'assets/narrators/<id>/eyes.png':'NAR<ID>EYES'
   $EMBED:'assets/narrators/<id>/mouth.png':'NAR<ID>MOUTH'
   $EMBED:'assets/narrators/<id>/overlay.png':'NAR<ID>OVERLAY'
   ```
   Leave out the overlay line if there is no overlay.
3. In `NAR_LoadChars` (`src/2d/narrator.bas`, the character manifest), add one line, with `""` in place of the overlay when there is none:
   ```
   NAR_LoadChar "<id>", _Embedded$("NAR<ID>BASE"), _Embedded$("NAR<ID>EYES"), _Embedded$("NAR<ID>MOUTH"), _Embedded$("NAR<ID>OVERLAY")
   ```
   The order of these lines is the order `--narrator-dev` takes turns in; the first one reads the crawls. Up to 4 characters.
4. Optionally give it its own `<id>.corner` and `<id>.scale` in `assets/config/narrator.ini`.

Code picks a speaker with `NAR_Speaker "<id>"` (see [Code](#code)).

## The cantinas

Each planet's cantina is a **venue**: a `[section]` of `assets/config/venues.ini` and a folder of PNGs with the same name, `assets/cantina/<venue>/`. The section says who is there and where they stand, and names the band, the song and the lines. The shipped venues are `oilspell`, the default (planets 1, 3 and 5), and `sansan`, Screamin' San-San & the Pads (planets 2 and 4, #637): the same room with another band in its close-up. It is not a narrator character: no face frame, always on.

**Every picture is optional.** A piece with no file is drawn by the game's own code, stretched to the size set for it, so files can arrive one at a time. Add, replace or delete PNGs and rebuild; there is nothing to register. The game never scales a file: it must be exactly the size below, or the game prints a `CANTINA WARNING` to the terminal it was started from (on Windows, with `--debug`), draws the built-in art, and `cantina_mouth_test` fails.

### The pictures

PNG, 32-bit with alpha; clear pixels show what is behind. A sheet is one row of equal cells, left to right, with no gaps. File names are small letters and digits.

| File | Shipped size | Cells | Notes |
|---|---|---|---|
| `room.png` | 320x240 | 1 | The room without its people, counter and table. Where it is clear, the moving lights show (`lights=`). It includes the CANTINA and EXIT signs. y 176 and below is under the text panel |
| `drums.png`, `guitar.png`, `bass.png` | 96x64 | 2 of 48x64 | One per band member: the poses in the order they play, in time with the song |
| `leader.png` | 96x64 | 2 of 48x64 | The singer. **No mouth** in either pose, and his head in the same place in both. The first cell is held while he speaks |
| `mouth.png` | 60x12 to 84x12 | 5 to 7 of 12x12 | [The singer's mouth](#the-singers-mouth) |
| `bar/cook.png` | 144x64 | 3 of 48x64 | The cook, in the folder `bar`: he is the same in every venue. Calm, pleased, cross. In the room (the counter covers his lower part), and in a kitchen without a painted picture |
| `guest1.png` to `guest3.png` | 64x52 | 2 of 32x52 | The patrons, seen from behind: head up, head nodding |
| `bar.png` | 176x24 | 1 | The counter, drawn over the cook |
| `table.png` | 131x16 | 1 | Drawn under the patrons |
| `kitchen.png` | 320x240 | 1 | [The kitchen](#the-kitchen) of the dish shift: wall, belt, wash station and the streak's board. The shipped one is in the folder `bar`, for every venue without its own |
| `plates.png` | 128x32 | 4 of 32x32 | Crusty, bubbly, clean, broken; each centred |
| `street.png` | 320x240 | 1 | The delivery ride's dock (#624), seen from above. It scrolls down and repeats, so its top row must meet its bottom row. The road is x 44 to 276; y 0 to 17 is under the strip. With a file, the built-in street's signs, crates, dock workers and floor paint are not drawn |
| `bike.png` | 120x32 | 5 of 24x32 | The player from above, facing up: two pedalling poses, leaning left, leaning right, crashed |
| `forklift.png` | 64x28 | 2 of 32x28 | Driving left, driving right |
| `tug.png`, `cart.png` | 24x26, 24x24 | 1 | The baggage train, going up: one tug, two carts behind it |
| `slick.png` | 48x20 | 1 | Oil on the floor |
| `picket.png` | 40x28 | 2 of 20x28 | One of the picket line; the two poses take turns |
| `customer.png` | 144x64 | 3 of 48x64 | Waiting, pleased (4 or 5 stars), cross (1 or 2) |
| `food.png` | 24x12 | 2 of 12x12 | An item of the bag; the same one lost |
| `closeup.png` and others | 320x240 | 1 | [The band's close-up](#the-bands-close-up). Without it there is none |

`room`, `kitchen`, `plates` and the ride's pictures (`street` to `food`) have fixed sizes, because the screen, the belt and the ride's rules do. Every other size is a setting: to paint the drummer at 96x128, change his line in `venues.ini` to that size and supply a 192x128 sheet. A character can be 12x12 to 320x240 px a cell, with 1 to 8 poses.

The game itself nods each band member 1 or 2 px on the beat, bobs the cook by 1 px and fades the lights; the art needs none of that. Nothing in the room may flash, for photosensitive players.

### Places and settings

All in `assets/config/venues.ini`, in px from the top left of the 320x240 room; the comments there cover every key.

- **A character:** `name=x,y,width,height,poses,poses a beat,beats late`. x,y is the top left corner of a cell. `drums=59,39,48,64,2,2,0` changes pose twice a beat.
- **Who is there:** `stage=` lists the band, back to front, with `banner` (the board over the stage) in its place among them; `patrons=` lists the patrons. Up to 8 of each, or `none`. The name is the file's name. The cook is not one of them: he is the same replicant on every planet, and his name is `cook_name` in `assets/gamevalues.ini`.
- **`sign=`** is what the board over the stage says, at most 13 characters; it is as wide as its text. Shipped: `LIVE MUSIC!`, on every planet whose venue doesn't set its own. The room never names the band: the logo in its close-up does, and the singer's lines. Without a close-up those lines are said in the room, so keep the name out of the first one.
- **`singer=`** is the member whose mouth moves, or `none`; **`mouth=x,y,cell`** is where on his cell.
- **`cook=x,y,width,height`**, and **`cook_shift=x,y`** for his corner in the kitchen: move it when his size changes.
- **`bar=`, `table=`, `lights=`** are `x,y,width,height` or `none`. **`banner=`, `board=`** place the board over the stage and the job board's paper, and the four **`_spot=`** lines are the yellow brackets: change these when a new `room.png` moves things. The brackets and their arrows pulse (`spot_frames`, `spot_breathe`, `spot_nudge` in `gigs.ini`); within 5 px of a screen edge the arrow on that side moves less.

### The singer's mouth

It follows his lines with the narrator's table.

- **Cells:** 5 to 7 square cells in a row, in the [Mouth](#mouth) order: IDLE, CLOSED, NARROW, OPEN, ROUND, then the optional FV and L, with the same fallbacks. They are cut close to the mouth; they are not full-sprite canvases.
- **Cell size and place:** `mouth=x,y,cell` (shipped: `18,20,12`), the cell's top left corner on his sprite and its size, 12 px or more. The strip must be exactly that tall and the cell must stay inside the sprite.
- **When it moves:** only while he is the one speaking. It shows IDLE before and after his line, while the cook speaks and while the menu is up.

### The band's close-up

A full-screen picture of the stage. A venue has one when `closeup.png` is in its folder: ENTER at the stage then opens it, instead of the singer talking in the room. The other files are optional.

| File | Size | Notes |
|---|---|---|
| `closeup.png` | 320x240 | The whole picture. **Whoever speaks has no mouth.** y 199 and below is under the text panel, which is see-through |
| `closeuplogo.png` | up to 320x240 | The band's logo, clear around the letters, with a dark outline so that it reads on any stage. It grows out of the middle, holds for about a second and leaves by the top. The stage dims behind it, and the singer waits for it |
| `closeupmouth1.png` to `closeupmouth4.png` | 5 to 7 square cells | One per speaker: his mouth, in the order of [The singer's mouth](#the-singers-mouth), each cell clear around the mouth. A speaker without the file has the built-in mouths |
| `closeuppatrons.png` | 320x240 | The patrons who nod, each cut out and at his place on the picture, everything else clear |

A file that doesn't fit gives a `CANTINA WARNING` and is left out; when it is `closeup.png`, ENTER at the stage does what it does without a close-up.

The settings are places on that picture, in the venue's section. **Unlike the others they are not taken from the default venue:** one that is left out means none.

- **`closeup_speaker1=` to `closeup_speaker4=x,y,cell,name,voice`**: who speaks. The mouth cell's top left corner on the picture, its size (12 px or more), his name on the panel, at most 15 characters (without one it is `singer_name`), and his [voice](#the-voices). Number 1 is the singer of the room, so the venue needs a `singer=`.
- **`closeup_says=1,2,2,1`**: whose each of the `singer_lines` is, in the order of the blocks in `gametext.txt`; a list shorter than the lines goes round again, so `1,2` takes turns. Left out, every line is number 1's. Only the mouth of the one speaking moves.
- **`closeup_light1=` to `closeup_light4=lamp x,lamp y,end x,end y,half width,red,green,blue`**: a soft beam the game adds over the picture, from the lamp down to where it ends, that wide there. The lights take turns: each swells and fades over two beats of the song, a beat after the one before, so the stage as a whole stays about as bright. Keep it that way: nothing here may flash, for photosensitive players.
- **`closeup_patron1=` to `closeup_patron8=x,y,width,height,beats late`**: a rectangle of `closeuppatrons.png` that sinks up to 2 px on each beat. Cut out only the head, leave the rest of the figure in `closeup.png`, and paint the background over the top 2 px of the head there, since the nod uncovers them. It can be anybody's head but a speaker's: in `sansan` it is the bassist's. The rectangles must not share a cut-out.

ENTER says the next line, and after the last line goes back to the room; ESC and pad B go back at any time. The room is as it was, at the stage, and the song plays on.

### The voices

A cantina speaker can have one of the voices of `assets/config/speech.ini`, `voice.<id>` (the synth's pitch, higher or lower; [README-speech.md](../src/sys/README-speech.md)). Shipped: `oilspell`, `stan` and `sansan`. Anybody without one has the default voice.

- **The band:** the fifth part of `closeup_speakerN=x,y,cell,name,voice`; leave the name empty to keep `singer_name`, as in `54,86,12,,oilspell`. Number 1's is also the voice of the singer in the room, so it works without a close-up. A venue that leaves it out has the default voice, not the default venue's.
- **The cook:** the same on `closeup_speaker1=` of `[bar]`. He has none.
- **The delivery's customer:** `customer_voice=`. Nobody has one yet.

In a line, an `&` is spoken as "and", and a name with a hyphen as two words. A word the dictionary doesn't have goes into `assets/custom_words.txt`.

### The bar's close-up

ENTER at the bar opens a full-screen picture of the cook, made like a band's close-up and the same in every venue. Its folder is `assets/cantina/bar/` and its settings, with all the cook's lines, are the section `[bar]` of `venues.ini`; neither is a venue, and no venue can have that name. It has `closeup.png` and `closeupmouth1.png` as above (here the cell holds the mustache too, and clear cells show the picture's own), and:

| File | Size | Notes |
|---|---|---|
| `closeupeyes.png` | 3 square cells across, one row per eye | Open, half closed, closed. A clear cell shows the picture's own eye |

- **`closeup_eye1=` to `closeup_eye4=x,y,frames early`**: where each row goes, and how many frames before the usual moment that eye blinks, so that they are not quite together.
- **`closeup_sign=left,top,right,bottom`**: a lit sign. The game darkens it slowly and lets it come back, with a deeper dip, under a second long and eased both ways, about twice a minute. It must never flash.

A band's close-up can have eyes and a sign too. y 149 and below is under the list of jobs, so keep a face above it.

He greets on every visit. ENTER opens the list of jobs over the picture, or, with none left, says his next line; JUST TALK in the list says it too. ESC and pad B close the list, then go back to the room. A line has one or two rows of at most 37 characters, a row to a line of its block in `gametext.txt`.

### The kitchen

The dish shift's picture is `bar/kitchen.png`, 320x240, for every venue; a venue with a `kitchen.png` of its own uses that. The game draws the plates, their piles, arrows and verdicts, the job boxes, the score bar and the streak over it, so the painted parts have fixed places: the belt's top at y 162 from the left edge to x 204, with its wheels' middles at y 172; the wash station's opening from x 136 to 184, down to the belt, under the tap; the streak's board with its middle at 264,48; the floor for the clean plates from x 214; and the job boxes from y 184. The game moves the belt's links and turns its wheels, and lights the opening while the plate in it can be handled. Without the picture it draws a kitchen of its own.

The cook stands behind the belt. His pictures are in `bar` too:

| File | Size | Notes |
|---|---|---|
| `kitchencook.png` | up to 320x240 (shipped: 80x109) | Him from the waist up, cut from `closeup.png`, clear around him. The belt covers what is below its top |
| `kitcheneyes.png` | 3 square cells across, one row per eye | Looking left, looking right, wide open |
| `kitchenmouth.png` | the cells of `closeupmouth1.png` and 2 more | The same mouths, with nothing beside his face, then the mustache low, and high |

**`kitchen_cook=x,y,cut x,cut y`** in `[bar]` is his corner on the screen, then the corner on `closeup.png` he was cut from. His eyes are the ones of the close-up; eyes and mouths have the same places relative to him. The plates pass in front of his chest: keep his face above y 131.

He speaks when the belt speeds up, about a broken plate at most every six seconds, at 5, 10, 20, ... clean plates in a row, and after nine seconds without a remark. The lines are the blocks named by `praise_lines`, `broken_lines`, `faster_lines` and `watching_lines`: one or two rows of at most 22 characters, drawn at random without repeats. Only a faster belt cuts a line off.

### Look at it

```
tools/dev run --scene cantina:oilspell    # a venue by name, whichever planet has it
tools/dev run --scene closeup:oilspell    # the close-up of its band
tools/dev run --scene closeup:sansan      # the other band's
tools/dev run --scene closeup:bar         # the cook's close-up
tools/dev run --scene dishes:oilspell     # its kitchen, in the dish shift
tools/dev run --scene ride:oilspell       # its street, in the delivery ride
tools/dev run --scene cantina2            # whatever venue planet 2 has
```

ENTER at the stage says the singer's next line; LEFT and RIGHT go to the bar and the board; ENTER at the bar opens the cook's close-up. New art for `oilspell` changes the render goldens: `tools/dev render --update cantina cantina_shift cantina_bar cantina_closeup closeup closeup_bar dishes dishes_idle ride ride_idle`. For `sansan`: `closeup_sansan`, and `dock_cantina` for its room.

### A venue for another planet

1. In `assets/config/venues.ini`, add a section, say `[moonbar]`. A key it leaves out has the default venue's value, so start with what differs; to have nobody, say `none`.
2. Under `[planets]`, add `planet3=moonbar` (or change the line that is there: the first of two counts). N is the planet's number, and the dock's: dock 3 is at `planet3` of `assets/gamevalues.ini`. Planets 1 to 5 have docks.
3. Put its PNGs in `assets/cantina/moonbar/`. Pictures are not taken from another venue's folder: a piece with no file here has the built-in art.
4. If it has its own band name, add a key to `assets/gamevalues.ini`, name that key in `band=`, and use it in at least one line as `{{key}}`. If it has its own lines, add numbered blocks to `assets/gametext.txt` (`moonbar_singer1`, `moonbar_singer2`, at most 37 characters each) and name them without the number: `singer_lines=moonbar_singer`. Then run `bash tools/bake_speech_dict`.
5. If it has its own song, add the `CUE` to `assets/music.mus` and name it in `cue=`.
6. For a close-up of its band, add `closeup.png` (and the logo, mouths and patrons, if any) to its folder and the `closeup_*` lines that go with it to its section, as in [The band's close-up](#the-bands-close-up). Look at it with `--scene closeup:moonbar`.
7. `tools/dev build`, look at it with `--scene cantina:moonbar`, and commit `src/state/venueart.bas` with the pictures.

`src/state/venueart.bas` is the list of the PNGs for the compiler, which can only embed files that exist. `tools/bake_venue_art` writes it; the game build runs that, and the test suite fails when the committed list is out of date.

The code is `src/state/venuelogic.bas` (the settings), `cantinaart.bas` (files or built-in art), `cantinaroom.bas` (drawing), `cantinaclose.bas` (the close-up) and `cantinamouth.bas`.

## Drawing at 32 px

- The face is tiny: everything reads by silhouette, not detail. Use a few strong, flat colours with a darker outline, and test at 1:1 in the game, not zoomed in an editor.
- Keep the base busy enough to be recognisable on its own (head shape, helmet, antenna, hair) and leave the eye and mouth areas plain, so the layers on top read cleanly.
- **Eyes:** 3 to 5 px wide each. HALF covers the top half (a lid line over the lower half of the eye); CLOSED is a 1 px line where the bottom of the open eye was, so the blink closes downwards.
- **Mouth:** roughly a 12x10 px area. Each shape shows for only a frame or two, so give every cell a different outline:
  - CLOSED: a short, thick bar, lips pressed;
  - NARROW: a wide, low slot (3 to 4 px tall);
  - OPEN: the tallest shape (8 to 10 px);
  - ROUND: a small ring, narrower than the others;
  - FV: teeth over a thick lower lip, no dark gap below;
  - L: open, with the tongue raised to the teeth;
  - IDLE: a 1 px line (or a small smile).
- Teeth and tongue as single rows or small blocks read better than shading. Keep the mouth's centre in the same place in every cell; a jump looks like the head moving.
- A mouth or eye cell only has to cover what changes: anything it leaves transparent shows the base.

The placeholders are generated by `tools/make_narrator_placeholder.bas`; see the comment at its top to regenerate them.

## Code

- `src/2d/narratorlogic.bas`: the characters and their settings (`NAR_AddChar%`, `NAR_Config`), the speaker (`NAR_Speaker`), the mouth table (`NAR_MouthOf%`, `NAR_MouthCell%`), the blink schedule (`NAR_EyeCell%`), the layer size check (`NAR_LayerCheck$`), the slot table (`NAR_SlotX%` / `NAR_SlotY%`), and the show, fade and tail state (`NAR_Show`, `NAR_Hide`, `NAR_Step`). Unit-tested by `tests/narrator_test.bas`.
- `src/2d/narrator.bas`: the character manifest (`NAR_LoadChars`), `NAR_Load` and `NAR_Draw`. Each frame a shown face is composed into a 32x32 scratch image (base, eyes, mouth, overlay), its alpha scaled for the fade while it fades, and drawn once with `_PutImage`.
- `SPK_CurPhone%` in `src/audio/speech.bas`: the sound being spoken on the game-time speech clock, the same clock the crawl's word highlight reads. Nothing reads the audio output or `TIMER`.
- Only the crawl shows the faces for now (`NAR_CTX_CRAWL`); the dock, in-game lines and the tutorial are later phases of #500. Nothing in the game text picks a speaker yet: `--narrator-dev` alternates them per paragraph as a stand-in.
