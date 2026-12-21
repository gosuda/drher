# drher protocol: Leases and size

## Size lease

`35 Lease(pane:ID,lease:ID,durationMs:u32)` is the result of `Acquire`.
The lease ID is the request number of `Acquire` in this epoch.
`36 LeaseEnded(pane:ID,lease:ID)` tells a connected holder that its lease ended.

Attachment MUST NOT grant a lease or change the size. The Client MUST request a lease with `Acquire`.
Only a live Pane in the authorized tree can receive a lease. Each Pane has at most one holder.
If the Pane has no holder, the Host MUST reserve the lease when it admits a valid `Acquire`.
Otherwise, the Host MUST keep authorized requests in admission order.
The Host MUST retain each admitted request's result and notice until it starts or until disconnect. This MUST NOT block another Peer's grant.
A responsive writer MUST eventually send each due frame once, in order.
At each grant, the Host MUST check authority and a live Pane. On lease end, it MUST grant the oldest eligible request in the same transition.
A grant reserves the lease for 30000 milliseconds on the Host's monotonic clock, even if the writer is blocked.
At the start of `Lease`, `durationMs` MUST give the remaining time in milliseconds, rounded up.
The Client MUST wait for `Lease` before it sends `Resize` or `Release`. The Host does not check this order. It judges `Resize` and `Release` against the start of `Lease`.
Only a valid `Resize` can change the Pane size after creation.
The Host MUST publish the new size and screen together after a successful resize.

Release, expiry, disconnect, loss of Size, park, and child exit end the lease. Expiry takes precedence at the deadline.
If the grant ends before `Lease` starts, the Host MUST return `Denied` for `Acquire` on a live connection.
It MUST NOT send `LeaseEnded` for that grant. Cancellation MUST NOT delay handoff to the next eligible Peer.
If the grant ends after `Lease` starts, the Host MUST finish that frame first, unless case 1, 2, or 3 of [Connection end](framing.md#connection-end) applies. A case 1, 2, or 3 event forbids finishing the frame and takes precedence.
It MUST then send `LeaseEnded` once to the connected former holder. This notice needs no Size grant and repeats only `Acquire` IDs. The Host MUST release the delivery obligation for that Peer and Pane when the final failure or `LeaseEnded` starts, while the writer finishes the started frame.
The Client MUST discard the specified lease on receipt. Disconnect cancels all unsent results and notices.
Loss of Size MUST cancel the Peer's waiting request with `Denied`.
Park and exit MUST atomically cancel all waiting requests and the lease before any grant.
For waiting and new requests, park requires `Denied` and exit requires `Exited`, subject to the [failure order](../protocol.md#authority-and-failures).
Restore MUST NOT revive requests or leases or clear Exited. The Pane keeps its size until a valid resize under a fresh lease.
