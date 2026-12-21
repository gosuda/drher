# Screen and history

[Plan](README.md) · [Evidence](experiments.md)

Reviewed [drher 5282631](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/README.md) and the pinned [Ghostty implementation](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/PageList.zig) by source comparison. The [current probe](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tools/ghostty-probe/build.zig#L7-L13) disables Kitty graphics. For S1 through S3, run both implementations at identical cell metrics in a graphics-enabled build before changing the formulas.

## S1 Preserve image anchors through resize

**P2 · Source**

Ghostty [tracks an independent pin for each ordinary placement](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/kitty/graphics_exec.zig#L307-L323). It [stops trimming at a pinned row](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/PageList.zig#L3537-L3560) and [clamps the column of every pin when blanking a redrawable prompt](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/PageList.zig#L2044-L2057). Two drher paths skip that information. Use this one-pixel red image for both checks. Escape sequences here are byte-string notation.

```text
\x1b_Ga=T,i=33,s=1,v=1,c=1,r=1,C=1;/wAA/w==\x1b\\
```

1. On a 4 by 3 terminal, feed `\x1b[3;1H`, the image, then `\x1b[H`. Shrink to 4 by 2. [Resize](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_resize.lgo#L54-L67) takes the fixed-width path. [Tracking](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_layout.lgo#L84-L101) only runs during width reflow, so [bottom trimming](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/graphics_reflow.lgo#L12-L22) sees an empty row and the image is clipped. Require the original ID at zero-based row 1. Repeat with text beside the image. Check [the second trimming pass](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_layout.lgo#L221-L234) after simultaneous widening and shortening too.
2. On an 8 by 3 terminal, feed `\x1b]133;A;redraw=1\x07\x1b[1;7H` followed by the image. Narrow to 4 by 3. [Prompt redraw](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_layout.lgo#L450-L461) skips the normal cell loop. [blankPrompt](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_prompt.lgo#L220-L237) moves the cursor, leaving the image absent from the anchor map. [Projection](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/graphics_scroll.lgo#L74-L87) clips the old column 6 away. Require the original image at column 3. A preceding line of six characters can also move the prompt down one row during narrowing.

Use the same placement information at every trimming stage. Map a blanked row directly to its destination, clamping the column. Limit work to the placement count. Compare the resulting cell through `screen.Composite` and retain the original placement slice across resize. Mutate by skipping the fixed-width pin check and, separately, removing the blank-row remap.

## S2 Bound image cursor travel from the starting cell

**P2 · Source**

On a 5 by 5 terminal, set margins to rows 2 through 5, put a marker at row 5 column 4 and start a seven-row image at home.

```text
\x1b[2;5r\x1b[5;4HX\x1b[H\x1b_Ga=T,i=33,s=1,v=1,c=1,r=7;/wAA/w==\x1b\\
```

The [current plan](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/graphics.lgo#L242-L284) gives four ordinary steps and two scrolls. That leaves X on row 3, counting from one. [Ghostty's movement allowance](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/kitty/graphics_exec.zig#L405-L435) gives extra steps only to starts inside the scrolling rectangle. Here the start is above the top margin. The [five allowed index operations](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/Terminal.zig#L3064-L3084) produce four moves and one scroll, leaving X on row 4.

Compute the allowance from the original coordinates before separating ordinary moves from scrolling. Keep admission, placement, and committed text displacement consistent. Test the marker, crop and cursor. Include a start inside the rectangle and `C=1`. Mutate by giving the extra allowance above the top margin. Preserve [the existing large-image behavior](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/graphics_limits_test.lgo#L108-L137) when the start is inside.

## S3 Round the missing image dimension in pixels

**P2 · Source**

With drher's 8 by 16 cell size, [the one-axis formula](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/graphics.lgo#L221-L234) goes straight to a whole-cell ceiling. Ghostty [scales to the nearest pixel](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/kitty/graphics_storage.zig#L2032-L2041) for [one-axis requests](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/kitty/graphics_storage.zig#L2140-L2170) and [then rounds up to a cell](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/kitty/graphics_storage.zig#L2183-L2204).

For a 9 by 17 RGB image with only one row requested, the reference rounds 144/17 to 8 pixels and uses one column. The drher formula rounds 18/17 up to two columns. At home on a two-column screen this wraps the cursor onto the next row. For a 17 by 35 image requesting one column, 280/17 rounds to 16 pixels. The drher formula rounds 35/34 up to two rows. Send 153 and 595 copies of the base64 group `AAAA` respectively with format 24. Inspect both geometry and cursor in a graphics-enabled build using identical cell metrics. Add exact-boundary and two-axis controls. Restore the direct cell ceiling as a mutation.

## S4 Cap history slots by the encoded byte budget

**P2 · Source**

[History slot selection](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_edit.lgo#L11-L54) uses the row and cell budgets. The byte budget is checked after allocation. With 80 columns and the [default limits](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal.lgo#L211-L230), the first scroll requests a 10,000-entry slice even when the byte budget is zero. Its entries are line descriptors. Measure descriptor allocation separately from cell storage.

An empty protocol line costs at least `3 + 17 × 80 = 1,363` bytes. A budget of 4,096 bytes can hold at most three. Bound the number of slots by the byte budget divided by the cheapest line at this width and retain exact accounting for each line. Compare allocated bytes for the first scroll against explicit history disablement at budgets 0 and 1,362. Verify retention at 1,363 and 1,364 using empty rows and one ASCII character. Repeat after a width change. Remove the byte-derived capacity bound as a mutation.

## S5 Preserve history identity across eviction

**P2 · Design**

This is preventive work for the future host. [History rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/history.md#L17-L26) require stable line numbers within a generation. [Inspection](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/inspect.lgo#L195-L218) materializes all retained rows without those identifiers. In a 4 by 1 pane with `WithHistory(2,8)`, repeating `x\r\n` twice and then once more leaves identical history text. The valid interval advances from `[0,2)` to `[1,3)`. Clearing with ED 3 and refilling can produce identical text under a new generation.

Record changes at [capture](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_edit.lgo#L46-L77), [clear](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_edit.lgo#L507-L514) and history replacement. Expose constant-time bounds. Validate each range against one generation and copy only the requested rows before the terminal advances. Exercise eviction, replacement, zero budget, identical lines and stale requests. Mutate by deriving the end from the retained count.

## S6 Publish complete UTF-8 titles

**P1 · Design**

[OSC 0 and 2](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_dispatch.lgo#L168-L181) preserve a raw 1,024-byte prefix. The [snapshot test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_osc_test.lgo#L63-L71) fixes this behavior for a 1,023-byte prefix followed by another three-byte scalar. [The wire encoder](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/picture.lgo#L73-L79) rejects that incomplete scalar. At host publication, remove the incomplete suffix once before assigning a revision, then apply negotiated limits to the same canonical title across peers. Round-trip 1,023 ASCII bytes followed by a four-byte scalar, then 1,020 bytes followed by that scalar. Expect 1,023 and 1,024 valid bytes respectively. Test a smaller peer limit separately without changing the shared title. Mutate by forwarding the raw bytes.

## S7 Ignore pixel mode in version 1 from pane creation

**P2 · Design**

[The local terminal](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_modes.lgo#L75-L95) recognizes pixel mouse mode 1016. [Version 1](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/pictures-and-credit.md#L20-L24) requires the host to ignore that mode from creation and report it as unknown. [The codec](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/types.lgo#L96-L103) rejects encoding 4. Apply the host rule to each mode parameter, including save and restore, before it can change input behavior. Feed `\x1b[?1003;1006;1016;2004h\x1b[?1016$p`. Require any-motion reporting, SGR cell bytes, bracketed paste and the reply `\x1b[?1016;0$y`. Repeat after reset and through save and restore. Keep standalone VT behavior intact. Mutate by applying mode 1016 before filtering the published result.

## S8 Send complete rows for a blank initial picture

**P2 · Design**

[The zero screen state](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/screen/state.lgo#L37-L63) is a real blank 1 by 1 grid. [Diff](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/screen/diff.lgo#L3-L14) against it can validly emit zero spans for a blank 1 by 1 target. A [full picture](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/pictures-and-credit.md#L37-L44) must carry one complete span per row, with an absent source and base zero. Use the explicit full-state builder even for the smallest blank grid. Exercise initial watch and recovery after rejection through the real encoder and receiver. Mutate the full-state branch to use a diff against the zero screen.
