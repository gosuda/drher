----------------------------- MODULE Protocol -----------------------------
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS LastRevision, LastEpoch, Faulty, Cap
Peers == {1, 2}
FaultyPeers == IF Faulty THEN {1} ELSE {}
Honest == Peers \ FaultyPeers
Size(r) == 1 + (r % 2)
NoDesc == [from |-> 0, target |-> 0]
None == [peer |-> 0, epoch |-> 0, watch |-> 0, kind |-> "None", from |-> 0, target |-> 0]
Live == {"none", "latched", "replying"}

VARIABLES epoch, watch, seen, revision,
          base, flight, ready, lastStart,
          pipe, back,
          replica, width, fresh, intact, typed, grant, commit,
          end, overlap, delayed

online == {p \in Peers : end[p] \in Live}
connections == <<epoch, watch, seen>>
credit == <<base, flight, ready, lastStart>>
transport == <<pipe, back>>
app == <<replica, width, fresh, intact, typed, grant, commit>>
session == <<connections, revision, credit, transport, app, end, overlap>>
vars == <<session, delayed>>

Frames == [from : 0..revision, target : 1..revision, watch : 1..2, epoch : 1..LastEpoch, done : BOOLEAN]
Answers == [peer : Peers, epoch : 1..LastEpoch, watch : 1..2,
            kind : {"Ack", "Reject"}, from : 0..revision, target : 1..revision]

WriterIdle(p) == IF pipe[p] = <<>> THEN TRUE ELSE pipe[p][Len(pipe[p])].done

TypeOK ==
    /\ epoch \in [Peers -> 1..LastEpoch]
    /\ watch \in [Peers -> 0..2]
    /\ seen \in [Peers -> 1..2]
    /\ revision \in 1..LastRevision
    /\ base \in [Peers -> 0..revision]
    /\ flight \in [Peers -> SUBSET [from : 0..revision, target : 1..revision]]
    /\ ready \in [Peers -> BOOLEAN]
    /\ lastStart \in [Peers -> {NoDesc} \cup [from : 0..revision, target : 1..revision]]
    /\ \A p \in Peers :
        /\ pipe[p] \in Seq(Frames) /\ Len(pipe[p]) <= Cap
        /\ back[p] \in Seq(Answers) /\ Len(back[p]) <= Cap
    /\ replica \in [Peers -> 0..revision]
    /\ width \in [Peers -> 1..2]
    /\ fresh \subseteq Peers
    /\ intact \in [Peers -> BOOLEAN]
    /\ typed \in [Peers -> BOOLEAN]
    /\ grant \in [Peers -> BOOLEAN]
    /\ commit \in [Peers -> BOOLEAN]
    /\ end \in [Peers -> {"none", "latched", "replying", "replied", "aborted", "ended"}]
    /\ overlap \in BOOLEAN
    /\ delayed \in {None} \cup Answers

Init ==
    /\ epoch = [p \in Peers |-> 1]
    /\ watch = [p \in Peers |-> 1]
    /\ seen = [p \in Peers |-> 1]
    /\ revision = 1
    /\ base = [p \in Peers |-> 0]
    /\ flight = [p \in Peers |-> {}]
    /\ ready = [p \in Peers |-> FALSE]
    /\ lastStart = [p \in Peers |-> NoDesc]
    /\ pipe = [p \in Peers |-> <<>>]
    /\ back = [p \in Peers |-> <<>>]
    /\ replica = [p \in Peers |-> 0]
    /\ width = [p \in Peers |-> 1]
    /\ fresh = {}
    /\ intact = [p \in Peers |-> FALSE]
    /\ typed = [p \in Peers |-> FALSE]
    /\ grant = [p \in Peers |-> TRUE]
    /\ commit = [p \in Peers |-> FALSE]
    /\ end = [p \in Peers |-> "none"]
    /\ overlap = FALSE
    /\ delayed = None

Publish ==
    /\ revision < LastRevision
    /\ revision' = revision + 1
    /\ UNCHANGED <<connections, credit, transport, app, end, overlap, delayed>>

Send(p, fits) ==
    /\ p \in online /\ end[p] = "none"
    /\ flight[p] = {}
    /\ base[p] < revision
    /\ WriterIdle(p)
    /\ Len(pipe[p]) < Cap
    /\ fits \/ (~Faulty /\ p = 1 /\ base[p] > 0)
    /\ LET wireBase == IF base[p] > 0 /\ fits THEN base[p] ELSE 0
           desc == [from |-> wireBase, target |-> revision]
           frame == [from |-> wireBase, target |-> revision, watch |-> watch[p],
                     epoch |-> epoch[p], done |-> (p # 1)]
       IN /\ pipe' = [pipe EXCEPT ![p] = Append(@, frame)]
          /\ flight' = [flight EXCEPT ![p] = {desc}]
          /\ lastStart' = [lastStart EXCEPT ![p] = desc]
          /\ overlap' = IF Faulty /\ p = 1 /\ wireBase > 0 /\ pipe[1] # <<>> /\ pipe[1][1].from = 0
                        THEN TRUE ELSE overlap
    /\ UNCHANGED <<connections, revision, base, ready, back, app, end, delayed>>

Finish(p) ==
    /\ pipe[p] # <<>> /\ ~pipe[p][Len(pipe[p])].done
    /\ pipe' = [pipe EXCEPT ![p][Len(pipe[p])].done = TRUE]
    /\ UNCHANGED <<connections, revision, credit, back, app, end, overlap, delayed>>

Deliver(p) ==
    /\ pipe[p] # <<>> /\ Head(pipe[p]).done /\ Len(back[p]) < Cap
    /\ LET frame == Head(pipe[p])
           current == frame.epoch = epoch[p] /\ frame.watch = watch[p]
           apply == frame.from = 0 \/ (frame.from = replica[p] /\ Size(frame.from) = width[p])
           ans == [peer |-> p, epoch |-> frame.epoch, watch |-> frame.watch,
                   from |-> frame.from, target |-> frame.target, kind |-> IF apply THEN "Ack" ELSE "Reject"]
       IN /\ pipe' = [pipe EXCEPT ![p] = Tail(@)]
          /\ IF current
             THEN /\ back' = [back EXCEPT ![p] = Append(@, ans)]
                  /\ IF apply
                     THEN /\ replica' = [replica EXCEPT ![p] = frame.target]
                          /\ width' = [width EXCEPT ![p] = Size(frame.target)]
                          /\ fresh' = fresh \cup {p}
                          /\ intact' = [intact EXCEPT ![p] = IF frame.from = 0 THEN TRUE ELSE @]
                     ELSE /\ intact' = [intact EXCEPT ![p] = FALSE]
                          /\ UNCHANGED <<replica, width, fresh>>
             ELSE UNCHANGED <<back, replica, width, fresh, intact>>
    /\ UNCHANGED <<connections, revision, credit, typed, grant, commit, end, overlap, delayed>>

EarlyAck(p) ==
    /\ p \in FaultyPeers /\ p \in online /\ end[p] = "none" /\ watch[p] # 0
    /\ flight[p] # {} /\ Len(back[p]) < Cap
    /\ LET f == CHOOSE x \in flight[p] : TRUE
           a == [peer |-> p, epoch |-> epoch[p], watch |-> watch[p],
                 kind |-> "Ack", from |-> f.from, target |-> f.target]
       IN /\ ~(\E i \in DOMAIN back[p] : back[p][i] = a)
          /\ back' = [back EXCEPT ![p] = Append(@, a)]
    /\ UNCHANGED <<connections, revision, credit, pipe, app, end, overlap, delayed>>

EnqueueReject(p) ==
    /\ p \in FaultyPeers /\ p \in online /\ end[p] = "none" /\ watch[p] # 0
    /\ flight[p] # {} /\ Len(back[p]) < Cap
    /\ LET f == CHOOSE x \in flight[p] : TRUE
       IN LET a == [peer |-> p, epoch |-> epoch[p], watch |-> watch[p], kind |-> "Reject", from |-> f.from, target |-> f.target]
          IN /\ ~(\E i \in DOMAIN back[p] : back[p][i] = a)
             /\ f.from = 0 \* The faulty peer enqueues only a full Reject for the live full flight (the R2 case).
             /\ back' = [back EXCEPT ![p] = Append(@, a)]
    /\ UNCHANGED <<connections, revision, credit, pipe, app, end, overlap, delayed>>

MatchingDescriptor(a) ==
    LET p == a.peer IN
        p \in online /\ end[p] = "none" /\ a.epoch = epoch[p] /\ a.watch = watch[p] /\
        \E f \in flight[p] : f.from = a.from /\ f.target = a.target

MatchingFullReject(a) ==
    MatchingDescriptor(a) /\ a.kind = "Reject" /\ a.from = 0

ReleaseOn(a) ==
    /\ base' = [base EXCEPT ![a.peer] = IF a.kind = "Ack" THEN a.target ELSE 0]
    /\ flight' = [flight EXCEPT ![a.peer] = {}]
    /\ ready' = [ready EXCEPT ![a.peer] = IF a.kind = "Ack" /\ a.from = 0 THEN TRUE ELSE @]

LatchFatal(p) ==
    /\ end' = [end EXCEPT ![p] = "latched"]
    /\ UNCHANGED <<connections, revision, credit, transport, app, overlap>>

DelayHead(p) ==
    \/ UNCHANGED delayed
    \/ /\ delayed = None /\ watch[p] = 1 /\ back[p] # <<>>
       /\ delayed' = Head(back[p])

Answer(p) ==
    /\ p \in online /\ end[p] = "none"
    /\ back[p] # <<>>
    /\ LET a == Head(back[p])
       IN IF MatchingFullReject(a)
          THEN /\ end' = [end EXCEPT ![p] = "latched"]
               /\ back' = [back EXCEPT ![p] = Tail(@)]
               /\ UNCHANGED <<connections, revision, credit, pipe, app, overlap, delayed>>
          ELSE /\ IF MatchingDescriptor(a)
                  THEN ReleaseOn(a)
                  ELSE UNCHANGED <<base, flight, ready>>
               /\ back' = [back EXCEPT ![p] = Tail(@)]
               /\ IF a.kind = "Reject" /\ p = 1 THEN DelayHead(p) ELSE UNCHANGED delayed
               /\ UNCHANGED <<connections, revision, lastStart, pipe, app, end, overlap>>

AdmitInput(p) ==
    /\ p \in online /\ end[p] = "none" /\ watch[p] # 0
    /\ ready[p] /\ grant[p] /\ ~typed[p]
    /\ typed' = [typed EXCEPT ![p] = TRUE]
    /\ UNCHANGED <<connections, revision, credit, transport, replica, width, fresh, intact, grant, commit, end, overlap, delayed>>

CommitInput(p) ==
    /\ Faulty /\ p = 1 /\ p \in online /\ end[p] = "none" /\ typed[p] /\ grant[p] /\ ~commit[p]
    /\ commit' = [commit EXCEPT ![p] = TRUE]
    /\ UNCHANGED <<connections, revision, credit, transport, replica, width, fresh, intact, typed, grant, end, overlap, delayed>>

LoseGrant(p) ==
    /\ Faulty /\ p = 1 /\ p \in online /\ grant[p] /\ ~commit[p] /\ revision <= 2
    /\ grant' = [grant EXCEPT ![p] = FALSE]
    /\ UNCHANGED <<connections, revision, credit, transport, replica, width, fresh, intact, typed, commit, end, overlap, delayed>>

DisturbCache(p) ==
    /\ p = 1 /\ ~Faulty /\ p \in online /\ end[p] = "none" /\ back[p] = <<>> /\ flight[p] # {}
    /\ base[p] > 0 /\ replica[p] = base[p] /\ width[p] = Size(base[p])
    /\ intact' = [intact EXCEPT ![p] = FALSE]
    /\ \/ /\ \E r \in 0..(base[p] - 1) : replica' = [replica EXCEPT ![p] = r]
          /\ UNCHANGED width
       \/ /\ width' = [width EXCEPT ![p] = 3 - @]
          /\ UNCHANGED replica
    /\ UNCHANGED <<connections, revision, credit, transport, fresh, typed, grant, commit, end, overlap, delayed>>

WrongAck(p) ==
    /\ p = 1 /\ ~Faulty /\ p \in online /\ end[p] = "none" /\ delayed = None /\ back[p] # <<>>
    /\ Head(back[p]).kind = "Ack"
    /\ Head(back[p]).from > 0 \/ base[p] > 0
    /\ delayed' = [Head(back[p]) EXCEPT !.from = IF @ = 0 THEN base[p] ELSE 0]
    /\ UNCHANGED session

FullReject(p) ==
    /\ p = 1 /\ p \in online /\ end[p] = "none" /\ delayed = None /\ back[p] # <<>>
    /\ Head(back[p]).kind = "Ack" /\ Head(back[p]).from = 0
    /\ delayed' = [Head(back[p]) EXCEPT !.kind = "Reject"]
    /\ UNCHANGED session

Invalidate(p) ==
    /\ p = 1 /\ ~Faulty /\ p \in online /\ end[p] = "none" /\ watch[p] = 1
    /\ watch' = [watch EXCEPT ![p] = 0]
    /\ base' = [base EXCEPT ![p] = 0]
    /\ flight' = [flight EXCEPT ![p] = {}]
    /\ ready' = [ready EXCEPT ![p] = FALSE]
    /\ lastStart' = [lastStart EXCEPT ![p] = NoDesc]
    /\ fresh' = fresh \ {p}
    /\ intact' = [intact EXCEPT ![p] = FALSE]
    /\ typed' = [typed EXCEPT ![p] = FALSE]
    /\ commit' = [commit EXCEPT ![p] = FALSE]
    /\ overlap' = FALSE
    /\ DelayHead(p)
    /\ UNCHANGED <<epoch, seen, revision, replica, width, pipe, back, grant, end>>

Renew(p) ==
    /\ end[p] = "none" /\ watch[p] # seen[p]
    /\ watch' = [watch EXCEPT ![p] = 2]
    /\ seen' = [seen EXCEPT ![p] = 2]
    /\ replica' = [replica EXCEPT ![p] = 0]
    /\ width' = [width EXCEPT ![p] = 1]
    /\ intact' = [intact EXCEPT ![p] = FALSE]
    /\ ready' = [ready EXCEPT ![p] = FALSE]
    /\ typed' = [typed EXCEPT ![p] = FALSE]
    /\ commit' = [commit EXCEPT ![p] = FALSE]
    /\ lastStart' = [lastStart EXCEPT ![p] = NoDesc]
    /\ overlap' = FALSE
    /\ UNCHANGED <<epoch, revision, base, flight, fresh, grant, pipe, back, end, delayed>>

DisconnectState(p) ==
    /\ base' = [base EXCEPT ![p] = 0]
    /\ flight' = [flight EXCEPT ![p] = {}]
    /\ ready' = [ready EXCEPT ![p] = FALSE]
    /\ lastStart' = [lastStart EXCEPT ![p] = NoDesc]
    /\ pipe' = [pipe EXCEPT ![p] = <<>>]
    /\ back' = [back EXCEPT ![p] = <<>>]
    /\ replica' = [replica EXCEPT ![p] = 0]
    /\ width' = [width EXCEPT ![p] = 1]
    /\ fresh' = fresh \ {p}
    /\ intact' = [intact EXCEPT ![p] = FALSE]
    /\ typed' = [typed EXCEPT ![p] = FALSE]
    /\ commit' = [commit EXCEPT ![p] = FALSE]
    /\ watch' = [watch EXCEPT ![p] = 1]
    /\ seen' = [seen EXCEPT ![p] = 1]
    /\ overlap' = IF p = 1 THEN FALSE ELSE overlap
    /\ UNCHANGED <<epoch, revision, grant>>

Disconnect(p) ==
    /\ p = 1 /\ ~Faulty /\ p \in online /\ end[p] = "none"
    /\ DisconnectState(p) /\ end' = [end EXCEPT ![p] = "ended"]
    /\ IF epoch[p] < LastEpoch THEN DelayHead(p) ELSE UNCHANGED delayed

Abort(p) ==
    /\ p \in online /\ end[p] \in {"latched", "replying"}
    /\ DisconnectState(p) /\ end' = [end EXCEPT ![p] = "aborted"] /\ UNCHANGED delayed

StartReply(p) ==
    /\ p \in online /\ end[p] = "latched" /\ WriterIdle(p)
    /\ end' = [end EXCEPT ![p] = "replying"]
    /\ UNCHANGED <<connections, revision, credit, transport, app, overlap, delayed>>

FinishReply(p) ==
    /\ p \in online /\ end[p] = "replying"
    /\ DisconnectState(p) /\ end' = [end EXCEPT ![p] = "replied"] /\ UNCHANGED delayed

Resume(p) ==
    /\ p \notin online /\ epoch[p] < LastEpoch
    /\ end' = [end EXCEPT ![p] = "none"]
    /\ epoch' = [epoch EXCEPT ![p] = @ + 1]
    /\ grant' = [grant EXCEPT ![p] = TRUE]
    /\ UNCHANGED <<watch, seen, revision, credit, transport, replica, width, fresh, intact, typed, commit, overlap, delayed>>

FinishDelayed ==
    /\ delayed # None
    /\ LET a == delayed
           p == a.peer
       IN IF p \in online /\ end[p] = "none" /\ MatchingFullReject(a)
          THEN LatchFatal(p)
          ELSE /\ IF p \in online /\ end[p] = "none" /\ MatchingDescriptor(a)
                  THEN ReleaseOn(a)
                  ELSE UNCHANGED <<base, flight, ready>>
               /\ UNCHANGED <<connections, revision, lastStart, transport, app, end, overlap>>
    /\ delayed' = None

Advance(p) ==
    /\ p \in online
    /\ \/ Finish(p)
       \/ Deliver(p)
       \/ Renew(p)
       \/ /\ watch[p] # 0
          /\ \/ \E fits \in BOOLEAN : Send(p, fits)
             \/ Answer(p)
             \/ EnqueueReject(p)

Fair(p) == WF_vars(Advance(p)) /\ WF_vars(StartReply(p)) /\ WF_vars(FinishReply(p)) /\ WF_vars(Abort(p))

Next ==
    \/ Publish \/ FinishDelayed
    \/ \E p \in Peers :
        \/ Advance(p) \/ EarlyAck(p) \/ AdmitInput(p) \/ CommitInput(p) \/ LoseGrant(p)
        \/ DisturbCache(p) \/ WrongAck(p) \/ FullReject(p) \/ Invalidate(p)
        \/ Disconnect(p) \/ Abort(p) \/ StartReply(p) \/ FinishReply(p) \/ Resume(p)
    \/ UNCHANGED vars

Spec == Init /\ [][Next]_vars

OneOutstanding == \A p \in Peers : Cardinality(flight[p]) <= 1
LiveIsLastStart == \A p \in Peers : flight[p] \subseteq {lastStart[p]}
TransmittedBase == \A p \in Peers : \A f \in flight[p] : f.from # 0 => f.from = base[p]

AdoptOnlyLive ==
    [][\A p \in Peers : base'[p] > base[p] => \E f \in flight[p] : f.target = base'[p]]_vars

PatchOnDeliveredBase ==
    [][\A p \in Peers :
        (pipe[p] # <<>> /\ Len(pipe'[p]) = Len(pipe[p]) - 1 /\ p \in online' /\ watch'[p] = watch[p] /\
         intact[p] /\ Head(pipe[p]).watch = watch[p] /\ Head(pipe[p]).epoch = epoch[p]) =>
        /\ pipe'[p] = Tail(pipe[p])
        /\ (Head(pipe[p]).from > 0 =>
            replica'[p] = Head(pipe[p]).target /\ width'[p] = Size(Head(pipe[p]).target) /\ intact'[p])]_vars

FullRejectCloses ==
    [][/\ (delayed # None /\ delayed' = None /\ MatchingFullReject(delayed)) =>
            (end'[delayed.peer] = "latched" /\ UNCHANGED <<flight, base, ready, pipe>>)
       /\ \A p \in Peers :
            (back[p] # <<>> /\ Len(back'[p]) < Len(back[p]) /\ watch'[p] = watch[p] /\
             MatchingFullReject(Head(back[p]))) =>
            (end'[p] = "latched" /\ UNCHANGED <<flight, base, ready, pipe>>)]_vars

FatalKeepsWriter == [][\A p \in Peers : (end[p] = "none" /\ end'[p] = "latched") => pipe'[p] = pipe[p]]_vars

CancellationKeepsWriter == [][\A p \in Peers : (watch'[p] # watch[p] /\ p \in online') => pipe'[p] = pipe[p]]_vars

ObsoleteDeliveryDiscarded ==
    [][\A p \in Peers :
        (pipe[p] # <<>> /\ Len(pipe'[p]) = Len(pipe[p]) - 1 /\ p \in online' /\
         ~(Head(pipe[p]).epoch = epoch[p] /\ Head(pipe[p]).watch = watch[p])) =>
        pipe'[p] = Tail(pipe[p]) /\ UNCHANGED <<replica, width, fresh, back>>]_vars

FatalBlocksReader ==
    [][\A p \in Peers : (end[p] \in {"latched", "replying"} /\ p \in online') =>
        base'[p] = base[p] /\ flight'[p] = flight[p] /\ ready'[p] = ready[p] /\
        typed'[p] = typed[p] /\ commit'[p] = commit[p]]_vars

FatalBlocksWriter ==
    [][\A p \in Peers : Len(pipe'[p]) > Len(pipe[p]) => end[p] = "none"]_vars

ReplyAfterFinish ==
    [][\A p \in Peers : (end[p] # "replying" /\ end'[p] = "replying") => end[p] = "latched" /\ WriterIdle(p)]_vars

OnlyAbortClosesPending ==
    [][\A p \in Peers :
        (p \in online /\ p \notin online' /\ end[p] \in {"latched", "replying"}) =>
        (end'[p] = "aborted" \/ (end[p] = "replying" /\ end'[p] = "replied"))]_vars

FatalCloseDistinct ==
    [][\A p \in Peers :
        /\ (end[p] # "replied" /\ end'[p] = "replied" => end[p] = "replying")
        /\ (end[p] # "aborted" /\ end'[p] = "aborted" => end[p] \in {"latched", "replying"})]_vars

ReadinessOnFullAck ==
    [][\A p \in Peers : (back[p] # <<>> /\ back'[p] = Tail(back[p]) /\ p \in online' /\ watch'[p] = watch[p] /\
         Head(back[p]).kind = "Ack" /\ Head(back[p]).from = 0 /\ MatchingDescriptor(Head(back[p]))) =>
        ready'[p]]_vars

ReadinessDelayedOnFullAck ==
    [][(delayed # None /\ delayed' = None /\ delayed.kind = "Ack" /\ delayed.from = 0 /\
        MatchingDescriptor(delayed) /\ delayed.peer \in online') =>
        ready'[delayed.peer]]_vars

DuplicateAnswerInert ==
    [][\A p \in Peers : (back[p] # <<>> /\ back'[p] = Tail(back[p]) /\ p \in online' /\ watch'[p] = watch[p] /\
         ~MatchingDescriptor(Head(back[p])) /\ ~MatchingFullReject(Head(back[p]))) =>
        base'[p] = base[p] /\ flight'[p] = flight[p] /\ ready'[p] = ready[p] /\
        typed'[p] = typed[p] /\ commit'[p] = commit[p]]_vars

AdmissionNeedsGrant ==
    [][\A p \in Peers : (~typed[p] /\ typed'[p]) => grant[p] /\ ready[p]]_vars

CommitNeedsGrant ==
    [][\A p \in Peers : (~commit[p] /\ commit'[p]) => typed[p] /\ grant[p]]_vars

UngrantedCannotCommit ==
    \A p \in Peers : ~grant[p] => ~ENABLED CommitInput(p) /\ ~ENABLED AdmitInput(p)

AppliedWidth ==
    \A p \in Peers : replica[p] \in {f.target : f \in flight[p]} => width[p] = Size(replica[p])

MismatchedAnswerInert ==
    [][(delayed # None /\ delayed' = None /\ ~MatchingDescriptor(delayed)) => UNCHANGED session]_vars

StaleEpochIgnored ==
    [][(delayed # None /\ delayed' = None /\
        (delayed.peer \notin online \/ delayed.epoch # epoch[delayed.peer])) => UNCHANGED session]_vars

StaleWatchIgnored ==
    [][(delayed # None /\ delayed' = None /\ delayed.peer \in online /\
        delayed.epoch = epoch[delayed.peer] /\ delayed.watch # watch[delayed.peer]) =>
            UNCHANGED session]_vars

RejectReturnsCredit ==
    [][\A p \in Peers :
        (back[p] # <<>> /\ back'[p] = Tail(back[p]) /\ Head(back[p]).kind = "Reject" /\
         Head(back[p]).from > 0 /\ MatchingDescriptor(Head(back[p])) /\
         watch'[p] = watch[p] /\ p \in online') =>
        base'[p] = 0 /\ flight'[p] = {}]_vars

AckReturnsCredit ==
    [][\A p \in online \cap online' :
        (back[p] # <<>> /\ back'[p] = Tail(back[p]) /\ Head(back[p]).kind = "Ack" /\
         MatchingDescriptor(Head(back[p])) /\ watch'[p] = watch[p]) =>
        flight'[p] = {} /\ base'[p] = Head(back[p]).target]_vars

FreshOnResume ==
    [][\A p \in online' \ online : epoch'[p] > epoch[p] /\ p \notin fresh' /\
        base'[p] = 0 /\ replica'[p] = 0 /\ flight'[p] = {} /\ ~ready'[p] /\ ~typed'[p] /\
        ~commit'[p] /\ pipe'[p] = <<>> /\ back'[p] = <<>> /\ end'[p] = "none" /\ grant'[p]]_vars

FullAppliesWithoutBase ==
    [][\A p \in Peers :
        (pipe[p] # <<>> /\ Len(pipe'[p]) = Len(pipe[p]) - 1 /\ p \in online' /\ watch'[p] = watch[p] /\
         Head(pipe[p]).from = 0 /\ Head(pipe[p]).watch = watch[p] /\ Head(pipe[p]).epoch = epoch[p]) =>
        pipe'[p] = Tail(pipe[p]) /\ Len(back'[p]) = Len(back[p]) + 1 /\
        back'[p][Len(back'[p])].kind = "Ack" /\ back'[p][Len(back'[p])].from = 0 /\
        replica'[p] = Head(pipe[p]).target]_vars

Current(p) == p \in fresh /\ replica[p] = revision /\ width[p] = Size(revision)

CurrentUntilChange ==
    [][\A p \in online \cap online' :
        (Current(p) /\ watch[p] = watch'[p] /\ revision' = revision) => Current(p)']_vars

WatchRecovery ==
    \A p \in Peers : Fair(p) =>
        ((p \in online /\ watch[p] = 0) ~> (p \notin online \/ (watch[p] = 2 /\ seen[p] = 2)))

FreshSubscription ==
    \A p \in Honest : p \notin fresh => base[p] = 0

CreditAfterApply ==
    [][\A p \in Honest : base'[p] > base[p] =>
        base'[p] = replica[p] /\ width[p] = Size(base'[p])]_vars

WrongBaseNeedsFull ==
    [][\A p \in (online \cap online') \cap Honest :
        (watch'[p] = watch[p] /\ flight[p] # {} /\ flight'[p] = {} /\
         replica[p] \notin {f.target : f \in flight[p]}) =>
            (replica'[p] = replica[p] /\ width'[p] = width[p] /\ base'[p] = 0)]_vars

PatchOnCorrectBase ==
    [][\A p \in Honest :
        (base'[p] > base[p] /\ base[p] > 0) =>
        p \in fresh /\ replica[p] = base'[p] /\ width[p] = Size(base'[p])]_vars

InputAfterApply ==
    \A p \in Honest : typed[p] => p \in fresh

CommitAfterApply ==
    \A p \in Honest : commit[p] => p \in fresh

ResponsiveConverges ==
    \A p \in Honest : Fair(p) =>
        ((p \in online) ~> (p \notin online \/ Current(p)))

CreditReturned ==
    \A p \in Honest : Fair(p) =>
        ((replica[p] \in {f.target : f \in flight[p]}) ~>
            (p \notin online \/ watch[p] = 0 \/ (flight[p] = {} /\ base[p] = replica[p])))

FatalTerminates == \A p \in Peers : Fair(p) => ((end[p] = "latched") ~> (end[p] \in {"replied", "aborted"}))
=============================================================================
