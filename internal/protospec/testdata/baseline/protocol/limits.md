# drher protocol: Limits

## Limits and windows

Both ends MUST enforce this table. Session counts include parked and unreadable objects.
Before startup, policy MUST partition supplied and resolved folder paths into fixed scopes numbered 0 through 63.
It MUST assign fixed capacity shares to the scopes.
Each scope has fixed shares of the session limits. Scopes MUST NOT borrow capacity.
Before startup, the Host MUST check each share against the remaining budget for that kind.
It MUST reject a negative share or a share that exceeds that budget. It MUST NOT use a wrapping sum.
For the seven fields of `Limits`, the ranges bound the negotiated maxima, not the lengths of individual values.
Empty text and blank cells are legal unless a field rule forbids them. Actual frames require at least 24 bytes.
A frame check applies before transmission and before the receiver allocates storage. Frame end releases that frame's budget.
A field bound applies to each occurrence. A malformed field requires the [frame error action](framing.md#session-header-order).
For valid commands, the failure order still applies. `Limit` is a numbered failure unless the table specifies otherwise.
A failed admission or transaction MUST NOT consume capacity. Disconnect releases epoch state and any command stream slot. It does not release session objects or persistent Peer records.

| What counts and maximum | When charged | When released | At overflow |
| --- | --- | --- | --- |
| 1024 persistent Peer records per instance, 16 for each of 64 fixed person slots | Start first Welcome for the person and token | Instance end only | Negotiation Limit for a new pair in a full slot. Resume known pairs |
| 8 active command streams per person, 512 per instance | Start Welcome | Disconnect, including Read loss or Detach | Negotiation Limit. Do not evict or borrow |
| One binding per namespace and disclosed object, at most 1216 per namespace. At most one command namespace per person in addition to persistent namespaces | First disclosure | Object retirement or instance end | Object quotas prevent excess. Never evict a live binding |
| One seen bit per person and current completion, at most 512 per person | Seen commits | Completion replacement, clear, exit, retirement or instance end | Replace the bit. Keep no event log |
| One ordered stream per Peer | Successful negotiation | Disconnect or replacement epoch | Retire the old epoch before accepting new commands |
| One Hello and one answer per connection | Negotiation | Connection end | Parse nothing after Hello before the answer starts. After Welcome starts, ignore epoch zero |
| Negotiation frame, 24..8192 bytes including header | Frame check | Frame end | Invalid length closes without reply |
| `frame`, 2097152..50331648 bytes including 24-byte header | Frame check after negotiation | Frame end | Invalid length closes without reply. Sender uses full instead of large patch, or fails the command with Limit |
| Optional fields, 4096 bytes including tags and lengths per frame | Add or parse field | Frame end | Omit fields that exceed this bound or the remaining frame space. Malformed on receipt |
| Fixed integers and tokens, declared bit or byte width. Text and list counts, declared bounds and remaining bytes | Encode or parse field | Frame end | No truncation or arithmetic wrap. Malformed on receipt |
| Folder 4096 and program 255 UTF-8 bytes per command | Frame check | Frame end | Malformed |
| Project, View and display names 255, question 1024, failure message 64 UTF-8 bytes each | Create field | Replacement or disposal | Derive bounded names as specified. Reject oversized reports. Malformed on wire |
| `input`, 1..1048576 UTF-8 bytes per paste, commit or answer | Frame check | Frame end | Malformed. Do not split a single event |
| Key text, 0..64 UTF-8 bytes per Key | Frame check | Frame end | Malformed above 64 bytes. No truncation |
| `columns`, 1..1024 per row, and `rows`, 1..512 per grid | Start or resize, each picture and history result | Replace grid or finish result | Limit for excessive requested size or history. Apply the watch rule for pictures |
| `cluster`, 1..64 bytes per cluster, and `title`, 0..4096 UTF-8 bytes per title | Full picture check or history result | Replace picture or finish result | Apply the watch rule. History with oversized cells requires Limit |
| Move and span lists, each at most target rows. One span per row. Cells and moves within their grids | Construct or apply picture | Frame end | Reject invalid picture and close. A large valid patch uses full state |
| Picture coordinates within grid, ratios 1..9999, and listed scalar, tag, flag and action values | Decode and check current state | End of check | Invalid UTF-8, record lengths, choice tags, booleans, and reserved bits are malformed. Decodable operation arguments use the numbered failure order |
| Unsigned counters and IDs through `2^64 - 1` for `u64` | Assign next value | Never reuse within scope | Use the structural budget for private object and layout serials. Stop other issuing lifetimes before wrap. Disclosure handle or public layout exhaustion MUST NOT fail an operation in another namespace |
| 64 admitted commands whose numbered result has not started, per epoch | Admit a numbered command | Start of numbered result or disconnect | Do not admit command 65 while full. Apply the fatal frame rule with Limit |
| 64 sent commands without a complete matching result, per epoch (Client) | Start sending a numbered command | Receive complete matching result or disconnect | Client MUST NOT start command 65 while full |
| One numbered result per admitted command | Commit or fail command | Complete result or disconnect | No second send. Unexpected result closes connection |
| 64 Projects, 128 Views, 512 Panes per session, including parked objects | Create at commit | Retire object | Limit |
| One Project per resolved folder, one child per Pane, exactly one leaf per Pane | Install object or leaf | Retire object or remove leaf | Open reuses Project. Reject duplicate attachment as Invalid |
| 32 splits per root-to-leaf path including reservations | Check proposed tree before commit | Remove split | Limit for excessive depth. Malformed tree on receipt |
| 512 disjoint reservations per session, 8000 ms each | Close commit | Restore or deadline | Limit for count, Conflict for overlap. Expire at deadline |
| One pending tree change indicator per epoch | Visible change | Start newest tree or disconnect | Coalesce changes into one pending indicator |
| One subscription per Peer, epoch and Pane | Install Watch at admission | Unwatch, park, failure to fit or disconnect | Duplicate is Busy. Oversized full state fails Watch with Limit or cancels only the active subscription |
| One picture credit per Peer, epoch and Pane | Reserve before frame start | Accept matching Ack or positive-base Reject, or end subscription | Withhold send. Keep only newest state, not a queue |
| One child input event in progress per Pane | First accepted byte | Last byte, exit or permanent write error | Keep later events pending in admission order, within command slots |
| 65536 unwritten terminal reply bytes per Pane | Admit a complete reply | Write each byte or close the writer | Drop only the new reply. Increment `droppedReplies`. Continue reading |
| 10000 lines and 16777216 encoded `Line` bytes per Pane | Append or replace history | Evict, clear or dispose of Pane | Evict whole oldest lines until both bounds hold |
| `lines`, 1..256 history lines per Range, each at most `columns` cells | Check count and snapshot before result | Result end | Limit for excess count or size. Zero count is Invalid |
| One size request or right per Peer and Pane, within the scope's Pane share per Peer including pending deliveries | Grant or queue a valid Acquire at admission | Start of failure or final notice, or disconnect | Busy for a duplicate. Limit for a full share. Other Peers can still acquire |
| One size holder per Pane, 30000 ms per grant | Reserve at grant | Release, expiry, authority loss, park, exit or disconnect | Queue eligible requests in order. At the deadline, end the grant before resize |
| One status slot per Pane with at most one current prompt and one current completion | Create Pane | Dispose of Pane | A new prompt or completion replaces the old one. Stale reply fails. Noncurrent Seen is a no-op |
| One answer per structured prompt | Channel program accepts named answer | Prompt retires on acceptance | Reject later answer as StaleReply |
| Confirmed prompts per Client and Peer, at most the Pane share per scope, 512 total | Process complete Tree | Absent prompt in that scope's next snapshot, Peer or instance change | Replace each included set, never accumulate a log |
| Zero image records in version 1 | Negotiate version | End epoch | Reject required image operation as Unsupported and close |
