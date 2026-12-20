# drher protocol: Input

## Input

Wire layouts for [`Event`](records.md#event), [`Key`](records.md#key), [`Pointer`](records.md#pointer), [`Paste`](records.md#paste), and [`Commit`](records.md#commit) live in [Records](records.md); scalar encodings including `f32` live in the [notation](records.md#notation).
A printable scalar is a Unicode scalar outside U+0000 through U+001F and U+007F through U+009F.

### Reference

The reference is Ghostty at commit `90c60853de95b1131cb560f443e429b22950bf1f`.
The Host MUST write the bytes that the reference encoder writes for the admitted event, the option set below, and the current Pane state.
The encoders are [key_encode.zig](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/input/key_encode.zig), [mouse_encode.zig](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/input/mouse_encode.zig), and [paste.zig](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/input/paste.zig).
The checked Host implementation is `vt.Encode`. A difference from the reference is a defect of `vt`.
This document states admission only. It does not state encoder outcomes.
If a checked event commits with an empty encoding, the Host MUST return `OK` and write nothing.
A field that the reference event cannot hold gives numbered `Invalid` at step 10, before the encoder runs.
Reserved bits, malformed UTF-8, and excess text length are malformed records.

### Key

`Key` is the reference `KeyEvent` of [key.zig](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/input/key.zig) lines 16-106, field for field.

| Wire field | Reference field | Valid values |
| --- | --- | --- |
| `action` | `action` | 0 release, 1 press, 2 repeat, as `Action` in `key.zig` lines 112-116 |
| `key` | `key` | The exact name `Key.w3c` gives for one `Key` member, for example `KeyA`, `IntlBackslash`, `NumpadEnd`, or `Unidentified` |
| `mods` | `mods` | The `Mods` bits of `key_mods.zig` lines 29-39: bit 0 Shift, 1 Control, 2 Alt, 3 Super, 4 Caps Lock, 5 Num Lock, 6 through 9 the right side of Shift, Control, Alt, and Super. Bits 10 through 15 are reserved |
| `consumed` | `consumed_mods` | The same bits as `mods` |
| `composing` | `composing` | False or true |
| `text` | `utf8` | Printable scalars within the [Key text limit](records.md#key) |
| `unshifted` | `unshifted_codepoint` | The [admission range](records.md#key) of `unshifted` |

The Host MUST set the reference `win32` field to its default value. No wire field carries it.
The Host MUST refuse these combinations with numbered `Invalid` at step 10:

- A bit in `consumed` that is clear in `mods`.
- Nonempty `text` with `action` 0.
- Nonempty `text` with `composing` true.

Every other combination of valid fields is admitted.
The earlier fields map to exactly one reference field each:

| Earlier field | Reference field |
| --- | --- |
| `code` as a Unicode scalar | `unshifted_codepoint` |
| `code` as a USB usage, and `base` | `key` |
| `action` | `action` |
| `modifiers` | `mods` bits 0 through 3 |
| `consumed` | `consumed_mods` |
| `flags` bits 0 and 1 | `mods` bits 4 and 5 |
| `flags` bit 2 | `key`, a `Numpad` navigation member |
| `text` | `utf8` |

The Client MUST keep composition, edits to composition, and cancellation local.
A completed composition takes precedence over any accompanying physical key, including Enter.
The Client MUST suppress the entire `Key` that carries an IME commit. It MUST send the committed text once as one `Commit`.
If the text violates a `Commit` scalar or negotiated byte limit, the Client MUST refuse the entire commit locally.
It MUST NOT send a fallback `Key`, split the text, or substitute text.

For other native key events the Client MUST copy each reference field.
If the native text contains a scalar that is not printable, the Client MUST send empty `text`.
On release and while composing, the Client MUST send empty `text`.
The Client MUST clear each `consumed` bit that is clear in `mods`.
The Client MUST send attached physical-key text once with its `Key`, never again as a `Commit`.
It MUST refuse oversized `Key` text locally without splitting, truncating, or substituting it.

### Encoder options

Version 1 has one option set on every Host operating system. The Host MUST use these values:

| Reference option | Value |
| --- | --- |
| `cursor_key_application` | Pane DEC mode 1 |
| `keypad_key_application` | Pane DEC mode 66 |
| `backarrow_key_mode` | Pane DEC mode 67 |
| `ignore_keypad_with_numlock` | Pane DEC mode 1035 |
| `alt_esc_prefix` | Pane DEC mode 1036 |
| `modify_other_keys_state_2` | Pane modifyOtherKeys level 2 |
| `kitty_flags` | Kitty keyboard flags of the active Pane screen |
| `macos_option_as_alt` | `false` |
| `win32_input` | `false` |
| Target operating system | Not macOS. Every branch on `builtin.target.os.tag == .macos` or `isDarwin()` takes its false arm |

The Pane values follow `Options.fromTerminal` in `key_encode.zig` lines 77-91.
A new Pane has the mode defaults of [modes.zig](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/terminal/modes.zig) lines 375-405.
The fixed values are the defaults in `key_encode.zig` lines 44, 60, and 62-71.
The macOS branches are in `key_encode.zig` lines 326, 487, 630, 650, and 673.

For `Pointer`, the Host MUST use these values of the reference `Options`, `mouse_encode.zig` lines 13-51:

| Reference option | Value |
| --- | --- |
| `event` | Pane mouse event mode |
| `format` | Pane mouse format. Version 1 never selects SGR pixels |
| `size` | Screen width and height equal to the committed Pane columns and rows, cell size 1 by 1, no padding |
| `any_button_pressed` | True if any Peer holds a button on this Pane after the proposed transition |
| `last_cell` | The Pane's last reported cell |

For `Paste`, the reference option `bracketed` is Pane mode 2004, `paste.zig` lines 12-19.

### Pointer

`Pointer` is the reference mouse `Event` of `mouse_encode.zig` lines 54-76, field for field.

| Wire field | Reference field | Valid values |
| --- | --- | --- |
| `action` | `action` | 0 press, 1 release, 2 motion, as `Action` in [mouse.zig](https://github.com/ghostty-org/ghostty/blob/90c60853de95b1131cb560f443e429b22950bf1f/src/input/mouse.zig) line 7 |
| `button` | `button` | 0 for no button. Values 1 through 12 select `Button` values 0 through 11 of `mouse.zig` lines 29-55: unknown, left, right, middle, and four through eleven |
| `mods` | `mods` | The `Key` `mods` bits |
| `x`, `y` | `pos` | The [admission range](records.md#pointer) of `x` and `y`, in cells, with origin zero at the Pane's top left |

Every action is admitted with every button.
The position bound keeps the reference grid conversion inside its 16-bit cell count, `renderer/size.zig` lines 142-147.
A position outside the grid is signed. The reference decides whether to report it and clamps a reported cell to the grid, `mouse_encode.zig` lines 86-104 and `renderer/size.zig` lines 129-148.

The Host keeps one held set per Pane, Peer and epoch. Each set starts empty.
For wire buttons 1 through 4 and 9 through 12, press adds that button and release removes it from the sender's set.
Motion, wire 0 (no button), and wire 5 through 8 (wheel steps) never change any set.
The Host MUST use the union of all sets after the proposed event for `any_button_pressed`.
This follows `Surface.zig` lines 3886-3905 and 3997. The wheel exception follows its scroll path at lines 3790-3806.
The Pane has one last reported cell, initially absent. Only the reference encoder changes it, `mouse_encode.zig` lines 106-117.
The Host MUST commit both state changes with the event, even for an empty encoding. A failed attempt changes neither.

Disconnect, epoch retirement, watch end, and loss or release of a held size lease clear only that Peer's held set for the Pane.
The Host MUST order this cleanup at the triggering transition, after preceding input commits and before the next encoding attempt.
It MUST NOT synthesize a release or erase the last reported cell. Input does not require a size lease.

### Paste and commit

`Commit` permits only printable scalars. The Host MUST write its UTF-8 bytes unchanged and without paste framing.
`Paste` permits printable scalars, tab (U+0009), line feed (U+000A), and carriage return (U+000D).
The Host MUST write the reference paste encoding of the admitted text.
An embedded paste terminator contains a forbidden scalar.
For a forbidden scalar in `Key`, `Commit`, or `Paste`, the Host MUST return numbered `Invalid` at step 10.
It MUST NOT write a prefix or replace a forbidden character. Invalid UTF-8 or excessive byte length is malformed.
The Client MUST distinguish a paste from a text commit.

### Readiness

After attach or reconnect, the Client MUST NOT send `Input` or `Reply` before it applies a fresh full state for that Pane.
The Client MUST send the acknowledgement before the first input or reply of the subscription.
Until it accepts that acknowledgement, the Host MUST reject input and replies with `NotReady`. A matching `Ack` of a full state is sufficient. The Host does not check that the Client received the picture.
The Client MUST discard unsent input on disconnect.

### Pane writer

Each Pane has one writer and one queue. Only this writer writes to the child input stream.
Each admitted `Input` enters in admission order. Each terminal reply enters when the terminal processes the request that causes it.
The Host MUST serialize those entries with each other. `Reply` answers use the report channel, not this queue.
The writer MUST take the oldest remaining item. It MUST remove a refused or canceled item without writing it. An empty encoding MUST wait for every older outstanding item, including a terminal reply, before it can commit.

Immediately before each attempt to commit `Input`, the Host MUST repeat the checks in the [failure order](../protocol.md#authority-and-failures).
It MUST encode against the modes, screen, geometry, held sets and last cell at that instant.
A precomputed encoding is valid only if all those inputs still match.
The checks, sample and first acceptance MUST be atomic with respect to all Pane changes.
Acceptance of byte one commits the event and freezes its bytes. A checked empty encoding commits at the same sample without a write.
A blocked attempt that accepts nothing does not commit. Before retry the Host MUST check and sample again.
No other item can interrupt a committed item, including a `Paste`. A terminal reply waits for the last byte.
Revocation, park and disconnect cannot cancel a committed suffix.

For one connection epoch and Pane, successful `Input` results MUST start in commit order, including empty encodings.
This order does not constrain early refusals or picture `Ack` frames. `OK` confirms acceptance, not consumption.
On child exit or permanent input failure, the Host MUST close the writer permanently and discard all remaining bytes.
It MUST resolve uncommitted commands in failure order, with `Exited` on exit and `Failed` on permanent input failure unless an earlier check wins. A later child exit MUST NOT revise a `Failed` result already fixed at permanent input failure. At child exit the Host MUST resolve every still-pending Input with `Exited` at that transition, not at a later delivery attempt.
Permanent writer failure latches `Failed` at step 11 for every later `Input` to this Pane, even if its encoding would be empty.
If the child subsequently exits, `Exited` at step 2 takes precedence over `Failed` for later input. The writer stays closed. The Host MUST NOT commit bytes, pointer state or an empty event on a closed writer.
It MUST suppress all subsequent terminal replies on a closed writer. It MUST NOT replay an item or reopen the stream.
The Host MUST continue to process child output and drain the final screen independently of the writer.

### Terminal reply budget

A Pane retains at most 65536 unwritten terminal reply bytes, including any partially written reply's suffix.
Before entry, compare the whole new reply with the remaining space. Exact fits enter normally.
If it does not fit, the Host MUST drop that new reply in full. It MUST NOT evict, split or reorder an older reply.
It MUST count each dropped reply once in the Pane's `droppedReplies` field, initially zero, saturating at `2^64 - 1`.
Each increment is a readable `Tree` change. The Client MUST show a nonzero count in the Pane status.
Neither replies discarded at closure nor replies suppressed after closure count as overflow. The budget MUST NOT stop the Host from reading or processing child output.
