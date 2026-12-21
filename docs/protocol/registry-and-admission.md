# drher protocol: Registry and admission

The Host MUST enforce the connection constants below on a monotonic clock.
It MUST reserve an ordinary transport or proof slot at accept, before it reads or processes any bytes.
It MUST reject an excess attempt before proof work. It MUST close a proof stream that exceeds the byte cap.
An unverified proof MUST NOT use the resume reserve. The transport MUST select the intake class before reading its stream.
After a valid proof, the transport MUST move the attempt to a free pre-authentication resume slot or close it.
The bounded proof check MUST NOT use an ordinary slot. A mode claim or Client token alone is not proof.
The proof MUST bind the attempt to a person, Host instance, and persistent registration.
On authentication, the Host MUST release the transport slot and charge that person's handshake slot.
It MUST reserve one handshake slot per person for a matching persistent resume. It MUST refuse excess attempts without eviction.
First-time registrations and command streams use ordinary slots. A full ordinary pool can refuse either request. No queue is required.

| Connection constant | Count or size | Start and end of time bound |
| --- | --- | --- |
| Proof intake | 16 connections globally, 1024 bytes per proof | 1000 ms from accept. Release on transfer or close |
| Ordinary pre-authentication | 64 connections globally, 65536 bytes per slot | 5000 ms from accept. Release on authentication or close |
| Resume pre-authentication | 16 connections globally, 65536 bytes per slot | 5000 ms from accept, including proof intake time. Release on authentication or close |
| Ordinary authenticated handshake | 128 globally, 2 per person | 5000 ms from authentication. Release at Welcome start or close |
| Resume authenticated handshake | 64 globally, 1 per person | Same handshake bound. Require matching persistent Hello |
| Output stall | One writer per connection | 5000 ms from frame start or the last write progress. End when the frame finishes or on close |
| Idle command stream | 8 per person, 512 globally | 10000 ms after Welcome start or the start of the last result if no request is pending. Stop on admission or close |
| Command stream lifetime | Same command pool | 120000 ms from Welcome start, including pending requests. Release on close |

The pre-authentication byte budget counts all transport authentication input, output, and retained state per slot.
The Host MUST close without a reply before it exceeds that budget. Before authentication it MUST NOT read ahead into protocol frames.
During the authenticated handshake it MUST limit protocol input per slot, including read-ahead, to the [negotiation frame limit](records.md#byte-limits).

At any deadline the Host MUST close without waiting for a result or frame to finish.
It MUST apply the same rule to a writer that makes no progress while trying to send a fatal failure.

## Identity and request order

The Host MUST choose a fresh `instance` token at each start.
A Client MUST scope durable object handles to the authenticated machine, instance, person, handle namespace, kind, and scope.
The namespace is a persistent Peer or the person's command namespace.
A Client MUST scope layout, request, watch, and lease numbers to the actual Peer and epoch.
It MUST NOT import those numbers into a new command stream.
A change of `instance` invalidates all previous Host identities and cached state.
An ID includes its kind and scope. The Host MUST NOT reuse an ID in that scope.

| Identity | Scope and lifetime |
| --- | --- |
| Project | One folder on one machine, until the Project expires |
| View | One shared layout in a Project, until the View expires |
| Pane | One terminal with one child, including its final screen, until the Pane expires |
| Run | One active run in a Pane status slot, with a number that is unique for that Pane |
| Prompt | One question or request for approval, with a serial that is unique within its run |
| Completion | One completed task, with a serial that is unique within its run |
| Peer | One persistent registration or one nonresumable command stream for an authenticated person at this Host |
| Epoch | One accepted connection of a Peer |

A persistent Client MUST retain its distinct token across reconnects. A command stream has no resume token.
The Host MUST NOT accept a token or an object ID as proof of authority.
Policy assigns the person slots before startup. Each person can know only their own registrations.
At `Welcome` start, the Host MUST do these steps in one registry critical section:

1. Check policy, the binding of a reserved resume, slots and number space again.
2. If a check fails, start the `Failure` of the first failed test instead of `Welcome`.
3. Assign the Peer and the epoch. A persistent epoch is one more than the highest epoch started for that Peer in this instance.
4. Register or resume the persistent Peer, or admit the command stream.
5. Retire the older epoch of that Peer. Retirement is case 3 of [Connection end](framing.md#connection-end) for the old stream: abort its writer, apply disconnect cleanup to the old stream, and admit no further frame on it. Retain only the durable registration and live bindings.
6. Encode `Welcome` from these values and start it.

The Host MUST NOT reuse a started epoch or a started command stream number in this instance.
This applies also if `Welcome` does not finish or does not arrive.
Persistent Peer numbers and epochs lie in the [mode 0 ranges](records.md#peer-modes) per person. The first epoch of a persistent Peer is the lowest of its range, and each resume increases it.
The Host MUST number command streams in the [mode 1 Peer range](records.md#peer-modes) per person and instance, in admission order.
Each command stream has the one epoch of the [mode 1 range](records.md#peer-modes). The Host MUST NOT replace another stream or reuse its number.
After the last number, the Host MUST refuse new command streams for that person with a negotiation `Limit` until restart.
A refusal consumes no number or slot. The failure MUST NOT identify the exhausted resource.
A resume MUST retain the Peer ID and all live bindings. The Host MUST retire the old epoch before new commands, as case 3 of [Connection end](framing.md#connection-end) for the old stream.
Each persistent record retains only its token, Peer ID, last epoch, up to 64 handle counters, and live bindings.
The Host MUST keep persistent records until instance end.
A person slot keeps the last command stream number and up to 64 command handle counters until instance end.
It MUST NOT keep a history of invocations.
On disconnect, Read loss, or Detach, the Host MUST release the command stream and all its epoch state.
At instance end, the Host MUST discard records, namespaces, and seen bits.
After an instance change, the Client MUST register again. It MUST NOT resume an old identity.
The [session header order](framing.md#session-header-order) applies from the [phase change](negotiation.md#phase-change).
At commit, the Host MUST check the connection identity and epoch again. A late acknowledgement or resize MUST NOT change the session.

The Client MUST number commands consecutively from 1 in each epoch.
The Host MUST start with last admitted request number zero and require each command to use one more than the last admitted number.
A first command numbered 2 or a gap such as 1 then 3 requires `Invalid`. The Host MUST admit commands in stream order.
Each connection epoch has 64 slots. The Host MUST charge one slot when it admits a command.
It MUST release that slot when the numbered result starts, including a numbered `Failure`. The Client MUST keep its own count of sent commands per epoch. It MUST increment that count when a command starts and decrement it only when it accepts the complete matching numbered result. The Client MUST NOT start a new command while 64 sent commands await a result.
Unsolicited frames, `Ack`, and `Reject` do not use slots.
Immediately before admission, the Host MUST count occupied slots, including commands that await a failure result.
If all 64 slots are occupied, the Host MUST apply case 4 of [Connection end](framing.md#connection-end) with `Limit`. The rejected command has no effect.
Each command has one result with the same request number unless the connection ends. The Client MUST disconnect on an unexpected result.
The default success result is [`4 OK`](records.md#4-ok). The ID is zero for a command without a result ID or for a withheld ID.
Unsolicited frames, `Ack`, `Reject`, and fatal failures before admission MUST have request number zero.
Each end MUST stop before a counter wraps. The Client MUST NOT replay a command after a lost result.
