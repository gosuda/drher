------------------------------ MODULE Writer ------------------------------
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS Bound, MaxItems
Inputs == {"pointer", "paste"}
Replies == {"short", "reply"}
Kinds == Inputs \cup Replies
Size(k) == IF k \in {"paste", "reply"} THEN 2 ELSE 1
VARIABLES items, queue, stream, canceled, empty, drops, count, writer, child, phase, narrow, drained, confirmed, closedRes, late
history == <<items, stream, canceled, empty, drops, count>>
status == <<writer, child, phase, narrow, drained>>
State == <<history, queue, status, confirmed, closedRes>>
vars == <<State, late>>
Ids == DOMAIN items
Queued == {queue[i] : i \in DOMAIN queue}
Written(id) == Cardinality({i \in DOMAIN stream : stream[i] = id})
Committed == empty \cup {i \in Ids : items[i] \in Inputs /\ Written(i) > 0}
HeadID == IF queue = <<>> THEN 0 ELSE Head(queue)
Unstarted(id) == id \in Queued /\ items[id] \in Inputs /\ Written(id) = 0
ReplyBytes == Cardinality({i \in Queued : items[i] \in Replies}) +
              Cardinality({i \in Queued : items[i] = "reply" /\ Written(i) = 0})

Init ==
    /\ items = <<>> /\ queue = <<>> /\ stream = <<>> /\ canceled = {} /\ empty = {} /\ drops = {} /\ count = 0 /\ confirmed = {}
    /\ closedRes = [i \in 1..MaxItems |-> "none"]
    /\ writer = "open" /\ child = TRUE /\ phase = "ready" /\ narrow = FALSE /\ drained = FALSE /\ late = <<>>

Enter(k) ==
    /\ writer = "open" /\ Len(items) < MaxItems
    /\ items' = Append(items, k)
    /\ LET id == Len(items')
       IN IF k \in Replies /\ ReplyBytes + Size(k) > Bound
          THEN /\ drops' = drops \cup {id} /\ count' = count + 1 /\ UNCHANGED queue
          ELSE /\ queue' = Append(queue, id) /\ UNCHANGED <<drops, count>>
    /\ UNCHANGED <<stream, canceled, empty, status, closedRes>>

Block ==
    /\ queue # <<>> /\ phase = "ready" /\ phase' = "blocked"
    /\ UNCHANGED <<history, queue, writer, child, narrow, drained, closedRes>>
Resume ==
    /\ phase = "blocked" /\ phase' = "resumed"
    /\ UNCHANGED <<history, queue, writer, child, narrow, drained, closedRes>>
Resize ==
    /\ phase = "blocked" /\ ~narrow /\ HeadID # 0 /\ items[HeadID] = "pointer"
    /\ narrow' = TRUE /\ UNCHANGED <<history, queue, writer, child, phase, drained, closedRes>>
Cancel(id) ==
    /\ Unstarted(id)
    /\ canceled' = canceled \cup {id}
    /\ queue' = SelectSeq(queue, LAMBDA i : i # id)
    /\ UNCHANGED <<items, stream, empty, drops, count, status, closedRes>>

WriteByte ==
    /\ phase # "blocked"
    /\ stream' = Append(stream, HeadID)
    /\ queue' = IF Written(HeadID) + 1 = Size(items[HeadID]) THEN Tail(queue) ELSE queue
    /\ UNCHANGED empty
Advance ==
    /\ writer = "open" /\ queue # <<>>
    /\ IF items[HeadID] = "pointer" /\ narrow
       THEN /\ empty' = empty \cup {HeadID} /\ queue' = Tail(queue) /\ UNCHANGED stream
       ELSE WriteByte
    /\ UNCHANGED <<items, canceled, drops, count, status, closedRes>>

Close(cause) ==
    /\ writer = "open" /\ cause \in {"failure", "exit"}
    /\ writer' = cause /\ child' = (cause # "exit") /\ queue' = <<>>
    /\ closedRes' = [i \in 1..MaxItems |->
           IF i \in Queued /\ items[i] \in Inputs /\ Written(i) = 0
           THEN IF cause = "exit" THEN "Exited" ELSE "Failed"
           ELSE closedRes[i]]
    /\ drained' = FALSE /\ UNCHANGED <<history, phase, narrow>>
ExitAfterFailure ==
    /\ writer = "failure" /\ child /\ child' = FALSE /\ drained' = FALSE
    /\ UNCHANGED <<history, queue, writer, phase, narrow, closedRes>>
FinalQuery ==
    /\ writer # "open" /\ ~drained /\ drained' = TRUE
    /\ UNCHANGED <<history, queue, writer, child, phase, narrow, closedRes>>
Output ==
    /\ writer = "open" /\ ~drained /\ drained' = TRUE
    /\ UNCHANGED <<history, queue, writer, child, phase, narrow, closedRes>>
Work ==
    \/ \E k \in Kinds : Enter(k)
    \/ \E i \in Queued : Cancel(i)
    \/ Block \/ Resume \/ Resize \/ Advance \/ Close("failure") \/ Close("exit") \/ ExitAfterFailure \/ FinalQuery \/ Output \/ UNCHANGED State
Confirm ==
    /\ \E i \in Committed \ confirmed :
        /\ \A j \in Committed \ confirmed : i <= j
        /\ confirmed' = confirmed \cup {i}
    /\ UNCHANGED <<history, queue, status, closedRes>>
LateInput(k) ==
    /\ writer # "open"
    /\ late' = <<k, IF child THEN "Failed" ELSE "Exited">>
    /\ UNCHANGED State
Next ==
    \/ late' = <<>> /\ (Confirm \/ (UNCHANGED confirmed /\ Work))
    \/ \E k \in {"empty", "paste"} : LateInput(k)
Spec == Init /\ [][Next]_vars /\ WF_State(Resume /\ UNCHANGED confirmed) /\
    WF_State(Advance /\ UNCHANGED confirmed) /\ WF_State(Confirm) /\ WF_State(FinalQuery /\ UNCHANGED confirmed)

TypeOK ==
    /\ confirmed \subseteq Committed
    /\ closedRes \in [1..MaxItems -> {"none", "Failed", "Exited"}]
    /\ items \in Seq(Kinds) /\ Len(items) <= MaxItems /\ queue \in Seq(Ids) /\ stream \in Seq(Ids)
    /\ canceled \subseteq Ids /\ empty \subseteq Ids /\ drops \subseteq Ids /\ count \in 0..MaxItems
    /\ writer \in {"open", "failure", "exit"} /\ child \in BOOLEAN /\ phase \in {"ready", "blocked", "resumed"}
    /\ narrow \in BOOLEAN /\ drained \in BOOLEAN
ExpectedBytes(i) == IF items[i] \in {"pointer","short"} THEN 1 ELSE 2
AcceptedInputs == {i \in Ids : items[i] \in {"pointer","paste"} /\ (i \in empty \/ i \in {stream[j] : j \in DOMAIN stream})}
WriteOrder == \A i \in 1..(Len(stream)-1) : stream[i] <= stream[i+1]
WholeItems ==
    \A i \in Ids : Written(i) \in {0, ExpectedBytes(i)} \/
        (Written(i) = 1 /\ i = stream[Len(stream)] /\ (writer # "open" \/ HeadID = i))
NothingLost ==
    writer = "open" => \A i \in Ids :
        IF i \in canceled \cup empty \cup drops THEN Written(i) = 0 /\ i \notin Queued
        ELSE (i \in Queued) = (Written(i) < ExpectedBytes(i))
SkippedNeverWritten == \A i \in canceled \cup empty \cup drops : Written(i) = 0
Outstanding ==
    LET ids == {i \in Ids \ drops : items[i] \in Replies}
        bytes == {<<i,n>> : i \in ids, n \in 1..2}
        accepted(i) == Cardinality({pos \in DOMAIN stream : stream[pos] = i})
    IN {b \in bytes : accepted(b[1]) < b[2] /\ (b[2] = 1 \/ items[b[1]] = "reply")}
ReplyBacklogBounded == writer = "open" => Cardinality(Outstanding) <= Bound
OnlyNewestDropped ==
    [][Len(items') > Len(items) =>
        LET i == Len(items')
            fits == items'[i] \notin Replies \/ Cardinality(Outstanding) + (IF items'[i] = "reply" THEN 2 ELSE 1) <= Bound
        IN IF fits THEN UNCHANGED <<drops, count>> /\ queue' = Append(queue, i)
           ELSE count' = count + 1 /\ drops' = drops \cup {i} /\ UNCHANGED <<queue, stream>>]_vars
DropCount == count = Cardinality(drops)
NonEntryKeepsDrops == [][items' = items => UNCHANGED <<drops, count>>]_vars
AdmissionOrder == \A i \in 2..Len(queue) : queue[i-1] < queue[i]
EarlierFinished(id) ==
    \A j \in 1..(id-1) : j \in canceled \cup empty \cup drops \/
        Written(j) = ExpectedBytes(j)
ExitIsFinal ==
    [][/\ ~child => ~child' /\ writer' # "open"
       /\ (writer = "open" /\ writer' = "open") => child /\ child'
       /\ (writer = "open" /\ writer' = "failure") => child /\ child' /\ ~drained' /\ UNCHANGED history
       /\ (writer = "open" /\ writer' = "exit") => child /\ ~child' /\ ~drained' /\ UNCHANGED history
       /\ (child /\ ~child' /\ writer = "failure") => writer' = "failure" /\ ~drained' /\ UNCHANGED history]_vars
CommitUsesCurrentSize ==
    [][(HeadID # 0 /\ items[HeadID] = "pointer" /\ narrow) => UNCHANGED stream]_vars
WriteRequiresReady ==
    [][stream' # stream => writer = "open" /\ phase # "blocked" /\ ~(items[HeadID] = "pointer" /\ narrow)]_vars
ClosureDispositions ==
    [][/\ (writer = "open" /\ writer' # "open") =>
            \A i \in 1..MaxItems :
                LET uncommitted == i <= Len(items) /\ items[i] \in Inputs /\
                                   i \notin canceled /\ i \notin empty /\
                                   ~(\E pos \in DOMAIN stream : stream[pos] = i)
                    code == IF writer' = "exit" THEN "Exited" ELSE "Failed"
                IN closedRes'[i] = IF uncommitted THEN code ELSE "none"
       /\ (writer = "open" /\ writer' = "open") => \A i \in 1..MaxItems : closedRes'[i] = "none"
       /\ writer # "open" => UNCHANGED closedRes]_vars
EveryInputResolved ==
    writer # "open" =>
        \A i \in Ids : items[i] \in Inputs =>
            /\ (i \in AcceptedInputs) => closedRes[i] = "none" /\ i \notin canceled
            /\ (i \in canceled) => closedRes[i] = "none" /\ i \notin AcceptedInputs
            /\ (i \notin AcceptedInputs /\ i \notin canceled) => closedRes[i] = (IF writer = "exit" THEN "Exited" ELSE "Failed")
OutputIndependent ==
    /\ writer = "open" /\ Len(items) < MaxItems => ENABLED Enter("reply")
    /\ writer # "open" /\ ~drained => ENABLED FinalQuery
    /\ writer = "open" /\ ~drained => ENABLED Output
OnlyCurrentEmpty ==
    [][empty' # empty =>
        writer = "open" /\ narrow /\ HeadID # 0 /\ items[HeadID] = "pointer" /\ EarlierFinished(HeadID) /\
        empty' = empty \cup {HeadID} /\ UNCHANGED stream]_vars
FailureLatched ==
    [][late' # <<>> => writer # "open" /\ UNCHANGED State /\
        late'[2] = (IF ~child THEN "Exited" ELSE "Failed")]_vars
DrainProgress == (writer # "open" /\ ~drained) ~> drained
ClosedEmpty == writer # "open" => queue = <<>> /\ HeadID = 0
QueueFrame ==
    [][/\ items' # items => UNCHANGED <<stream, empty, canceled, status, confirmed, closedRes>>
       /\ confirmed' # confirmed => UNCHANGED <<history, queue, status, closedRes>>
       /\ canceled' # canceled => UNCHANGED <<items, stream, empty, status, confirmed, closedRes>>
       /\ phase' # phase \/ narrow' # narrow => UNCHANGED <<history, queue, confirmed, closedRes>>
       /\ drained' /\ ~drained => UNCHANGED <<history, queue, confirmed, writer, child, closedRes>>
       /\ stream' # stream => /\ UNCHANGED <<items, empty, canceled, status, confirmed, closedRes>>
                              /\ writer = "open" /\ phase # "blocked"
                              /\ Len(stream') = Len(stream) + 1 /\ stream' = Append(stream, HeadID)
                              /\ EarlierFinished(HeadID)]_vars
ClosurePermanent == [][writer # "open" => UNCHANGED <<history, writer, queue, closedRes>>]_vars
ConfirmationOrder == confirmed \subseteq AcceptedInputs /\ (\A i \in confirmed : \A j \in AcceptedInputs : j < i => j \in confirmed)
ConfirmationProgress == \A i \in 1..MaxItems : (i \in AcceptedInputs) ~> (i \in confirmed)
WriterProgress == \A id \in 1..MaxItems : (id \in Queued) ~> (id \notin Queued)
=============================================================================
