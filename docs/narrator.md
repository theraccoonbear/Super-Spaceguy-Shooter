# The narrator sprite

While the voice reads a crawl, a small 32x32 face shows in the bottom right corner of the screen and its mouth follows the speech. The art is one PNG, `assets/narrator.png`. Replace that file and rebuild: no code changes are needed.

## The sheet

- A horizontal strip of **32x32 cells**, left to right, with no gaps or borders: 32 px tall and 32 px wide per cell (8 cells = 256x32).
- The cell size comes from the image height: cells are square, as wide as the image is tall, and the game counts them from the width (width / height). Extra cells past the eighth, and a part cell at the right, are ignored. 32 is the documented size; another square size (a 512x64 strip of 64x64 cells, say) also works and is drawn at that size, still in the bottom right corner.
- **PNG with alpha.** Transparent pixels show the crawl behind the face. Partial alpha is fine. The face sits in a thin see-through panel frame (2 px larger than the cell on each side), so it does not need its own border.
- Drawn 1:1, never scaled: paint it at the size it shows.
- 32-bit colour, no palette limit.

| Cell | Name | Required | What it shows | Used for | Example words (the cell's sound in capitals) |
|---|---|---|---|---|---|
| 0 | IDLE | yes | Mouth closed, neutral face | Not speaking: the face before a line starts and for a moment after it ends | (silence) |
| 1 | CLOSED | yes | Lips together | M B P, and short silences inside a line | Mother, Bay, sloP |
| 2 | NARROW | yes | Slightly open, teeth showing, an "ee" | Most consonants (T D N NG S Z SH ZH CH J K G H Y TH DH) and the close front vowels EE, IH, AY-as-in-"day" | Tea, Dog, Sea, sHip, CHain, Key, Go, Hat, Yes, THin, THis, sEE, sIt, dAY |
| 3 | OPEN | yes | Wide open | The open vowels AA AE AH AY AW EH ER | fAther, cAt, cUt, mY, nOW, bEd, hER |
| 4 | ROUND | yes | Pursed, an "oo" | OW UW UH AO OY and W | gO, fOOd, bOOk, lAW, bOY, Way |
| 5 | FV | no | Lower lip under the upper teeth | F V | Fire, Void |
| 6 | L | no | Tongue tip up behind the teeth | L R | Light, Run |
| 7 | BLINK | no | The IDLE face with the eyes or lights closed or flickered | Now and then while idle (5 frames in every 80) | (silence) |

**Missing optional cells.** Without cell 5, F and V use NARROW. Without cell 6, L uses NARROW and R uses ROUND. Without cell 7, the face never blinks. Because cells are counted from the left, a sheet can't have cell 7 without cells 5 and 6: give it all 8, or stop at 5, 6 or 7.

**Too few cells.** With fewer than 5 cells (an image less than 5 times as wide as it is tall, or one that does not load), the game prints a warning, `NARRATOR WARNING: ...`, to the terminal it was started from (on Windows, with `--debug`), and draws a plain built-in 32x32 face instead.

### Drawing mouths at 32 px

- The mouth gets roughly a 12x10 px area. Each shape changes for only a frame or two, so it reads by its outline, not its detail.
- Give every mouth cell a different silhouette, and keep everything else (head, eyes, outline) identical across cells so only the mouth moves:
  - CLOSED: a short, thick bar, lips pressed;
  - NARROW: a wide, low slot (3 to 4 px tall);
  - OPEN: the tallest shape (8 to 10 px);
  - ROUND: a small ring, narrower than the others;
  - FV: teeth over a thick lower lip, no dark gap below;
  - L: open, with the tongue raised to the teeth;
  - IDLE and BLINK: a 1 px line.
- Use one or two strong colours for the mouth against a dark face. Teeth and tongue as single rows or small blocks read better than shading.
- Keep the mouth in the same place in every cell; a jump between cells looks like the head moving.
- Check it at 1:1 in the game, not zoomed in an editor.

### Every synth sound

The voice is a phoneme synthesizer with 40 sounds (`src/audio/speech.bas`, ARPAbet names). Stress (the 0, 1 and 2 on dictionary vowels) does not change the cell.

| Cell | Sounds |
|---|---|
| 1 CLOSED | M B P, SIL (a pause inside a line) |
| 2 NARROW | T D N NG S Z SH ZH CH JH K G HH Y TH DH, IY IH EY |
| 3 OPEN | AA AE AH AY AW EH ER |
| 4 ROUND | OW UW UH AO OY W |
| 5 FV | F V |
| 6 L | L R |

## How it behaves

- It fades in over 10 frames when the voice starts and stays while the crawl is read, through the short gaps between paragraphs. About 1.5 seconds after the voice stops, it fades out.
- With narration off in the settings, or on a crawl that is never narrated (the credits), it doesn't show.
- The mouth follows the game's speech clock, so a held fast-forward makes it move faster with the voice.
- At 32x32 it sits at 284,204 to 315,235, 4 px in from the right and bottom edges, in a panel frame 2 px larger on each side. The crawl text is centred and at most 34 characters (272 px) wide, ending at x 295: the face covers the last 1.5 characters of a full-width line and none of a line under 32 characters. It is drawn over the bottom fade band, so the band does not dim it.

## Dropping in a new sheet

1. Save the art as `assets/narrator.png` (replace the placeholder).
2. Rebuild: `tools/dev build` (or `./tools/buildqb sss.bas` with a native QB64-PE). The PNG is embedded into the game at build time.
3. Look at it: `tools/dev run --scene crawl:stage1` plays the chapter 1 crawl with narration (narration must be on in Settings). `tools/dev run --crawls` lists every crawl; ENTER plays one, and ←/→ picks the narration speed for the session.
4. The render test `tests/render/scenes/crawl.txt` takes screenshots of the crawl with the face. New art changes them: re-bless with `tools/dev render --update crawl` and look at the new `tests/render/golden/crawl-*.png` (see [testing](testing.md#render-tests)).

The placeholder is generated by `tools/make_narrator_placeholder.bas` (a plain machine face); see the comment at its top to regenerate it.

## Code

- `src/2d/narratorlogic.bas`: the cell table (`NAR_MouthOf%`), the idle and blink choice (`NAR_CellFor%`), the per-context position (`NAR_CtxX%` / `NAR_CtxY%`), and the show, fade and tail state (`NAR_Show`, `NAR_Hide`, `NAR_Step`). Unit-tested by `tests/narrator_test.bas`.
- `src/2d/narrator.bas`: `NAR_Load` (the sheet and its fade levels) and `NAR_Draw`.
- `SPK_CurPhone%` in `src/audio/speech.bas`: the sound being spoken on the game-time speech clock, the same clock the crawl's word highlight reads. Nothing reads the audio output or `TIMER`, so screenshots and the scripted playthrough are the same on every run.
- Only the crawl shows the narrator for now (`NAR_CTX_CRAWL`); the dock, in-game lines and the tutorial are later phases of #500.
