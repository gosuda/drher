------------------------------- MODULE Lease -------------------------------
EXTENDS Naturals, FiniteSets, Sequences

CONSTANTS LastEpoch, LastToken, PeerCount
Peers == 1..PeerCount
Epochs == 1..LastEpoch
Tokens == 1..LastToken
None == [peer |-> 0, epoch |-> 0, token |-> 0]
NoFrame == [peer |-> 0, epoch |-> 0, token |-> 0, op |-> "None"]
FrameOps == {"Start", "Lease", "LeaseEnded", "Denied", "Exited", "FinishFinal"}
Failure == {"Denied", "Exited"}
Pending == {"Unsent", "Started", "Finishing", "Notice"} \cup Failure

VARIABLES online, authorized, epoch, token, phase, holders, queue, scenario,
          result, writer, wide, submitted, sent

peers == <<online, authorized, epoch, scenario>>
waiting == {queue[i] : i \in DOMAIN queue}
lease == <<token, holders, queue>>
state == <<peers, lease, phase, wide>>
session == <<state, result, writer>>
vars == <<session, submitted, sent>>
Live == ~phase.parked /\ ~phase.exited
TokenLimit == IF scenario = "fifo" THEN 1 ELSE LastToken

TypeOK ==
    /\ online \subseteq Peers /\ authorized \subseteq Peers
    /\ epoch \in [Peers -> Epochs] /\ token \in [Peers -> 0..LastToken]
    /\ phase \in [parked : BOOLEAN, exited : BOOLEAN]
    /\ holders \subseteq Peers /\ queue \in Seq(Peers) /\ Len(queue) = Cardinality(waiting)
    /\ scenario \in {"lifecycle", "fifo"}
    /\ result \in [Peers -> Pending \cup {"None", "Held"}]
    /\ writer \in [Peers -> {"idle", "final"}]
    /\ sent \in {NoFrame} \cup [peer : Peers, epoch : Epochs, token : 0..LastToken, op : FrameOps]
    /\ wide \in BOOLEAN
    /\ submitted \in {None} \cup [peer : Peers, epoch : Epochs, token : Tokens]

Init ==
    /\ scenario \in {"lifecycle", "fifo"}
    /\ online = (IF scenario = "fifo" THEN Peers ELSE {1, 2}) /\ authorized = Peers
    /\ epoch = [p \in Peers |-> 1] /\ token = [p \in Peers |-> 0]
    /\ phase = [parked |-> FALSE, exited |-> FALSE] /\ holders = {} /\ queue = <<>>
    /\ result = [p \in Peers |-> "None"] /\ writer = [p \in Peers |-> "idle"]
    /\ wide = FALSE /\ submitted = None /\ sent = NoFrame

Acquire(p) ==
    /\ p \in online \cap authorized
    /\ result[p] = "None"
    /\ p \notin holders \cup waiting /\ token[p] < TokenLimit
    /\ token' = [token EXCEPT ![p] = @ + 1]
    /\ IF ~Live THEN UNCHANGED <<holders, queue>>
       ELSE IF holders = {}
            THEN /\ holders' = {p} /\ UNCHANGED queue
            ELSE /\ queue' = Append(queue, p) /\ UNCHANGED holders
    /\ UNCHANGED <<peers, phase, wide>>

HandOff ==
    IF queue = <<>> THEN holders' = {} /\ UNCHANGED queue
    ELSE holders' = {Head(queue)} /\ queue' = Tail(queue)

ExpireOrRelease ==
    /\ holders # {}
    /\ HandOff
    /\ UNCHANGED <<peers, phase, token, wide>>

Revoke(p) ==
    /\ IF p \in holders THEN HandOff
       ELSE UNCHANGED holders /\ queue' = SelectSeq(queue, LAMBDA q : q # p)
    /\ UNCHANGED <<epoch, phase, token, wide, scenario>>

Disconnect(p) ==
    /\ p \in online
    /\ online' = online \ {p}
    /\ authorized' \in IF scenario = "fifo" THEN {authorized} ELSE {authorized, authorized \ {p}}
    /\ Revoke(p)

Withdraw(p) ==
    /\ p \in authorized /\ (scenario = "fifo" \/ p \in {1, 2})
    /\ authorized' = authorized \ {p} /\ UNCHANGED online
    /\ Revoke(p)

Reauthorize(p) ==
    /\ p \notin authorized
    /\ authorized' = authorized \cup {p}
    /\ UNCHANGED <<online, epoch, phase, lease, wide, scenario>>

Resume(p) ==
    /\ scenario = "lifecycle" /\ p \in {1, 2}
    /\ p \notin online /\ epoch[p] < LastEpoch
    /\ online' = online \cup {p}
    /\ epoch' = [epoch EXCEPT ![p] = @ + 1]
    /\ token' = [token EXCEPT ![p] = 0]
    /\ UNCHANGED <<authorized, phase, holders, queue, wide, scenario>>

Park ==
    /\ ~phase.parked /\ phase' = [phase EXCEPT !.parked = TRUE]
    /\ holders' = {} /\ queue' = <<>>
    /\ UNCHANGED <<peers, token, wide>>

Exit ==
    /\ ~phase.exited /\ phase' = [phase EXCEPT !.exited = TRUE]
    /\ holders' = {} /\ queue' = <<>>
    /\ UNCHANGED <<peers, token, wide>>

Restore ==
    /\ phase.parked /\ phase' = [phase EXCEPT !.parked = FALSE]
    /\ UNCHANGED <<peers, lease, wide>>

Disposition(p) ==
    IF p \notin online' THEN "None"
    ELSE CASE p \in holders' \ holders -> "Unsent"
           [] phase.parked /\ token'[p] > token[p] -> "Denied"
           [] ~phase.parked /\ phase.exited /\ token'[p] > token[p] -> "Exited"
           [] p \in holders \ holders' ->
                (CASE result[p] = "Unsent" -> "Denied"
                  [] result[p] = "Started" -> "Finishing"
                  [] result[p] = "Held" -> "Notice")
           [] p \in waiting \ (waiting' \cup holders') -> IF phase'.exited THEN "Exited" ELSE "Denied"
           [] OTHER -> result[p]

SetResults ==
    /\ result' = [p \in Peers |-> Disposition(p)]
    /\ writer' = [p \in Peers |-> IF p \notin online' THEN "idle" ELSE writer[p]]

Emit(p, op, next, nextW) ==
    /\ sent' = [peer |-> p, epoch |-> epoch[p], token |-> token[p], op |-> op]
    /\ result' = [result EXCEPT ![p] = next]
    /\ writer' = [writer EXCEPT ![p] = nextW]
    /\ submitted' = None
    /\ UNCHANGED state

Write(p) ==
    \/ writer[p] = "final" /\ Emit(p, "FinishFinal", result[p], "idle")
    \/ writer[p] = "idle" /\ result[p] = "Unsent" /\ Emit(p, "Start", "Started", "idle")
    \/ writer[p] = "idle" /\ result[p] = "Started" /\ Emit(p, "Lease", "Held", "idle")
    \/ writer[p] = "idle" /\ result[p] = "Finishing" /\ Emit(p, "Lease", "Notice", "idle")
    \/ writer[p] = "idle" /\ result[p] = "Notice" /\ Emit(p, "LeaseEnded", "None", "final")
    \/ writer[p] = "idle" /\ result[p] \in Failure /\ Emit(p, IF p \in authorized THEN result[p] ELSE "Denied", "None", "final")

Attempt(p, e, n) ==
    /\ submitted' = [peer |-> p, epoch |-> e, token |-> n]
    /\ IF p \in holders /\ result[p] # "Unsent" /\ e = epoch[p] /\ n = token[p]
       THEN wide' = ~wide ELSE UNCHANGED wide
    /\ UNCHANGED <<peers, lease, phase, result, writer>>

Next ==
    \/ /\ submitted' = None /\ sent' = NoFrame
       /\ \/ /\ \/ Park \/ Exit \/ Restore \/ ExpireOrRelease
                \/ \E p \in Peers : Acquire(p) \/ Disconnect(p) \/ Withdraw(p) \/ Resume(p) \/ Reauthorize(p)
             /\ SetResults
          \/ UNCHANGED session
    \/ \E p \in Peers : Write(p)
    \/ /\ scenario = "lifecycle" /\ submitted = None /\ Live /\ sent' = NoFrame
       /\ \E p \in online, n \in Tokens : \E e \in 1..epoch[p] : Attempt(p, e, n)

Spec == Init /\ [][Next]_vars /\
    WF_vars(ExpireOrRelease /\ SetResults /\ submitted' = None /\ sent' = NoFrame)

OneHolder == Cardinality(holders) <= 1
LeaseAuthority == (holders \cup waiting) \subseteq (online \cap authorized)
LiveOnly == Live \/ (holders = {} /\ waiting = {})

ExitDuringPark == phase.parked /\ ~phase.exited => ENABLED (Next /\ phase'.exited)

ExitedAcquire ==
    \A p \in online \cap authorized :
        (phase.exited /\ ~phase.parked /\ result[p] = "None" /\ token[p] < TokenLimit)
            => ENABLED (Acquire(p) /\ SetResults /\ result'[p] = "Exited")

ParkedAcquire ==
    \A p \in online \cap authorized :
        (phase.parked /\ result[p] = "None" /\ token[p] < TokenLimit)
            => ENABLED (Acquire(p) /\ SetResults /\ result'[p] = "Denied")

AcquireAllowedWhileFinalInWriter ==
    \A p \in online \cap authorized :
        (writer[p] = "final" /\ result[p] = "None" /\ p \notin holders \cup waiting /\ token[p] < TokenLimit)
            => ENABLED (Acquire(p) /\ SetResults /\ writer'[p] = "final")

ExitPermanent == [][phase.exited => phase'.exited]_vars
ReauthorizationEnabled == \A p \in Peers \ authorized : ENABLED (Next /\ p \in authorized')

FreshAcquireRequired ==
    [][\A p \in (holders' \cup waiting') \ (holders \cup waiting) :
        /\ p \in online \cap authorized
        /\ epoch'[p] = epoch[p] /\ token'[p] = token[p] + 1]_vars

ReauthorizationPreservesDelivery ==
    [][\A p \in authorized' \ authorized :
        /\ result'[p] = result[p]
        /\ p \notin holders' \cup waiting']_vars

PendingResult ==
    [][\A p \in (waiting \ (waiting' \cup holders')) \cap online' :
        result'[p] = (IF phase'.exited THEN "Exited" ELSE "Denied")]_vars

StartedWithRight ==
    [][\A p \in Peers : (result[p] # "Started" /\ result'[p] = "Started") =>
        result[p] = "Unsent" /\ writer[p] = "idle" /\ p \in holders \cap online \cap authorized /\ Live]_vars

GrantEnd ==
    [][\A p \in (holders \ holders') \cap online' :
        result'[p] = (IF result[p] = "Unsent" THEN "Denied"
                      ELSE IF result[p] = "Started" THEN "Finishing" ELSE "Notice")]_vars

PreserveObligation ==
    [][\A p \in online \cap online' :
        /\ (result[p] # "None" => token'[p] = token[p])
        /\ (sent'.peer # p /\ token'[p] = token[p] /\ (p \in holders) = (p \in holders') /\ p \notin (waiting \ waiting')
            => result'[p] = result[p])]_vars

OrderedDelivery ==
    [][sent' # NoFrame =>
        LET p == sent'.peer IN
            /\ p \in online /\ sent'.epoch = epoch[p] /\ sent'.token = token[p]
            /\ CASE sent'.op = "FinishFinal" -> writer[p] = "final" /\ writer'[p] = "idle" /\ result'[p] = result[p]
                 [] sent'.op = "Start" -> writer[p] = "idle" /\ result[p] = "Unsent" /\ result'[p] = "Started" /\ writer'[p] = "idle"
                 [] sent'.op = "Lease" ->
                       writer[p] = "idle" /\ <<result[p], result'[p]>> \in {<<"Started", "Held">>, <<"Finishing", "Notice">>}
                 [] sent'.op = "LeaseEnded" -> writer[p] = "idle" /\ result[p] = "Notice" /\ result'[p] = "None" /\ writer'[p] = "final"
                 [] sent'.op \in Failure ->
                       /\ writer[p] = "idle" /\ result[p] \in Failure /\ result'[p] = "None" /\ writer'[p] = "final"
                       /\ sent'.op = (IF p \in authorized THEN result[p] ELSE "Denied")]_vars

ResponsiveWriter ==
    \A p \in Peers : WF_vars(Write(p)) =>
        ((result[p] \in Pending \/ writer[p] = "final") ~> (p \notin online \/ (result[p] \notin Pending /\ writer[p] = "idle")))

AdmissionOrder ==
    [][\A p \in Peers : token'[p] > token[p] =>
        IF ~Live THEN result'[p] = (IF phase.parked THEN "Denied" ELSE "Exited") /\ UNCHANGED <<holders, queue>>
        ELSE IF holders = {} THEN holders' = {p} /\ result'[p] = "Unsent"
        ELSE holders' = holders /\ queue' = Append(queue, p)]_vars

GrantInOrder ==
    [][(waiting # {} /\ holders' # holders /\ Live') =>
        holders' = {queue[1]} /\ result'[queue[1]] = "Unsent" /\ queue' = Tail(queue)]_vars

CancelPreservesOrder ==
    [][(Live' /\ waiting \ waiting' # {} /\ holders' = holders) =>
        queue' = SelectSeq(queue, LAMBDA p : p \in online' \cap authorized')]_vars

NoIdleWait == waiting # {} => holders # {} /\ waiting \cap holders = {}

SizeRequiresLease ==
    [][wide' # wide =>
        LET s == submitted' IN
            /\ s.peer \in holders
            /\ result[s.peer] \in {"Started", "Held"}
            /\ s.epoch = epoch[s.peer]
            /\ s.token = token[s.peer]]_vars

StaleEpochIgnored ==
    [][(submitted' # None /\ submitted'.epoch # epoch[submitted'.peer]) => UNCHANGED session]_vars

LeaseHandoff ==
    \A p \in Peers : (p \in waiting) ~>
        (p \in holders \/ p \notin (online \cap authorized) \/ ~Live)
=============================================================================
