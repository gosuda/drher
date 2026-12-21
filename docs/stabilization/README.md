# Stabilization plan for drher

**Start with the parity and model gates.** The parity recipe selects 1 of 14 tagged VT tests. The model driver accepted both malformed witness declarations and a test double's conflicting diagnostics. Fixing these gates first makes later terminal and protocol changes easier to judge.

[Reviewed commit 5282631](https://github.com/gosuda/drher/commit/5282631841a8dc6f325d1783b76e4e9ceacf0896) · [Reproduction notes](experiments.md) · [Contribution rules](../../CONTRIBUTE.md)

The [development build](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/README.md#L3-L8) exposes libraries and a command that checks arguments. The host and client integration items below specify behavior for future work. This plan changes no product code or protocol requirement.

## Recommended order

| Order | Work | Evidence required to finish |
|---|---|---|
| 1 | [G1](gate.md#g1-run-all-tagged-vt-tests), [G2](gate.md#g2-isolate-the-probe-executable-for-each-run) | Both drivers run all tagged VT tests against an executable private to the run. A page arithmetic error fails the gate. |
| 2 | [G6](gate.md#g6-reject-extra-declarations-in-witness-constants), [G7](gate.md#g7-reject-mixed-tlc-error-diagnostics), [G8](gate.md#g8-forward-cancellation-to-the-active-model-job) | Malformed inputs stop before TLC. Mixed errors fail. Interrupts leave no child or scratch directory. Run the real model suite afterward. |
| 3 | [V1](fixtures.md#v1-seed-every-whole-vector-before-its-prefixes), [V2](fixtures.md#v2-reject-ambiguous-fixture-labels-and-fences), [V3](fixtures.md#v3-compare-reencoded-history-fixtures) | Every fixture enters the seed set whole. Each named history example checks independently supplied bytes against re-encoding. |
| 4 | [A1](session.md#a1-clear-the-display-run-on-a-shell-prompt), [L1](lifecycle.md#l1-reap-the-pty-child-after-a-failed-final-wait), [L2](lifecycle.md#l2-release-the-supervisor-handle-on-wait-failure), [T1](terminal.md#t1-limit-ordinary-csi-and-dcs-separators) | Reproduce each source finding independently. Check the tree codec after a prompt, kernel child and handle state after wait failure, and paste bytes after a long mode list. |
| 5 | [W1](wire.md#w1-decide-request-order-at-byte-24), [W2](wire.md#w2-preserve-transport-errors-delivered-with-bytes), [W8](wire.md#w8-start-the-receive-deadline-on-the-first-byte), [W9](wire.md#w9-release-command-slots-at-the-correct-event), [W10](wire.md#w10-own-queued-input-before-reusing-the-frame) | A counted reader and a blocked writer agree on the last accepted command, end of input and ownership of queued bytes. |
| 6 | [L3](lifecycle.md#l3-apply-pane-size-and-folder-before-launch), [L4](lifecycle.md#l4-expose-one-nonblocking-write-attempt), [T4](terminal.md#t4-commit-pointer-state-with-the-input-event), [T8](terminal.md#t8-admit-complete-terminal-replies-under-the-pane-budget) | The child sees its initial size. Zero progress permits a new sample. Positive progress fixes the complete suffix. Replies respect the byte budget. |
| 7 | [T3](terminal.md#t3-apply-both-history-budgets-at-pane-creation), [S5](screen.md#s5-preserve-history-identity-across-eviction), [S6](screen.md#s6-publish-complete-utf-8-titles), [S7](screen.md#s7-ignore-pixel-mode-in-version-1-from-pane-creation), [S8](screen.md#s8-send-complete-rows-for-a-blank-initial-picture) | The host delivers a blank first picture, a title at the UTF-8 boundary and consistent history through reflow to two clients. |

Rows 1 through 3 can proceed independently. Keep changes to process lifecycle separate from terminal changes. Start the graphics comparisons in parallel. Wait for a graphics-enabled reference before accepting S1 through S3. Establish V4 before migrating any codecs in V5.

## Reading the checklist

Each of the **55 proposals** links to the relevant source and gives a regression check with a deliberate change that should break it. Use the item IDs in follow-up pull requests. The priority expresses implementation order. An integration item can be P1 because it must hold before a particular feature ships.

| Evidence | Items | Interpretation |
|---|---:|---|
| Experiment | 4 | Ran the shell or driver with a controlled substitute. |
| Inventory | 2 | Counted test names or computed coverage from the checked-in data. |
| Source | 27 | Traced code or compared contracts. Confirm using the proposed test before changing behavior. |
| Design | 22 | Acceptance criteria for integration, validation or tooling. |

**P1** covers 16 items to resolve first or before enabling the affected path. **P2** covers 36 focused follow-ups. **P3** covers 3 changes that can be scheduled separately.

## Verification policy

Run the narrow test first. Repeat it in a disposable checkout with the stated behavior broken and record the failing assertion. Restore the correct implementation and rerun it under both drivers. Use independent evidence for the expected outcome. Avoid snapshotting the implementation's own output.

Follow the [repository gates](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/AGENTS.md#L5-L21) for each implementation. Run `just check` and add `just parity` for terminal and reference changes or `just model` for protocol and model changes. Preserve the signal launcher, cgo policy and capability grants. For process changes, exercise the numeric route as well.

Only the [six local checks](experiments.md) and source review were completed for this proposal. The Linux PTY observations describe kernel behavior. The LoGOs build, race tests, live Ghostty comparison, TLC verification and proposed product mutations remain unverified.

## Verification gates

- [ ] [G1 · Run all tagged VT tests](gate.md#g1-run-all-tagged-vt-tests) · P1 · Inventory
- [ ] [G2 · Isolate the probe executable for each run](gate.md#g2-isolate-the-probe-executable-for-each-run) · P1 · Experiment
- [ ] [G3 · Require each expected page query exactly once](gate.md#g3-require-each-expected-page-query-exactly-once) · P2 · Source
- [ ] [G4 · Count only parity checks that ran](gate.md#g4-count-only-parity-checks-that-ran) · P2 · Source
- [ ] [G5 · Bound probe shutdown after EOF](gate.md#g5-bound-probe-shutdown-after-eof) · P2 · Source
- [ ] [G6 · Reject extra declarations in witness constants](gate.md#g6-reject-extra-declarations-in-witness-constants) · P1 · Experiment
- [ ] [G7 · Reject mixed TLC error diagnostics](gate.md#g7-reject-mixed-tlc-error-diagnostics) · P1 · Experiment
- [ ] [G8 · Forward cancellation to the active model job](gate.md#g8-forward-cancellation-to-the-active-model-job) · P2 · Experiment
- [ ] [G9 · Compile both Linux targets in the review gate](gate.md#g9-compile-both-linux-targets-in-the-review-gate) · P3 · Design

## Wire fixtures and declarations

- [ ] [V1 · Seed every whole vector before its prefixes](fixtures.md#v1-seed-every-whole-vector-before-its-prefixes) · P1 · Inventory
- [ ] [V2 · Reject ambiguous fixture labels and fences](fixtures.md#v2-reject-ambiguous-fixture-labels-and-fences) · P2 · Source
- [ ] [V3 · Compare reencoded history fixtures](fixtures.md#v3-compare-reencoded-history-fixtures) · P2 · Source
- [ ] [V4 · Check live records against the approved declaration](fixtures.md#v4-check-live-records-against-the-approved-declaration) · P2 · Source
- [ ] [V5 · Derive both Open codecs from one layout](fixtures.md#v5-derive-both-open-codecs-from-one-layout) · P3 · Design

## Session and agent status

- [ ] [A1 · Clear the display run on a shell prompt](session.md#a1-clear-the-display-run-on-a-shell-prompt) · P1 · Source
- [ ] [A2 · Align program text checks at admission](session.md#a2-align-program-text-checks-at-admission) · P2 · Source
- [ ] [A3 · Preserve the root dot on discovered host names](session.md#a3-preserve-the-root-dot-on-discovered-host-names) · P2 · Source
- [ ] [A4 · Expose the next park expiry to the host](session.md#a4-expose-the-next-park-expiry-to-the-host) · P2 · Design
- [ ] [A5 · Dispatch approved OSC 7501 events before the short cutoff](session.md#a5-dispatch-approved-osc-7501-events-before-the-short-cutoff) · P2 · Design

## Linux processes and local storage

- [ ] [L1 · Reap the PTY child after a failed final wait](lifecycle.md#l1-reap-the-pty-child-after-a-failed-final-wait) · P1 · Source
- [ ] [L2 · Release the supervisor handle on wait failure](lifecycle.md#l2-release-the-supervisor-handle-on-wait-failure) · P2 · Source
- [ ] [L3 · Apply pane size and folder before launch](lifecycle.md#l3-apply-pane-size-and-folder-before-launch) · P1 · Design
- [ ] [L4 · Expose one nonblocking write attempt](lifecycle.md#l4-expose-one-nonblocking-write-attempt) · P1 · Design
- [ ] [L5 · Share a deadline across both lookup passes](lifecycle.md#l5-share-a-deadline-across-both-lookup-passes) · P2 · Source
- [ ] [L6 · Charge the exact newline count on append](lifecycle.md#l6-charge-the-exact-newline-count-on-append) · P2 · Source
- [ ] [L7 · Report and retry a failed directory sync](lifecycle.md#l7-report-and-retry-a-failed-directory-sync) · P2 · Source

## Stream order and protocol state

- [ ] [W1 · Decide request order at byte 24](wire.md#w1-decide-request-order-at-byte-24) · P1 · Source
- [ ] [W2 · Preserve transport errors delivered with bytes](wire.md#w2-preserve-transport-errors-delivered-with-bytes) · P1 · Source
- [ ] [W3 · Return Limit for oversized valid history](wire.md#w3-return-limit-for-oversized-valid-history) · P2 · Source
- [ ] [W4 · Check reservations against the complete tree](wire.md#w4-check-reservations-against-the-complete-tree) · P2 · Design
- [ ] [W5 · Require a completion serial for authenticated Done](wire.md#w5-require-a-completion-serial-for-authenticated-done) · P2 · Source
- [ ] [W6 · Separate the two Reject transitions](wire.md#w6-separate-the-two-reject-transitions) · P2 · Source
- [ ] [W7 · Validate history intervals before updating the cache](wire.md#w7-validate-history-intervals-before-updating-the-cache) · P2 · Design
- [ ] [W8 · Start the receive deadline on the first byte](wire.md#w8-start-the-receive-deadline-on-the-first-byte) · P1 · Design
- [ ] [W9 · Release command slots at the correct event](wire.md#w9-release-command-slots-at-the-correct-event) · P2 · Design
- [ ] [W10 · Own queued input before reusing the frame](wire.md#w10-own-queued-input-before-reusing-the-frame) · P1 · Design

## Terminal parsing and pane input

- [ ] [T1 · Limit ordinary CSI and DCS separators](terminal.md#t1-limit-ordinary-csi-and-dcs-separators) · P1 · Source
- [ ] [T2 · Release oversized OSC buffers after use](terminal.md#t2-release-oversized-osc-buffers-after-use) · P2 · Source
- [ ] [T3 · Apply both history budgets at pane creation](terminal.md#t3-apply-both-history-budgets-at-pane-creation) · P2 · Design
- [ ] [T4 · Commit pointer state with the input event](terminal.md#t4-commit-pointer-state-with-the-input-event) · P2 · Design
- [ ] [T5 · Resolve wire keys by their exact names](terminal.md#t5-resolve-wire-keys-by-their-exact-names) · P2 · Design
- [ ] [T6 · Keep focus local to each client](terminal.md#t6-keep-focus-local-to-each-client) · P3 · Design
- [ ] [T7 · Preserve the last buffered reply status](terminal.md#t7-preserve-the-last-buffered-reply-status) · P2 · Source
- [ ] [T8 · Admit complete terminal replies under the pane budget](terminal.md#t8-admit-complete-terminal-replies-under-the-pane-budget) · P1 · Design

## Screen and history

- [ ] [S1 · Preserve image anchors through resize](screen.md#s1-preserve-image-anchors-through-resize) · P2 · Source
- [ ] [S2 · Bound image cursor travel from the starting cell](screen.md#s2-bound-image-cursor-travel-from-the-starting-cell) · P2 · Source
- [ ] [S3 · Round the missing image dimension in pixels](screen.md#s3-round-the-missing-image-dimension-in-pixels) · P2 · Source
- [ ] [S4 · Cap history slots by the encoded byte budget](screen.md#s4-cap-history-slots-by-the-encoded-byte-budget) · P2 · Source
- [ ] [S5 · Preserve history identity across eviction](screen.md#s5-preserve-history-identity-across-eviction) · P2 · Design
- [ ] [S6 · Publish complete UTF-8 titles](screen.md#s6-publish-complete-utf-8-titles) · P1 · Design
- [ ] [S7 · Ignore pixel mode in version 1 from pane creation](screen.md#s7-ignore-pixel-mode-in-version-1-from-pane-creation) · P2 · Design
- [ ] [S8 · Send complete rows for a blank initial picture](screen.md#s8-send-complete-rows-for-a-blank-initial-picture) · P2 · Design

## Wayland queues

- [ ] [Y1 · Reject descriptors without frame bytes](wayland.md#y1-reject-descriptors-without-frame-bytes) · P2 · Source
- [ ] [Y2 · Drain complete events in descriptor order](wayland.md#y2-drain-complete-events-in-descriptor-order) · P2 · Design
- [ ] [Y3 · Retire the object map when sending fails](wayland.md#y3-retire-the-object-map-when-sending-fails) · P2 · Design
