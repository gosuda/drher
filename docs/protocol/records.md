# drher protocol: Records

This catalog is maintained by hand and is not generated, and is checked against the closed declaration in `internal/protospec/spec.lgo` over operations, field order, widths and bounds, while a prose-only edit does not change that check. Keep the tables consistent with [Framing](framing.md) and the other protocol chapters; when one changes a field, limit, or code, update the others to match. A conforming implementation MUST generate its codecs from one closed declaration as [Framing](framing.md#record-notation) requires.

The [notation](#notation) defines the types. Read fields in table order without names or padding. All offsets start at zero.
Only the header and operation tables use frame-relative offsets. Field types use type-relative offsets. Start again at each nested value, optional section, list or array element, and chosen record after its tag.
In a bound, a backticked limit name denotes the selected field of [Limits](#limits), even if the record has a field of the same name.
In an offset or size, a variable field name counts the bytes beyond its fixed prefix. For a list, n is its encoded element count. For an array, n is the value of its count field. Sum individual element widths for `0 <= i < n`. An empty sum is zero.

Each range applies at one stage. A wire bound applies during record validation: a value outside it makes the record malformed. A command argument outside its admission range still decodes as its full scalar type. Apply the [numbered failure order](../protocol.md#authority-and-failures), including authority checks, before refusing it. In a record that is not a command, such as `Picture`, a command argument range is a wire bound. Offers and selections use the [negotiation checks](negotiation.md#host-decision). The `Hello` mode range applies at step 5 of those checks.

## Notation

| Type | Bytes | Encoding |
| --- | ---: | --- |
| `u8` | 1 | unsigned integer of 8 bits, least significant byte first |
| `u16` | 2 | unsigned integer of 16 bits, least significant byte first |
| `u32` | 4 | unsigned integer of 32 bits, least significant byte first |
| `u64` | 8 | unsigned integer of 64 bits, least significant byte first |
| `f32` | 4 | IEEE 754 binary32, least significant byte first |
| `bool` | 1 | one byte: 0 for false, 1 for true |
| `Token` | 16 | 16 opaque bytes |
| `ID` | 8 | a nonzero `u64`; a field that permits zero has the type `u64` |
| `Handle` | 8 | a layout reference: a `u64` with a scope number in the high 6 bits and a nonzero serial in the low 58 bits; a `layout` field whose wire bound permits zero holds zero or a `Handle` |
| Text | 4 + length | a `u32` byte count, then that many bytes of UTF-8, at most the bound of the field |
| List of `T` | 2 + elements | a `u16` element count, then that many elements, at most the bound of the field |
| Array of `T` | elements | as many elements as the earlier count field states, without a count of its own |
| a [record type](#field-types) | its fields | the fields of the named record type in table order, without names, tags or padding |
| a [choice type](#field-types) | 1 + chosen record | a `u8` tag, then the fields of the record that the tag selects |

## Frame header

Every frame is the 24-byte header and then one record.

| Offset | Bytes | Type | Field | Meaning |
| ---: | ---: | --- | --- | --- |
| 0 | 4 | `u32` | `length` | total frame length, header included |
| 4 | 2 | `u16` | `version` | 0 in negotiation; the selected version in the session |
| 6 | 2 | `u16` | `operation` | the operation number of the record |
| 8 | 8 | `u64` | `epoch` | 0 in negotiation; the admitted epoch in the session |
| 16 | 8 | `u64` | `request` | 0 for negotiation and unnumbered frames; 1 or higher otherwise |
| 24 | length minus 24 | Record | record | the fields of the operation, then its optional fields |

## Byte limits

| Limit | Value |
| --- | --- |
| Header | 24 bytes |
| Frame length | 24..8192 bytes during negotiation; 24..`frame` after it, header included |
| Offers and selections | [Limits](#limits) |
| Optional fields | at most 4096 bytes per frame, tags and lengths included |
| One optional field | 6 bytes at least, including [tag and length](#optionalfield) |
| `Hello` | 70 bytes without sections; 76..4166 bytes with sections |
| `Welcome` | 84 bytes without sections; 90..4180 bytes with sections |
| Maximum full-state `Picture` without optional fields | 81 + title + rows * (7 + columns * (17 + cluster)) bytes |
| Maximum full-state `Picture` at the hard `Limits`, without optional fields | 42475089 bytes |
| Maximum full-state `Picture` at the hard `Limits`, with optional fields | at most 42479185 bytes |
| Row moves of a patch | at most 3072 bytes |

## Version and features

| Value | Declared |
| --- | --- |
| Protocol version of these records | 1 |
| Selectable feature bits of version 1 | none: the mask is 0 |

[Negotiation](negotiation.md#host-decision) selects the version and the features.

## Peer modes

`Hello.peerMode` offers a mode and `Welcome.peerMode` echoes it. The mode fixes the Client token of the offer and the ranges of the Peer and the epoch of the answer. [Negotiation](negotiation.md#host-decision) and [registration](registry-and-admission.md#identity-and-request-order) apply them.

| Mode | Client token | Peer | Epoch |
| ---: | --- | --- | --- |
| 0 | nonzero | 1..16 | 1..`2^64 - 1` |
| 1 | zero | 17..`2^64 - 1` | 1..1 |

## Operations

| Operation | Record | Phase | Direction | Request number | Rules |
| ---: | --- | --- | --- | --- | --- |
| 1 | [`Hello`](#1-hello) | Negotiation | Client to Host | 0 | [negotiation.md](negotiation.md) |
| 2 | [`Welcome`](#2-welcome) | Negotiation | Host to Client | 0 | [negotiation.md](negotiation.md) |
| 3 | [`Failure`](#3-failure) | Negotiation | Host to Client | 0 | [protocol.md](../protocol.md#authority-and-failures) |
| 3 | [`Failure`](#3-failure) | Session | Client to Host | 0 | [protocol.md](../protocol.md#authority-and-failures) |
| 3 | [`Failure`](#3-failure) | Session | Host to Client | 0 | [protocol.md](../protocol.md#authority-and-failures) |
| 3 | [`Failure`](#3-failure) | Session | Host to Client | the number of the command | [protocol.md](../protocol.md#authority-and-failures) |
| 4 | [`OK`](#4-ok) | Session | Host to Client | the number of the command | [commands.md](commands.md) |
| 5 | [`Tree`](#5-tree) | Session | Host to Client | 0 | [tree-and-layout.md](tree-and-layout.md) |
| 10 | [`Open`](#10-open) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 11 | [`NewView`](#11-newview) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 12 | [`Divide`](#12-divide) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 13 | [`Move`](#13-move) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 14 | [`Swap`](#14-swap) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 15 | [`Proportion`](#15-proportion) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 17 | [`Close`](#17-close) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 18 | [`Restore`](#18-restore) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 19 | [`Detach`](#19-detach) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 20 | [`Watch`](#20-watch) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 21 | [`Unwatch`](#21-unwatch) | Session | Client to Host | the command number, 1 or higher | [commands.md](commands.md) |
| 22 | [`Input`](#22-input) | Session | Client to Host | the command number, 1 or higher | [input.md](input.md) |
| 23 | [`Bounds`](#23-bounds) | Session | Client to Host | the command number, 1 or higher | [history.md](history.md) |
| 24 | [`Range`](#24-range) | Session | Client to Host | the command number, 1 or higher | [history.md](history.md) |
| 25 | [`Acquire`](#25-acquire) | Session | Client to Host | the command number, 1 or higher | [leases-and-size.md](leases-and-size.md) |
| 26 | [`Resize`](#26-resize) | Session | Client to Host | the command number, 1 or higher | [leases-and-size.md](leases-and-size.md) |
| 27 | [`Release`](#27-release) | Session | Client to Host | the command number, 1 or higher | [leases-and-size.md](leases-and-size.md) |
| 28 | [`Reply`](#28-reply) | Session | Client to Host | the command number, 1 or higher | [agent.md](agent.md) |
| 29 | [`Seen`](#29-seen) | Session | Client to Host | the command number, 1 or higher | [agent.md](agent.md) |
| 30 | [`Picture`](#30-picture) | Session | Host to Client | 0 | [pictures-and-credit.md](pictures-and-credit.md) |
| 31 | [`Ack`](#31-ack) | Session | Client to Host | 0 | [pictures-and-credit.md](pictures-and-credit.md) |
| 32 | [`Reject`](#32-reject) | Session | Client to Host | 0 | [pictures-and-credit.md](pictures-and-credit.md) |
| 33 | [`HistoryBounds`](#33-historybounds) | Session | Host to Client | the number of the command | [history.md](history.md) |
| 34 | [`Lines`](#34-lines) | Session | Host to Client | the number of the command | [history.md](history.md) |
| 35 | [`Lease`](#35-lease) | Session | Host to Client | the number of the command | [leases-and-size.md](leases-and-size.md) |
| 36 | [`LeaseEnded`](#36-leaseended) | Session | Host to Client | 0 | [leases-and-size.md](leases-and-size.md) |

No record has operation 6 through 9 or 16. Operation 0 and any operation number above 36 are unassigned.

### 1 `Hello`

[Phase, direction and request number](#operations). 70 bytes before optional fields. At most one section per offered version may follow. Rules: [negotiation.md](negotiation.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `client` | `Token` | 16 |  |  |
| 40 | `low` | `u16` | 2 | 1..65535 |  |
| 42 | `high` | `u16` | 2 |  |  |
| 44 | `features` | `u64` | 8 |  |  |
| 52 | `limits` | [`Limits`](#limits) | 17 |  |  |
| 69 | `peerMode` | `u8` | 1 |  | [step 5](negotiation.md#host-decision): 0..1 |

### 2 `Welcome`

[Phase, direction and request number](#operations). 84 bytes before optional fields. At most one section, for the selected version, may follow. Rules: [negotiation.md](negotiation.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `instance` | `Token` | 16 |  |  |
| 40 | `peer` | `ID` | 8 | nonzero |  |
| 48 | `epoch` | `ID` | 8 | nonzero |  |
| 56 | `version` | `u16` | 2 |  |  |
| 58 | `features` | `u64` | 8 |  |  |
| 66 | `limits` | [`Limits`](#limits) | 17 |  |  |
| 83 | `peerMode` | `u8` | 1 |  |  |

### 3 `Failure`

[Phase, direction and request number](#operations). At least 30 bytes before optional fields. No optional field follows. Rules: [protocol.md](../protocol.md#authority-and-failures).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `code` | `u16` | 2 | 1..13 |  |
| 26 | `message` | Text | 4 + length | at most 64 bytes |  |

#### Failure codes

`Failure` is the only failure record. The sender MUST send exactly one of these pairs without optional fields or diagnostics. The receiver MUST reject an unknown code or a message that differs from the table without echoing it.

| Code | Name | Message |
| ---: | --- | --- |
| 1 | Version | No common protocol version. |
| 2 | Unsupported | This operation is not supported. |
| 3 | Invalid | The message is invalid. |
| 4 | Limit | The size exceeds a limit. |
| 5 | Denied | This item is unavailable. |
| 6 | Conflict | The layout changed. |
| 7 | Busy | A request is already active. |
| 8 | Exited | The program has stopped. |
| 9 | NotReady | The screen is not ready for input. |
| 10 | StaleRange | This history range is no longer available. |
| 11 | NoLease | Request control of the size again. |
| 12 | StaleReply | This answer is no longer available. |
| 13 | Failed | The operation failed. |

### 4 `OK`

[Phase, direction and request number](#operations). 32 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `id` | `u64` | 8 |  |  |

### 5 `Tree`

[Phase, direction and request number](#operations). At least 26 bytes before optional fields. Optional fields may follow. Rules: [tree-and-layout.md](tree-and-layout.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `scopes` | List of [`Scope`](#scope) | 2 + sum of (20 + `scopes[i].projects` + `scopes[i].parks`) | at most 64 elements |  |

### 10 `Open`

[Phase, direction and request number](#operations). At least 44 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | zero, or a `Handle` with a nonzero serial |  |
| 32 | `folder` | Text | 4 + length | at most 4096 bytes |  |
| 36 + folder | `start` | [`Start`](#start) | 8 + `program` |  |  |

### 11 `NewView`

[Phase, direction and request number](#operations). At least 48 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | nonzero serial |  |
| 32 | `project` | `ID` | 8 | nonzero |  |
| 40 | `start` | [`Start`](#start) | 8 + `program` |  |  |

### 12 `Divide`

[Phase, direction and request number](#operations). At least 49 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | nonzero serial |  |
| 32 | `pane` | `ID` | 8 | nonzero |  |
| 40 | `axis` | `u8` | 1 |  | 0..1 |
| 41 | `start` | [`Start`](#start) | 8 + `program` |  |  |

### 13 `Move`

[Phase, direction and request number](#operations). 49 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | nonzero serial |  |
| 32 | `pane` | `ID` | 8 | nonzero |  |
| 40 | `beside` | `ID` | 8 | nonzero |  |
| 48 | `edge` | `u8` | 1 |  | 0..3 |

### 14 `Swap`

[Phase, direction and request number](#operations). 48 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | nonzero serial |  |
| 32 | `pane` | `ID` | 8 | nonzero |  |
| 40 | `other` | `ID` | 8 | nonzero |  |

### 15 `Proportion`

[Phase, direction and request number](#operations). 50 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | nonzero serial |  |
| 32 | `first` | `ID` | 8 | nonzero |  |
| 40 | `second` | `ID` | 8 | nonzero |  |
| 48 | `ratio` | `u16` | 2 |  | 1..9999 |

### 17 `Close`

[Phase, direction and request number](#operations). 41 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | nonzero serial |  |
| 32 | `kind` | `u8` | 1 |  | 0..2 |
| 33 | `target` | `ID` | 8 | nonzero |  |

### 18 `Restore`

[Phase, direction and request number](#operations). 40 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `layout` | `Handle` | 8 | nonzero serial |  |
| 32 | `park` | `ID` | 8 | nonzero |  |

### 19 `Detach`

[Phase, direction and request number](#operations). 24 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

No body fields.

### 20 `Watch`

[Phase, direction and request number](#operations). 32 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |

### 21 `Unwatch`

[Phase, direction and request number](#operations). 40 bytes before optional fields. Optional fields may follow. Rules: [commands.md](commands.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `watch` | `ID` | 8 | nonzero |  |

### 22 `Input`

[Phase, direction and request number](#operations). At least 41 bytes before optional fields. Optional fields may follow. Rules: [input.md](input.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `watch` | `ID` | 8 | nonzero |  |
| 40 | `event` | [`Event`](#event) | 1 + chosen record |  |  |

### 23 `Bounds`

[Phase, direction and request number](#operations). 32 bytes before optional fields. Optional fields may follow. Rules: [history.md](history.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |

### 24 `Range`

[Phase, direction and request number](#operations). 50 bytes before optional fields. Optional fields may follow. Rules: [history.md](history.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `generation` | `ID` | 8 | nonzero |  |
| 40 | `first` | `u64` | 8 |  |  |
| 48 | `count` | `u16` | 2 |  | 1..`lines` |

### 25 `Acquire`

[Phase, direction and request number](#operations). 32 bytes before optional fields. Optional fields may follow. Rules: [leases-and-size.md](leases-and-size.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |

### 26 `Resize`

[Phase, direction and request number](#operations). 44 bytes before optional fields. Optional fields may follow. Rules: [leases-and-size.md](leases-and-size.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `lease` | `ID` | 8 | nonzero |  |
| 40 | `size` | [`Size`](#size) | 4 |  |  |

### 27 `Release`

[Phase, direction and request number](#operations). 40 bytes before optional fields. Optional fields may follow. Rules: [leases-and-size.md](leases-and-size.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `lease` | `ID` | 8 | nonzero |  |

### 28 `Reply`

[Phase, direction and request number](#operations). At least 62 bytes before optional fields. Optional fields may follow. Rules: [agent.md](agent.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `watch` | `ID` | 8 | nonzero |  |
| 40 | `run` | `ID` | 8 | nonzero |  |
| 48 | `prompt` | `ID` | 8 | nonzero |  |
| 56 | `kind` | `u8` | 1 |  | 0..2 |
| 57 | `action` | `u8` | 1 |  | 0..2 |
| 58 | `text` | Text | 4 + length | at most `input` bytes | empty when `kind` = 2 |

### 29 `Seen`

[Phase, direction and request number](#operations). 48 bytes before optional fields. Optional fields may follow. Rules: [agent.md](agent.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `run` | `ID` | 8 | nonzero |  |
| 40 | `completion` | `ID` | 8 | nonzero |  |

### 30 `Picture`

[Phase, direction and request number](#operations). At least 81 bytes before optional fields. Optional fields may follow. Rules: [pictures-and-credit.md](pictures-and-credit.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `watch` | `ID` | 8 | nonzero |  |
| 40 | `base` | `u64` | 8 |  |  |
| 48 | `target` | `ID` | 8 | nonzero |  |
| 56 | `from` | [`SourceSize`](#sourcesize) | 4 |  |  |
| 60 | `to` | [`Size`](#size) | 4 | both dimensions must satisfy the [Size ranges](#size) |  |
| 64 | `cursor` | [`Cursor`](#cursor) | 6 |  |  |
| 70 | `modes` | [`Modes`](#modes) | 3 |  |  |
| 73 | `title` | Text | 4 + length | at most `title` bytes |  |
| 77 + title | `moves` | List of [`MoveRows`](#moverows) | 2 + n x 6 | at most `rows` elements |  |
| 79 + title + moves | `spans` | List of [`Span`](#span) | 2 + sum of (7 + `spans[i].cells`) | at most `rows` elements |  |

### 31 `Ack`

[Phase, direction and request number](#operations). 56 bytes before optional fields. Optional fields may follow. Rules: [pictures-and-credit.md](pictures-and-credit.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `watch` | `ID` | 8 | nonzero |  |
| 40 | `base` | `u64` | 8 |  |  |
| 48 | `target` | `ID` | 8 | nonzero |  |

### 32 `Reject`

[Phase, direction and request number](#operations). 56 bytes before optional fields. Optional fields may follow. Rules: [pictures-and-credit.md](pictures-and-credit.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `watch` | `ID` | 8 | nonzero |  |
| 40 | `base` | `u64` | 8 |  |  |
| 48 | `target` | `ID` | 8 | nonzero |  |

### 33 `HistoryBounds`

[Phase, direction and request number](#operations). 56 bytes before optional fields. Optional fields may follow. Rules: [history.md](history.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `generation` | `ID` | 8 | nonzero |  |
| 40 | `first` | `u64` | 8 |  |  |
| 48 | `end` | `u64` | 8 |  |  |

### 34 `Lines`

[Phase, direction and request number](#operations). At least 50 bytes before optional fields. Optional fields may follow. Rules: [history.md](history.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `generation` | `ID` | 8 | nonzero |  |
| 40 | `first` | `u64` | 8 |  |  |
| 48 | `lines` | List of [`Line`](#line) | 2 + sum of (3 + `lines[i].cells`) | at most `lines` elements |  |

### 35 `Lease`

[Phase, direction and request number](#operations). 44 bytes before optional fields. Optional fields may follow. Rules: [leases-and-size.md](leases-and-size.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `lease` | `ID` | 8 | nonzero |  |
| 40 | `durationMs` | `u32` | 4 |  |  |

### 36 `LeaseEnded`

[Phase, direction and request number](#operations). 40 bytes before optional fields. Optional fields may follow. Rules: [leases-and-size.md](leases-and-size.md).

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 24 | `pane` | `ID` | 8 | nonzero |  |
| 32 | `lease` | `ID` | 8 | nonzero |  |

## Optional fields

`Hello` takes at most one section per offered version. `Welcome` takes at most one section, for the selected version. `Failure` takes no optional field. Every other record can take optional fields after its required fields. Each section or optional field uses [OptionalField](#optionalfield).

## Field types

### `Limits`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `frame` | `u32` | 4 |  | offer or selection: 2097152..50331648 |
| 4 | `columns` | `u16` | 2 |  | offer or selection: 1..1024 |
| 6 | `rows` | `u16` | 2 |  | offer or selection: 1..512 |
| 8 | `cluster` | `u8` | 1 |  | offer or selection: 1..64 |
| 9 | `title` | `u16` | 2 |  | offer or selection: 0..4096 |
| 11 | `input` | `u32` | 4 |  | offer or selection: 1..1048576 |
| 15 | `lines` | `u16` | 2 |  | offer or selection: 1..256 |

### `Size`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `columns` | `u16` | 2 |  | 1..`columns` |
| 2 | `rows` | `u16` | 2 |  | 1..`rows` |

### `SourceSize`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `columns` | `u16` | 2 | 0..`columns` |  |
| 2 | `rows` | `u16` | 2 | 0..`rows` |  |

### `Start`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `program` | Text | 4 + length | at most 255 bytes |  |
| 4 + program | `size` | [`Size`](#size) | 4 |  |  |

### `Counts`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `projects` | `u16` | 2 |  |  |
| 2 | `views` | `u16` | 2 |  |  |
| 4 | `panes` | `u16` | 2 |  |  |
| 6 | `parks` | `u16` | 2 |  |  |

### `Prompt`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `serial` | `u64` | 8 |  |  |
| 8 | `kind` | `u8` | 1 | 0..2 |  |
| 9 | `actions` | `u8` | 1 |  |  |
| 10 | `question` | Text | 4 + length | at most 1024 bytes |  |

### `AgentStatus`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `run` | `u64` | 8 |  |  |
| 8 | `name` | Text | 4 + length | at most 255 bytes |  |
| 12 + name | `label` | `u8` | 1 | 0..5 |  |
| 13 + name | `completion` | `u64` | 8 |  |  |
| 21 + name | `prompt` | [`Prompt`](#prompt) | 14 + `question` |  |  |
| 35 + name + prompt | `authenticated` | `bool` | 1 |  |  |

### `Pane`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `id` | `ID` | 8 | nonzero |  |
| 8 | `status` | `u8` | 1 | 0..1 |  |
| 9 | `watch` | `u64` | 8 |  |  |
| 17 | `fits` | `bool` | 1 |  |  |
| 18 | `droppedReplies` | `u64` | 8 |  |  |
| 26 | `agent` | [`AgentStatus`](#agentstatus) | 36 + `name` + `prompt.question` |  |  |

### `Leaf`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `pane` | `ID` | 8 | nonzero |  |

### `Split`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `axis` | `u8` | 1 | 0..1 |  |
| 1 | `ratio` | `u16` | 2 | 1..9999 |  |
| 3 | `first` | [`Node`](#node) | 1 + chosen record |  |  |
| 4 + first | `second` | [`Node`](#node) | 1 + chosen record |  |  |

### `Node`

A `u8` tag selects the record. At most 32 `Split` tags lie on each root-to-leaf path. The final `Leaf` does not count.

| Tag | Record |
| ---: | --- |
| 0 | [`Leaf`](#leaf) |
| 1 | [`Split`](#split) |

### `View`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `id` | `ID` | 8 | nonzero |  |
| 8 | `name` | Text | 4 + length | at most 255 bytes |  |
| 12 + name | `root` | [`Node`](#node) | 1 + chosen record |  |  |

### `Project`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `id` | `ID` | 8 | nonzero |  |
| 8 | `name` | Text | 4 + length | at most 255 bytes |  |
| 12 + name | `views` | List of [`View`](#view) | 2 + sum of (13 + `views[i].name` + `views[i].root`) | at most 128 elements |  |
| 14 + name + views | `panes` | List of [`Pane`](#pane) | 2 + sum of (62 + `panes[i].agent.name` + `panes[i].agent.prompt.question`) | at most 512 elements |  |

### `Park`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `id` | `ID` | 8 | nonzero |  |
| 8 | `project` | `ID` | 8 | nonzero |  |
| 16 | `kind` | `u8` | 1 | 0..2 |  |
| 17 | `target` | `ID` | 8 | nonzero |  |
| 25 | `remainingMs` | `u16` | 2 | 1..8000 |  |
| 27 | `charge` | [`Counts`](#counts) | 8 |  |  |

### `Scope`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `layout` | `Handle` | 8 | nonzero serial |  |
| 8 | `limits` | [`Counts`](#counts) | 8 |  |  |
| 16 | `projects` | List of [`Project`](#project) | 2 + sum of (16 + `projects[i].name` + `projects[i].views` + `projects[i].panes`) | at most 64 elements |  |
| 18 + projects | `parks` | List of [`Park`](#park) | 2 + n x 35 | at most 512 elements |  |

### `Key`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `action` | `u8` | 1 |  | 0..2 |
| 1 | `key` | Text | 4 + length | at most 32 bytes |  |
| 5 + key | `mods` | `u16` | 2 | 0..1023 |  |
| 7 + key | `consumed` | `u16` | 2 | 0..1023 |  |
| 9 + key | `composing` | `bool` | 1 |  |  |
| 10 + key | `text` | Text | 4 + length | at most 64 bytes |  |
| 14 + key + text | `unshifted` | `u32` | 4 |  | zero or a Unicode scalar |

### `Pointer`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `action` | `u8` | 1 |  | 0..2 |
| 1 | `button` | `u8` | 1 |  | 0..12 |
| 2 | `mods` | `u16` | 2 | 0..1023 |  |
| 4 | `x` | `f32` | 4 |  | finite, -65535..65535 |
| 8 | `y` | `f32` | 4 |  | finite, -65535..65535 |

### `Paste`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `text` | Text | 4 + length | at most `input` bytes |  |

### `Commit`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `text` | Text | 4 + length | at most `input` bytes |  |

### `Event`

A `u8` tag selects the record.

| Tag | Record |
| ---: | --- |
| 0 | [`Key`](#key) |
| 1 | [`Pointer`](#pointer) |
| 2 | [`Paste`](#paste) |
| 3 | [`Commit`](#commit) |

### `Cursor`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `column` | `u16` | 2 |  |  |
| 2 | `row` | `u16` | 2 |  |  |
| 4 | `shape` | `u8` | 1 | 0..3 |  |
| 5 | `visible` | `bool` | 1 |  |  |

### `Modes`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `flags` | `u8` | 1 | 0..31 |  |
| 1 | `reporting` | `u8` | 1 | 0..4 |  |
| 2 | `encoding` | `u8` | 1 | 0..3 |  |

### `Color`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `kind` | `u8` | 1 | 0..2 |  |
| 1 | `redOrIndex` | `u8` | 1 |  |  |
| 2 | `green` | `u8` | 1 |  |  |
| 3 | `blue` | `u8` | 1 |  |  |

### `Cell`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `width` | `u8` | 1 | 0..2 |  |
| 1 | `link` | `bool` | 1 |  |  |
| 2 | `foreground` | [`Color`](#color) | 4 |  |  |
| 6 | `background` | [`Color`](#color) | 4 |  |  |
| 10 | `line` | [`Color`](#color) | 4 |  |  |
| 14 | `attributes` | `u8` | 1 |  |  |
| 15 | `underline` | `u8` | 1 | 0..5 |  |
| 16 | `length` | `u8` | 1 | 0..`cluster` |  |
| 17 | `cluster` | Array of `u8` | `cluster` | UTF-8, as many bytes as `length` states |  |

### `MoveRows`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `source` | `u16` | 2 |  |  |
| 2 | `destination` | `u16` | 2 |  |  |
| 4 | `count` | `u16` | 2 | 1..65535 |  |

### `Span`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `row` | `u16` | 2 |  |  |
| 2 | `column` | `u16` | 2 |  |  |
| 4 | `wrapped` | `bool` | 1 |  |  |
| 5 | `count` | `u16` | 2 | 0..`columns` |  |
| 7 | `cells` | Array of [`Cell`](#cell) | sum of (17 + `cells[i].cluster`) | as many as `count` states |  |

### `Line`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `wrapped` | `bool` | 1 |  |  |
| 1 | `cells` | List of [`Cell`](#cell) | 2 + sum of (17 + `cells[i].cluster`) | at most `columns` elements |  |

### `OptionalField`

| Offset | Field | Type | Bytes | Wire bound | Admission |
| ---: | --- | --- | ---: | --- | --- |
| 0 | `tag` | `u16` | 2 | 1..65535 |  |
| 2 | `length` | `u32` | 4 |  |  |
| 6 | `value` | Array of `u8` | `value` | as many as `length` states |  |

