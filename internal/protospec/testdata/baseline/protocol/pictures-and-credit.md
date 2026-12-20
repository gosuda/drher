# drher protocol: Pictures and credit

## Screen synchronization

The Host MUST assign each Pane a positive revision that increases on every screen change.
A revision identifies one immutable picture, including metadata.
The Host MUST NOT send a stream of terminal output bytes.
The Host sends `Picture`. The Client answers with `Ack` or `Reject`. Each record uses the `Watch` request number for `watch`.

```text
30 Picture(pane:ID,watch:ID,base:u64,target:ID,from:SourceSize,to:Size,cursor:Cursor,
           modes:Modes,title:Text[title],moves:List[MoveRows,rows],spans:List[Span,rows])
31 Ack(pane:ID,watch:ID,base:u64,target:ID)
32 Reject(pane:ID,watch:ID,base:u64,target:ID)
   SourceSize(columns:u16,rows:u16)
   Cursor(column:u16,row:u16,shape:u8,visible:bool)
   Modes(flags:u8,reporting:u8,encoding:u8)
   MoveRows(source:u16,destination:u16,count:u16)
   Span(row:u16,column:u16,wrapped:bool,count:u16,cells:Cell[count])
   Cell(width:u8,link:bool,foreground:Color,background:Color,line:Color,
        attributes:u8,underline:u8,length:u8,cluster:u8[length])
   Color(kind:u8,redOrIndex:u8,green:u8,blue:u8)
```

All coordinates start at zero.
The cursor MUST be inside the target grid.
Cursor shapes 0 through 3 mean block, bar, underline, and hollow block.
Mode bits 0 through 4 select application cursor keys, application keypad, bracketed paste, focus reporting, and the alternate buffer.
Bit 3 reports only the child's mode 1004 request. Focus belongs to each Client, not to the shared Pane.
The Host and the Client MUST NOT generate focus reports on enable, focus change, attach, detach or any other event.
A clear bit 4 selects the main buffer.
Reporting values 0 through 4 mean off, X10, normal, button motion, and any motion.
Encoding values 0 through 3 mean X10, UTF-8, SGR, and URXVT. Value 4 reserves SGR pixels.
Version 1 has cell coordinates only. From Pane creation, the Host terminal MUST ignore DEC private mode 1016 set, reset, save, and restore.
It MUST process other modes in the same list in order. An ignored request MUST NOT change the cell encoding or reporting mode.
A set or reset alone sends no reply. For `CSI ? 1016 $ p`, the Host MUST submit `CSI ? 1016 ; 0 $ y` without spaces to the [Pane writer](input.md#pane-writer). The writer's overflow and closure rules apply to all terminal replies.
The Host MUST NOT infer pixel coordinates or publish encoding 4. A receiver MUST reject encoding 4 in a version 1 `Picture`.
All other mode bits are reserved.

Width values 0, 1, and 2 mean one column, wide head, and wide tail.
Each wide head MUST have a nonempty cluster and an adjacent wide tail in the same row.
Each wide tail MUST immediately follow a wide head and have an empty cluster.
The Host MUST resolve clusters and widths. The Client MUST use those widths without a new calculation.
A cluster MUST contain valid UTF-8 within the cluster limit. An empty one-column cell is blank.
`link` indicates a hyperlink. Color kinds 0, 1, and 2 mean default, palette index, and RGB.
For default color, all data bytes MUST be zero. For a palette index, green and blue MUST be zero.
Attribute bits 0 through 7 mean bold, faint, italic, blink, inverse, invisible, strikethrough, and overline.
Underline values 0 through 5 mean none, single, double, curly, dotted, and dashed.

### Full state and patch

For full state, `base` MUST be zero and `from` MUST be `(0,0)`.
For a positive `base`, `from` MUST satisfy the positive `Size` bounds and specify the base grid.
For a patch, `target` MUST exceed `base`.
The cursor, modes, and title always describe the complete target metadata.
A full state or a change of size MUST have no moves and one complete span per target row.
For equal sizes, the Client MUST start with the base rows and their wrap flags.

1. The Client MUST read all moves from the unchanged base at the same time.
2. It MUST copy each block of consecutive rows with its wrap flags to the destination.
3. It MUST apply the spans to the resulting rows.
4. It MUST set each affected row's wrap flag to `wrapped`, even when `count` is zero.
5. It MUST validate all resulting wide pairs before it publishes the target.

Move counts MUST be positive.
All source and destination ranges MUST fit their grids.
Move destinations MUST NOT overlap.
Each span MUST start inside its target row and end at or before the row boundary.
Each target row can have at most one span.
Each list count MUST NOT exceed the target row count.
On any failure, the Client MUST leave its previous picture and revision unchanged.

### Credit and resume

If the full picture does not fit, the Host MUST reject an otherwise valid `Watch` with a numbered `Limit` and install nothing.
It MUST send a current tree after that result. The connection and other subscriptions stay active.
After `OK`, the first picture MUST be a full state. If full state later fails to fit, the Host MUST cancel only that subscription.
It MUST update `watch` and `fits` together. It MUST NOT send an unsolicited `Limit` or truncate a picture.
For each Peer, epoch, and Pane, the Host MUST have at most one outstanding `Picture` across all revisions.
Before the frame starts, the Host MUST reserve one credit for the actual frame.
It MUST store the epoch, Pane, watch, transmitted base, target, and immutable target state.
A full frame uses base zero, even after a positive acknowledgement.
The Host MUST keep the last acknowledged state separate. It MUST NOT use that state to infer the transmitted base.
Until the Client answers, the Host MUST NOT queue another picture or patch for that subscription.
A blocked Peer MUST NOT delay another Peer or the child.

The Client MUST apply a picture and its revision atomically.
After it applies each picture, the Client MUST send `Ack`. It MUST NOT acknowledge a picture before it applies it.
If the patch base is absent or the revision or size differs, the Client MUST send `Reject` without application or acknowledgement.
For other invalid pictures, the Client MUST close the connection.
The Client MUST echo the base and target from the frame.
An answer matches if its epoch, Pane, watch, base and target are equal to the live descriptor of that subscription.
The live descriptor is the stored descriptor of the last started `Picture` of the subscription, until the Host accepts a matching `Ack` or positive-base `Reject` for it.
The Host MUST judge an answer when it parses the answer. It MUST NOT wait for the frame to finish.
Transport acceptance and write completion MUST NOT change the result.
A matching `Ack` is the statement of the Client that it applied the frame. The Host does not check receipt.
The Host MUST accept a matching `Ack` or positive-base `Reject` also if the Client has not received all of the frame.
The effects of that answer stay within the grants of that Peer.
A nonmatching answer MUST NOT change the flight, acknowledged state, or readiness.
On a matching `Ack`, the Host MUST adopt the stored target as the acknowledged state and release credit atomically.
On a matching `Reject` with a positive base, the Host MUST release credit. It MUST replace the failed patch with a full state at the newest revision.
A matching `Reject` with base zero is a fatal frame error. It is not accepted as a credit answer. The Host MUST apply case 4 of [Connection end](framing.md#connection-end) with `Invalid`. A matching `Reject` with a positive base invalidates the patch base: the next picture for that subscription MUST be a full state.
It MUST NOT change the flight, acknowledged state, or readiness for that answer.
On a matching `Ack` that adopts a new acknowledged state, if a newer state exists, the Host MUST send a patch from the acknowledged state to the newest state. If that patch exceeds the frame limit, it MUST send the full state instead. This newer-state rule applies only after a successful `Ack`; a positive-base `Reject` never authorizes a patch from the old acknowledged state.
On subscription end, both ends MUST discard the credit and base for that subscription.
After complete record validation passes, the Client MUST ignore `Picture` and the Host MUST ignore `Ack` and `Reject` for obsolete subscriptions. A malformed `Ack` or `Reject` for an obsolete watch, such as target zero, fails validation with fatal `Invalid`.
For an obsolete `watch` in `Input`, `Reply`, or `Unwatch`, the Host MUST return a command failure without any effect.
When updates stop, a responsive connected Peer MUST eventually hold the newest state for each subscription.
