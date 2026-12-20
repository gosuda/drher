# drher protocol: Test vectors

This appendix gives byte-exact wire examples. `tools/protogen` checks each fixture against the declaration that generates the [record catalog](records.md).
All values are hexadecimal octets separated by single spaces. Unless noted, examples assume version 1, epoch 1, writable streams, no expired deadline, a Host that offers version 1 alone, and the hard maxima of [Limits](records.md#limits) as the selected limits.

## Fixture captions

Each fixture is one list item, a label and a caption, followed by one block of octets.
The caption starts with the stated record, if the fixture has one. Every value names its declared field, at every depth, for example `Size(columns=80, rows=24)`. A value without a name, with an unknown name, or with a repeated name is an error.
A list holds values. A choice is the stated record of its chosen alternative. A quoted string or `hex"..."` gives a byte string, and `hex"00*16"` gives 16 copies of one byte. An `OptionalField` states its `tag`, `length` and `value`. The optional fields of `Hello` and `Welcome` follow the keyword `sections`; those of the other records follow `options`.
Prose follows the record. The final parentheses give the header values by field name, then a semicolon and the clause. Every fixture states its clause; there is no default. The clause states what the declaration decides about the bytes and, when the declaration passes the frame and the outcome depends on state, what the state rules do with it:

`[after L, ]R in P[ with no admitted command] D at byte N[ by S at F][; state, not checked here: E per [sentence](chapter.md#section)]`

- `R` is `Host` or `Client`, the end that reads the bytes, and `P` is its phase, `negotiation` or `session`. `with no admitted command` states a Host that has admitted no command in the epoch.
- `D` is the decision of the declaration: `accepts`, `passes`, `closes` (close without a reply), `skips` (discard a frame of another epoch), or `fails with C` for the failure code `C`. With `accepts` and `passes`, no check of the declaration refuses the frame. `accepts` also states that the receiver applies the frame. `passes` hands the frame to the state rules, and the state part gives their outcome.
- `N` is the number of bytes of the frame that the receiver reads before it decides. The block ends at byte `N`.
- `by S at F` names the stage `S` of the check that decides and the field `F` that it refuses. Stage `wire` checks the frame length, the header and the record. Stage `negotiation` checks the version and epoch of a session header and the values that negotiation selects. Stage `admission` checks the arguments of a command. Acceptance and a close after a valid `Failure` refuse no field.
- `after L` puts the bytes of fixture `L` first. The receiver accepts `L`, then reads this frame, and `N` counts from the start of this frame.
- The state part follows `passes` and only `passes`. `E` is `accepts`, `ignores`, `closes` or `fails with C`, and the link quotes the chapter sentence that decides it. `tools/protogen` checks that the sentence occurs in the linked section. It does not check the outcome.
- A fixture whose prose names a failure cannot state `accepts`: the words are `Invalid`, `fatal`, `close`, `Denied`, `ignored` and `Reject`, in any case and with the endings `s`, `d` or `ed`. Such a fixture states a failure, or `passes` with the outcome of the state rules.

`tools/protogen` computes the decision of the declaration from the declaration and the bytes alone, in protocol order, and requires the stated one.

A `text` block is also a codec vector: the tests of package `wire` decode it. A `hex` block is checked against the declaration only.

Each fixture below is independent unless it states a prior state. A command fixture with request number N assumes only that requests 1 through N-1 were already admitted in the same epoch, not that other fixtures of this appendix ran before it, unless specific commands are named. A numbered result assumes its command is outstanding. Each Input or Reply fixture assumes an open stream with watch 2 live and full-state acknowledged on Pane 3, a valid grant, and, for Reply, prompt delivery as stated. C10 assumes park 6 from C9 binds target View 2.
For aborted writes (case 1, 2, or 3 of [Connection end](framing.md#connection-end)), a peer can observe any byte prefix from zero bytes to the full frame length.

## Hello (operation 1)

- H1: Hello(client=hex"00*16", low=1, high=1, features=0xffffffffffffffff, limits=Limits(frame=2097152, columns=1, rows=1, cluster=1, title=0, input=1, lines=1), peerMode=1) Mode 1 command stream, v1..v1, all features offered, minimal limits; valid Host answer: W1 (length=70, version=0, operation=1, epoch=0, request=0; Host in negotiation accepts at byte 70).

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 ff ff ff ff ff ff ff ff 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 01
```

- H2: Hello(client=hex"0102030405060708090a0b0c0d0e0f10", low=1, high=2, features=1, limits=Limits(frame=2097152, columns=80, rows=24, cluster=8, title=256, input=4096, lines=64), peerMode=0, sections=[OptionalField(tag=1, length=0, value=hex""), OptionalField(tag=2, length=1, value=hex"2a")]) Mode 0 persistent peer, nonzero token, v1..v2, optional sections tag 1 (0 bytes) and tag 2 (1 byte 0x2a); valid Host answer: v1 Welcome with features 0 (length=83, version=0, operation=1, epoch=0, request=0; Host in negotiation accepts at byte 83).

```text
53 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 10 01 00 02 00 01 00 00 00 00 00 00 00 00 00 20 00 50 00 18 00 08 00 01 00 10 00 00 40 00 00 01 00 00 00 00 00 02 00 01 00 00 00 2a
```

- H3: Hello(client=hex"00*16", low=2, high=2) 44-byte prefix declaring length 70 with low=2, high=2; a v1-only Host sends F1 (Version) at byte 44 without waiting for bytes 45..70 (length=70, version=0, operation=1, epoch=0, request=0; Host in negotiation fails with Version at byte 44 by negotiation at Hello.low).

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02 00 02 00
```

## Welcome (operation 2)

- W1: Welcome(instance=hex"000102030405060708090a0b0c0d0e0f", peer=17, epoch=1, version=1, features=0, limits=Limits(frame=2097152, columns=1, rows=1, cluster=1, title=0, input=1, lines=1), peerMode=1) Mode 1 command stream, minimal limits (length=84, version=0, operation=2, epoch=0, request=0; Client in negotiation accepts at byte 84).

```text
54 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 11 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 01
```

- W2: Welcome(instance=hex"000102030405060708090a0b0c0d0e0f", peer=1, epoch=1, version=1, features=0, limits=Limits(frame=2097152, columns=80, rows=24, cluster=8, title=256, input=4096, lines=64), peerMode=0) Mode 0 persistent peer, 80x24 limits (length=84, version=0, operation=2, epoch=0, request=0; Client in negotiation accepts at byte 84).

```text
54 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 20 00 50 00 18 00 08 00 01 00 10 00 00 40 00 00
```

- W3: Welcome(instance=hex"000102030405060708090a0b0c0d0e0f", peer=1, epoch=2, version=1, features=0, limits=Limits(frame=2097152, columns=1, rows=1, cluster=1, title=0, input=1, lines=1), peerMode=0, sections=[OptionalField(tag=1, length=0, value=hex"")]) Mode 0 persistent resume, empty v1 section tag 1 (length=90, version=0, operation=2, epoch=0, request=0; Client in negotiation accepts at byte 90).

```text
5a 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 00 01 00 00 00 00 00
```

## Failure (operation 3)

- F1: Failure(code=1, message='No common protocol version.') Negotiation Version failure; receiver closes without reply (length=57, version=0, operation=3, epoch=0, request=0; Client in negotiation closes at byte 57).

```text
39 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 1b 00 00 00 4e 6f 20 63 6f 6d 6d 6f 6e 20 70 72 6f 74 6f 63 6f 6c 20 76 65 72 73 69 6f 6e 2e
```

- F2: Failure(code=2, message='This operation is not supported.') Fatal session Unsupported failure; receiver closes without reply (length=62, version=1, operation=3, epoch=1, request=0; Host in session closes at byte 62).

```text
3e 00 00 00 01 00 03 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02 00 20 00 00 00 54 68 69 73 20 6f 70 65 72 61 74 69 6f 6e 20 69 73 20 6e 6f 74 20 73 75 70 70 6f 72 74 65 64 2e
```

- F3: Failure(code=3, message='The message is invalid.') Numbered command Invalid failure; with 5 outstanding the connection stays open; with nothing outstanding the receiver closes without a reply (length=53, version=1, operation=3, epoch=1, request=5; Client in session passes at byte 53; state, not checked here: accepts per [a valid current-epoch version-1 `Failure` whose nonzero request number matches an outstanding command resolves that command](framing.md#session-header-order)).

```text
35 00 00 00 01 00 03 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 17 00 00 00 54 68 65 20 6d 65 73 73 61 67 65 20 69 73 20 69 6e 76 61 6c 69 64 2e
```

## OK (operation 4)

- O1: OK(id=0) Detach without a result ID; not for a first Input numbered 1 because that epoch needs Watch 1 plus a full-state Ack first (length=32, version=1, operation=4, epoch=1, request=1; Client in session accepts at byte 32).

```text
20 00 00 00 01 00 04 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- O2: OK(id=1) Scope-0 handle 1 for Open (length=32, version=1, operation=4, epoch=1, request=1; Client in session accepts at byte 32).

```text
20 00 00 00 01 00 04 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

- O3: OK(id=0) Seen or a retired result ID (length=32, version=1, operation=4, epoch=1, request=4; Client in session accepts at byte 32).

```text
20 00 00 00 01 00 04 00 01 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

## Tree (operation 5)

- T1: Tree(scopes=[Scope(layout=1, limits=Counts(projects=64, views=128, panes=512, parks=512), projects=[], parks=[])]) Empty scope 0, layout 1, 0 projects, 0 parks (length=46, version=1, operation=5, epoch=1, request=0; Client in session accepts at byte 46).

```text
2e 00 00 00 01 00 05 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 00 40 00 80 00 00 02 00 02 00 00 00 00
```

- T2: Tree(scopes=[Scope(layout=1, limits=Counts(projects=64, views=128, panes=512, parks=512), projects=[Project(id=1, name='app', views=[View(id=2, name='View 1', root=Leaf(pane=3))], panes=[Pane(id=3, status=0, watch=0, fits=true, droppedReplies=0, agent=AgentStatus(run=0, name='', label=4, completion=0, prompt=Prompt(serial=0, kind=0, actions=0, question=''), authenticated=false))])], parks=[])]) Scope 0 with Project 1, View 2, live Pane 3 without watch or run (length=154, version=1, operation=5, epoch=1, request=0; Client in session accepts at byte 154).

```text
9a 00 00 00 01 00 05 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 00 40 00 80 00 00 02 00 02 01 00 01 00 00 00 00 00 00 00 03 00 00 00 61 70 70 01 00 02 00 00 00 00 00 00 00 06 00 00 00 56 69 65 77 20 31 00 03 00 00 00 00 00 00 00 01 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- T3: Tree(scopes=[Scope(layout=2, limits=Counts(projects=64, views=128, panes=512, parks=512), projects=[Project(id=1, name='app', views=[View(id=2, name='View 1', root=Leaf(pane=3))], panes=[Pane(id=3, status=0, watch=2, fits=true, droppedReplies=1, agent=AgentStatus(run=1, name='agent', label=0, completion=0, prompt=Prompt(serial=1, kind=2, actions=6, question='Run?'), authenticated=true))])], parks=[])]) Scope 0, layout 2, Pane 3 with watch 2, droppedReplies 1, authenticated run 1 Needs you with prompt serial 1 (length=163, version=1, operation=5, epoch=1, request=0; Client in session accepts at byte 163).

```text
a3 00 00 00 01 00 05 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 02 00 00 00 00 00 00 00 40 00 80 00 00 02 00 02 01 00 01 00 00 00 00 00 00 00 03 00 00 00 61 70 70 01 00 02 00 00 00 00 00 00 00 06 00 00 00 56 69 65 77 20 31 00 03 00 00 00 00 00 00 00 01 00 03 00 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 05 00 00 00 61 67 65 6e 74 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 06 04 00 00 00 52 75 6e 3f 01 00 00
```

## Structural and lifecycle commands (operations 10..21)

C1..C3 and C4..C11 are independent command fixtures; each fixture with request number N assumes only prior request numbers 1..N-1 in the same epoch unless named below.

- C1: Open(layout=0, folder='/work', start=Start(program='', size=Size(columns=80, rows=24))) (length=49, version=1, operation=10, epoch=1, request=1; Host in session accepts at byte 49).

```text
31 00 00 00 01 00 0a 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 05 00 00 00 2f 77 6f 72 6b 00 00 00 00 50 00 18 00
```

- C2: Watch(pane=3) (length=32, version=1, operation=20, epoch=1, request=2; Host in session accepts at byte 32).

```text
20 00 00 00 01 00 14 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- C3: Detach() (length=24, version=1, operation=19, epoch=1, request=3; Host in session accepts at byte 24).

```text
18 00 00 00 01 00 13 00 01 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- C4: NewView(layout=1, project=1, start=Start(program='', size=Size(columns=80, rows=24))) (length=48, version=1, operation=11, epoch=1, request=2; Host in session accepts at byte 48).

```text
30 00 00 00 01 00 0b 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 50 00 18 00
```

- C5: Divide(layout=2, pane=3, axis=0, start=Start(program='', size=Size(columns=80, rows=24))) (length=49, version=1, operation=12, epoch=1, request=3; Host in session accepts at byte 49).

```text
31 00 00 00 01 00 0c 00 01 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 50 00 18 00
```

- C6: Move(layout=3, pane=4, beside=3, edge=1) (length=49, version=1, operation=13, epoch=1, request=4; Host in session accepts at byte 49).

```text
31 00 00 00 01 00 0d 00 01 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01
```

- C7: Swap(layout=4, pane=3, other=4) (length=48, version=1, operation=14, epoch=1, request=5; Host in session accepts at byte 48).

```text
30 00 00 00 01 00 0e 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00
```

- C8: Proportion(layout=5, first=3, second=4, ratio=6000) (length=50, version=1, operation=15, epoch=1, request=6; Host in session accepts at byte 50).

```text
32 00 00 00 01 00 0f 00 01 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 70 17
```

- C9: Close(layout=6, kind=1, target=2) Parks View 2 (length=41, version=1, operation=17, epoch=1, request=7; Host in session accepts at byte 41).

```text
29 00 00 00 01 00 11 00 01 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00 01 02 00 00 00 00 00 00 00
```

- C10: Restore(layout=7, park=6) Restores View 2 and returns OK(2); requires park 6 from C9 to bind target View 2, with the ID surviving until result start (length=40, version=1, operation=18, epoch=1, request=8; Host in session accepts at byte 40).

```text
28 00 00 00 01 00 12 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00
```

- C11: Unwatch(pane=3, watch=2) (length=40, version=1, operation=21, epoch=1, request=9; Host in session accepts at byte 40).

```text
28 00 00 00 01 00 15 00 01 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

## Input (operation 22)

Each input fixture assumes an open stream where watch 2 is live and full-state acknowledged on Pane 3, with consecutive prior request numbers in the same epoch.

- I1: Input(pane=3, watch=2, event=Key(action=1, key='KeyA', mods=0, consumed=0, composing=false, text='a', unshifted=97)) (length=64, version=1, operation=22, epoch=1, request=4; Host in session accepts at byte 64).

```text
40 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 01 04 00 00 00 4b 65 79 41 00 00 00 00 00 01 00 00 00 61 61 00 00 00
```

- I2: Input(pane=3, watch=2, event=Pointer(action=0, button=1, mods=0, x=1.0, y=2.0)) (length=53, version=1, operation=22, epoch=1, request=5; Host in session accepts at byte 53).

```text
35 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 01 00 00 00 00 80 3f 00 00 00 40
```

- I3: Input(pane=3, watch=2, event=Paste(text='hi\n')) (length=48, version=1, operation=22, epoch=1, request=6; Host in session accepts at byte 48).

```text
30 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 02 03 00 00 00 68 69 0a
```

- I4: Input(pane=3, watch=2, event=Commit(text='ok')) (length=47, version=1, operation=22, epoch=1, request=7; Host in session accepts at byte 47).

```text
2f 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 02 00 00 00 6f 6b
```

## History commands (operations 23 and 24)

- HC1: Bounds(pane=3) (length=32, version=1, operation=23, epoch=1, request=8; Host in session accepts at byte 32).

```text
20 00 00 00 01 00 17 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- HC2: Range(pane=3, generation=1, first=0, count=1) (length=50, version=1, operation=24, epoch=1, request=9; Host in session accepts at byte 50).

```text
32 00 00 00 01 00 18 00 01 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00
```

- HC3: Range(pane=3, generation=1, first=5, count=10) (length=50, version=1, operation=24, epoch=1, request=10; Host in session accepts at byte 50).

```text
32 00 00 00 01 00 18 00 01 00 00 00 00 00 00 00 0a 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 0a 00
```

## History results (operations 33 and 34)

- HR1: HistoryBounds(pane=3, generation=1, first=0, end=0) Empty history (length=56, version=1, operation=33, epoch=1, request=8; Client in session accepts at byte 56).

```text
38 00 00 00 01 00 21 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- HR2: HistoryBounds(pane=3, generation=1, first=0, end=10) Ten lines (length=56, version=1, operation=33, epoch=1, request=8; Client in session accepts at byte 56).

```text
38 00 00 00 01 00 21 00 01 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 0a 00 00 00 00 00 00 00
```

- HR3: Lines(pane=3, generation=1, first=0, lines=[Line(wrapped=false, cells=[Cell(width=0, link=false, foreground=Color(kind=0, redOrIndex=0, green=0, blue=0), background=Color(kind=0, redOrIndex=0, green=0, blue=0), line=Color(kind=0, redOrIndex=0, green=0, blue=0), attributes=0, underline=0, length=1, cluster='a')])]) 1 unwrapped line with 1 cell 'a' (length=71, version=1, operation=34, epoch=1, request=9; Client in session accepts at byte 71).

```text
47 00 00 00 01 00 22 00 01 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 61
```

## Lease commands (operations 25, 26, and 27)

- LC1: Acquire(pane=3) (length=32, version=1, operation=25, epoch=1, request=11; Host in session accepts at byte 32).

```text
20 00 00 00 01 00 19 00 01 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00
```

- LC2: Resize(pane=3, lease=11, size=Size(columns=80, rows=24)) (length=44, version=1, operation=26, epoch=1, request=12; Host in session accepts at byte 44).

```text
2c 00 00 00 01 00 1a 00 01 00 00 00 00 00 00 00 0c 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 50 00 18 00
```

- LC3: Release(pane=3, lease=11) (length=40, version=1, operation=27, epoch=1, request=13; Host in session accepts at byte 40).

```text
28 00 00 00 01 00 1b 00 01 00 00 00 00 00 00 00 0d 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00
```

## Lease result and notice (operations 35 and 36)

- LH1: Lease(pane=3, lease=11, durationMs=30000) Full remaining duration (length=44, version=1, operation=35, epoch=1, request=11; Client in session accepts at byte 44).

```text
2c 00 00 00 01 00 23 00 01 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 30 75 00 00
```

- LH2: Lease(pane=3, lease=11, durationMs=12500) The result waited 17500 ms after grant, with writer progress inside the stall bound; durationMs is the remaining time, not pre-grant waiting (length=44, version=1, operation=35, epoch=1, request=11; Client in session accepts at byte 44).

```text
2c 00 00 00 01 00 23 00 01 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00 d4 30 00 00
```

- LH3: LeaseEnded(pane=3, lease=11) Unsolicited notice after Lease finishes (length=40, version=1, operation=36, epoch=1, request=0; Client in session accepts at byte 40).

```text
28 00 00 00 01 00 24 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 0b 00 00 00 00 00 00 00
```

## Agent commands (operations 28 and 29)

- A1: Reply(pane=3, watch=2, run=1, prompt=1, kind=2, action=2, text='') Kind 2 denial with empty text (mask 6); with a published prompt, a valid grant and readiness, and all earlier gates passing, the Host returns OK; a matching mask alone never suffices before publication (length=62, version=1, operation=28, epoch=1, request=14; Host in session accepts at byte 62).

```text
3e 00 00 00 01 00 1c 00 01 00 00 00 00 00 00 00 0e 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 02 00 00 00 00
```

- A2: Reply(pane=3, watch=2, run=1, prompt=1, kind=2, action=2, text='x') Kind 2 denial with text 'x'; after all earlier gates pass, the Host returns numbered Invalid at step 6 (length=63, version=1, operation=28, epoch=1, request=15; Host in session fails with Invalid at byte 63 by admission at Reply.text).

```text
3f 00 00 00 01 00 1c 00 01 00 00 00 00 00 00 00 0f 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 02 01 00 00 00 78
```

- A3: Seen(pane=3, run=1, completion=1) (length=48, version=1, operation=29, epoch=1, request=16; Host in session accepts at byte 48).

```text
30 00 00 00 01 00 1d 00 01 00 00 00 00 00 00 00 10 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

## Picture (operation 30)

- P1: Picture(pane=3, watch=2, base=0, target=1, from=SourceSize(columns=0, rows=0), to=Size(columns=1, rows=1), cursor=Cursor(column=0, row=0, shape=0, visible=true), modes=Modes(flags=0, reporting=0, encoding=0), title='', moves=[], spans=[Span(row=0, column=0, wrapped=false, count=1, cells=[Cell(width=0, link=false, foreground=Color(kind=0, redOrIndex=0, green=0, blue=0), background=Color(kind=0, redOrIndex=0, green=0, blue=0), line=Color(kind=0, redOrIndex=0, green=0, blue=0), attributes=0, underline=0, length=0, cluster='')])]) Full 1x1 blank picture (length=105, version=1, operation=30, epoch=1, request=0; Client in session accepts at byte 105).

```text
69 00 00 00 01 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- P2: Picture(pane=3, watch=2, base=0, target=2, from=SourceSize(columns=0, rows=0), to=Size(columns=1, rows=1), cursor=Cursor(column=0, row=0, shape=1, visible=true), modes=Modes(flags=4, reporting=0, encoding=0), title='sh', moves=[], spans=[Span(row=0, column=0, wrapped=false, count=1, cells=[Cell(width=0, link=false, foreground=Color(kind=0, redOrIndex=0, green=0, blue=0), background=Color(kind=0, redOrIndex=0, green=0, blue=0), line=Color(kind=0, redOrIndex=0, green=0, blue=0), attributes=0, underline=0, length=1, cluster='a')])]) Full 1x1 picture with bar cursor, bracketed paste flag 4, title 'sh', cell 'a' (length=108, version=1, operation=30, epoch=1, request=0; Client in session accepts at byte 108).

```text
6c 00 00 00 01 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 01 01 04 00 00 02 00 00 00 73 68 00 00 01 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 61
```

- P3: Picture(pane=3, watch=2, base=1, target=2, from=SourceSize(columns=1, rows=2), to=Size(columns=1, rows=2), cursor=Cursor(column=0, row=1, shape=0, visible=true), modes=Modes(flags=0, reporting=0, encoding=0), title='', moves=[MoveRows(source=1, destination=0, count=1)], spans=[Span(row=1, column=0, wrapped=false, count=1, cells=[Cell(width=0, link=false, foreground=Color(kind=0, redOrIndex=0, green=0, blue=0), background=Color(kind=0, redOrIndex=0, green=0, blue=0), line=Color(kind=0, redOrIndex=0, green=0, blue=0), attributes=0, underline=0, length=1, cluster='b')])]) Patch 1x2 picture, 1 move row 1->0 count 1, 1 span row 1 cell 'b' (length=112, version=1, operation=30, epoch=1, request=0; Client in session accepts at byte 112).

```text
70 00 00 00 01 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 02 00 01 00 02 00 00 00 01 00 00 01 00 00 00 00 00 00 00 01 00 01 00 00 00 01 00 01 00 01 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 62
```

## Ack (operation 31)

- K1: Ack(pane=3, watch=2, base=0, target=1) Matching full-state Ack; Host adopts target 1, enables readiness, and releases credit (length=56, version=1, operation=31, epoch=1, request=0; Host in session accepts at byte 56).

```text
38 00 00 00 01 00 1f 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

- K2: Ack(pane=3, watch=2, base=1, target=2) Matching patch Ack; Host adopts target 2 and releases credit (length=56, version=1, operation=31, epoch=1, request=0; Host in session accepts at byte 56).

```text
38 00 00 00 01 00 1f 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

- K3: Ack(pane=3, watch=99, base=1, target=0) Malformed obsolete-watch Ack with target 0; validation precedes obsolete ignore: fatal Invalid (case 4) (length=56, version=1, operation=31, epoch=1, request=0; Host in session fails with Invalid at byte 56 by wire at Ack.target).

```text
38 00 00 00 01 00 1f 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 63 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

## Reject (operation 32)

- R1: Reject(pane=3, watch=2, base=1, target=2) Matching patch Reject; Host releases credit and sends full state (length=56, version=1, operation=32, epoch=1, request=0; Host in session passes at byte 56; state, not checked here: accepts per [On a matching `Reject` with a positive base, the Host MUST release credit](pictures-and-credit.md#credit-and-resume)).

```text
38 00 00 00 01 00 20 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

- R2: Reject(pane=3, watch=2, base=0, target=1) Matching full-state Reject; fatal Invalid (case 4); flight, base, and readiness stay unchanged (length=56, version=1, operation=32, epoch=1, request=0; Host in session passes at byte 56; state, not checked here: fails with Invalid per [A matching `Reject` with base zero is a fatal frame error](pictures-and-credit.md#credit-and-resume)).

```text
38 00 00 00 01 00 20 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

- R3: Reject(pane=3, watch=99, base=1, target=2) Valid obsolete-watch Reject; record validation passes and Host ignores it (length=56, version=1, operation=32, epoch=1, request=0; Host in session passes at byte 56; state, not checked here: ignores per [the Host MUST ignore `Ack` and `Reject` for obsolete subscriptions](pictures-and-credit.md#credit-and-resume)).

```text
38 00 00 00 01 00 20 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 63 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

## Framing and stream precedence

- S1: Invalid total length 23. Receiver applies case 3 immediately at byte 4 without a reply (length=23; Host in session closes at byte 4 by wire at header.length).

```text
17 00 00 00
```

- S2: Stale epoch 2 with version 2 and operation 37. Host consumes 24 bytes and continues without a reply (length=24, version=2, operation=37, epoch=2, request=0; Host in session skips at byte 24 by negotiation at header.epoch).

```text
18 00 00 00 02 00 25 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- S3: Current epoch 1, v1, unassigned operation 37 declaring length 25. Host latches Unsupported at byte 24 without waiting for byte 25, finishes any started frame, sends F2, and closes (case 4) (length=25, version=1, operation=37, epoch=1, request=0; Host in session fails with Unsupported at byte 24 by wire at header.operation).

```text
19 00 00 00 01 00 25 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- S4: Valid Hello H1 followed immediately by 00 00 00 00 in one read or two. Host starts Welcome (consuming the epoch), then applies case 3 on zero length. Peer observes a 0..N byte prefix of the selected Welcome answer (N is its exact length: 84 for minimal W1, 90 with the legal 6-byte suffix), no Failure, and close. The four zero bytes MUST NOT start another frame; intervening Tree output may appear between reads (length=0; after H1, Host in session closes at byte 4 by wire at header.length).

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 ff ff ff ff ff ff ff ff 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 01 00 00 00 00
```

- S5: Current epoch 1, version 2, raw operation 30 received by a v1 Client. Step 2 fails before operation 30 dispatch. Client applies case 4 with fatal Invalid (length=24, version=2, operation=30, epoch=1, request=0; Client in session fails with Invalid at byte 24 by negotiation at header.version).

```text
18 00 00 00 02 00 1e 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

- S6: First command in epoch 1, a Detach, using request number 2. Step 5 requires 1. Host applies case 4 with fatal Invalid (length=24, version=1, operation=19, epoch=1, request=2; Host in session with no admitted command fails with Invalid at byte 24 by wire at header.request).

```text
18 00 00 00 01 00 13 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00
```

- S7: Current epoch 1, v1, unassigned operation 16 declaring length 24. Step 3 rejects operation 16 as Unsupported. Host applies case 4 with fatal Failure code 2 (length=24, version=1, operation=16, epoch=1, request=1; Host in session fails with Unsupported at byte 24 by wire at header.operation).

```text
18 00 00 00 01 00 10 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00
```

## New exact vectors

Concatenate groups; `00xN` denotes exactly N zero octets. Assume writable, authenticated, authorized streams, available slots, unexpired deadlines, Host v1 with hard maxima, and no EOF. Offsets are zero-based.

- N1: Detach(options=[OptionalField(tag=65535, length=4090, value=hex"00*4090")]) Maximum optional budget, first Detach on Client-to-Host stream; unknown tag 65535 with a 4090-byte zero payload plus 6 header bytes; the Host skips it, sends O1 on Host-to-Client, finishes, and detaches (length=4120, version=1, operation=19, epoch=1, request=1; Host in session accepts at byte 4120).

```text
18 10 00 00 01 00 13 00 01 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 ff ff fa 0f 00 00
```
Client-to-Host continuation: `00x4090` (4120 bytes total on Client-to-Host). Host-to-Client result: the 32-byte `O1` frame for request 1.

- N2: Hello(client=hex"00*16", low=1, high=1) Oversized Hello optional area, no more bytes offered; after v1 selection at offsets 40..43, 4167-70=4097 exceeds the 4096-byte optional budget; negotiation returns Invalid at byte 44 without waiting for the remaining 4123 bytes (length=4167, version=0, operation=1, epoch=0, request=0; Host in negotiation fails with Invalid at byte 44 by wire at header.length).

```text
47 10 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00
```

- N3: Input(pane=3, watch=2, event=Pointer(action=0, button=1, mods=0x0400, x=1.0, y=2.0)) Reserved Pointer modifier; with prior request numbers 1..4 admitted, bit 10 at bytes 43..44 makes the record malformed; fatal unnumbered Invalid, no event, even with an obsolete watch (length=53, version=1, operation=22, epoch=1, request=5; Host in session fails with Invalid at byte 53 by wire at Input.event.Pointer.mods).

```text
35 00 00 00 01 00 16 00 01 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 01 00 01 00 04 00 00 80 3f 00 00 00 40
```

- N4: One above the maximum negotiated frame. Silent close at byte four without header allocation or Failure (length=50331649; Host in session closes at byte 4 by wire at header.length).

```text
01 00 00 03
```

- N5: Hello(client=hex"00*16", low=1, high=1, features=0, limits=Limits(frame=42475089, columns=1024, rows=512, cluster=64, title=4096, input=1048576, lines=256), peerMode=1) Exact maximum-grid fit; Welcome with those limits and features 0: 81+4096+512*(7+1024*81)=42475089 exactly (length=70, version=0, operation=1, epoch=0, request=0; Host in negotiation accepts at byte 70).

```text
46 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 00 00 00 00 00 00 00 00 51 1e 88 02 00 04 00 02 40 00 10 00 00 10 00 00 01 01
```

### Impossible optional tail prefixes

These prefixes use `hex` blocks: the codec of package `wire` does not decide them yet.

- TAIL1: Hello(client=hex"00*16", low=1, high=1) Impossible 1-byte optional tail (71-70=1 in 1..5); cannot hold a 6-byte section header; Host returns Invalid at byte 44 without waiting for bytes 45..71 (length=71, version=0, operation=1, epoch=0, request=0; Host in negotiation fails with Invalid at byte 44 by wire at header.length).

```hex
47 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00
```

- TAIL2: Hello(client=hex"00*16", low=1, high=1, features=0xffffffffffffffff, limits=Limits(frame=2097152, columns=1, rows=1, cluster=1, title=0, input=1, lines=1), peerMode=1, sections=[OptionalField(tag=1, length=2)]) Section header whose declared payload (2 bytes) exceeds the 1 remaining byte of the 77-byte frame; Host returns Invalid at byte 76 without waiting for byte 77 (length=77, version=0, operation=1, epoch=0, request=0; Host in negotiation fails with Invalid at byte 76 by wire at Hello.sections[0].length).

```hex
4d 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01 00 01 00 ff ff ff ff ff ff ff ff 00 00 20 00 01 00 01 00 01 00 00 01 00 00 00 01 00 01 01 00 02 00 00 00
```
