# drher protocol: Commands

### Commit table

The numbered Client requests in [Operations](records.md#operations) are commands. The other rows specify handshake, result, update, and credit frames.
[`Start`](records.md#start) selects an approved program or, for an empty name, the default shell.
Apply the [Size admission ranges](records.md#size) in the [command failure order](../protocol.md#authority-and-failures).
This table takes precedence. The Host MUST commit each effect only at the stated point.
It MUST atomically check the applicable epoch, grants, conditions, and capacity at that point.
If preparation precedes commit, the Host MUST bind it to the exact private structural revision, targets, and proposed identities.
Equal serials on different branches do not identify the same revision.
The Host MUST check target access before it checks the private revision identity. A mismatch requires `Conflict`.
Exit and changes in another scope do not change this identity.
At commit, the Host MUST recheck each external authority or policy dependency.
On refusal, it MUST dispose of unpublished launch resources. It MUST NOT install a child or use the plan for another child.
It MUST retain all effects of due expiry.
A structural check requires valid geometry and no reservation conflict.
It also requires the current `layout` of the scope, except for `Open` with layout zero.
Before and After cover loss of a required right, watch, live child, or target on a continuing connection.
The Host MUST use the first applicable code in the [failure order](../protocol.md#authority-and-failures), including for repeats.
On disconnect, both ends MUST drop uncommitted work and unsent results for that epoch. Committed effects stand.
`OK` means one success result.
Repeat means the same arguments under a new request number, or a repeated frame for operations without a command.
The sender MUST check frame size before transmission. The receiver MUST check it before decoding.
Fixed means the required body fits the minimum frame. All other capacity checks apply before commit unless specified.
Keep means that the operation neither creates nor retires a container. Frame start is the [start](framing.md#send-order-and-local-order) of the frame.

| Operation | Commit point and effect | Atomic checks | Before | After | Repeat or supersession | Capacity | Containers |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `1 Hello` | Host accepts offer for negotiation | Authenticated stream, first record, offer | Close unauthenticated stream | Close on lost authentication | Skip a later epoch-zero frame after Welcome starts | [Negotiation frame limit](records.md#byte-limits), offer bounds | Keep |
| `2 Welcome` | Admit the selected Peer mode at Welcome start | Identity, mode, admission quota, common version, features, limits | Close or negotiation failure | Retire epoch on disconnect | Reader changes phase at Welcome start | [Negotiation frame limit](records.md#byte-limits), full grid fits, selected mode's quota | Keep |
| `3 Failure` | Start error frame | Code, safe message, disclosure, current epoch after step 1 | Read loss ends the epoch | Finish; zero request ends stream | One result; never answer a failure | [Failure message limit](records.md#3-failure) | Keep |
| `4 OK` | Start confirmation of committed command | Request and result ID visibility | Withhold hidden ID, not success | Finish confirmation | Start Input confirmations in commit order per Pane and epoch. Duplicate result closes stream | Fixed | Keep |
| `5 Tree` | Start newest authorized snapshot | Readable scopes, handles, layouts, watches, fits | Refresh scopes | Finish, then replace on change | Replace whole tree; do not revive old watches | Scope and session counts, handles, depth and frame | Keep |
| [`10 Open`](records.md#10-open) | Resolve or install Project; OK with Project ID | Launch, Read, canonical folder, structural check | Denied, Conflict, Limit or Invalid in failure order | Keep result or creation; OK | Reuse an accessible Project. A nonzero stale layout conflicts | Folder, Start; new Project, View and Pane slots only on creation | Reuse or create Project with first View and Pane |
| [`11 NewView`](records.md#11-newview) | Append View; OK with View ID | Launch, Layout and structural check | Denied or Conflict | Keep View; OK | Old layout conflicts | Start, View and Pane slots | Add View and Pane |
| [`12 Divide`](records.md#12-divide) | Install equal split with new Pane second; OK with Pane ID | Launch, Layout, leaf, axis, structural check | Denied or Conflict | Keep split; OK | Old layout conflicts | Start, Pane slot, split depth | Add Pane |
| [`13 Move`](records.md#13-move) | Replace target leaf with equal split at requested edge | Layout, distinct leaves, edge, structural check | Denied or Conflict | Keep move; OK | Old layout conflicts after change | Structural budget, resulting depth and extent | Retire source View only if empty and unreserved |
| [`14 Swap`](records.md#14-swap) | Exchange leaves | Layout, distinct leaves, structural check | Denied or Conflict | Keep swap; OK | Old layout conflicts | Structural budget. Unchanged depth and extent | Keep |
| [`15 Proportion`](records.md#15-proportion) | Set ratio of lowest separating split | Layout, ordered leaves, ratio, structural check | Denied or Conflict | Keep ratio; OK | Old layout conflicts after change | Structural budget and resulting extent | Keep |
| [`17 Close`](records.md#17-close) | Park subtree; OK with park ID | Close, kind, structural check | Denied or Conflict | Keep reservation and deadline; OK | Parked or expired target is Denied | Park slot; retain object slots | Reserve until restore or expiry |
| [`18 Restore`](records.md#18-restore) | Consume reservation; OK with target ID | Close, unexpired reservation, structural check | Denied on expiry or loss; otherwise Conflict on layout change | Keep restored objects; OK | Consumed park ID is Denied | Reuse reserved slots | Restore same objects |
| [`19 Detach`](records.md#19-detach) | Start OK; end connection after frame | Connection, own epoch | Disconnect cancels request | Finish OK, disconnect | Admit nothing after commit | Fixed | Keep children and tree |
| [`20 Watch`](records.md#20-watch) | Install at admission; request number identifies subscription | Read, no subscription, fits | Denied; exit permits final screen | OK; on cancellation update tree | Active watch is Busy | Full picture or numbered Limit | Keep |
| [`21 Unwatch`](records.md#21-unwatch) | Drop subscription and credit | Read, matching watch | Denied or NotReady | Keep cancellation; OK | Old watch is NotReady | Fixed | Keep |
| [`22 Input`](records.md#22-input) | First accepted child byte or checked empty encoding | Input, live child, acknowledged watch, prompt, event, current modes, geometry and pointer state at commit | First applicable failure; no write | OK; finish original event or discard unwritable suffix | New number means new event | Input bytes and event fields | Keep |
| [`23 Bounds`](records.md#23-bounds) | Start HistoryBounds from current snapshot | Read, Pane | Apply the history result rule. | Finish snapshot | Take new snapshot | Fixed | Keep |
| [`24 Range`](records.md#24-range) | Start Lines from one retained snapshot | Read, generation, whole interval | Apply the history result rule. | Finish snapshot despite eviction | Recheck snapshot | Count, columns, clusters and frame | Keep |
| [`25 Acquire`](records.md#25-acquire) | Start Lease; grant only reserves the slot until then | Size, live Pane, current reservation, deadline | Denied for lost access or grant; Exited for a waiter on exit | Finish Lease; send one notice on end | Busy if this Peer holds, waits, or has an unstarted failure or LeaseEnded at admission | One holder; one request per Peer and Pane, scope's Pane share per Peer | Keep |
| [`26 Resize`](records.md#26-resize) | Publish new size and corresponding screen together | Size, live Pane, holder, lease ID, epoch, started Lease, deadline | Denied, Exited or NoLease | Keep size; OK | Same size is OK without change | Selected grid; recheck each watch on publication | Keep |
| [`27 Release`](records.md#27-release) | End lease and hand off | Size, live Pane, holder, lease ID, epoch, started Lease, deadline | Denied, Exited or NoLease | Keep handoff; OK and one notice | Old lease is NoLease | Fixed | Keep |
| [`28 Reply`](records.md#28-reply) | Named prompt accepts entire answer and closes | Reply, Input, live child, acknowledged watch, channel run, active published prompt, kind, action | Denied, Exited, NotReady or StaleReply; no delivery | OK. A newer report, channel end, or exit supersedes unsent Working | Consumed prompt is StaleReply | Input bytes, allowed kind and action | Keep |
| [`29 Seen`](records.md#29-seen) | Compare and mark matching Done for this person | Read, readable Pane, current run and completion | Denied if missing or unreadable. Park permits Seen | OK; preserve later Done | Noncurrent or already seen is OK without change | Fixed; no completion log | Keep |
| `30 Picture` | Start immutable target frame | Read, matching watch, free credit reserved for target | Drop on cancellation; exit permits final picture | Finish; discard credit on cancellation | Coalesce pending changes; no second flight | Cancel this watch if full fails to fit; replace oversize patch with full | Keep |
| `31 Ack` | Host accepts match and releases credit | Read, epoch, Pane, watch, base, target | Ignore obsolete answer | Keep credit release; cancellation clears base | Ignore if no match | Fixed | Keep |
| `32 Reject` | Host accepts patch match and replaces it with full state | Read, epoch, Pane, watch, positive transmitted base, target | Ignore obsolete answer | Cancel retry if watch ends | Consume the matching answer through the ordered queue. Ignore if no match. A matching full Reject is fatal Invalid | Fixed; recheck full picture | Keep |
| `33 HistoryBounds` | Start Bounds result | Read, current history snapshot | Apply the history result rule. | Finish frame | One result; duplicate closes stream | Fixed | Keep |
| `34 Lines` | Start Range result | Read, retained generation and interval | Apply the history result rule. | Finish frame | One result; duplicate closes stream | Count, cells and frame | Keep |
| `35 Lease` | Start Acquire result | Size, active reservation, epoch, deadline | Denied instead; no notice | Finish before notice | One per grant; duplicate closes stream | Fixed; remaining duration | Keep |
| `36 LeaseEnded` | Start notice after Lease finishes | Connected former holder, same epoch and lease ID | Send even after Size loss | Finish notice | Send once; discard only matching lease | Fixed; echo IDs only | Keep |
