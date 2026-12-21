----------------------------- MODULE Receiver -----------------------------
EXTENDS Integers, Sequences, FiniteSets

FrameLimit == 56
ReadBuffer == 46
Waiting == {"partial", "body"}
Attempts == {1, 2}
HostPhases == {"idle", "hello", "started", "retired"}
ClientPhases == {"idle", "waiting", "arrived", "lost", "installed", "discarded"}
IdleAttempt == [stamp |-> 0, helloInst |-> 0, inst |-> 0, epoch |-> 0, hostPhase |-> "idle",
                clientPhase |-> "idle", held |-> FALSE, committed |-> FALSE]

VARIABLES welcome, arrival, answer, state, cause, latched, replied, wframe, timer, stall, elapsed, progress,
          length, bytes, received, consumed, trace,
          instance, high, att, generation, currentInst, maxEpoch, owner, buffered, applied, source

clock == <<timer, stall, elapsed, progress>>
header == <<welcome, arrival, answer, length>>
wire == <<header, clock, state, cause, latched, replied, wframe, bytes, received, consumed, trace>>
client == <<instance, high, att, generation, currentInst, maxEpoch, owner, buffered, applied>>
vars == <<wire, client, source>>

WriterBusy == wframe # "none"
FrameClockRunning ==
    welcome = 1 /\
    (state \in Waiting \/ (state = "empty" /\ received >= 1) \/
     (state = "ready" /\ received = 57) \/ (state = "admitted" /\ received > 102))
ReaderOpen == state \in {"empty", "partial", "body", "stopped", "admitted"} \/ (state = "ready" /\ received < 102)
EndConnection(c) ==
    /\ state' = "closed" /\ cause' = c /\ bytes' = 0 /\ consumed' = received /\ wframe' = "none"

Init ==
    /\ state \in {"empty", "reconnect"}
    /\ welcome = 0 /\ arrival = 0 /\ answer \in IF state = "reconnect" THEN {"Ack"} ELSE {"Ack", "Reject", "Unknown"}
    /\ cause = "none" /\ latched = "none" /\ replied = FALSE /\ wframe = "none"
    /\ timer = 0 /\ stall = 0 /\ elapsed = 0 /\ progress = 0 /\ trace = <<>>
    /\ bytes = 0 /\ received = 0 /\ consumed = 0 /\ length = -1
    /\ instance = 1 /\ high = 0 /\ att = [a \in Attempts |-> IdleAttempt]
    /\ generation = 0 /\ currentInst \in IF state = "reconnect" THEN {0, 1} ELSE {0}
    /\ maxEpoch = 0 /\ owner = 0 /\ buffered = {} /\ applied = <<>> /\ source = 0

WriteWelcome ==
    /\ welcome = 0 /\ state = "empty" /\ wframe = "none"
    /\ welcome' = 1 /\ wframe' = "welcome" /\ stall' = 0
    /\ UNCHANGED <<arrival, answer, length, timer, elapsed, progress, state, cause, latched, replied,
                   bytes, received, consumed, trace>>

TakeLengthByte ==
    /\ state = "empty" /\ received < 4
    /\ arrival' = IF welcome = 1 THEN 1 ELSE 0
    /\ received' = received + 1 /\ bytes' = bytes + 1
    /\ UNCHANGED <<welcome, answer, length, clock, state, cause, latched, replied, wframe, consumed, trace>>

JudgeLength ==
    /\ state = "empty" /\ welcome = 1 /\ received = 4
    /\ length' \in {0, IF answer = "Unknown" THEN 25 ELSE 56}
    /\ IF length' = 0
       THEN EndConnection("silent") /\ UNCHANGED <<clock, latched, replied, received, trace>>
       ELSE /\ state' = "partial"
            /\ UNCHANGED <<clock, cause, latched, replied, wframe, bytes, received, consumed, trace>>
    /\ UNCHANGED <<welcome, arrival, answer>>

ReceiveHeader ==
    /\ state = "partial"
    /\ progress' = elapsed /\ received' = 24
    /\ IF answer = "Unknown"
       THEN /\ state' = "stopped" /\ latched' = "Unsupported" /\ consumed' = 24 /\ bytes' = 0
       ELSE /\ state' = "body" /\ bytes' = 24 /\ UNCHANGED <<consumed, latched>>
    /\ UNCHANGED <<header, timer, stall, elapsed, cause, replied, wframe, trace>>

BufferAnswer ==
    /\ state = "body" /\ state' = "checking" /\ bytes' = length /\ received' = 56
    /\ UNCHANGED <<header, clock, cause, latched, replied, wframe, trace, consumed>>

FinishAnswer ==
    /\ state = "checking" /\ state' = "ready" /\ trace' = Append(trace, answer)
    /\ consumed' = consumed + 56 /\ bytes' = bytes - length
    /\ UNCHANGED <<header, clock, cause, latched, replied, wframe, received>>

ReadAhead ==
    /\ \/ /\ state \in {"checking", "ready"} /\ received = 56 /\ bytes < FrameLimit + ReadBuffer
          /\ \E take \in {1, 46} :
                 /\ received' = 56 + take
                 /\ bytes' = bytes + take
          /\ timer' = 0 /\ elapsed' = 0
       \/ /\ state = "ready" /\ received = 57
          /\ received' = 102 /\ bytes' = bytes + 45
          /\ UNCHANGED <<timer, elapsed>>
       \/ /\ state = "admitted" /\ received = 102
          /\ \E take \in {1, 3} :
                 /\ received' = 102 + take
                 /\ bytes' = bytes + take
          /\ timer' = 0 /\ elapsed' = 0
    /\ UNCHANGED <<header, stall, progress, state, cause, latched, replied, wframe, consumed, trace>>

AdmitInput ==
    /\ state = "ready" /\ bytes = 46
    /\ state' = "admitted" /\ trace' = Append(trace, "Input")
    /\ consumed' = consumed + 46 /\ bytes' = 0
    /\ UNCHANGED <<header, clock, cause, latched, replied, wframe, received>>

Eof ==
    /\ ReaderOpen /\ ~replied
    /\ ~(state = "ready" /\ bytes = 46) \* A complete buffered command is admitted before end of input closes.
    /\ EndConnection("eof")
    /\ UNCHANGED <<header, clock, latched, replied, received, trace>>

WriteError ==
    /\ WriterBusy /\ ReaderOpen
    /\ ~(state = "ready" /\ bytes = 46) \* A complete buffered command is admitted before a write error closes.
    /\ EndConnection("write")
    /\ UNCHANGED <<header, clock, latched, replied, received, trace>>

Tick ==
    /\ state # "checking" /\ (FrameClockRunning \/ WriterBusy)
    /\ ~(state = "ready" /\ bytes = 46) \* A complete buffered Input is admitted before a writer stall or timeout closes.
    /\ elapsed' = IF FrameClockRunning THEN elapsed + 1 ELSE elapsed
    /\ timer' = IF FrameClockRunning THEN timer + 1 ELSE timer
    /\ stall' = IF WriterBusy THEN stall + 1 ELSE stall
    /\ IF FrameClockRunning /\ timer' = 2 THEN EndConnection("timeout")
       ELSE IF WriterBusy /\ stall' = 2 THEN EndConnection("stall")
       ELSE UNCHANGED <<state, cause, bytes, consumed, wframe>>
    /\ UNCHANGED <<header, latched, replied, progress, received, trace>>

Progress ==
    /\ WriterBusy /\ stall' = 0
    /\ UNCHANGED <<header, timer, elapsed, progress, state, cause, latched, replied, wframe, bytes, received, consumed, trace>>
FinishFrame ==
    /\ WriterBusy
    /\ IF wframe = "failure"
       THEN /\ replied' = TRUE /\ trace' = Append(trace, latched)
            /\ EndConnection("failure")
       ELSE /\ wframe' = "none"
            /\ UNCHANGED <<replied, trace, state, cause, bytes, consumed>>
    /\ UNCHANGED <<header, timer, stall, elapsed, progress, latched, received>>
StartTree ==
    /\ wframe = "none" /\ welcome = 1 /\ latched = "none" /\ state # "closed" /\ state # "reconnect"
    /\ ~(state = "empty" /\ received = 4) \* A held or buffered length is judged before any other normal start.
    /\ state # "checking" \* A complete buffered answer is processed before any other normal start.
    /\ ~(state = "ready" /\ bytes = 46) \* A complete buffered Input is admitted before any other normal start.
    /\ wframe' = "tree" /\ stall' = 0
    /\ UNCHANGED <<header, timer, elapsed, progress, state, cause, latched, replied, bytes, received, consumed, trace>>
StartFailure ==
    /\ wframe = "none" /\ latched # "none" /\ ~replied /\ state # "closed"
    /\ wframe' = "failure" /\ stall' = 0
    /\ UNCHANGED <<header, timer, elapsed, progress, state, cause, latched, replied, bytes, received, consumed, trace>>

ReadStream ==
    WriteWelcome \/ TakeLengthByte \/ JudgeLength \/ ReceiveHeader \/ BufferAnswer \/ ReadAhead \/
    FinishAnswer \/ AdmitInput \/ Eof \/ WriteError \/ Tick \/ Progress \/ FinishFrame \/ StartTree \/
    StartFailure

SendHello(a, isHeld) ==
    /\ state = "reconnect" /\ att[a].hostPhase = "idle"
    /\ (a = 1 \/ att[1].hostPhase # "idle")
    /\ (a = 1 \/ ~isHeld)
    /\ att' = [att EXCEPT ![a] = [@ EXCEPT !.stamp = generation, !.helloInst = instance, !.hostPhase = "hello",
                                           !.clientPhase = "waiting", !.held = isHeld]]
    /\ UNCHANGED <<wire, instance, high, generation, currentInst, maxEpoch, owner, buffered, applied>>

StartWelcome(a) ==
    /\ state = "reconnect" /\ att[a].hostPhase = "hello" /\ high < 2
    /\ high' = high + 1
    /\ att' = [b \in Attempts |->
                  IF b = a THEN [att[a] EXCEPT !.inst = instance, !.epoch = high', !.hostPhase = "started"]
                  ELSE IF att[b].hostPhase = "started" THEN [att[b] EXCEPT !.hostPhase = "retired"]
                  ELSE att[b]]
    /\ UNCHANGED <<wire, instance, generation, currentInst, maxEpoch, owner, buffered, applied>>

CommitHeld(a) ==
    /\ state = "reconnect" /\ att[a].hostPhase = "started" /\ att[a].helloInst = instance /\ att[a].held /\ ~att[a].committed
    /\ att' = [att EXCEPT ![a].committed = TRUE]
    /\ UNCHANGED <<wire, instance, high, generation, currentInst, maxEpoch, owner, buffered, applied>>

HostRestart ==
    /\ state = "reconnect" /\ instance = 1 /\ att[1].hostPhase # "idle"
    /\ instance' = 2 /\ high' = 0
    /\ att' = [b \in Attempts |->
                  IF att[b].hostPhase \in {"hello", "started"} THEN [att[b] EXCEPT !.hostPhase = "retired"]
                  ELSE att[b]]
    /\ UNCHANGED <<wire, generation, currentInst, maxEpoch, owner, buffered, applied>>

LoseWelcome(a) ==
    /\ state = "reconnect" /\ att[a].hostPhase \in {"started", "retired"} /\ att[a].clientPhase = "waiting"
    /\ att' = [att EXCEPT ![a].clientPhase = "lost"]
    /\ UNCHANGED <<wire, instance, high, generation, currentInst, maxEpoch, owner, buffered, applied>>

ArriveWelcome(a) ==
    /\ state = "reconnect" /\ att[a].hostPhase \in {"started", "retired"} /\ att[a].inst # 0 /\ att[a].clientPhase = "waiting"
    /\ att' = [att EXCEPT ![a].clientPhase = "arrived"]
    /\ UNCHANGED <<wire, instance, high, generation, currentInst, maxEpoch, owner, buffered, applied>>

AcceptWelcome(a) ==
    /\ state = "reconnect" /\ att[a].clientPhase = "arrived"
    /\ LET changed == att[a].inst # currentInst
       IN IF att[a].stamp = generation /\ (changed \/ att[a].epoch > maxEpoch)
          THEN /\ generation' = IF changed THEN generation + 1 ELSE generation
               /\ currentInst' = att[a].inst /\ maxEpoch' = att[a].epoch
               /\ owner' = a /\ buffered' = {a}
               /\ att' = [b \in Attempts |->
                             IF b = a THEN [att[a] EXCEPT !.clientPhase = "installed"]
                             ELSE IF att[b].clientPhase = "installed" THEN [att[b] EXCEPT !.clientPhase = "discarded"]
                             ELSE att[b]]
          ELSE /\ att' = [att EXCEPT ![a].clientPhase = "discarded"]
               /\ UNCHANGED <<generation, currentInst, maxEpoch, owner, buffered>>
    /\ UNCHANGED <<wire, instance, high, applied>>

AttemptTree(a) ==
    /\ state = "reconnect" /\ att[a].clientPhase \in {"installed", "discarded"} /\ source' = a
    /\ IF a \in buffered
       THEN applied' = Append(applied, a) /\ buffered' = buffered \ {a}
       ELSE UNCHANGED <<applied, buffered>>
    /\ UNCHANGED <<wire, instance, high, att, generation, currentInst, maxEpoch, owner>>

ReconnectStep ==
    \/ HostRestart
    \/ \E a \in Attempts :
        \/ (\E isHeld \in BOOLEAN : SendHello(a, isHeld))
        \/ StartWelcome(a) \/ CommitHeld(a) \/ LoseWelcome(a) \/ ArriveWelcome(a) \/ AcceptWelcome(a)

Next ==
    \/ source' = 0 /\ ((ReadStream /\ UNCHANGED client) \/ ReconnectStep)
    \/ (\E a \in Attempts : AttemptTree(a))
    \/ UNCHANGED vars
Spec == Init /\ [][Next]_vars /\ WF_wire(Tick) /\ WF_wire(StartFailure) /\
    WF_wire(FinishAnswer) /\ WF_wire(AdmitInput) /\ WF_wire(FinishFrame)

TypeOK ==
    /\ welcome \in 0..1 /\ arrival \in 0..1 /\ timer \in 0..2 /\ stall \in 0..2 /\ elapsed \in 0..2 /\ progress \in 0..1
    /\ answer \in {"Ack", "Reject", "Unknown"} /\ length \in {-1, 0, 25, 56}
    /\ latched \in {"none", "Unsupported"} /\ replied \in BOOLEAN /\ wframe \in {"none", "welcome", "tree", "failure"}
    /\ cause \in {"none", "eof", "write", "timeout", "stall", "silent", "failure"}
    /\ state \in {"empty", "partial", "body", "checking", "ready", "admitted", "stopped", "closed", "reconnect"}
    /\ bytes \in Nat /\ received \in Nat /\ consumed \in Nat /\ Len(trace) <= 2
    /\ instance \in 1..2 /\ high \in 0..2 /\ generation \in 0..2 /\ currentInst \in 0..2 /\ maxEpoch \in 0..2
    /\ owner \in 0..2 /\ buffered \subseteq Attempts /\ applied \in Seq(Attempts) /\ source \in 0..2
    /\ att \in [Attempts -> [stamp : 0..2, helloInst : 0..2, inst : 0..2, epoch : 0..2,
                             hostPhase : HostPhases, clientPhase : ClientPhases,
                             held : BOOLEAN, committed : BOOLEAN]]

ParseAfterStart == (state \notin {"empty", "closed", "reconnect"} \/ length # -1) => welcome = 1
LengthNeedsFourBytes == length # -1 => received >= 4
OneFailure == Cardinality({i \in DOMAIN trace : trace[i] = "Unsupported"}) <= 1
HeaderEndsReceipt ==
    length = 25 /\ received >= 24 =>
        received = 24 /\ latched = "Unsupported" /\ state \in {"stopped", "closed"}
TimerEligible ==
    /\ (state = "ready" => (FrameClockRunning <=> received = 57))
    /\ (state = "checking" => ~FrameClockRunning)
ReadAheadBounded == bytes <= FrameLimit + ReadBuffer
ByteConservation == received = consumed + bytes
Backpressure ==
    state = "checking" /\ bytes = FrameLimit + ReadBuffer => ~ENABLED ReadAhead /\ ENABLED FinishAnswer
NoAdmissionBeforeAnswer ==
    state = "admitted" => trace = <<answer, "Input">> /\ received >= 102
AnswerConservesInput ==
    [][(state = "checking" /\ state' = "ready") =>
        UNCHANGED received /\ consumed' = 56 /\ bytes' + 56 = received /\ trace' = <<answer>>]_vars
IdleDoesNotAdmit == state = "ready" /\ received < 102 => ~ENABLED AdmitInput
DeadlineCloses == elapsed = 2 => state = "closed" /\ bytes = 0
StallCloses == stall = 2 => state = "closed" /\ bytes = 0
CauseConsistent ==
    /\ (cause = "failure") = (replied /\ state = "closed")
    /\ (cause = "failure" => trace[Len(trace)] = "Unsupported")
    /\ (cause \in {"eof", "write", "timeout", "stall", "silent"} => ~replied)
StartedInCurrentInstance ==
    state = "reconnect" => \A a \in Attempts : att[a].hostPhase = "started" => att[a].helloInst = instance
ArrivedMustHaveStarted == state = "reconnect" => \A a \in Attempts : att[a].clientPhase \in {"arrived", "installed"} => att[a].inst # 0 /\ att[a].epoch > 0
QuietAfterTerminal == [][state = "closed" => UNCHANGED wire]_vars
WriterHoldsFrame == [][wframe # "none" => wframe' \in {wframe, "none"}]_vars
FailureWaitsForWriter == [][(wframe # "failure" /\ wframe' = "failure") => wframe = "none" /\ latched # "none"]_vars
NoNormalFrameAfterFatal == [][(wframe = "none" /\ wframe' \in {"welcome", "tree"}) => latched = "none"]_vars
CompleteBeforeTerminal == [][state = "checking" => state' \in {"checking", "ready"} /\ cause' = "none"]_vars
CompleteReadyBeforeTerminal == [][(state = "ready" /\ bytes = 46) => (state' \in {"ready", "admitted"} /\ cause' = "none")]_vars
NoTreeStartWithUnprocessedFrame == [][(wframe = "none" /\ wframe' = "tree") => /\ state # "checking" /\ ~(state = "ready" /\ bytes = 46) /\ ~(state = "empty" /\ received = 4)]_vars
ReceiveClockEndsAtRejection == [][state = "stopped" => UNCHANGED <<timer, elapsed>>]_vars
RestartRetiresHandshakes ==
    [][instance' # instance =>
        \A a \in Attempts : att'[a].hostPhase # "hello"
                            /\ (att[a].hostPhase = "started" => att'[a].hostPhase = "retired")]_vars
ReceiveProgress == (state \in Waiting \cup {"checking", "stopped"}) ~> (state \in {"closed", "ready", "admitted"})
HeldBytesProgress == (welcome = 1 /\ state = "empty" /\ received >= 1) ~> (state # "empty")
InputProgress == (state = "ready" /\ received > 56) ~> (state \in {"closed", "admitted"})
FatalCloses == latched # "none" ~> state = "closed"
WriterProgress == WriterBusy ~> (~WriterBusy \/ state = "closed")

StartedEpochUnique ==
    state = "reconnect" =>
        \A a, b \in Attempts : (a # b /\ att[a].inst # 0 /\ att[a].inst = att[b].inst) => att[a].epoch # att[b].epoch
HighWaterMonotonic ==
    [][state = "reconnect" /\ instance' = instance => high' >= high]_vars
OneLiveOnHost ==
    state = "reconnect" => Cardinality({a \in Attempts : att[a].hostPhase = "started"}) <= 1
CommitOnlyLive ==
    [][state = "reconnect" => \A a \in Attempts :
        (~att[a].committed /\ att'[a].committed) =>
            att[a].hostPhase = "started" /\ att[a].held /\ att[a].helloInst = instance]_vars
EpochHighWater ==
    state = "reconnect" /\ owner # 0 =>
        /\ att[owner].clientPhase = "installed"
        /\ att[owner].inst = currentInst /\ att[owner].epoch = maxEpoch
        /\ \A b \in Attempts : b # owner => att[b].clientPhase # "installed"
        /\ buffered = IF owner \in {applied[i] : i \in DOMAIN applied} THEN {} ELSE {owner}
InstallOracle ==
    [][state = "reconnect" => \A a \in Attempts :
        (att[a].clientPhase = "arrived" /\ att'[a].clientPhase # "arrived") =>
            IF att[a].stamp = generation /\ (att[a].inst # currentInst \/ att[a].epoch > maxEpoch)
            THEN /\ att'[a].clientPhase = "installed" /\ owner' = a
                 /\ currentInst' = att[a].inst /\ maxEpoch' = att[a].epoch
                 /\ generation' = IF att[a].inst # currentInst THEN generation + 1 ELSE generation
                 /\ buffered' = {a}
                 /\ \A b \in Attempts \ {a} : att[b].clientPhase = "installed" => att'[b].clientPhase = "discarded"
            ELSE /\ att'[a].clientPhase = "discarded"
                 /\ UNCHANGED <<generation, currentInst, maxEpoch, owner, buffered>>]_vars
OwnerOnlyApplies ==
    [][source' # 0 =>
        IF source' = owner /\ source' \notin {applied[i] : i \in DOMAIN applied}
        THEN applied' = Append(applied, owner) /\ buffered' = {}
        ELSE UNCHANGED <<applied, buffered>>]_vars
StreamFrame ==
    [][/\ state = "reconnect" => UNCHANGED wire
       /\ state # "reconnect" => UNCHANGED client
       /\ source' = 0 => UNCHANGED applied
       /\ source' # 0 => UNCHANGED <<instance, high, att, generation, currentInst, maxEpoch, owner>>
       /\ consumed' >= consumed /\ received' >= received
       /\ trace' # trace => UNCHANGED answer]_vars
=============================================================================
