# drher protocol: Authority and visibility


After `Welcome` starts, the Host MUST give equal frames for equal inputs, readable scope histories, and connection events.
Compare negotiation frames only when applicable admission state is also equal: proof validity, occupancy of the selected shared pools, the person's quotas and counters, and deadline events.
For one person the public admission history includes registrations, resumes, command admissions, releases, grant changes, and connection ends.
For a command namespace it also includes authorized disclosures by other members. The Host MUST NOT identify other occupants or disclose their activity beyond admission or refusal.
Its handles MUST NOT reveal allocations in unreadable scopes or another person's activity.
Each member MUST have the same standing Read policy for that person.
The Host MUST refuse a narrower transport with negotiation `Denied`. The Client MAY try persistent mode on a new connection.
On a grant change for a member, the Host MUST disconnect all its member streams at that transition.
The Host MUST NOT derive authority from a namespace or a printed handle.
Read applies only to whole capacity scopes. It covers all structure, reservations, charges, subscriptions, history, and personal seen state.
Input, Reply, Size, Layout, Close, and Launch require additional grants. These grants can be narrower but MUST NOT hide structure.

Launch covers the folder, program, and proposed Pane. Connection permits only detach of the caller's epoch.
For each affected object, the Host MUST check Read and required grants at admission, commit, and data disclosure.
Missing grants and unbound handles require `Denied`. Detach and Host cleanup need no Read.
Read loss on any scope MUST end that Peer's connection as a disconnect at the same commit. Its old frames are stale.

The Host MUST check disclosure rights atomically at frame start. It MUST finish started frames unless the connection ends.
It MUST start only current snapshots and subscribed pictures.
A committed success stands. If the result ID has retired, the Host MUST send `OK(0)` instead of `OK(id)`.
