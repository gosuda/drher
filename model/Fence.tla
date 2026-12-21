----------------------------- MODULE Fence -----------------------------
EXTENDS Naturals

Commands == {"Watch", "Acquire"}
Links == {"persistent1", "persistent2", "command17", "command18"}
EpochOf(link) == IF link = "persistent2" THEN 2 ELSE 1
None == [link |-> "", epoch |-> 0]
VARIABLES readable, connected, link, transit, installed, crossed, pane, exited,
          generation, first, request, frame
connection == <<readable, connected, link, transit, installed, crossed>>
history == <<pane, exited, generation, first, request, frame>>
vars == <<connection, history>>

Idle == [kind |-> "", phase |-> "idle", result |-> "", generation |-> 0]
Init ==
    /\ readable = TRUE /\ connected = TRUE
    /\ link \in {"persistent1", "command17"}
    /\ transit = [c \in Commands |-> None] /\ installed = {} /\ crossed = {}
    /\ pane = "active" /\ exited = FALSE /\ generation = 1 /\ first = 0
    /\ request = Idle /\ frame = <<"", 0, 0>>

Send(c) ==
    /\ connected /\ readable /\ transit[c] = None /\ c \notin installed
    /\ transit' = [transit EXCEPT ![c] = [link |-> link, epoch |-> EpochOf(link)]]
    /\ UNCHANGED <<readable, connected, link, installed, crossed, history>>

EndLink(loss) ==
    /\ connected /\ link \in {"persistent1", "command17"}
    /\ readable' = ~loss /\ connected' = FALSE /\ installed' = {}
    /\ crossed' = {c \in Commands : transit[c] # None}
    /\ request' = Idle /\ frame' = <<"", 0, 0>>
    /\ UNCHANGED <<link, transit, pane, exited, generation, first>>

RegainRead ==
    /\ ~readable /\ readable' = TRUE
    /\ UNCHANGED <<connected, link, transit, installed, crossed, history>>

Resume ==
    /\ ~connected /\ readable /\ connected' = TRUE
    /\ link' = IF link = "persistent1" THEN "persistent2" ELSE "command18"
    /\ UNCHANGED <<readable, transit, installed, crossed, history>>

Receive(c) ==
    /\ connected /\ transit[c] # None
    /\ transit' = [transit EXCEPT ![c] = None]
    /\ crossed' = crossed \ {c}
    /\ installed' = IF readable /\ transit[c].link = link /\ transit[c].epoch = EpochOf(link)
                    THEN installed \cup {c} ELSE installed
    /\ UNCHANGED <<readable, connected, link, history>>

Admit(kind) ==
    /\ connected /\ readable /\ request.phase = "idle"
    /\ request' = [kind |-> kind, phase |-> "pending", generation |-> generation,
                   result |-> IF pane = "active" THEN "" ELSE "Denied"]
    /\ UNCHANGED <<connection, pane, exited, generation, first, frame>>

TargetChange(from, to) ==
    /\ pane = from /\ pane' = to
    /\ request' = IF to # "active" /\ request.phase = "pending"
                  THEN [request EXCEPT !.result = "Denied"] ELSE request
    /\ UNCHANGED <<connection, exited, generation, first, frame>>

StartResult ==
    /\ connected /\ readable /\ request.phase = "pending"
    /\ LET code == IF request.result = "Denied" THEN "Denied"
                   ELSE IF request.kind = "Range" /\ (request.generation # generation \/ first > 0)
                        THEN "StaleRange" ELSE "OK"
       IN frame' = IF code = "OK" THEN <<code, generation, first>> ELSE <<code, 0, 0>>
    /\ request' = [request EXCEPT !.phase = "started"]
    /\ UNCHANGED <<connection, pane, exited, generation, first>>

FinishResult ==
    /\ request.phase = "started"
    /\ request' = [request EXCEPT !.phase = "done"]
    /\ UNCHANGED <<connection, pane, exited, generation, first, frame>>

Next == EndLink(TRUE) \/ EndLink(FALSE) \/ RegainRead \/ Resume
    \/ (\E c \in Commands : Send(c) \/ Receive(c))
    \/ Admit("Bounds") \/ Admit("Range") \/ StartResult \/ FinishResult
    \/ TargetChange("active", "parked") \/ TargetChange("parked", "active")
    \/ TargetChange("parked", "retired")
    \/ /\ ~exited /\ pane # "retired" /\ exited' = TRUE
       /\ UNCHANGED <<connection, pane, generation, first, request, frame>>
    \/ /\ generation = 1 /\ generation' = 2 /\ pane # "retired"
       /\ UNCHANGED <<connection, pane, exited, first, request, frame>>
    \/ /\ first = 0 /\ first' = 1 /\ pane # "retired"
       /\ UNCHANGED <<connection, pane, exited, generation, request, frame>>
    \/ UNCHANGED vars
Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ connected \in BOOLEAN /\ readable \in BOOLEAN /\ link \in Links
    /\ transit \in [Commands -> {None} \cup {[link |-> l, epoch |-> EpochOf(l)] : l \in Links}]
    /\ installed \subseteq Commands /\ crossed \subseteq Commands
    /\ pane \in {"active", "parked", "retired"} /\ exited \in BOOLEAN /\ generation \in 1..2 /\ first \in 0..1
    /\ request \in [kind : {"", "Bounds", "Range"}, phase : {"idle", "pending", "started", "done"},
                   result : {"", "Denied"}, generation : 0..2]
    /\ frame \in {"", "OK", "Denied", "StaleRange"} \X (0..2) \X (0..1)

NoPreLossAdmission ==
    [][\A c \in installed' \ installed :
        /\ connected /\ readable /\ c \notin crossed
        /\ transit[c].link = link /\ transit[c].epoch = EpochOf(link) /\ transit'[c] = None]_vars
LossRetiresEpoch == [][(readable /\ ~readable') => ~connected' /\ installed' = {} /\ request' = Idle]_vars
TargetLossLocal ==
    [][(connected /\ pane # pane' /\ pane' # "active" /\ request.phase = "pending") =>
        connected' /\ installed' = installed /\ request'.result = "Denied" /\ request'.phase = "pending"]_vars
HistoryFailureLatched ==
    [][(request.phase = "pending" /\ request.result = "Denied" /\ connected') =>
        IF request'.phase = "started" THEN frame'[1] = "Denied" ELSE request'.result = "Denied"]_vars
HistorySnapshot ==
    [][(request.phase = "pending" /\ request'.phase = "started" /\ request.result # "Denied") =>
        IF request.kind = "Range" /\ (generation # request.generation \/ first > 0)
        THEN frame' = <<"StaleRange", 0, 0>> ELSE frame' = <<"OK", generation, first>>]_vars
StartedHistoryImmutable ==
    [][(request.phase = "started" /\ connected') => UNCHANGED frame]_vars
========================================================================
