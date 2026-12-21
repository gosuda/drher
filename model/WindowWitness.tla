---- MODULE WindowWitness ----
EXTENDS Window

ReachHonestBlockedWriterNoLimit == ~(honest /\ Cardinality(clientOpen) = MaxWindow /\ writer # NoWrite /\ ~writer.done /\ Cardinality(hostPending) = MaxWindow - 1)
ReachMaxPlusOneUnfinished == ~(~honest /\ Cardinality(hostPending) = MaxWindow /\ writer # NoWrite /\ ~writer.done)
ReachFaultyHitsLimit == ~(~honest /\ limitHit)
ReachHonestDrainsAndSendsNext == ~(honest /\ nextReq = LastReq + 1 /\ clientOpen = {})
ReachSlotReleasedAtStart == [][~(writer = NoWrite /\ writer' # NoWrite /\ Cardinality(hostPending') = Cardinality(hostPending) - 1)]_vars
====
