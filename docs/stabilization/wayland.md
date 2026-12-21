# Wayland queues

[Plan](README.md) · [Evidence](experiments.md)

Keep the queue responsible for byte and descriptor ownership. Give one connection owner responsibility for event order and object lifetime.

## Y1 Reject descriptors without frame bytes

**P2 · Source**

[Push](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue.lgo#L339-L357) accepts an empty byte slice and a descriptor on a fresh queue. [Empty](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue.lgo#L307-L313) is then true while PendingFds is one. [Offer and Sent](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue.lgo#L359-L388) have no legal positive byte count for that offer. Zero leaves ownership unchanged. Without a later push or failure, a sender that drains until Empty has no way to hand off the descriptor.

Reject a descriptor-bearing push with no frame bytes using the existing terminal failure policy. Release each incoming and pending descriptor exactly once. Test this on an empty queue and behind a queued frame. Confirm repeat failure is idempotent and retain the [positive short-send test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue_test.lgo#L721-L748). Remove the empty-frame check to see the stranded descriptor. Normal encoded requests contain bytes, so this is a queue contract edge.

## Y2 Drain complete events in descriptor order

**P2 · Design**

[Next](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue.lgo#L217-L249) consumes a complete frame before TakeFds can report a shortage. [End](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue.lgo#L252-L282) intentionally discards all buffered data. The [object map](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/objects.lgo#L390-L420) defines the descriptor count even for discarded events. The [two-keymap test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/objects_test.lgo#L461-L498) supplies both frames and descriptors in one push.

Use a single receive loop. Retain at most one pending frame until its descriptor prefix is available. Stop on a terminal transport error or an impossible shortage. Never dispatch a later frame ahead of that pending frame. Drain complete deliverable events before End and account for the pending frame separately on truncation.

Split the existing discarded and live keymaps across byte boundaries. Vary when their descriptors enter the queue. Expect the discarded descriptor to close once and the second to transfer to the live event. Repeat with EOF following a complete event and half the next header. Deliver the first and report the truncation. Reverse the drain and End calls to demonstrate loss.

## Y3 Retire the object map when sending fails

**P2 · Design**

[ObjectMap.Request](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/objects.lgo#L325-L345) applies creation and retirement before it returns a frame. The subsequent [queue push](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue.lgo#L339-L357) can fail permanently. Retrying with the same map on a new connection would carry object state that the new peer never received. This is a constraint on the future connection owner.

Keep the map and its queues under one connection lifetime. On terminal send failure, stop dispatch and discard the map with that connection. Extend the [overflow test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/wayland/wire/queue_test.lgo#L108-L154) through reconnect. Fail the first push of a new pool, then create the same ID on a fresh map after rebinding. Reusing the old map must make the check fail.

Use a local socket pair to check a short positive send followed by failure. Expect one descriptor transfer, exactly one local close by the sender after handoff, and no retransmission of rights with the suffix. Keep the queue's existing ownership transition.
