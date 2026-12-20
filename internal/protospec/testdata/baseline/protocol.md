# drher protocol, version 1

The Host owns the session, terminal, and children on one machine. A Client displays state and sends commands.
A Peer identifies one Client at the Host. MUST, MUST NOT, and MAY have the meanings in RFC 2119.

## Topics

- [Framing](protocol/framing.md): transport, frame header, and record notation.
- [Negotiation](protocol/negotiation.md): Hello, Welcome, version, features, and negotiated limits.
- [Limits](protocol/limits.md): shared numeric limits, scope shares, and field bounds.
- [Registry and admission](protocol/registry-and-admission.md): connection admission, identities, Peer registration, and request order.
- [Tree and layout](protocol/tree-and-layout.md): the session tree, handles, layout serials, structural changes, and lifecycle.
- [Commands](protocol/commands.md): the commit table for every operation.
- [Pictures and credit](protocol/pictures-and-credit.md): screen pictures, patches, credit, and resume.
- [Input](protocol/input.md): Key, Pointer, Paste, and Commit records and the per-Pane input writer.
- [History](protocol/history.md): history bounds and line ranges.
- [Leases and size](protocol/leases-and-size.md): the size lease and resize.
- [Agent status](protocol/agent.md): the Pane status slot, runs, prompts, replies, and the report channel.
- [Authority and visibility](protocol/authority-and-visibility.md): equal frames, grants, and disclosure checks.
- [Models](protocol/models.md): what each finite model checks.
- [Images](protocol/images.md): the reserved image feature.
- [Test vectors](protocol/vectors.md): normative wire encodings and stream examples.

## Authority and failures

Use the [handshake order](protocol/negotiation.md#host-decision) during negotiation and the [session header order](protocol/framing.md#session-header-order) before admission.

For a valid current-epoch command, the Host MUST apply the following checks in order.
The first applicable failure determines the only result. The commit table specifies which checks apply. Check `Busy` only at admission.
If a pending command loses a required grant, target, live child, or watch, it MUST fail at that transition. Later recovery MUST NOT revive it.
A failed command MUST NOT commit its requested effect. An expired reservation counts as missing.
Targets for access checks are Projects, Views, Panes, folders, and reservations.
Watch, lease, run, prompt, completion, and generation numbers are conditions on targets, not access targets.

1. For `Open` only, reject bad lexical syntax with `Invalid`. Then check folder authorization and resolution. A failure requires `Denied`.
   After these checks, return `Invalid` for a nonzero layout from another scope, before any Project lookup.
   For all commands: return `Denied` if a target is missing, unreadable, parked, or outside a required grant. `Restore` targets the reservation.
   For `Acquire`, this code also applies if the grant ends before `Lease` starts.
   `Seen` MAY target a readable parked Pane. Other commands retain the park check.
2. `Exited`: the child stopped and the command requires input, reply, or size control.
3. `Conflict`: the layout differs or the change conflicts with a reservation.
4. `NotReady`: a required `watch` is obsolete or missing, or `Input` or `Reply` precedes the first full acknowledgement.
5. `NoLease`: a resize or release lacks the current holder's valid lease, or its `Lease` frame has not started.
6. For a kind 2 `Reply` with nonempty decision text, return numbered `Invalid` before the other prompt checks.
   Otherwise return `StaleReply` for a failed prompt check, including a repeat answer, or for `Input` to a Pane with a structured prompt.
7. `Busy`: `Watch` duplicates a subscription, or a prior admitted `Acquire` still holds, waits, or has an unstarted failure or `LeaseEnded` for this Peer and Pane.
8. `StaleRange`: the history generation or interval is unavailable.
9. `Limit`: the command or result exceeds a resource limit.
10. `Invalid`: the arguments fail another command condition.
11. `Failed`: the operation cannot commit for any other reason.

At step 9, a positive requested size above the selected maximum requires `Limit`.
At step 10, zero requested size or an invalid axis, edge, kind, or ratio requires `Invalid`.
An invalid relationship between leaves also requires `Invalid`.
The Host MUST apply an earlier check only when it has all its operands.
For `Divide`, it MUST check candidate depth and extent before the remaining `Start` validity checks.
For `Move`, it MUST check access to both leaves first. It MUST check edge-independent depth before it checks the edge.
It MUST NOT compute candidate extent until the move is defined.
For `Close`, it MUST check access to the actual target, reservation conflict, and park capacity before the supplied kind.

All `Denied` results MUST be indistinguishable. The Host MUST NOT disclose which target or check failed.
The Host MUST check Pane authority before it compares any run or prompt serial.

`Failure` is the only failure record.
The sender MUST send exactly one of these pairs without optional fields or diagnostics.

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

The frame and negotiation rules specify when a receiver closes without a reply.
For a failed command without a more specific code, the Host MUST return `Failed`.
After negotiation, a failure without a request number ends the connection.
The receiver MUST reject an unknown code or a message that differs from the table without echoing it.
