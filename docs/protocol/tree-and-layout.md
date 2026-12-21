# drher protocol: Tree and layout

## Session tree

The Host MUST send `Tree` after `Welcome` and on any readable tree change, including Read changes but excluding countdown ticks.
It MUST contain exactly the readable scopes, including empty scopes, in increasing scope number order.
Each `Tree` includes the complete structure, including parked objects. The Client MUST replace it atomically.
A blocked writer MUST coalesce changes into one pending update.

Wire layouts for [`5 Tree`](records.md#5-tree), [`Scope`](records.md#scope), [`Counts`](records.md#counts), [`Project`](records.md#project), [`View`](records.md#view), [`Node`](records.md#node), [`Leaf`](records.md#leaf), [`Split`](records.md#split), [`Pane`](records.md#pane), and [`Park`](records.md#park) live in [Records](records.md).

`limits` gives the scope's fixed shares. Each listed object costs one slot of its kind.
`charge` counts the reserved subtree by kind plus one reservation. These counts are part of the totals, not extra charges.
The Host MUST list Projects, Views, Panes, and reservations in creation order within each list. This is the shared display order.
A Project MUST use the same folder for every new child.
The Host MUST resolve folder aliases before it tests Project identity.
A View contains a binary tree. For the tags and the split limit on each path, see [Node](records.md#node).
Axis 0 places the first child on the left and axis 1 places it above the second child.
The ratio gives the share of the first child in ten-thousandths. See the [Split range](records.md#split).
For extent `E` and ratio `r` on the split axis, the first child receives `floor(E*r/10000)` cells.
The second child receives the rest. Both children receive the full perpendicular extent.
The Host and Client MUST use exact arithmetic. They MUST NOT subtract space for a separator.

The Host MUST test the complete proposed View with all reserved positions present.
At a width and height of `2^31 - 1` cells, every leaf MUST have at least one cell on both axes.
If the View fails this test, the Host MUST return `Limit`. The rectangle does not specify a terminal `Size` or a grid to allocate.

For display, the Client MUST first collapse parked subtrees. For each Rect axis, the origin and extent MUST be in `1..2^31 - 1`.
The last cell, `origin + extent - 1`, MUST be in the same range on every platform. Any other Rect is `Invalid`.
If the viewport cannot hold the active layout, the Client MUST report insufficient space locally.
It MAY show only the already-focused Pane. It MUST NOT resize a child, generate focus input, or change the tree.

A leaf MUST refer to a Pane of the same Project.
Every Pane MUST occupy exactly one leaf of one View in its Project.
Pane status 0 means Live and status 1 means Exited.
`droppedReplies` counts [terminal reply overflows](input.md#terminal-reply-budget) over this Pane's lifetime.
`fits` is true if and only if this Peer can receive the current full picture within all selected limits.
Each change of `fits` requires a replacement tree.
`watch` is the active `Watch` request number for this Peer and epoch, or zero after cancellation or without a subscription.
The Host MUST mark each readable change, even if the previous state returns before transmission.
It MUST mark each published change even when the writer coalesces snapshots.
The Host MUST order the success result for `Watch` before any tree that reflects that command or a later cancellation.
The Client MUST discard a local subscription if the new tree omits the Pane or reports a different `watch`.
A numbered `Limit` for `Watch` blocks automatic retry until a later tree reports `fits` true.
Otherwise, the Client MUST request `Watch` for a needed unparked Pane with `fits` true and no active or pending subscription.

A command stream needs only the Panes required for its command. It MAY close after its numbered result.
On a new stream, it MUST use a fresh `Tree` for layouts and a fresh acknowledged subscription for `Input` or `Reply`.
It MUST NOT replay a command after a lost result.
A printed command handle MUST identify its instance and command namespace.
The Client MUST reject a reference from a different machine, person, instance, or namespace before lookup.
The list and wait commands use the regular `Tree` and `Picture` records.

The high six bits of each `layout` and object handle give the scope number. The low 58 bits give a positive serial. A `layout` field has the type [`Handle`](records.md#notation); an object reference is an `ID`.
At authorized frame start, the Host MUST assign new handles in first-reference order.
The serial starts at 1 per namespace and scope. The Host MUST serialize first assignment within a namespace.
It MUST NOT allocate a handle before disclosure. Command streams for one person share surviving bindings.
Handles cover Projects, Views, Panes, and reservations. Run, prompt, and completion serials are not handles. They survive park, reconnect, and Read loss.
On Read gain the Host MUST publish the entire scope with the same surviving handles.
The Host MUST discard bindings on retirement without reusing their numbers.
Before handle exhaustion it MUST revoke Read for that namespace and scope only.

On first disclosure in an epoch, the Host MUST assign public layout serial 1 for that scope.
It MUST bind that number to the current private structural revision.
It MUST compare a public layout only in its Peer, epoch, and scope.
It MUST NOT expose a private serial or compare it directly with a public one. Structural changes commit atomically.
The Host MUST increment the public serial once for each readable change to membership, splits, leaf positions, or reservations.
Countdown, status, watch, and size changes do not count. Before public layout exhaustion, the Host MUST end only that Peer epoch.

Let `M` be the largest serial that fits a [Handle](records.md#notation). The Host MUST check the entire transaction before allocation, launch, or change.
The last new private object serial MUST NOT exceed `M`.
The resulting private layout serial plus outstanding reservations MUST NOT exceed `M`.
Each reservation owns one increment for either restore or expiry. An excess requires numbered `Limit`.
The Host MUST NOT wrap, issue a partial batch, or borrow from another scope.

One structural change uses one revision, even when it adds several objects.
`Open` reuse, an identical `Move`, and an unchanged `Proportion` use none.
For operations 13 through 15, the Host MUST require one unreserved revision at admission even for a no-op.
It MUST NOT consume that revision for a no-op.

Each structural command except `Open` with layout zero MUST name the current public layout of its scope.
Only the layout field of `Open` permits this sentinel. Zero omits the Client's revision precondition.
A refusal MUST NOT commit the requested effect. It MUST NOT undo due expiry.
For commands 10 through 18, the Host MUST send the current tree before success.

### Structural transitions

The Host MUST preserve all fields except the specified changes. Output, reports, time, and grants are separate inputs.
The Client MUST send an absolute `folder` path in the Host's path syntax.
The Host MUST check the supplied path without filesystem access.
It MUST return numbered `Invalid` for a relative path or a path with an empty, `.`, or `..` component.
The root alone is legal. A leading root delimiter does not count as an empty component.
Fixed policy MUST select a scope from the supplied path, before resolution.
The Host MUST return `Denied` if the path is outside an assigned folder or the Peer lacks Read or Launch there.
Only then can the Host resolve the path. It MUST NOT traverse outside folders assigned to that scope during resolution.
If resolution fails or the resolved folder belongs to a different scope, the Host MUST return `Denied`.
The Host MUST check Launch for the resolved folder and program before Project lookup.
Neither layout zero nor an existing Project can bypass these checks.

The numbered failure order checks a nonzero layout scope before Project lookup.
A nonzero layout with low serial zero is malformed.
In the policy scope, a parked Project requires `Denied` before revision comparison.
With layout zero, the Host MUST bind the plan to the current private revision.
It MUST still check reservations, capacity, and `Start`.
It MUST NOT install two children from concurrent `Open` commands for one resolved folder.
The Client MUST complete negotiation before `Open`. `Open` with layout zero does not require prior receipt of `Tree`.

An existing Project keeps its name and children.
The Host MUST validate `Start` on reuse. It MUST NOT apply `start` to that Project.
For a new Project, the Host MUST use the last nonempty component of the supplied `folder` as its name.
Both `/` and `\` separate components for this name. For a root without components, the name is `/`.
The Host MUST use the longest complete UTF-8 prefix of this name that fits the [Project name limit](records.md#project).
A new View's name is `View`, one space, and the lowest unused positive decimal integer in that scope without leading zeros.
`Open` of a new folder and `NewView` each create a View with a single new leaf.
Each new Pane starts Live at `start.size`, with a blank grid, empty title, and no watch.
The Host MUST compute `fits` for each Peer.
`Divide` replaces the specified leaf with `Split(axis,5000,old,new)`.

`Move`, `Swap`, and `Proportion` require distinct leaves in the same Project.
For `Move`, the Host MUST remove `pane` first. If it has a parent split, the remaining child replaces that split.
The Host MUST locate `beside` by ID after removal, even for a move in the same View.
It MUST replace that leaf with exactly one split. All other splits keep their axes, ratios, and child order.
For `A = Leaf(pane)` and `B = Leaf(beside)`, the following rules apply:

| `edge` | Side of A | Replacement |
| ---: | --- | --- |
| 0 | Left | `Split(0,5000,A,B)` |
| 1 | Right | `Split(0,5000,B,A)` |
| 2 | Top | `Split(1,5000,A,B)` |
| 3 | Bottom | `Split(1,5000,B,A)` |

`Swap` exchanges only the two leaf IDs. It MUST NOT change a split.
`Proportion` changes only the ratio at the lowest common split of two leaves in one View.
The first leaf MUST be in its first child and the second leaf in its second child.
The Host MUST check depth and capacity on the complete result before it commits a change.
At each structural commit and park expiry, the Host MUST retire each View without a leaf or reserved position.
It MUST then retire each Project without a Pane or reservation. Exited and parked Panes count.
Retirement releases each retired object's capacity. When a Project retires, it also releases its folder identity. A later `Open` creates fresh IDs.
Layout changes MUST NOT resize a terminal.

### Selection and lifecycle

Each Client MUST keep its selected Project, selected View, focused Pane, zoom, and previous selection locally.
Selection and focus MUST NOT change the shared tree or another Client's selection or focus.
After reconnect, the Client MUST retain selections that remain active.
A structural command MUST NOT select or focus a new object. Focus and zoom follow a visible Pane by ID across moves.
For a focused Pane, the Client MUST select its current Project and View.
It MUST clear missing or parked selections, focus, zoom, and previous selection IDs without selecting a replacement.

Closing a Client window MUST detach the Client, not close any object.
On detach or disconnect, the Host MUST cancel the writer, subscriptions, pending requests, and leases of that epoch.
It MUST NOT stop a child or discard a Pane because a connection ends.
The Client MAY show the last screen as disconnected. It MUST show Offline or Reconnecting on the machine, never on an agent.
After reconnect, the Client MUST obtain a new tree. It MUST use the new tree's Pane IDs and `fits` values for subscriptions.

For `Close` and `Park`, kind 0 means Pane, 1 means View, and 2 means Project.
`Close` marks the target and its descendants as parked at their original positions in the complete tree.
They remain in `Tree` with their IDs. The Host MUST retain their processes, screens, and history.
Only the Client's active layout omits parked subtrees. It MUST collapse single-child splits and omit empty containers there.
The Host MUST continue to read child output. It MUST end subscriptions and all size rights for those Panes at park commit.
The reservation lasts eight seconds from commit on the Host's monotonic clock.
If that deadline cannot be represented, the Host MUST return `Limit` before it allocates a reservation.
Overlapping reservations and structural changes to a View with a reservation require `Conflict`, except `Restore` of that reservation.
At most one reservation can affect a View. An unreserved View in the same Project remains available.
`remainingMs` gives the time left at transmission, rounded up within the [Park range](records.md#park).
Before the deadline, `Restore` MUST remove the reservation and reactivate the same objects in place.
The objects keep their current state, including each Pane's size. Watches and size rights remain absent.
The Host MUST NOT start another process.
Before admission, preparation, commit, or the start of a fresh snapshot, the Host MUST expire all due reservations.
A reservation is due when its deadline is at or before the sampled monotonic time.
The timer MUST also expire due reservations without waiting for a command.
A clock sample MUST NOT shift an existing deadline or revive an expired reservation.
Expiry is independent of command success. Only expiry after explicit close disposes of a Pane.
Only `Restore` can cancel disposal after `Close`. The Host owns expiry and MUST NOT require another grant.
At expiry, the Host MUST remove the reserved subtree. For a single leaf, its sibling replaces their parent split, if present.
It MUST retire those objects and empty ancestors before processing a command. The Host MUST order expiry by deadline, then by `Close` commit order across all scopes.
It MUST NOT use handles or scope numbers to break ties.
It MUST release retired capacity and increment the affected layout once per expiry. It MUST stop and reap remaining children before it frees their storage.

On child exit the Host MUST close the Pane input writer immediately. It MUST drain the last output before it publishes Exited.
While draining it MUST suppress terminal replies. Writer operations MUST NOT delay that drain.
Exit for an unknown, retired, or already Exited child has no effect. Exit MUST NOT change the structural revision.
It MUST keep the last screen and history available until disposal.
It MUST end the size lease and reject further input, replies, and size changes with `Exited`.
If the child exits while parked, restore MUST show the final screen as Exited.
