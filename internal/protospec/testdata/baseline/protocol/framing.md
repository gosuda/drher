# drher protocol: Framing

## Transport and frames

Each connection MUST use one ordered, reliable, bidirectional byte stream.
The transport MUST authenticate both ends before the first frame. The Host MUST derive the person's identity from the transport.
Remote transports MUST protect confidentiality and integrity. The Client MUST verify the identity of each machine.
A failure on one machine MUST NOT block a connection to another machine.

A frame contains a 24-byte header and one record. Offsets start at zero.

| Offset | Bytes | Type | Field |
| ---: | ---: | --- | --- |
| 0 | 4 | `u32` | Total frame length, including the header |
| 4 | 2 | `u16` | Protocol version |
| 6 | 2 | `u16` | Operation number |
| 8 | 8 | `u64` | Connection epoch |
| 16 | 8 | `u64` | Request number |
| 24 | Length minus 24 | Record | Operation fields, then optional fields |

The sender MUST serialize whole frames. The receiver MUST accept a frame across any number of reads.
The receiver MUST process frames of one connection in stream order.
Before it admits a later frame, the receiver MUST complete the effect of each earlier `Ack` or `Reject`. A matching full Reject is consumed through this ordered answer queue like any other answer. It need not wait for the next picture.
This order does not require a pending command to commit before the next command enters.

### Send order and local order

Each end has one writer for each connection. The writer is idle or it has one started frame.
A frame starts when the writer takes it as the next frame of the stream. This step is atomic.
After this step, the bytes of the frame are the next bytes of the stream, or the stream ends.
The frame finishes when the transport accepts its last byte. Then the writer is idle.
The writer MUST NOT start a frame while another frame has started and not finished.
A write that accepts zero bytes does not start, finish or cancel a frame.

Each end MUST keep one local order of its protocol events.
These events are frame starts, parse decisions, frame finishes, deadline expiries, grant and authority changes,
revision publications, admissions, phase and epoch changes, commits, end of input and transport errors.
The end MUST make this order in one event loop or with short critical sections.
A critical section MUST NOT contain a wait for input, output or a timer.
The critical section that starts a frame MUST also contain each check whose result the frame encodes.
The end MUST decide about a received frame only from the events before its parse decision in the local order.
Transport acceptance, write completion and the arrival time of unparsed bytes MUST NOT change a decision.
A byte is received when the transport gives it to the protocol reader. This includes read-ahead.
The reader MUST process all complete frames of one read in stream order before it handles the next event.
This also applies when the same read reports end of input or an error. The reader MUST judge a held or buffered length before it starts any other normal frame. It MUST process every complete buffered frame before any later terminal event, including a writer stall, timeout, end of input, or a read or write error. A complete Input buffered while the writer is busy MUST be admitted before a stall closes the connection.
A blocked writer delays only the next frame start on its connection.
It MUST NOT delay the reader, a deadline, a grant expiry, another connection or the child.

For a new frame, check the length as soon as its four bytes are present and before reserving storage. The minimum is 24 bytes.
The maximum is 8192 bytes for `Hello` and its [negotiation](negotiation.md) answer and the selected [frame limit](limits.md#limits-and-windows) after it.
On an invalid length the receiver MUST close without a reply. It MUST NOT search for another header.
For a valid length, the receiver MUST judge the header as soon as all 24 header bytes are present.
A fatal header error ends receipt of that frame. Apply the error action without waiting for, allocating or decoding its body.
For an ignored epoch, discard the remaining bytes of that frame before reading the next header.

The 5000 ms receive deadline below applies to session frames, including read-ahead after the answer. The negotiation answer itself uses the handshake and output-stall deadlines. After Welcome starts, receipt of byte one of a frame starts a 5000 ms monotonic deadline for that frame, including buffered bytes.
For bytes held before `Welcome` starts, the deadline starts at the start of `Welcome`.
Further reads MUST NOT restart it. It ends at complete receipt or fatal header rejection.
If the deadline expires first, the receiver MUST discard the incomplete frame and close without a reply.

After the handshake, each receiver MUST limit unprocessed protocol bytes to `frame + 65536` per connection.
This is one negotiated maximum frame plus a fixed read buffer. Count each byte once, including read-ahead, partial frames and complete frames awaiting processing or admission.
Each read MUST fit the remaining space. At the cap the receiver MUST apply transport backpressure until processing releases space. The charge is the received byte position minus the consumed byte position. Completing a frame consumes exactly that frame. Only a completely received command can enter admission. A credit answer alone cannot create a command.
It MUST NOT use the command window or a pending credit check to increase this budget.

### Session header order

During negotiation use the [handshake order](negotiation.md#host-decision). After negotiation check these fields in order, after length: The Failure close rules below apply only after the epoch check in step 1 succeeds.

1. If the epoch differs, skip the entire frame without a reply.
2. If the version differs, fail with `Invalid`.
3. If the operation is unknown, fail with `Unsupported`. Operations 16 and 37 are unassigned.
4. If the known operation is not permitted in this direction or phase, fail with `Invalid`.
5. Check the [request number](registry-and-admission.md#identity-and-request-order) for that operation. On the Host, the first command in an epoch MUST use request number 1, and each later command MUST use one more than the last admitted command number. Any other command number, including zero, a repeat, a decrease, a first number above 1, or a gap, requires `Invalid`. On the Client, a numbered result MUST match an outstanding command request number. Otherwise, close without a reply. A nonzero number on an unsolicited frame, `Ack` or `Reject` requires `Invalid`.
6. Validate the complete record before any dispatch, admission, or ignore rule. A malformed record requires `Invalid`, also for an obsolete subscription.

On a fatal frame error, either end MUST apply [Connection end](#connection-end).
On the Client, a valid current-epoch version-1 `Failure` whose nonzero request number matches an outstanding command resolves that command without closing the connection.
For any other current-epoch frame whose header operation field is 3 (Failure), including request zero, an unknown request number, a wrong version, or a malformed record, both ends MUST apply case 3 without a reply. A frame with a stale epoch is skipped under step 1 even if its operation field is 3.
After step 2 succeeds, the Client MUST apply case 3 without a reply on an unexpected result or an invalid `Picture`.
If step 2 fails with a different version, the Client MUST apply case 4 with Invalid regardless of the raw operation number, except for a current-epoch operation 3, which uses the Failure rules above.
In the session the Client sends commands, `Ack` and `Reject`. The Host sends results, `Tree`, `Picture` and `LeaseEnded`.
Either end can send a fatal `Failure`. Only the Host can send a numbered `Failure`.

### Connection end

At each point of the local order, the end MUST apply the first case that applies:

1. A write error, a read error or end of input: close immediately. Do not finish a started frame. Do not send `Failure`.
2. An expired deadline: close immediately without a reply. Do not finish a started frame.
3. A silent-close rule: invalid length, receipt of Failure, a Client close rule, or retirement of this stream by replacement. Close immediately without a reply. Do not finish a started frame. Apply disconnect cleanup to the retired stream and retain only the durable registration and live bindings.
4. A fatal frame error with a reply: latch the error. Do not start another normal frame. Do not parse a later byte.
   Finish the started frame, if there is one. Then start `Failure` with request zero, finish it and close.
5. Otherwise continue.

During the wait in case 4, an event of case 1, 2 or 3 takes precedence.
Only the first fatal error is latched. Bytes after the fatal frame have no effect.
End of input ends the connection, also if the other direction stays open.
The frames before end of input are processed first. Then the end discards the partial frame.
On connection end, both ends MUST drop uncommitted work and unsent frames. Committed effects stand.
A deadline expires when the monotonic clock reads at least its start plus its bound.
A frame is complete in time only if the reader handles its last byte before that expiry.
The Client MUST apply the output-stall bound to its own writer.
The Client MUST close without a reply if it has not accepted a complete `Welcome` or `Failure` 10000 ms after `Hello` starts.

### Record notation

| Notation | Encoding |
| --- | --- |
| `u8`, `u16`, `u32`, `u64` | Unsigned integer of the stated bit width, least significant byte first |
| `bool` | One byte, 0 for false or 1 for true |
| `ID` | A nonzero `u64` unless the field permits zero |
| `Token` | Exactly 16 opaque bytes |
| `Text[n]` | A `u32` byte count and that many UTF-8 bytes, at most `n` bytes |
| `List[T,n]` | A `u16` element count and that many consecutive values of type `T`, at most `n` values |
| `T[k]` for a fixed count or a previous field `k` | Exactly `k` consecutive values of type `T`, without another count |
| `Name(a:T,b:U)` | Fields `a` and `b` in that order, without names, tags, or padding |
| `tag:Type` in a choice table | The stated tag followed by exactly the fields of that choice |

Only the outer record can have optional fields of the form `(tag:u16,length:u32,value:u8[length])`.
The sender MUST use nonzero tags in strictly increasing order within the operation.
The total size of optional fields MUST NOT exceed 4096 bytes per frame.
The receiver MUST skip an unknown optional field by its checked length.
The sender MUST NOT put required semantics in an optional field.
The receiver MUST reject a zero, duplicate, or decreasing optional tag as malformed.
A zero `ID` is malformed unless the field explicitly permits zero. An unbound nonzero ID uses the command failure order.
Only bits that the field definition marks reserved are reserved bits. The sender MUST clear them.
A `features` mask has no reserved bits. Unknown offer bits do not survive feature selection.
This specification defines exact wire syntax and decoding rules, not one canonical byte string per semantic operation.
Optional fields, signed binary32 zeros, and the order of distinct row spans in a `Picture` MAY vary across valid encodings of the same semantic message.
Receivers MUST accept all valid encodings without requiring canonical normalization.

The codec generator MUST use one closed declaration per record or choice at compile time.
Each declaration MUST specify the field order, widths, bounds, and choice tags in this specification.
The generator MUST generate both codecs from that declaration without reflection or native structure layout.
Before allocation or access, the decoder MUST check lengths, counts, sums, grid products, and remaining bytes at each level.
It MUST check overflow before index conversion. It MUST validate the complete record before any effect.
It MUST reject invalid UTF-8, invalid tags, reserved bits, duplicate optional fields, and incomplete fields.
The decoder MUST return read-only views into the frame without heap allocation or a copy of the payload.
A view remains valid only while the receiver owns the unchanged frame.
To keep data longer, the receiver MUST retain the frame or copy the data into its own state.
