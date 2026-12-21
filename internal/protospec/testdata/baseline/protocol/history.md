# drher protocol: History

## History

```text
33 HistoryBounds(pane:ID,generation:ID,first:u64,end:u64)
34 Lines(pane:ID,generation:ID,first:u64,lines:List[Line,lines])
   Line(wrapped:bool,cells:List[Cell,columns])
```

The Host MUST retain the longest suffix of complete lines within both history bounds.
Each `Line` costs three bytes plus `17 + length` per cell. The frame header and outer list count do not count.
`Bounds` returns `HistoryBounds` with the first retained line number and the exclusive end.

History result rule: Before result start, park or retirement of the target MUST fix the result as numbered `Denied`.
Restore MUST NOT revive that request. The epoch and unrelated watches and leases stay active.
Exit alone preserves history. Only `Range` can fail with `StaleRange`, for an unavailable generation or interval on an accessible Pane.
The Host MUST apply the failure order. Disconnect or Read loss discards unsent results of the epoch.
After a result starts, the Host MUST finish that result unchanged unless the connection ends.

Line numbers start at zero in each generation.
Append and eviction MUST NOT renumber retained lines.
On clear, reflow, or replacement of existing lines, the Host MUST assign a new generation.
A range starts at `first` and contains `count` consecutive lines.
The count MUST be between 1 and the selected line limit.
The Host MUST check the generation and the entire range against one snapshot.
For a different generation or a range outside the retained interval, it MUST return `StaleRange`.
If the result exceeds a selected limit, the Host MUST return `Limit`.
Otherwise, it MUST return exactly the requested lines in order in `Lines`.
The Client MUST NOT combine lines from different generations.
