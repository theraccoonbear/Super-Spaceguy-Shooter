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

## The cantina singer's mouth

The band leader in the cantina's room (`--scene cantina`, #538) has a mouth strip too, and it follows his lines with the same table. It is not a narrator character: no face frame, no eyes, always on, and the `enabled` switch does not touch it.

- **File:** `assets/cantina/leader_mouth.png`. Replace it and rebuild; the build needs the file to exist.
- **Cells:** 5 to 7 square cells in a row, left to right with no gaps, in the [Mouth](#mouth) order: IDLE, CLOSED, NARROW, OPEN, ROUND, then the optional FV and L, with the same fallbacks.
- **Cell size:** `leader_mouth_cell` in `assets/config/gigs.ini`, 12 to 48 px (shipped: 12, so the strip is 60x12 to 84x12). The strip must be exactly that tall. These cells are cut close to the mouth; they are not full-sprite canvases.
- **Anchor:** `leader_mouth_x` and `leader_mouth_y` in the same file (shipped: 18, 20): where a cell's top left corner goes on his 48x64 sprite, in px from the sprite's top left. The cell must stay inside the sprite.
- **Transparency:** PNG with alpha. Clear pixels show the sprite under them.
- **The sprite under it must have no mouth of its own**, in either pose, and his head must stay in the same place in both: one anchor serves both.
- **When it moves:** only while he is the one speaking. It shows IDLE before and after his line, while the cook speaks and while the menu is up.
- **A strip that doesn't fit** (another height, fewer than 5 cells, unreadable) prints a `CANTINA WARNING` and plain built-in mouths are drawn; `cantina_mouth_test` then fails.
- **Look at it:** `tools/dev run --scene cantina`; ENTER at the stage says his next line. New art changes the `cantina` render goldens: `tools/dev render --update cantina cantina_shift`.

The code is `src/state/cantinamouth.bas`.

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
