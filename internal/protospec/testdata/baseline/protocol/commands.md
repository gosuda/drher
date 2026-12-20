# drher protocol: Commands

### Commit table

Only operations 10 through 15 and 17 through 29 are commands. Operation 16 is unassigned. The other rows specify handshake, result, update, and credit frames.
`Start(program:Text[255],size:Size)` selects an approved program or, for an empty name, the default shell.
`Size(columns:u16,rows:u16)` requires positive dimensions within the selected limits.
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
| `1 Hello` | Host accepts offer for negotiation | Authenticated stream, first record, offer | Close unauthenticated stream | Close on lost authentication | Skip a later epoch-zero frame after Welcome starts | 8192 bytes, offer bounds | Keep |
| `2 Welcome` | Admit the selected Peer mode at Welcome start | Identity, mode, admission quota, common version, features, limits | Close or negotiation failure | Retire epoch on disconnect | Reader changes phase at Welcome start | 8192 bytes, full grid fits, selected mode's quota | Keep |
| `3 Failure` | Start error frame | Code, safe message, disclosure, current epoch after step 1 | Read loss ends the epoch | Finish; zero request ends stream | One result; never answer a failure | 64 message bytes | Keep |
| `4 OK` | Start confirmation of committed command | Request and result ID visibility | Withhold hidden ID, not success | Finish confirmation | Start Input confirmations in commit order per Pane and epoch. Duplicate result closes stream | Fixed | Keep |
| `5 Tree` | Start newest authorized snapshot | Readable scopes, handles, layouts, watches, fits | Refresh scopes | Finish, then replace on change | Replace whole tree; do not revive old watches | Scope and session counts, handles, depth and frame | Keep |
| `10 Open(layout:u64,folder:Text[4096],start:Start)` | Resolve or install Project; OK with Project ID | Launch, Read, canonical folder, structural check | Denied, Conflict, Limit or Invalid in failure order | Keep result or creation; OK | Reuse an accessible Project. A nonzero stale layout conflicts | Folder, Start; new Project, View and Pane slots only on creation | Reuse or create Project with first View and Pane |
| `11 NewView(layout:ID,project:ID,start:Start)` | Append View; OK with View ID | Launch, Layout and structural check | Denied or Conflict | Keep View; OK | Old layout conflicts | Start, View and Pane slots | Add View and Pane |
| `12 Divide(layout:ID,pane:ID,axis:u8,start:Start)` | Install equal split with new Pane second; OK with Pane ID | Launch, Layout, leaf, axis, structural check | Denied or Conflict | Keep split; OK | Old layout conflicts | Start, Pane slot, split depth | Add Pane |
| `13 Move(layout:ID,pane:ID,beside:ID,edge:u8)` | Replace target leaf with equal split at requested edge | Layout, distinct leaves, edge, structural check | Denied or Conflict | Keep move; OK | Old layout conflicts after change | Structural budget, resulting depth and extent | Retire source View only if empty and unreserved |
| `14 Swap(layout:ID,pane:ID,other:ID)` | Exchange leaves | Layout, distinct leaves, structural check | Denied or Conflict | Keep swap; OK | Old layout conflicts | Structural budget. Unchanged depth and extent | Keep |
| `15 Proportion(layout:ID,first:ID,second:ID,ratio:u16)` | Set ratio of lowest separating split | Layout, ordered leaves, ratio, structural check | Denied or Conflict | Keep ratio; OK | Old layout conflicts after change | Structural budget and resulting extent | Keep |
| `17 Close(layout:ID,kind:u8,target:ID)` | Park subtree; OK with park ID | Close, kind, structural check | Denied or Conflict | Keep reservation and deadline; OK | Parked or expired target is Denied | Park slot; retain object slots | Reserve until restore or expiry |
| `18 Restore(layout:ID,park:ID)` | Consume reservation; OK with target ID | Close, unexpired reservation, structural check | Denied on expiry or loss; otherwise Conflict on layout change | Keep restored objects; OK | Consumed park ID is Denied | Reuse reserved slots | Restore same objects |
| `19 Detach()` | Start OK; end connection after frame | Connection, own epoch | Disconnect cancels request | Finish OK, disconnect | Admit nothing after commit | Fixed | Keep children and tree |
| `20 Watch(pane:ID)` | Install at admission; request number identifies subscription | Read, no subscription, fits | Denied; exit permits final screen | OK; on cancellation update tree | Active watch is Busy | Full picture or numbered Limit | Keep |
| `21 Unwatch(pane:ID,watch:ID)` | Drop subscription and credit | Read, matching watch | Denied or NotReady | Keep cancellation; OK | Old watch is NotReady | Fixed | Keep |
| `22 Input(pane:ID,watch:ID,event:Event)` | First accepted child byte or checked empty encoding | Input, live child, acknowledged watch, prompt, event, current modes, geometry and pointer state at commit | First applicable failure; no write | OK; finish original event or discard unwritable suffix | New number means new event | Input bytes and event fields | Keep |
| `23 Bounds(pane:ID)` | Start HistoryBounds from current snapshot | Read, Pane | Apply the history result rule. | Finish snapshot | Take new snapshot | Fixed | Keep |
| `24 Range(pane:ID,generation:ID,first:u64,count:u16)` | Start Lines from one retained snapshot | Read, generation, whole interval | Apply the history result rule. | Finish snapshot despite eviction | Recheck snapshot | Count, columns, clusters and frame | Keep |
| `25 Acquire(pane:ID)` | Start Lease; grant only reserves the slot until then | Size, live Pane, current reservation, deadline | Denied for lost access or grant; Exited for a waiter on exit | Finish Lease; send one notice on end | Busy if this Peer holds, waits, or has an unstarted failure or LeaseEnded at admission | One holder; one request per Peer and Pane, scope's Pane share per Peer | Keep |
| `26 Resize(pane:ID,lease:ID,size:Size)` | Publish new size and corresponding screen together | Size, live Pane, holder, lease ID, epoch, started Lease, deadline | Denied, Exited or NoLease | Keep size; OK | Same size is OK without change | Selected grid; recheck each watch on publication | Keep |
| `27 Release(pane:ID,lease:ID)` | End lease and hand off | Size, live Pane, holder, lease ID, epoch, started Lease, deadline | Denied, Exited or NoLease | Keep handoff; OK and one notice | Old lease is NoLease | Fixed | Keep |
| `28 Reply(pane:ID,watch:ID,run:ID,prompt:ID,kind:u8,action:u8,text:Text[input])` | Named prompt accepts entire answer and closes | Reply, Input, live child, acknowledged watch, channel run, active published prompt, kind, action | Denied, Exited, NotReady or StaleReply; no delivery | OK. A newer report, channel end, or exit supersedes unsent Working | Consumed prompt is StaleReply | Input bytes, allowed kind and action | Keep |
| `29 Seen(pane:ID,run:ID,completion:ID)` | Compare and mark matching Done for this person | Read, readable Pane, current run and completion | Denied if missing or unreadable. Park permits Seen | OK; preserve later Done | Noncurrent or already seen is OK without change | Fixed; no completion log | Keep |
| `30 Picture` | Start immutable target frame | Read, matching watch, free credit reserved for target | Drop on cancellation; exit permits final picture | Finish; discard credit on cancellation | Coalesce pending changes; no second flight | Cancel this watch if full fails to fit; replace oversize patch with full | Keep |
| `31 Ack` | Host accepts match and releases credit | Read, epoch, Pane, watch, base, target | Ignore obsolete answer | Keep credit release; cancellation clears base | Ignore if no match | Fixed | Keep |
| `32 Reject` | Host accepts patch match and replaces it with full state | Read, epoch, Pane, watch, positive transmitted base, target | Ignore obsolete answer | Cancel retry if watch ends | Consume the matching answer through the ordered queue. Ignore if no match. A matching full Reject is fatal Invalid | Fixed; recheck full picture | Keep |
| `33 HistoryBounds` | Start Bounds result | Read, current history snapshot | Apply the history result rule. | Finish frame | One result; duplicate closes stream | Fixed | Keep |
| `34 Lines` | Start Range result | Read, retained generation and interval | Apply the history result rule. | Finish frame | One result; duplicate closes stream | Count, cells and frame | Keep |
| `35 Lease` | Start Acquire result | Size, active reservation, epoch, deadline | Denied instead; no notice | Finish before notice | One per grant; duplicate closes stream | Fixed; remaining duration | Keep |
| `36 LeaseEnded` | Start notice after Lease finishes | Connected former holder, same epoch and lease ID | Send even after Size loss | Finish notice | Send once; discard only matching lease | Fixed; echo IDs only | Keep |
