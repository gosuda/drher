# Wire fixtures and declarations

[Plan](README.md) · [Evidence](experiments.md)

Keep the hand-authored examples independent of the encoder. Test the document loader and the codec as separate steps.

## V1 Seed every whole vector before its prefixes

**P1 · Inventory**

[The seed loop](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/property_test.lgo#L643-L656) reaches the last byte only when the stride divides the vector length. Of 66 text blocks, 53 contained exactly one declared frame longer than 24 bytes. The loop adds none of those 53 intact. C2 ends at 30 of 32 bytes and P1 at 96 of 105. The deterministic vector suite remains separate.

Add each full vector once, then iterate only strict prefixes. A test callback should observe each exact frame once per fixture. Remove the explicit full seed to prove the test. See the [independent count](experiments.md#whole-frame-seeds).

## V2 Reject ambiguous fixture labels and fences

**P2 · Source**

The [fixture contract](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/vectors.md#L6-L18) gives a label one caption and one octet block. The [loader](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/vectors_file_test.lgo#L53-L94) flushes at both the closing fence and the following caption. It overwrites an existing map entry and never clears the flushed state. A duplicate label can replace a fixture silently. The floor of 52 entries is below the 66 currently present.

Consume a caption exactly once and commit its block on a matching closing fence. Report the label and line of duplicate, empty, missing, extra and unterminated blocks. Check the caption's decision byte against the logical input to that decision. F2 stops at byte 24 despite a declared length of 62. For [N1](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/vectors.md#L434-L439), count its explicit continuation of 4,090 zero bytes with the 30-byte prefix. Use a temporary fixture with duplicate labels and different valid bodies. Keep the other 65 labels intact. Restoring last-write-wins must fail this test.

## V3 Compare reencoded history fixtures

**P2 · Source**

The [classifier](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/vectors_file_test.lgo#L147-L182) checks the prefix H before the groups HC and HR. All [six history examples](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/vectors.md#L228-L264) reach the [negotiation fallback](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/vectors_file_test.lgo#L303-L321). The [stream check](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/vectors_file_test.lgo#L433-L452) compares bytes returned by the reader with its input. It discards the re-encoded bytes. The [record check](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/vectors_file_test.lgo#L474-L490) compares those bytes and runs admission.

Split labels into the complete uppercase family and decimal ordinal. Route HC and HR through the record check. Keep the special negotiation, stream and partial cases. Require a new unknown family such as HX to fail classification. Change the first line number only on re-encoding HC3 in a scratch tree. The named HC3 comparison must fail even when the reader returned the correct input. Keep this equality scoped to the declared fixtures. Valid alternative encodings remain legal on the wire.

## V4 Check live records against the approved declaration

**P2 · Source**

[Package documentation](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/protospec/spec.lgo#L1-L9) names a generator at `tools/protogen` that is absent from this tree. The [record catalog](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/records.md#L1-L10) and [vector appendix](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/vectors.md#L1-L10) require manual maintenance. [Citation tests](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/protospec/cite_test.lgo#L17-L32) use a frozen reference. A comparison with `git diff --no-index --stat internal/protospec/testdata/baseline/protocol docs/protocol` shows 13 changed chapters and one added catalog. Differences in prose alone establish no byte mismatch.

Document ownership explicitly. Preserve the historical baseline and check the live catalog separately against declaration facts such as operation, field order, widths and limits. Compare structured field values rather than prose formatting. Change a single field bound only in a temporary catalog, require an error naming the record and field, and accept a wording-only edit. Keep independently authored example bytes outside the generator.

## V5 Derive both Open codecs from one layout

**P3 · Design**

[Framing](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/framing.md#L114-L123) requires one compile-time declaration for both directions. [Fixed fields](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/field.lgo#L25-L65) already have compile-time machinery. For Open, [AppendOpen and DecodeOpen](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/command_layout.lgo#L56-L95) separately spell out the variable field order also listed in [the declaration](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/protospec/records.lgo#L70-L78). No incorrect Open bytes were established.

Start with Open. Generate both directions from the same ordered layout, keeping the wire checks separate from numbered admission. Respect the [package boundaries](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/boundary/boundary_test.lgo#L123-L134) by keeping generation outside the product import graph or using LoGOs compile-time facilities within wire. Remove the corresponding hand-written path when migrating each record. Retain borrowed views, exact failure precedence, zero decode allocations and unchanged destination prefixes on error.

Swap the folder and program text in both directions in an isolated build. Self round trips can then agree while an independently encoded Open with distinct, nonempty fields must fail. Verify each cut through the variable fields and compare allocation counts before expanding the migration.
