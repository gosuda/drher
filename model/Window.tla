------------------------------ MODULE Window ------------------------------
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS MaxWindow, LastReq
VARIABLES honest, nextReq, toHost, hostPending, writer, toClient, clientOpen, limitHit

vars == <<honest, nextReq, toHost, hostPending, writer, toClient, clientOpen, limitHit>>

NoWrite == [req |-> 0, done |-> FALSE]

Init ==
    /\ honest \in BOOLEAN
    /\ nextReq = 1
    /\ toHost = <<>>
    /\ hostPending = {}
    /\ writer = NoWrite
    /\ toClient = <<>>
    /\ clientOpen = {}
    /\ limitHit = FALSE

ClientSend ==
    /\ nextReq <= LastReq
    /\ (~honest \/ Cardinality(clientOpen) < MaxWindow)
    /\ toHost' = Append(toHost, nextReq)
    /\ clientOpen' = clientOpen \cup {nextReq}
    /\ nextReq' = nextReq + 1
    /\ UNCHANGED <<honest, hostPending, writer, toClient, limitHit>>

HostAdmit ==
    /\ ~limitHit /\ toHost # <<>>
    /\ LET r == Head(toHost)
       IN /\ toHost' = Tail(toHost)
          /\ IF Cardinality(hostPending) = MaxWindow
             THEN /\ limitHit' = TRUE /\ UNCHANGED hostPending
             ELSE /\ hostPending' = hostPending \cup {r} /\ UNCHANGED limitHit
    /\ UNCHANGED <<honest, nextReq, writer, toClient, clientOpen>>

StartResult ==
    /\ ~limitHit /\ writer = NoWrite /\ hostPending # {}
    /\ \E r \in hostPending :
        /\ hostPending' = hostPending \ {r}
        /\ writer' = [req |-> r, done |-> FALSE]
    /\ UNCHANGED <<honest, nextReq, toHost, toClient, clientOpen, limitHit>>

FinishResult ==
    /\ writer # NoWrite /\ ~writer.done
    /\ writer' = [writer EXCEPT !.done = TRUE]
    /\ UNCHANGED <<honest, nextReq, toHost, hostPending, toClient, clientOpen, limitHit>>

DeliverResult ==
    /\ writer # NoWrite /\ writer.done
    /\ toClient' = Append(toClient, writer.req)
    /\ writer' = NoWrite
    /\ UNCHANGED <<honest, nextReq, toHost, hostPending, clientOpen, limitHit>>

ClientReceive ==
    /\ toClient # <<>>
    /\ LET r == Head(toClient)
       IN /\ toClient' = Tail(toClient)
          /\ clientOpen' = clientOpen \ {r}
    /\ UNCHANGED <<honest, nextReq, toHost, hostPending, writer, limitHit>>

Next ==
    \/ ClientSend \/ HostAdmit \/ StartResult \/ FinishResult \/ DeliverResult \/ ClientReceive
    \/ UNCHANGED vars

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ honest \in BOOLEAN
    /\ nextReq \in 1..(LastReq + 1)
    /\ toHost \in Seq(1..LastReq)
    /\ hostPending \subseteq 1..LastReq
    /\ writer \in {NoWrite} \cup [req : 1..LastReq, done : BOOLEAN]
    /\ toClient \in Seq(1..LastReq)
    /\ clientOpen \subseteq 1..LastReq
    /\ limitHit \in BOOLEAN

HostSlotsBounded == Cardinality(hostPending) <= MaxWindow
UnfinishedBounded == Cardinality(hostPending) + (IF writer # NoWrite THEN 1 ELSE 0) <= MaxWindow + 1
HonestClientBounded == honest => Cardinality(clientOpen) <= MaxWindow
HonestCountDominatesHost == honest => Cardinality(hostPending) <= Cardinality(clientOpen)
HonestNeverHitsLimit == honest => ~limitHit
SlotReleasedAtStart ==
    [][(writer = NoWrite /\ writer' # NoWrite) =>
        writer'.req \in hostPending /\ hostPending' = hostPending \ {writer'.req} /\ ~writer'.done]_vars
FinishDoesNotChangeSlots ==
    [][(writer # NoWrite /\ ~writer.done /\ writer'.done) => UNCHANGED hostPending]_vars
ClientCountMatchesHistory ==
    LET inFlight == {toHost[i] : i \in DOMAIN toHost} \cup hostPending \cup
                    (IF writer # NoWrite THEN {writer.req} ELSE {}) \cup
                    {toClient[i] : i \in DOMAIN toClient}
    IN ~limitHit => clientOpen = inFlight
=============================================================================
