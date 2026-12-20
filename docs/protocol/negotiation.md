# drher protocol: Negotiation

## Stable envelope

The Client MUST send one `Hello` first. The Host MUST answer with one `Welcome` or `Failure` unless a close rule applies.
These frames have zero version, epoch, and request in the header. Their length limit is the negotiation frame bound in [Records](records.md#byte-limits).
Both ends MUST withhold session frames until negotiation succeeds.

The normative wire layouts for [`1 Hello`](records.md#1-hello), [`2 Welcome`](records.md#2-welcome), [`3 Failure`](records.md#3-failure), and [`Limits`](records.md#limits) live in [Records](records.md).

Version 1 is the first wire layout. All versions MUST keep this header, these required fields, their offsets and their meanings.
The stable prefix ends after the `high` field of [Hello](records.md#1-hello). The [byte limits](records.md#byte-limits) include the header.
All versions MUST keep the exact `Version` failure record and message in the [failure table](records.md#failure-codes).
`Failure` has no extension. Later versions MAY add sections only after the fixed `Hello` or `Welcome`.
For the permitted sections, see [Optional fields](records.md#optional-fields). The tag is the version number.
The receiver MUST check each [section header](records.md#optionalfield) and remainder in increasing tag order through the exact frame end. It MUST skip unknown payloads by length.
Version 1 interprets no section payload.
A later version MUST NOT require a section for a different version or change negotiation of an earlier version.

## Host decision

The interval offers every version from `low` through `high`. Mode 0 is persistent and mode 1 is a command stream. [Peer modes](records.md#peer-modes) gives the token that each mode requires.
The Host MUST NOT look up a persistent registration for mode 1.
After the [frame length check](framing.md#transport-and-frames), the Host MUST apply the following tests in order.
The first failure wins. The Host MUST send that `Failure` and close, unless a close rule below applies.
The Host MUST apply each test as soon as its operands are present. It MUST NOT wait for later bytes of `Hello` to send the result of an earlier test.

1. Require the first operation to be `Hello` with a negotiation header. Otherwise return `Invalid`. Never answer a `Failure`.
2. Require the complete stable prefix, `low > 0` and `high >= low`. Otherwise return `Invalid`.
3. Select the highest common version. If none exists, return `Version` without decoding the rest.
4. As soon as the prefix selects a version, check the declared frame length against the [permitted lengths](records.md#byte-limits) for that version. Then validate the fixed record. Check each section tag, length and remainder as soon as the section header is complete, before waiting for the payload. Validate the selected version's section if present. On malformed data, return `Invalid`.
5. Require a mode within the [`peerMode` range](records.md#1-hello) and its corresponding token value. Otherwise return `Invalid`. Record validation in step 4 does not check the mode.
6. Check transport policy and the binding of any reserved resume. On refusal, return `Denied`.
7. Check the offers, full-state size, available slots and number space. If any bound fails, return `Limit`.

For each field of [`Limits`](records.md#limits), both offers MUST be within its declared range.
The Host MUST select the smaller value in each pair. These bounds hold for the entire epoch.
The selected `frame` limit MUST cover the full-state `Picture` formula in [byte limits](records.md#byte-limits) without optional fields; that table also gives the hard-limit total and the maximum patch row-move overhead.
The Host MUST echo the mode. It MUST select only features defined for the selected version and supported by both ends.
It MUST select their full intersection. Unknown bits are outside that intersection. [Version and features](records.md#version-and-features) gives the selectable bits of the version.
Cells and input are required in version 1. Each end MUST use only the selected optional features.

## Phase change

The Host admits the Peer at the [start of Welcome](registry-and-admission.md#identity-and-request-order).
After the complete `Hello`, the Host MUST NOT parse another byte until its answer starts.
It MUST keep such bytes within the handshake input limit. At that limit it MUST apply transport backpressure.
After `Failure` starts, the Host MUST NOT parse a later byte. It closes when `Failure` finishes.
From the start of `Welcome`, the selected limits and the session header order apply to each later byte.
This includes bytes that the Host received before that start.
For such a byte, the frame deadline starts at the start of `Welcome`.
The Client MUST NOT send a session frame before it accepts `Welcome`. The Host does not check this order.
A session frame that the Host parses after `Welcome` starts belongs to the admitted epoch. Its effects can commit.

The Client MUST accept only a `Welcome` in [Records](records.md#2-welcome) or `Failure` with the negotiation header and a valid record.
It MUST verify the selected version is in its offer and the mode matches. It MUST check the Peer and epoch ranges for that mode.
It MUST reject a limit outside its offer or the table in [Limits](records.md#limits), or a selection that cannot carry a full state.
It MUST reject any selected bit that it did not offer or that the selected version does not define.
On any invalid answer or `Failure`, the Client MUST close without replying. It MUST NOT use any returned identity.
The Client MUST apply the handshake and output-stall deadlines in [Connection end](framing.md#connection-end).
For each authenticated machine and person the Client keeps one local generation and the current Host instance, initially absent.
It MUST stamp every connection attempt with that generation before sending `Hello`.
It MUST serialize the following checks and installation for that machine and person:

1. If the attempt's stamp differs from the current generation, discard its stream and all buffered bytes without processing them.
   This also applies when the returned instance has never been seen. Instance tokens have no ordering.
2. For the first instance or a change of instance, install the new instance and advance the generation.
   Retain only the winning stream. Retire all other outstanding attempts, installed streams and cached identities for this machine and person.
   A retry requires a fresh connection with the new generation.
3. For a persistent Peer, the Client MUST keep a one-to-one binding between known persistent tokens and persistent Peer IDs for each authenticated machine, instance and person, cleared on instance change.
   If the attempt's token is already bound to a different Peer, or the returned Peer is already bound to a different token, the Client MUST close and discard only the offending stream without changing any binding, maximum epoch or installed stream.
   Otherwise, require an epoch greater than the highest accepted for this machine, instance, person and Peer.
   The initial maximum is zero. Gaps are permitted. Disconnect does not lower the maximum.
   On a stale or duplicate epoch, discard only that stream. Otherwise bind the token and Peer if new, record the maximum and retire the older stream for that Peer.
4. For a mode-1 command stream, require the Peer and epoch ranges of [mode 1](records.md#peer-modes).
   The Client MUST keep the set of active command-stream Peer IDs for this machine, instance and person, cleared on instance change.
   If another active command stream already uses the returned Peer, the Client MUST close and discard only the newly arriving stream without displacing the existing stream.
   Otherwise install the stream and retain its Peer in the active set until the stream closes or is retired.

Retirement of a replaced stream is case 3 of [Connection end](framing.md#connection-end): abort its processing, apply disconnect cleanup, and discard all unprocessed bytes. Retain only the durable registration and live bindings. Only the installed stream may apply a buffered frame for its Peer and epoch.
Effects that the Host committed on a retired or discarded stream stand. The Client MUST NOT replay those commands.
After complete validation and acceptance of `Welcome`, the Client MUST apply the selected limits and epoch to all subsequent bytes.
This applies also to bytes from the same read. The [session header order](framing.md#session-header-order) now applies.
