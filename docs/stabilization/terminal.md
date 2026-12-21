# Terminal parsing and pane input

[Plan](README.md) · [Evidence](experiments.md)

Keep the standalone emulator usable independently. Apply Host policies in the pane adapter from creation. Compare standalone changes against the pinned Ghostty revision.

## T1 Limit ordinary CSI and DCS separators

**P1 · Source**

[The package contract](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/doc.lgo#L27-L30) and [pinned Ghostty limit](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/Parser.zig#L209) suppress [CSI dispatch](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/Parser.zig#L373-L381) and [DCS hook](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/Parser.zig#L297-L304) on separator 24. [drher](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer.lgo#L222-L266) applies the [extended SGR limit](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer.lgo#L4-L6) of 30 to every command. This can change what a user pastes. Start with a fresh terminal. Feed `\x1b[?` followed by `1;` repeated 24 times and `2004h`. The [mode handler](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_dispatch.lgo#L32-L38) accepts all 25 parameters. The predicted result is a bracketed paste in drher and a plain paste in the reference.

Restore the 24-separator check for ordinary sequences. Preserve the [existing 29-separator SGR case](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer_test.lgo#L105-L120). Confine the longer limit to plain SGR and document that extension. Keep [full-style status replay](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_program_test.lgo#L67-L95) working and avoid changing the [image header budget](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/graphics_input.lgo#L9-L10). Exercise 23, 24, 29 and 30 separators at every input split. Compare mode state and the bytes of a paste with the reference. Check DCS hook counts and recovery on the following command. Reapplying the longer limit to ordinary CSI or DCS should fail the corresponding check.

## T2 Release oversized OSC buffers after use

**P2 · Source**

[The OSC reader](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer_strings.lgo#L26-L46) can grow one slice to about 8 MiB. [Leaving OSC](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer.lgo#L173-L182) retains that slice. [Starting another command](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer.lgo#L151-L163) shortens it to zero while keeping its capacity. One large operation can leave a long-lived pane holding the peak allocation even after a short title arrives. The retention is bounded per tokenizer.

Keep the ordinary 2,053-byte buffer class. Release a larger allocation once the [borrowed callback](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer_strings.lgo#L67-L79) returns, at cancellation or finish, or when overflow makes delivery impossible. Reuse the [OSC 52 boundary case](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer_budget_test.lgo#L68-L94), follow it with a small title and check live heap after collection with tokenizers kept reachable. Feed the large body from a single reusable block and count callbacks without retaining their bytes. Repeat with cancellation, unfinished input and a one-byte overrun. Keep [zero allocations for steady normal traffic](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer_budget_test.lgo#L145-L167). As a mutation, retain the large backing array on one termination path.

## T3 Apply both history budgets at pane creation

**P2 · Design**

The [v1 limit](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/limits.md#L51) is 10,000 rows and 16,777,216 encoded bytes. [NewTerminal](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal.lgo#L211-L230) defaults to an unlimited byte budget. The [scrollback implementation](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_edit.lgo#L11-L68) already supports the required limit. Pass `WithHistoryBytes(16 << 20)` at pane creation before any child output. Keep the standalone default.

In a 200-column, one-row pane, feed `x\r\n` 10,000 times. Each captured line costs `3 + 17 × 200 + 1 = 3,404` bytes. The default row and cell limits permit all 34,040,000 bytes. The v1 suffix starts at line 5,072 and ends just before 10,000. Its 4,928 lines cost 16,774,912 bytes. One additional row would cost 16,778,316 in total. Use the [independent suffix check](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_pane_test.lgo#L88-L105) after reflow too. Remove the option to demonstrate failure. At 80 columns repeat with 10,001 rows to exercise the row limit independently.

## T4 Commit pointer state with the input event

**P2 · Design**

[The encoder](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/encode.lgo#L339-L361) may advance the last cell while producing no bytes. [Held buttons](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/encode.lgo#L196-L212) are per peer. [The Host](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/input.md#L116-L126) must commit both with an accepted empty encoding, retain neither change on a blocked attempt, and preserve other peers' holds during cleanup. Extend the [existing two-peer checks](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/encode_test.lgo#L279-L359) through the actual writer.

Enable any-motion SGR on an 80 by 24 pane. Peer A presses wire button 1 at zero-based (5,5). It has no encodable button code. Require OK with no child bytes. Peer B's motion without a button in the same cell must also be silent. Its next motion to (90,5) must produce `\x1b[<35;80;6M` because A still holds a button. End A's watch and repeat outside on row 6. Expect silence and no synthetic release. Repeat the first reportable motion with a blocked writer, end A's watch before retry and require the retry to resample the union. Mutate by committing on nonempty output only, then by committing on the initial blocked attempt. Inspect state before retry to catch premature changes.

## T5 Resolve wire keys by their exact names

**P2 · Design**

[Wire admission](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/key_name.lgo#L3-L9) has 176 distinct names. Compare them with the [CLI table](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/cmd/drher/keys.lgo#L37-L45) and the [VT parity table](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/encode_parity_test.lgo#L22-L29). They agree after adding Unidentified to the CLI vocabulary. Wire lists it last. [VT assigns it value zero](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/encode_key.lgo#L60-L70). The [CLI lookup](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/cmd/drher/keys.lgo#L220-L230) also accepts aliases that the [protocol](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/input.md#L19-L40) forbids. The risk arises when converting admitted input into a terminal event.

Give the adapter one exact W3C lookup and keep CLI aliases local. Use the [live reference enumeration](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/encode_parity_test.lgo#L125-L142) to send each name through wire admission and compare the selected key and emitted bytes with the reference. Include Backquote, Unidentified and keypad navigation. A syntactically valid `arrow_up` must decode, then fail admission as numbered Invalid. Mutate by mapping the table index directly to a VT value or by accepting CLI aliases.

## T6 Keep focus local to each client

**P3 · Design**

[Standalone VT](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/encode.lgo#L103-L110) can send focus reports when requested. [Version 1](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/pictures-and-credit.md#L15-L17) exposes the request in the picture and forbids generating those reports. Keep the focus event out of the v1 adapter. Enable mode 1004, attach a second client, switch focus, detach, reconnect and disable the mode. Require the picture bit to track the child's request while a recording child sees zero focus bytes. Enqueue a focus event on attachment as the mutation.

## T7 Preserve the last buffered reply status

**P2 · Source**

[Overflow](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal.lgo#L235-L283) promises to report the last Feed failure once. The [collector](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_reports.lgo#L8-L16) sets the limit error. An intervening FeedTo or FeedReplies clears it at the start of runFeed, even for empty input.

Keep the last buffered Feed result separate from transient sink failures. Extend the [existing limit test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_control_test.lgo#L146-L166) with an empty streaming call and a sink failure before checking Overflow. Require the sink error to reach its caller and the earlier limit error to remain available exactly once. Resetting the pending error on every call must fail the test.

## T8 Admit complete terminal replies under the pane budget

**P1 · Design**

The [standalone collector](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal.lgo#L21-L25) allows 8 MiB per Feed. The [pane writer](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/input.md#L160-L177) admits at most 65,536 unwritten reply bytes across feeds. Use [FeedReplies](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal.lgo#L245-L251) and reserve space for each complete answer before copying its borrowed bytes. Keep one ordered writer for replies and committed input suffixes. Continue reading output when writing stops.

Start with 65,533 bytes pending. Offer four bytes, then three. Drop only the first answer, increment the published counter once and admit the exact fit. Write two bytes and admit another pair. Verify order, saturation at the maximum counter, and a final screen update after permanent writer failure. Closure discards must leave the counter unchanged. Charge the full original length after a short write as the mutation.
