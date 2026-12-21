---- MODULE FenceWitness ----
EXTENDS Fence

ReachNoPreLossAdmission == [][~(installed' \ installed # {})]_vars

ReachLossRetiresEpoch == [][~(readable /\ ~readable')]_vars

ReachTargetLossLocal == [][~(connected /\ pane # pane' /\ pane' # "active" /\ request.phase = "pending")]_vars

ReachHistoryFailureLatched == [][~(request.phase = "pending" /\ request.result = "Denied" /\ connected' /\ request'.phase = "started")]_vars

ReachHistorySnapshotStale == [][~(request.phase = "pending" /\ request'.phase = "started" /\ request.result # "Denied" /\ request.kind = "Range" /\ (generation # request.generation \/ first > 0))]_vars

ReachHistorySnapshotCurrent == [][~(request.phase = "pending" /\ request'.phase = "started" /\ request.result # "Denied" /\ ~(request.kind = "Range" /\ (generation # request.generation \/ first > 0)))]_vars

ReachStartedHistoryImmutable == [][~(request.phase = "started" /\ connected' /\ pane' # pane)]_vars
====
