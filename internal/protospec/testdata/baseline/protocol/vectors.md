# drher protocol: Test vectors

This appendix gives byte-exact wire vectors derived from the normative record layouts.
All values are hexadecimal octets separated by single spaces. Unless noted, examples assume version 1, epoch 1, writable streams, and no expired deadline.

Each fixture below is independent unless it states a prior state. Command fixtures assume the consecutive prior requests of this appendix in the same epoch. A numbered result assumes its command is outstanding. An Input or Reply fixture assumes a valid grant, a full-state acknowledgement, and, for Reply, prompt delivery as stated. C10 assumes park 6 from C9 binds target View 2.
For aborted writes (case 1, 2, or 3 of [Connection end](framing.md#connection-end)), a peer can observe any byte prefix from zero bytes to the full frame length.

## Hello (operation 1)

- H1: Mode 1 command stream, v1..v1, all features offered, minimal limits (70 bytes). Valid Host answer: W1.

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 ff ff ff ff ff ff ff ff 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 01
```

- H2: Mode 0 persistent peer, nonzero token, v1..v2, optional sections tag 1 (0 bytes) and tag 2 (1 byte 0x2a) (83 bytes). Valid Host answer: v1 Welcome with features 0.

```text
53 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 10 01 00 02 00 01 00 00 00 00 00 00 00 00 00 20 00 50 00 18 00 08 00 01 00 10 00 00 40 00 00 01 00 00 00 00 00 02 00 01 00 00 00 2a
```

- H3: 44-byte prefix declaring length 70 with low=2, high=2. A v1-only Host sends F1 (Version) at byte 44 without waiting for bytes 45..70.

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02 00 02 00
```

## Welcome (operation 2)

- W1: Mode 1 command stream, instance 00..0f, Peer 17, epoch 1, v1, features 0, minimal limits (84 bytes).

```text
54 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 11 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 01
```

- W2: Mode 0 persistent peer, instance 00..0f, Peer 1, epoch 1, v1, features 0, 80x24 limits (84 bytes).

```text
54 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 20 00 50 00 18 00 08 00 01 00 10 00 00 40 00 00
```

- W3: Mode 0 persistent resume, instance 00..0f, Peer 1, epoch 2, v1, features 0, minimal limits, empty v1 section tag 1 (90 bytes).

```text
5a 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 00 01 00 00 00 00 00
```

## Failure (operation 3)

- F1: Negotiation Version failure (code 1, epoch 0, request 0, 57 bytes). Receiver closes without reply.

```text
39 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 1b 00 00 00 4e 6f 20 63 6f 6d 6d 6f 6e 20 70 72 6f 74 6f 63 6f 6c 20 76 65 72 73 69 6f 6e 2e
```

- F2: Fatal session Unsupported failure (code 2, v1, epoch 1, request 0, 62 bytes). Receiver closes without reply.

```text
3e 00 00 00 01 00 03 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02 00 20 00 00 00 54 68 69 73 20 6f 70 65 72 61 74 69 6f 6e 20 69 73 20 6e 6f 74 20 73 75 70 70 6f 72 74 65 64 2e
```

- F3: Numbered command Invalid failure (code 3, v1, epoch 1, request 5, 53 bytes). With 5 outstanding the connection stays open; with nothing outstanding the receiver closes without a reply.

```text
35 00 00 00 01 00 03 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 17 00 00 00 54 68 65 20 6d 65 73 73 61 67 65 20 69 73 20 69 6e 76 61 6c 69 64 2e
```

## OK (operation 4)

- O1: OK(0) for Detach without a result ID (v1, epoch 1, request 1, 32 bytes). Not for a first Input numbered 1: that epoch needs Watch 1 plus a full-state Ack first, so use request 2 after Watch 1.

```text
20 00 00 00 01 00 04 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- O2: OK(1) returning scope-0 handle 1 for Open (v1, epoch 1, request 1, 32 bytes).

```text
20 00 00 00 01 00 04 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

- O3: OK(0) for Seen or a retired result ID (v1, epoch 1, request 4, 32 bytes).

```text
20 00 00 00 01 00 04 00 01 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

## Tree (operation 5)

- T1: Empty scope 0, layout 1, shares (64, 128, 512, 512), 0 projects, 0 parks (46 bytes).

```text
2e 00 00 00 01 00 05 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 00 40 00 80 00 00 02 00 02 00 00 00 00
```

- T2: Scope 0 with Project 1 ('app'), View 2 ('View 1', Leaf 3), live Pane 3 without watch or run (154 bytes).

```text
9a 00 00 00 01 00 05 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 00 40 00 80 00 00 02 00 02 01 00 01 00 00 00 00 00 00 00 03 00 00 00 61 70 70 01 00 02 00 00 00 00 00 00 00 06 00 00 00 56 69 65 77 20 31 00 03 00 00 00 00 00 00 00 01 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- T3: Scope 0, layout 2, Pane 3 with watch 2, droppedReplies 1, authenticated run 1 ('agent') Needs you with decision prompt serial 1, kind 2, actions 6, question 'Run?' (163 bytes).

```text
a3 00 00 00 01 00 05 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 02 00 00 00 00 00 00 00 40 00 80 00 00 02 00 02 01 00 01 00 00 00 00 00 00 00 03 00 00 00 61 70 70 01 00 02 00 00 00 00 00 00 00 06 00 00 00 56 69 65 77 20 31 00 03 00 00 00 00 00 00 00 01 00 03 00 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 05 00 00 00 61 67 65 6e 74 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 06 04 00 00 00 52 75 6e 3f 01 00 00
```

## Structural and lifecycle commands (operations 10..21)

- C1: 10 Open(layout=0, folder='/work', start=Start('', Size(80, 24))) (v1, epoch 1, request 1, 49 bytes).

```text
31 00 00 00 01 00 0a 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 05 00 00 00 2f 77 6f 72 6b 00 00 00 00 50 00 18 00
```

- C2: 20 Watch(pane=3) (v1, epoch 1, request 2, 32 bytes).

```text
20 00 00 00 01 00 14 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- C3: 19 Detach() (v1, epoch 1, request 3, 24 bytes).

```text
18 00 00 00 01 00 13 00 01 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- C4: 11 NewView(layout=1, project=1, start=Start('', Size(80, 24))) (v1, epoch 1, request 2, 48 bytes).

```text
30 00 00 00 01 00 0b 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 50 00 18 00
```

- C5: 12 Divide(layout=2, pane=3, axis=0, start=Start('', Size(80, 24))) (v1, epoch 1, request 3, 49 bytes).

```text
31 00 00 00 01 00 0c 00 01 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 50 00 18 00
```

- C6: 13 Move(layout=3, pane=4, beside=3, edge=1) (v1, epoch 1, request 4, 49 bytes).

```text
31 00 00 00 01 00 0d 00 01 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01
```

- C7: 14 Swap(layout=4, pane=3, other=4) (v1, epoch 1, request 5, 48 bytes).

```text
30 00 00 00 01 00 0e 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00
```

- C8: 15 Proportion(layout=5, first=3, second=4, ratio=6000) (v1, epoch 1, request 6, 50 bytes).

```text
32 00 00 00 01 00 0f 00 01 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 70 17
```

- C9: 17 Close(layout=6, kind=1, target=2) parks View 2 (v1, epoch 1, request 7, 41 bytes).

```text
29 00 00 00 01 00 11 00 01 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00 01 02 00 00 00 00 00 00 00
```

- C10: 18 Restore(layout=7, park=6) restores View 2 and returns OK(2) (v1, epoch 1, request 8, 40 bytes). Requires park 6 from C9 to bind target View 2, with the ID surviving until result start.

```text
28 00 00 00 01 00 12 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00
```

- C11: 21 Unwatch(pane=3, watch=2) (v1, epoch 1, request 9, 40 bytes).

```text
28 00 00 00 01 00 15 00 01 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

## Input (operation 22)

- I1: 22 Input Key: pane 3, watch 2, press 'KeyA', mods 0, consumed 0, composing false, text 'a', unshifted 97 (64 bytes).

```text
40 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 01 04 00 00 00 4b 65 79 41 00 00 00 00 00 01 00 00 00 61 61 00 00 00
```

- I2: 22 Input Pointer: pane 3, watch 2, press button 1, mods 0, x=1.0f, y=2.0f (53 bytes).

```text
35 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 01 00 00 00 00 80 3f 00 00 00 40
```

- I3: 22 Input Paste: pane 3, watch 2, text 'hi\n' (48 bytes).

```text
30 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 02 03 00 00 00 68 69 0a
```

- I4: 22 Input Commit: pane 3, watch 2, text 'ok' (47 bytes).

```text
2f 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 02 00 00 00 6f 6b
```

## History commands (operations 23 and 24)

- HC1: 23 Bounds(pane=3) (v1, epoch 1, request 8, 32 bytes).

```text
20 00 00 00 01 00 17 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- HC2: 24 Range(pane=3, generation=1, first=0, count=1) (v1, epoch 1, request 9, 50 bytes).

```text
32 00 00 00 01 00 18 00 01 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00
```

- HC3: 24 Range(pane=3, generation=1, first=5, count=10) (v1, epoch 1, request 10, 50 bytes).

```text
32 00 00 00 01 00 18 00 01 00 00 00 00 00 00 00 0a 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 0a 00
```

## History results (operations 33 and 34)

- HR1: 33 HistoryBounds(pane=3, generation=1, first=0, end=0) empty history (request 8, 56 bytes).

```text
38 00 00 00 01 00 21 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- HR2: 33 HistoryBounds(pane=3, generation=1, first=0, end=10) ten lines (request 8, 56 bytes).

```text
38 00 00 00 01 00 21 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 0a 00 00 00 00 00 00 00
```

- HR3: 34 Lines(pane=3, generation=1, first=0, 1 unwrapped line with 1 cell 'a') (request 9, 71 bytes).

```text
47 00 00 00 01 00 22 00 01 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 61
```

## Lease commands (operations 25, 26, and 27)

- LC1: 25 Acquire(pane=3) (v1, epoch 1, request 11, 32 bytes).

```text
20 00 00 00 01 00 19 00 01 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- LC2: 26 Resize(pane=3, lease=11, size=(80, 24)) (v1, epoch 1, request 12, 44 bytes).

```text
2c 00 00 00 01 00 1a 00 01 00 00 00 00 00 00 00 0c 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 50 00 18 00
```

- LC3: 27 Release(pane=3, lease=11) (v1, epoch 1, request 13, 40 bytes).

```text
28 00 00 00 01 00 1b 00 01 00 00 00 00 00 00 00 0d 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00
```

## Lease result and notice (operations 35 and 36)

- LH1: 35 Lease(pane=3, lease=11, durationMs=30000) full remaining duration (request 11, 44 bytes).

```text
2c 00 00 00 01 00 23 00 01 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 30 75 00 00
```

- LH2: 35 Lease(pane=3, lease=11, durationMs=12500) (request 11, 44 bytes). The result waited 17500 ms after grant, with writer progress inside the stall bound; durationMs is the remaining time, not pre-grant waiting.

```text
2c 00 00 00 01 00 23 00 01 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 d4 30 00 00
```

- LH3: 36 LeaseEnded(pane=3, lease=11) unsolicited notice after Lease finishes (request 0, 40 bytes).

```text
28 00 00 00 01 00 24 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00
```

## Agent commands (operations 28 and 29)

- A1: 28 Reply kind 2 denial with empty text (mask 6, tail 02 02 00 00 00 00, 62 bytes). With a published prompt, a valid grant and readiness, and all earlier gates passing, the Host returns OK; a matching mask alone never suffices before publication.

```text
3e 00 00 00 01 00 1c 00 01 00 00 00 00 00 00 00 0e 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 02 00 00 00 00
```

- A2: 28 Reply kind 2 denial with text 'x' (tail 02 02 01 00 00 00 78, 63 bytes). After all earlier gates pass, the Host returns numbered Invalid at step 6.

```text
3f 00 00 00 01 00 1c 00 01 00 00 00 00 00 00 00 0f 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 02 01 00 00 00 78
```

- A3: 29 Seen(pane=3, run=1, completion=1) (request 16, 48 bytes).

```text
30 00 00 00 01 00 1d 00 01 00 00 00 00 00 00 00 10 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

## Picture (operation 30)

- P1: Full 1x1 blank picture (pane 3, watch 2, base 0, target 1, from (0,0), to (1,1), empty title, 105 bytes).

```text
69 00 00 00 01 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- P2: Full 1x1 picture with bar cursor, bracketed paste flag 4, title 'sh', cell 'a' (base 0, target 2, 108 bytes).

```text
6c 00 00 00 01 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 01 01 04 00 00 02 00 00 00 73 68 00 00 01 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 61
```

- P3: Patch 1x2 picture (base 1, target 2, from (1,2), to (1,2), 1 move row 1->0 count 1, 1 span row 1 cell 'b', 112 bytes).

```text
70 00 00 00 01 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 02 00 01 00 02 00 00 00 01 00 00 01 00 00 00 00 00 00 00 01 00 01 00 00 00 01 00 01 00 01 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 62
```

## Ack (operation 31)

- K1: Matching full-state Ack (pane 3, watch 2, base 0, target 1, 56 bytes). Host adopts target 1, enables readiness, and releases credit.

```text
38 00 00 00 01 00 1f 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

- K2: Matching patch Ack (pane 3, watch 2, base 1, target 2, 56 bytes). Host adopts target 2 and releases credit.

```text
38 00 00 00 01 00 1f 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

- K3: Malformed obsolete-watch Ack with target 0 (watch 99, target 0, 56 bytes). Validation precedes obsolete ignore: fatal Invalid (case 4).

```text
38 00 00 00 01 00 1f 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 63 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

## Reject (operation 32)

- R1: Matching patch Reject (pane 3, watch 2, base 1, target 2, 56 bytes). Host releases credit and sends full state.

```text
38 00 00 00 01 00 20 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

- R2: Matching full-state Reject (pane 3, watch 2, base 0, target 1, 56 bytes). Fatal Invalid (case 4). Flight, base, and readiness stay unchanged.

```text
38 00 00 00 01 00 20 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

- R3: Valid obsolete-watch Reject (pane 3, watch 99, base 1, target 2, 56 bytes). Record validation passes and Host ignores it.

```text
38 00 00 00 01 00 20 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 63 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

## Framing and stream precedence

- S1: Invalid total length 23 (4 bytes). Receiver applies case 3 immediately at byte 4 without a reply.

```text
17 00 00 00
```

- S2: Stale epoch 2 with version 2 and operation 37 (24 bytes). Host consumes 24 bytes and continues without a reply.

```text
18 00 00 00 02 00 25 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- S3: Current epoch 1, v1, unassigned operation 37 declaring length 25 (24-byte header). Host latches Unsupported at byte 24 without waiting for byte 25, finishes any started frame, sends F2, and closes (case 4).

```text
19 00 00 00 01 00 25 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- S4: Valid Hello H1 followed immediately by 00 00 00 00 in one read or two (74 bytes). Host starts Welcome (consuming the epoch), then applies case 3 on zero length. Peer observes a 0..N byte prefix of the selected Welcome answer (N is its exact length: 84 for minimal W1, 90 with the legal 6-byte suffix), no Failure, and close. The four zero bytes MUST NOT start another frame; intervening Tree output may appear between reads.

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 ff ff ff ff ff ff ff ff 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 01 00 00 00 00
```

- S5: Current epoch 1, version 2, raw operation 30 received by a v1 Client (24 bytes). Step 2 fails before operation 30 dispatch. Client applies case 4 with fatal Invalid.

```text
18 00 00 00 02 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- S6: First command in epoch 1 using request number 2 (19 Detach, request 2, 24 bytes). Step 5 requires 1. Host applies case 4 with fatal Invalid.

```text
18 00 00 00 01 00 13 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

- S7: Current epoch 1, v1, unassigned operation 16 declaring length 24 (24-byte header). Step 3 rejects operation 16 as Unsupported. Host applies case 4 with fatal Failure code 2.

```text
18 00 00 00 01 00 10 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

## New exact vectors

Concatenate groups; 00xN denotes exactly N zero octets. Assume writable, authenticated, authorized streams, available slots, unexpired deadlines, Host v1 with hard maxima, and no EOF. Offsets are zero-based.

- N1: Maximum optional budget, first Detach (4120 bytes). Unknown tag 65535 with a 4090-byte payload plus 6 header bytes. The Host skips it, sends OK(0) for request 1, finishes, and detaches.

```text
18 10 00 00 01 00 13 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 ff ff fa 0f 00 00
```
followed by 4090 payload bytes, then the 32-byte O1 result for request 1.

- N2: Oversized Hello optional area, no more bytes offered (44 bytes available, 4167 declared). After v1 selection, 4167-70=4097 exceeds the 4096-byte optional budget. Negotiation returns Invalid now; it MUST NOT wait for the other 4123 bytes.

```text
47 10 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 00 00 00
```

- N3: Reserved Pointer modifier (53 bytes). After commands 1..4, bit 10 at bytes 43..44 makes the record malformed. Fatal unnumbered Invalid, no event, even with an obsolete watch.

```text
35 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 01 00 04 00 00 80 3f 00 00 00 40
```

- N4: One above the maximum negotiated frame (4 bytes). Length 50331649. Silent close at byte four without header allocation or Failure.

```text
01 00 00 03
```

- N5: Exact maximum-grid fit (mode 1, limits (42475089, 1024, 512, 64, 4096, 1048576, 256)). Welcome with those limits and features 0: 81+4096+512x(7+1024x81)=42475089 exactly. Equality is sufficient.

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 00 00 00 51 1e 88 02 00 04 00 02 40 00 10 00 00 10 00 00 01 01
```
