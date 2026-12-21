# Stream order and protocol state

[Plan](README.md) · [Evidence](experiments.md)

The codec validates syntax. The connection owner supplies current request state and makes timing decisions. Exercise those boundaries with counted reads, a fake clock and a blocked writer.

## W1 Decide request order at byte 24

**P1 · Source**

[Framing](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/framing.md#L43-L45) requires a fatal decision at byte 24. [Reader.Next](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/frame.lgo#L117-L141) checks the shape of the number under the [header ordering rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/framing.md#L57-L66), then reads the body. There is no opportunity for a session to supply its last admitted request or outstanding result set. [S6](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/vectors_file_test.lgo#L433-L452) checks order after decoding a bodyless Detach. It cannot show when an invalid number is detected.

Expose the decision between header validation and body allocation. The session owns the counters. It advances them only on admission. Use a counted reader with vector C2. With zero prior commands the Host must reject request 2 at byte 24. With request 1 admitted it must consume all 32 bytes. For F3 with request 5 outstanding consume all 53 bytes. Without that request the Client must close at byte 24. Move the check past the body read to demonstrate failure.

The same decision must distinguish [client close rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/framing.md#L69-L72) from the broad reply guidance in [wire/doc.lgo](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/doc.lgo#L14-L22). S5 has the wrong version and gets Invalid. A version 1 P1 with mouse encoding 4 must close silently. Assert the outbound byte count in both cases.

## W2 Preserve transport errors delivered with bytes

**P1 · Source**

[Reader](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/frame.lgo#L56-L105) calls [LoGOs ReadFull](https://github.com/gosuda/LoGOs/blob/65364adb3100e9a7e12afa3a86ac03b33b0d1ccc/src/io/io.go#L326-L355), which clears an error when the read satisfies its requested size. [Framing](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/framing.md#L34-L36) orders complete frames before an error from the same read. An error that disappears can allow another read or outgoing frame after end of input.

Keep the first transport error with its byte position. Surface the complete frame and the pending end to the connection owner together. With request 1 admitted, feed a valid 32-byte Watch for request 2 in reads of 4, 20 and 8 bytes. Return a one-shot error with the last 8. Expect one frame, then shutdown under the [connection end rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/framing.md#L76-L93) without a reply or fourth read. Move the error to the end of the first or second read and expect no frame. Restore plain ReadFull to demonstrate the missed stop.

## W3 Return Limit for oversized valid history

**P2 · Source**

[History](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/limits.md#L32-L36) requires Limit when a valid stored cluster exceeds the peer's negotiated budget. [checkLinesEnc](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/history.lgo#L127-L170) checks columns but calls [checkCellBasic](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/cells.lgo#L29-L45), which combines excessive length and invalid UTF-8 in one Invalid branch. A two-byte é with a one-byte selection distinguishes these cases.

In the outbound history path, validate the stored cell against the hard bound first, then return `Limit` for a smaller negotiated bound. Keep `Invalid` for malformed cells. Test the same valid cell with one and two bytes selected and a malformed control case. Revert just the error classification to demonstrate failure.

Accumulate encoded size during the existing outbound validation pass. A Lines frame with n rows of 1024 cells each carrying 64 bytes uses 50 + n × (3 + 1024 × 81) bytes. With one selected grid row and a 2,097,152-byte frame, full screen negotiation fits. A 25-line history result uses 2,073,725 bytes. A 26-line result uses 2,156,672 bytes and still lies inside the 16 MiB history budget. The latter should return Limit before growing the output. Check the destination prefix and allocations with inputs prepared outside the measurement. Move the check back to finalization to show the extra allocation.

## W4 Check reservations against the complete tree

**P2 · Design**

The [reservation contract](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/tree-and-layout.md#L156-L164) retains the actual subtree and allows one reservation per affected view. [Encoding](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/tree.lgo#L301-L315) and [decoding](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/tree_decode.lgo#L119-L145) check local fields and uniqueness of the reservation ID. The [generator](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/property_test.lgo#L173-L193) draws unrelated project and target IDs and charges only a reservation.

Before a snapshot can replace the client tree, resolve each target by kind within its project. Compare the [reserved subtree counts](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/tree-and-layout.md#L5-L14) without charging twice. Bound scratch space by the object limits. Keep structural codec tests separate from whole-tree semantic tests. Check project 1, view 2, pane 3, reservation 4 on pane 3 with charge (0,0,1,1). Independently change the owner, remove the target, omit the pane charge, retain a watch on that pane, or add a second reservation on view 2. The prior snapshot stays intact. Drop owner matching as a mutation.

## W5 Require a completion serial for authenticated Done

**P2 · Source**

[checkAgentRun](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/tree.lgo#L157-L179) permits authenticated Done with completion zero. [AppendSeen](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/commands.lgo#L320-L325) cannot acknowledge it. The [completion rule](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/agent.md#L76-L85) requires a positive serial. The [tracker](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/agent/tracker.lgo#L363-L372) assigns a positive serial on completion. Test both directions with an independently encoded zero serial. Retain display-only Done with zero, Quiet before completion and Quiet with the same serial after Seen. Preserve a zero prompt before eligibility. Remove the authenticated Done check to prove the test.

## W6 Separate the two Reject transitions

**P2 · Source**

[The credit rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/pictures-and-credit.md#L86-L91) place an ambiguous instruction to keep the flight unchanged immediately after the positive-base Reject. [The model](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/model/Protocol.tla#L154-L180) releases the flight and clears the patch base for a matching positive-base Reject. A matching zero-base Reject latches a fatal error and leaves credit unchanged. State these outcomes in separate rows, with nonmatching answers in a third row. Check FullRejectCloses and RejectReturnsCredit and mutate the latter transition to retain its flight.

## W7 Validate history intervals before updating the cache

**P2 · Design**

The [history result layout](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/records.md#L416-L436) gives first and end independent unsigned fields. The [wire generator](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/property_test.lgo#L308-L312) draws them independently. That is useful codec coverage. A receiver still needs a consistent interval before it updates its cache. [History](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/history.md#L7-L26) uses an exclusive end and forbids mixing generations.

At the application boundary accept an empty interval at any valid position. Validate first ≤ end before subtraction. Check a Lines result against the pane, generation, first and count of the outstanding Range before appending. Preserve the last coherent cache on inconsistency. Keep numeric field decoding independent.

Start with HR2. Change its first to 11 while keeping end 10. Change HR3 to another generation with the same text. Neither case may overwrite the good state. Exercise a range starting near the largest unsigned value without wrapping its end. Match by request number alone as the mutation.

## W8 Start the receive deadline on the first byte

**P1 · Design**

The [Reader](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/frame.lgo#L89-L116) finishes four length bytes before returning a header. The [5,000 ms deadline](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/framing.md#L47-L55) starts on receipt of byte one, including read-ahead. A timer armed by the completed header would start too late.

Give the connection owner the receive time of the first unread byte. Carry the original deadline through partial reads and epoch skips. For bytes already present at Welcome start, use that start. Limit each read to remaining space in the negotiated frame size plus 65,536 bytes, counting each unprocessed byte once.

With a fake clock, return a single length byte at time zero and the last byte at 4,999, 5,000 and 5,001 ms in separate runs. Only the first can complete. Repeat with a whole first frame and one byte of a second in the same read. Fill the cap and assert that no additional read occurs until consumption frees bytes. Reset the timer at every read and require the boundary test to fail.

## W9 Release command slots at the correct event

**P2 · Design**

The [slot rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/registry-and-admission.md#L83-L94) release a Host slot at result start. A Client releases its own slot on complete matching receipt. [Window.tla](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/model/Window.tla#L21-L64) separates those transitions. A common counter tied to write completion would model neither end correctly.

Use a blocked writer and 64 commands. Start one numbered Failure and pause before finishing it. Expect 63 occupied Host slots and 64 outstanding Client requests. A Client must still withhold command 65 until it receives that result. Repeat with OK and interleave unsolicited frames. In a separate Host test, supply the next command when all 64 slots are still occupied and require the fatal Limit result with no command effect. Move the Host release to write completion, then move the Client release to header receipt. Require each altered transition to fail its own check. Replay the reduced trace against the model.

## W10 Own queued input before reusing the frame

**P1 · Design**

[Reader ownership](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/doc.lgo#L1-L3) ends at the next call. [readBody](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/frame.lgo#L74-L87) reuses its backing array. The [writer contract](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/input.md#L145-L159) lets an input wait across later reads and be encoded again after a blocked attempt.

Transfer ownership of live input data at admission. Copy only the fields the queue retains or hold an immutable buffer with an explicit release point. Avoid retaining a maximum-sized frame for a small queued event. Leave synchronous decode allocation-free.

Block before accepting a paste. Read a second equal-length paste with different bytes into the same Reader. Resume and verify the first payload, then the second, under separately sampled modes. Test cancellation before commit and completion after a short positive write. Retain the borrowed slice directly to prove the first-payload check catches aliasing.
