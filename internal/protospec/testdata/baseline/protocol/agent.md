# drher protocol: Agent status

## Agents and prompts

```text
AgentStatus(run:u64,name:Text[255],label:u8,completion:u64,prompt:Prompt,authenticated:bool)
Prompt(serial:u64,kind:u8,actions:u8,question:Text[1024])
```

| Label | Value | Meaning |
| --- | ---: | --- |
| Needs you | 0 | The agent waits for an answer or approval. |
| Working | 1 | The agent runs a task. |
| Done | 2 | The agent finished a task that this person has not seen. |
| Quiet | 3 | The agent is ready for another task. |
| Unknown | 4 | The Host has no reliable signal. |
| Exited | 5 | The child stopped. |

Each Pane has one status slot from creation to disposal. Nothing in the slot changes tree membership or layout revision.
If the slot projects no run, the Host MUST send zero run, prompt, and completion fields and an empty name.
It MUST set `authenticated` to false. It MUST send Unknown for a live Pane and Exited for an exited Pane.
The status slot needs no capacity share. The Host MUST NOT advance the layout for a slot change.
The Host MUST end a display-only run before it starts a channel run.
It MUST issue a new positive run number when it starts a run.
Run numbers increase within one Pane. The Host MUST NOT reuse a run number, including across source changes.
At child exit, the slot MUST show Exited until disposal. The run ends and the Host MUST clear the current prompt and completion.
It MUST ignore all subsequent observations and reports for that Pane. Park alone does not end a run.

The Host MUST set `authenticated` to true if and only if the slot projects the current private-channel run.
The latest Done projection retains that channel source until clear or replacement, but permits the next `Start`.
OSC 7501 is unauthenticated. The Host MUST consume and ignore it unless the Pane's launched root is an approved agent program.
If the slot projects no channel run, the Host MAY use OSC 7501 for a display-only run.
It MUST NOT change a channel run. It MUST NOT create a prompt, completion serial, notification, or reply path.
The Host MUST ignore an invalid observation. It MUST apply the display name bounds to a valid observation.
The Host MUST NOT restore an earlier display-only run after it clears or replaces a channel run.
A Client MUST distinguish unauthenticated status. The Host MUST NOT send OSC 7501, process IDs, or raw reports to Peers.
Working maps to Working. Blocked maps to Needs you. Idle maps to Quiet. Done and error map to Done.

A Client MUST show authenticated Needs you ahead of other labels in its attention list.
Only local processing of a complete `Tree` confirms prompts. Handle assignment and picture `Ack` do not.
For each included scope, the Client MUST compare current (Pane, run, prompt serial) tuples with its confirmed set, initially empty.
While unfocused, it MUST notify once for each newly confirmed prompt tuple with a nonzero serial. It MAY notify for an authenticated Done.
It MUST replace the set atomically with processing. Interrupted frames, disconnect, and omitted scopes leave that scope's set unchanged.
Selecting an unparked waiting agent MUST focus its Pane only in the requesting Client.

Only an authenticated Needs you can have a nonzero prompt serial.
The Host MUST send zero prompt fields and an empty question for all other rows.
The Host MUST issue a fresh positive prompt serial within the run on entry to blocked, including after withdrawal.
It MUST issue a fresh serial if the question, kind, or allowed actions change. A repeat of the current prompt MUST retain its serial.
Kind 0 means terminal input only and requires an empty action mask.
If the question is empty, the Host MUST use `Waiting for you`. A report alone does not give approval authority.
Only trusted atomic prompt delivery can enable kinds 1 and 2.
Kind 1 permits a text reply with action 0 and mask bit 0.
Kind 2 permits approval with action 1 and bit 1 or denial with action 2 and bit 2.
Only a trusted structured prompt can permit approval or denial.
For kinds 1 and 2, the Host MUST set at least one allowed bit and no other bits. The [failure order](../protocol.md#authority-and-failures) classifies decision text at step 6.

A prompt is active from the acceptance of the report that creates it until its withdrawal, replacement, consumption, or exit.
Publication does not change the ordinary `Input` fence. It is an additional condition for `Reply`.
If a structured prompt is active on the Pane, the Host MUST reject ordinary `Input` with `StaleReply` at admission and at commit.
This applies also before publication of that prompt.
The Host MUST serialize `Reply` with all input, prompt changes, and exit for that Pane.
After the decision-text check, the Host MUST check the run, prompt serial, kind and allowed action against the active prompt.
Only a new `Reply` admitted after the first authorized `Tree` containing this prompt starts can pass the publication check.
Before that start the Host MUST refuse the answer with `StaleReply`. Publication MUST NOT revive this refusal.
If a prompt or publication check fails, the Host MUST fix the result as `StaleReply`. It MUST NOT queue a refused answer.
The Host MUST retain the whole admitted request unchanged, including its text and the original prompt identity, kind and action mask.
Any prompt replacement MUST refuse a pending answer with `StaleReply`, even if the new prompt permits the same action. The Host MUST fix the result of a pending answer at the transition that withdraws its prompt: Done, error completion, a matching Working report, Clear, or replacement. It MUST NOT wait for the next delivery attempt.
After earlier writes finish, the Host MUST check the command again in the [failure order](../protocol.md#authority-and-failures).
It MUST check the Pane, channel run, prompt serial, kind, and action against the current prompt.
The Host MUST use a delivery operation that accepts the entire answer only for that prompt, at most once.
Without such an operation, the Host MUST offer only kind 0 and MUST NOT accept `Reply`.
The commit point is acceptance of the complete answer for that prompt by the channel program. The Host MUST consume that prompt at the same point.
No competing command, authority change, or report can intervene between the final check and commit.
If delivery cannot commit, the Host MUST return the applicable failure without consumption or partial input.
On success, the Host MUST return `OK`. The same authenticated run stays active in Working, with no prompt and no completion. At commit, the Host MUST mark a readable `Tree` change for that Working state. A later report, channel end-of-file, or child exit MAY supersede the unsent Working snapshot while `OK` stands.
A later answer to a consumed prompt is stale. The Host MUST NOT forward it to another prompt.

Each completed task in a channel run has a fresh positive completion serial within that run.
The Host MUST retain the current completion serial after `Seen`. It MUST show Quiet to the person who saw it.
A repeated completion MUST retain its serial. A new completion requires a new run.
The Host MUST send zero for `completion` after clear, exit, retirement, or replacement by a noncompleted task.
A Client MUST NOT compare serials across Panes or runs.
After the person sees an authenticated Done, the Client MUST send `Seen` with its Pane, run, and completion serial.
The Host MUST atomically compare the run and completion serial with the current values.
It MUST permit `Seen` on a readable parked Pane.
On a match it MUST mark that completion seen and replace that Done with Quiet on the person's devices.
A repeated or noncurrent completion requires `OK` without a change. The Host MUST NOT mark a future completion in advance.
It MUST NOT replace a newer Done, change another person's seen state, or move focus.

The Host MUST NOT wrap a run or serial counter. If a run cannot issue a new serial, the Host MUST end that run.
If the slot cannot issue another run number, the Host MUST stop accepting new runs for that Pane.
Neither exhaustion changes the layout or ends a Peer epoch.

### Private report channel

Only an approved agent launch can have a report channel. If the identity facilities below are unavailable, the Host MUST NOT create a channel.
Otherwise the Host MUST create a connected `AF_UNIX` `SOCK_SEQPACKET` socket pair at launch.
The Host MUST keep one end. It MUST pass the other end to that program at launch and name its number in the child's environment.
The Host MUST NOT use a descriptor kind that another process can open by name, for example a pipe or a FIFO.
At launch, the Host MUST also get a process descriptor for the launched program.
The Host MUST accept a channel message only with sender credentials that the kernel supplies for that message.
These credentials MUST identify the same process as that process descriptor. A process that reuses its number cannot match.
Linux requires kernel 6.9 or later for this profile.
Before launch the Host MUST enable `SO_PASSPIDFD`. For each message it MUST require a kernel `SCM_PIDFD`.
It MUST compare the pidfs device and inode from `fstat` on the two live pidfds, not process or descriptor numbers.
Both [per-message pidfds](https://github.com/torvalds/linux/blob/v6.5/include/net/scm.h#L123-L154) and [pidfs identity](https://github.com/torvalds/linux/blob/v6.9/fs/pidfs.c#L127-L225) are required.
Without a reliable process descriptor, per-message credentials and identity comparison, there is no channel, even if the socket option exists.
The trust boundary is the launched program and every process that can trace or control it.
A descendant that holds the descriptor can receive and withhold Host messages, including reply text.
Its reports cannot start, change, clear or end a run. It can cause receive end-of-file by shutting down the shared sending endpoint.
The launched program MUST NOT pass the descriptor to untrusted code. It MUST prevent descriptor inheritance by untrusted descendants.
Neither the environment value nor a Peer stream gives channel authority.

The channel has at most one open run. `Start` while a run is open requires local `Invalid` without a slot change.
Otherwise `Start` issues a fresh run number and sets Working. It replaces the earlier completion regardless of `Seen` and retires any old prompt.
An update MUST name the open run. `Done` or an error completion closes it but keeps its projection until replacement or clear. It withdraws the prompt immediately and fixes a still-pending answer as `StaleReply` at that transition, without delivery. A matching Working report for the open run also withdraws prompt authority immediately and fixes a still-pending answer as `StaleReply` at that transition.
A clear MUST name the run in the slot. The Host MUST ignore a stale clear without changing the slot, outstanding answer, result, delivery or any other state. A matching clear removes its projection and closes the run if still open.
It withdraws the prompt immediately. The Host MUST fail a still-pending answer with `StaleReply` without delivery.
A repeated `Done` for that retained run retains its serial. No other late update can change it.
The channel ends when the Host observes receive end-of-file on its own socket, irrespective of who holds a copy.
A report packet MUST be nonempty. A zero-byte receive counts as end-of-file.
At that instant the Host MUST stop receiving reports, end the channel run and clear its projection.
It MUST withdraw any published or unpublished channel prompt and remove the ordinary input fence.
A pending channel answer that has not already failed MUST fail with `StaleReply`. A committed answer stands with `OK`, and channel end-of-file supersedes any unsent Working snapshot.
Child exit takes precedence at the same instant. It requires `Exited` and the final-screen drain.
The channel can report a label, a prompt and its allowed choices, or completion.
A display name has at most 255 UTF-8 bytes. A question has at most 1024 UTF-8 bytes.
These fields MUST NOT contain U+0000 through U+001F or U+007F through U+009F.
The Host MUST ignore an invalid report without changing the slot. The Host defines the channel format. It is not a Peer protocol operation.
The Host MUST process at most one packet of at most 4096 bytes per Pane per scheduling turn.
It MUST discard oversized packets and packets with missing, truncated or unexpected credentials.
After each receive it MUST close all descriptors it received, including those on a discarded packet.
A full socket applies backpressure to the sender. The Host MUST NOT accumulate a second intake queue or block Peer or child service.

The Host MAY coalesce non-authoritative display observations for at most 100 ms before publication.
It MUST NOT defer exit, withdrawal of reply authority, prompt consumption, or release of capacity.
Each fresh prompt has one pending publication at acceptance. A repeat MUST NOT restart the timer or schedule another publication.
If the Pane has never published a prompt, the new prompt is eligible at acceptance.
Otherwise eligibility starts at the later of acceptance and 100 ms after the most recent publication on that Pane's monotonic clock.
At eligibility the Host MUST mark a readable `Tree` change for every Peer that can read that Pane, even without another report.
For each Peer the change stays pending until its writer starts a `Tree` with that prompt or the Peer loses access.
Supersession, withdrawal, consumption or retirement cancels that pending publication. A blocked writer MUST NOT delay another writer.
Each responsive writer MUST eventually start its pending snapshot. A prior withdrawal snapshot cannot consume a later eligibility change.

The start of the first authorized `Tree` containing the prompt publishes it and starts the next 100 ms interval. Another disclosure of that same prompt MUST NOT start or extend the interval.
Before eligibility the Host MUST send zero prompt fields and an empty question. An omitted scope cannot publish a prompt.
At or after eligibility every newly started snapshot of the readable Pane MUST include the surviving prompt.
Each Pane has at most one active unpublished prompt. A newer prompt replaces it at acceptance.
The replaced unpublished prompt is withdrawn without publication. Its serial stays used and is never published.
A published prompt loses its authority at withdrawal. The Host MUST mark its withdrawal immediately, without waiting for the next eligibility time.

The Host MUST treat terminal bytes as untrusted. Any process that can write to a Pane terminal can send OSC 7501.
The Host MUST use it only for display in Panes with an approved agent program as their launched root.
The private report channel gives no Peer authority. The Host MUST NOT accept agent status from a Peer connection.
