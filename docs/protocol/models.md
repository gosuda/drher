# drher protocol: Models

## Finite model

[Visibility.tla](../../model/Visibility.tla) compares two runs with independent hidden scopes. Both scopes use the same actions.
It checks a shared filesystem, session totals, expiry order, reservation charges, and handle namespaces. It also verifies that `Restore` returns the parked View or Project target ID.
[Prompts.tla](../../model/Prompts.tla) checks terminal observation isolation, run replacement, and prompt confirmation after interrupted Tree delivery.
It checks Reply commit by run and prompt serial and checks Seen by two people.
It checks admission and commit of ordinary input across activation, first Tree publication, cooldown and progress, and Reply after publication.
It checks sender identity, channel end, matching clear, withdrawal-fixed answers at Done, error completion, matching Working, Clear and replacement, pending Input resolved with Exited at child exit, the run high-water mark and interrupted delivery through omission and regain.
Decision checks include text refusal on approval and denial, immutable admitted answers bound to raw input and delivered payload, stale clear, Done withdrawal, channel EOF after commit, redisclosure, mask replacement, unchanged confirmation and notification history at Tree start, and the state after success.
[Registry.tla](../../model/Registry.tla) checks two durable slots, three persistent tokens, and two concurrent command slots per person.
It checks separate pools, proof and writer bounds, resume, and namespace-wide release.
[Window.tla](../../model/Window.tla) checks the Client command window against the Host slot window with a blocked result writer. An honest Client that caps its outstanding commands never causes the Host `Limit`, and at most one command sits in the result writer beyond the 64 Host slots.
The credit model uses one Pane, two Peers, and two epochs per Peer across three layers: Host credit, bounded transport with backpressure, and Client application. A subscription end abandons its credit.
[Protocol.tla](../../model/Protocol.tla) (`Faulty = FALSE, Cap = 2`) and [ProtocolFaulty.tla](../../model/ProtocolFaulty.tla) (`Faulty = TRUE, Cap = 3`) use alternating grid sizes. A matching full Reject is consumed through the ordered answer queue, a faulty peer can enqueue a Reject for the live flight directly, and every latched peer reaches replied or aborted. `DisturbCache` changes the local revision or size.
`Invalidate` and `Renew` cover one tree update while keeping any unfinished started frame in the writer until `Finish` and discarding obsolete deliveries. `delayed` retains a stale, repeated, or wrong-base answer.
`Send` starts a frame and reserves credit. `Finish` marks transport acceptance, which only the writer and `Deliver` read. A matching full `Reject` latches a fatal reply behind the started writer and closes only after the reply finishes or on abort.
With `Faulty = TRUE`, Peer 1 can send `EarlyAck` for the live flight, and `grant` and `commit` observe Input confinement through grant loss while Peer 2 satisfies all honest-only properties, including `InputAfterApply`. An honest responsive Peer has weak fairness for subscription, send, finish, delivery, answer handling, and fatal reply completion.
[Lease.tla](../../model/Lease.tla) checks two epochs, two lease numbers, independent park and exit, Size or Read loss, and reauthorization.
Its three-Peer case grants only the first eligible request in the ordered queue.
`Write` records each frame, Peer, epoch, and lease ID. The writer holds a started `LeaseEnded` or numbered failure until `FinishFinal` while the delivery obligation releases at start, and `Resize` is permitted from `Lease` start. Writers and expiry have weak fairness.
[Ingress.tla](../../model/Ingress.tla) checks the fixed Hello prefix, the 4096-byte optional field cap checked after version selection and before waiting for the body (N2), first-frame Failure silent close, Open scope precedence, and successful empty encodings.
It checks that a committed composition cannot also produce a Key, and that version 1 cannot select a feature bit.
It samples both Hello modes, token mismatches, ordered version sections, both Pointer axes, independent held sets, Key spellings and combinations, fixed encoder options, consecutive command request numbers, validation before obsolete ignore, version check before operation-30 silent close, persistent token-to-Peer binding, unique active mode-1 identities, prefix decisions at bytes 3, 4, 24, and 44 (`Version` at byte 44 of a 70-byte `Hello`), numbered versus fatal `Failure` in Client dispatch, and unassigned operations 16 and 37.
[Receiver.tla](../../model/Receiver.tla) checks that the Host parses no byte before `Welcome` start, judges a held or buffered length before any other normal start, admits every complete buffered frame before any later terminal event including a writer stall, waits for all four length bytes before judging a frame length, arms the held-byte deadline at `Welcome` start, processes a complete answer before a later timeout or error, stops the frame receive clock on fatal header rejection, tracks an independent writer and output-stall timer, and places fatal `Failure` behind any started frame.
Its reconnect half retires pending handshakes on Host restart, forbids arrival of a never-started answer, and models atomic `StartWelcome`, unique started epochs, monotonic high-water marks, commits on discarded streams, and Client install and buffered-Tree ownership rules.
[Writer.tla](../../model/Writer.tla) checks FIFO writes and confirmations, whole replies, overflow counts, cancellation, resize before commit, readiness for stream writes, closure dispositions of uncommitted inputs, child liveness on permanent input failure, and permanent closure.
It checks exact fits after partial writes, empty commits in queue order, non-overflow discards and exit after permanent input failure.
Completion or removal assumes eventual readiness and a fair writer. A fair reader drains available final output even after writer closure.
[Fence.tla](../../model/Fence.tla) delays `Watch` and `Acquire` across Read loss, regain, and resume.
It also checks history result start, park, restore, retirement, exit, eviction, and transient connection identity.

Each `Name.witness` file lists reachability checks for `Name.tla`. They are defined in `NameWitness.tla`, or in `Name.tla` if that module does not exist.
Each check excludes a required state or transition trace. TLC MUST report each check violated.

## Running the models

`just model` runs all positive cfgs then each witness check separately. `just model Ingress Receiver` scopes by basename. Unknown or ambiguous names are rejected. No demanded check is skipped. A missing cfg or witness pair fails, and an unscoped run fails on a witness file with no cfg.

The generated cfg for a witness check is the witness prelude plus one `INVARIANT` or `PROPERTY` line. The prelude may contain `SPECIFICATION`, `CONSTANT` on one line or a `CONSTANTS` block, and `VIEW`. An unsupported or malformed prelude or check declaration fails before TLC runs. The check runs against `NameWitness.tla`, or `Name.tla` if that module is absent (`Start`).

A check passes only with the exit code and the one exact diagnostic for its class. TLC 2.19 exits 12 for an invariant violation and 13 for an action property violation. An `INVARIANT` check needs exit 12 and exactly one `Error: Invariant NAME is violated.` line, or the `Error: Invariant NAME is violated by the initial state:` line. A `PROPERTY` check needs exit 13 and exactly one `Error: Action property NAME is violated.` line. Exit 0, any other exit code, a violation of another name or class, duplicate violation lines, a parser error, or the 600s timeout fails.
