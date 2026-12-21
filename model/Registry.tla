---------------------------- MODULE Registry ----------------------------
EXTENDS Naturals, FiniteSets

CONSTANTS People, Slots, Tokens, Epochs, CommandSlots, LastCommand
Keys == (1..People) \X (1..Tokens)
None == <<0, 0>>
Persons == 1..People
Streams == Persons \X ((Slots + 1)..LastCommand)
VARIABLES identity, epoch, online, refused, instance, scenario, commands, gate, release, timer
persistent == <<identity, epoch, online, refused>>
vars == <<persistent, instance, scenario, commands, gate, release, timer>>
Known == <<1, 1>>
EmptyGate == [ordinary |-> "free", resume |-> "free"]
EmptyCommands == [high |-> [p \in Persons |-> Slots], live |-> {}, wait |-> {}, refused |-> 0]

Empty == [k \in Keys |-> 0]
ProofCount == 1
ProofBytes == 2
EmptyTimer == [proof |-> 0, decision |-> "none", link |-> FALSE, age |-> 0,
               write |-> 0, idle |-> 0, pending |-> FALSE, ended |-> "none"]

Init ==
    /\ scenario \in {"persistent", "mixed", "reserve", "limits"}
    /\ identity = (IF scenario = "reserve" THEN [Empty EXCEPT ![Known] = 1] ELSE Empty)
    /\ epoch = identity
    /\ online = {} /\ refused = None /\ instance = 1
    /\ commands = EmptyCommands /\ gate = EmptyGate /\ release = 0
    /\ timer = EmptyTimer

Registered == {k \in Keys : identity[k] # 0}
Owned(p) == {k \in Registered : k[1] = p}
Admit(k) == k \in Registered \/ Cardinality(Owned(k[1])) < Slots

CanOffer(k) == epoch[k] < Epochs /\
    (scenario = "persistent" \/ (scenario = "mixed" /\ k[1] = 1 /\ k[2] <= Slots /\ epoch[k] = 0))

Hello(k) ==
    /\ IF Admit(k)
       THEN /\ online' = online \cup {k} /\ refused' = None
            /\ epoch' = [epoch EXCEPT ![k] = @ + 1]
            /\ identity' = [identity EXCEPT ![k] =
                   IF @ = 0 THEN Cardinality(Owned(k[1])) + 1 ELSE @]
       ELSE /\ refused' = k /\ UNCHANGED <<online, identity, epoch>>
    /\ UNCHANGED <<instance, scenario, commands>>

Detach(k) ==
    /\ k \in online /\ online' = online \ {k}
    /\ UNCHANGED <<identity, epoch, refused, instance, scenario, commands>>

Restart ==
    /\ instance = 1 /\ instance' = 2
    /\ identity' = Empty /\ epoch' = Empty /\ online' = {} /\ refused' = None
    /\ commands' = EmptyCommands /\ gate' = EmptyGate /\ UNCHANGED scenario

LiveFor(p) == {s \in commands.live : s[1] = p}
CanAdmit(p) == Cardinality(LiveFor(p)) < CommandSlots /\ commands.high[p] < LastCommand

CommandHello(p) ==
    /\ p \notin commands.wait
    /\ commands' = [commands EXCEPT !.wait = @ \cup {p}, !.refused = IF @ = p THEN 0 ELSE @]

CancelHello(p) ==
    /\ p \in commands.wait
    /\ commands' = [commands EXCEPT !.wait = @ \ {p}]

CommandWelcome(p) ==
    /\ p \in commands.wait
    /\ IF CanAdmit(p)
       THEN LET next == commands.high[p] + 1
            IN commands' = [commands EXCEPT !.wait = @ \ {p}, !.high[p] = next,
                             !.live = @ \cup {<<p, next>>}, !.refused = 0]
       ELSE commands' = [commands EXCEPT !.wait = @ \ {p}, !.refused = p]

CommandClose(s) == commands' = [commands EXCEPT !.live = @ \ {s}]

Phase == {"free", "auth", "hello"}
OpenGate(lane, validProof) ==
    /\ gate[lane] = "free" /\ (lane = "ordinary" \/ validProof)
    /\ gate' = [gate EXCEPT ![lane] = "auth"]

AcceptIdentity(lane) ==
    /\ gate[lane] = "auth"
    /\ gate' = [gate EXCEPT ![lane] = "hello"]

CancelOrExpire(lane) ==
    /\ gate[lane] # "free" /\ gate' = [gate EXCEPT ![lane] = "free"]

ResumeWelcome ==
    /\ gate.resume = "hello" /\ Known \in Registered /\ epoch[Known] < Epochs
    /\ Hello(Known) /\ gate' = [gate EXCEPT !.resume = "free"]

ReserveWork ==
    \/ /\ UNCHANGED <<persistent, instance, scenario, commands>>
       /\ \E lane \in DOMAIN gate :
              (\E proof \in BOOLEAN : OpenGate(lane, proof)) \/ AcceptIdentity(lane) \/
              (lane = "resume" /\ CancelOrExpire(lane))
    \/ /\ UNCHANGED <<persistent, instance, scenario>> /\ CancelOrExpire("ordinary")
       /\ commands' = [commands EXCEPT !.wait = @ \ {1}]
    \/ ResumeWelcome
    \/ /\ gate.ordinary = "hello" /\ UNCHANGED <<persistent, instance, scenario>>
       /\ \/ CommandHello(1) /\ UNCHANGED gate
          \/ CommandWelcome(1) /\ gate' = [gate EXCEPT !.ordinary = "free"]
    \/ /\ UNCHANGED <<persistent, instance, scenario, gate>>
       /\ \E s \in commands.live : CommandClose(s)

Normal ==
    \/ UNCHANGED gate /\ (\E k \in Keys : (CanOffer(k) /\ Hello(k)) \/ Detach(k))
    \/ scenario = "reserve" /\ ReserveWork
    \/ /\ scenario = "mixed" /\ UNCHANGED <<persistent, instance, scenario, gate>>
       /\ \/ \E p \in Persons : CommandHello(p) \/ CancelHello(p) \/ CommandWelcome(p)
          \/ \E s \in commands.live : CommandClose(s)
    \/ Restart

ReleasePerson(p) ==
    /\ LiveFor(p) # {} /\ release' = p
    /\ commands' = [commands EXCEPT !.live = @ \ LiveFor(p), !.wait = @ \ {p}]
    /\ UNCHANGED <<persistent, instance, scenario, gate, timer>>

Intake == timer' = [timer EXCEPT !.proof = IF @ < ProofCount THEN 1 ELSE @,
                               !.decision = IF timer.proof = ProofCount THEN "full" ELSE "intake"]
ReadProof(n) ==
    /\ timer.proof > 0
    /\ timer' = [timer EXCEPT !.proof = IF n > ProofBytes THEN 0 ELSE @,
                   !.decision = IF n > ProofBytes THEN "bytes" ELSE "intake"]
FinishProof(ok) ==
    /\ timer.proof > 0
    /\ timer' = [timer EXCEPT !.proof = 0, !.decision = IF ok THEN "verified" ELSE "invalid"]
FinishWelcome ==
    /\ ~timer.link
    /\ timer' = [timer EXCEPT !.link = TRUE, !.age = 0, !.write = 0, !.idle = 0,
                              !.pending = FALSE, !.ended = "none"]
Work ==
    /\ timer.link
    /\ \/ timer' = [timer EXCEPT !.pending = TRUE, !.idle = 0]
       \/ timer.pending /\ timer' = [timer EXCEPT !.write = 1]
       \/ timer.pending /\ timer' = [timer EXCEPT !.pending = FALSE, !.idle = 0, !.write = 0]

Tick ==
    LET end == CASE ~timer.link -> "none"
                 [] timer.write = 1 -> "stall"
                 [] ~timer.pending /\ timer.idle = 1 -> "idle"
                 [] timer.age = 2 -> "lifetime"
                 [] OTHER -> "none"
    IN timer' = [timer EXCEPT !.proof = 0,
         !.decision = IF timer.proof > 0 THEN "deadline" ELSE @,
         !.link = timer.link /\ end = "none", !.ended = IF timer.link THEN end ELSE @,
         !.age = IF timer.link /\ end = "none" THEN @ + 1 ELSE @,
         !.idle = IF timer.link /\ end = "none" /\ ~timer.pending THEN @ + 1 ELSE @]

LimitWork ==
    /\ UNCHANGED <<persistent, instance, scenario, commands, gate>> /\ release' = 0
    /\ Intake \/ (\E n \in 1..3 : ReadProof(n)) \/ (\E ok \in BOOLEAN : FinishProof(ok)) \/ FinishWelcome \/ Work \/ Tick

Next ==
    \/ scenario # "limits" /\ Normal /\ release' = 0 /\ UNCHANGED timer
    \/ scenario = "mixed" /\ \E p \in Persons : ReleasePerson(p)
    \/ scenario = "limits" /\ LimitWork
    \/ UNCHANGED vars
Spec == Init /\ [][Next]_vars /\ WF_vars(scenario = "limits" /\ Tick /\ UNCHANGED <<persistent, instance, scenario, commands, gate, release>>)

TypeOK ==
    /\ identity \in [Keys -> 0..Tokens] /\ epoch \in [Keys -> 0..Epochs]
    /\ online \subseteq Registered /\ refused \in Keys \cup {None}
    /\ instance \in 1..2 /\ scenario \in {"persistent", "mixed", "reserve", "limits"}
    /\ gate \in [ordinary : Phase, resume : Phase] /\ release \in 0..People
    /\ timer \in [proof : 0..ProofCount, decision : {"none", "intake", "full", "bytes", "verified", "invalid", "deadline"},
                   link : BOOLEAN, age : 0..2, write : 0..1, idle : 0..1, pending : BOOLEAN,
                   ended : {"none", "stall", "idle", "lifetime"}]
    /\ commands \in [high : [Persons -> Slots..LastCommand], live : SUBSET Streams,
                    wait : SUBSET Persons, refused : 0..People]

RetainedPeersBounded ==
    /\ Cardinality(Registered) <= People * Slots
    /\ \A p \in 1..People : Cardinality(Owned(p)) <= Slots

RefusalOnlyAtCapacity ==
    refused # None => refused \notin Registered /\ Cardinality(Owned(refused[1])) = Slots

EveryKeyCanNegotiate ==
    \A k \in Keys : CanOffer(k) =>
        IF k \in Registered \/ Cardinality(Owned(k[1])) < Slots
        THEN ENABLED (Hello(k) /\ epoch'[k] = epoch[k] + 1 /\ k \in online')
        ELSE ENABLED (Hello(k) /\ refused' = k)

StableResume ==
    [][instance' = instance => \A k \in Registered : identity'[k] = identity[k]]_vars

OnlyMatchingEpochReplaced ==
    [][instance' = instance =>
        \A k \in Keys : epoch'[k] # epoch[k] =>
            /\ epoch'[k] = epoch[k] + 1
            /\ online' = online \cup {k}
            /\ \A j \in Keys \ {k} : epoch'[j] = epoch[j] /\ identity'[j] = identity[j]]_vars
TransientNeverResumes ==
    [][instance' = instance => \A s \in commands'.live \ commands.live :
        s[2] > commands.high[s[1]] /\ commands'.high[s[1]] = s[2]]_vars

NoTransientRecordAfterClose ==
    [][(instance' = instance /\ release' = 0) => \A s \in commands.live \ commands'.live :
        commands' = [commands EXCEPT !.live = @ \ {s}] /\ UNCHANGED persistent]_vars

GrantLossReleasesPerson ==
    [][release' # 0 =>
        /\ commands'.live = {s \in commands.live : s[1] # release'}
        /\ commands'.wait = commands.wait \ {release'}
        /\ UNCHANGED <<persistent, commands.high, commands.refused>>]_vars

IndependentPools ==
    /\ Cardinality(commands.live) <= People * CommandSlots
    /\ \A p \in Persons :
          /\ Cardinality(LiveFor(p)) <= CommandSlots
          /\ \A s \in LiveFor(p) : s[2] <= commands.high[p]

IndependentAdmission ==
    [][instance' = instance =>
       /\ (commands' # commands => UNCHANGED persistent)
       /\ (persistent' # persistent => UNCHANGED commands)
       /\ \A p \in Persons : commands'.high[p] # commands.high[p] =>
             /\ CanAdmit(p) /\ commands'.high[p] = commands.high[p] + 1
             /\ LiveFor(p)' = LiveFor(p) \cup {<<p, commands'.high[p]>>}
             /\ \A q \in Persons \ {p} : UNCHANGED <<commands.high[q], LiveFor(q)>>]_vars

CommandRefusesOnlyAtLimit ==
    [][(instance' = instance /\ commands'.refused # 0 /\
         commands'.refused \in commands.wait \ commands'.wait) => ~CanAdmit(commands'.refused)]_vars

NoSeatBeforeWelcome ==
    [][(instance' = instance /\ commands'.wait \ commands.wait # {}) =>
        UNCHANGED <<commands.live, commands.high, persistent>>]_vars

ResetOnRestart ==
    [][instance' # instance => commands' = EmptyCommands /\ identity' = Empty /\ online' = {} /\ gate' = EmptyGate]_vars

ResumeReserveAvailable ==
    (scenario = "reserve" /\ Known \in Registered /\ epoch[Known] < Epochs) =>
        CASE gate.resume = "free" -> ENABLED OpenGate("resume", TRUE)
          [] gate.resume = "auth" -> ENABLED AcceptIdentity("resume")
          [] OTHER -> ENABLED ResumeWelcome

CommandCannotTakeResumeSlot ==
    [][(scenario = "reserve" /\ commands' # commands /\ instance' = instance) => UNCHANGED gate.resume]_vars
ProofLimits ==
    scenario = "limits" =>
    /\ (timer.proof = ProofCount => ENABLED (Intake /\ timer'.proof = timer.proof /\ timer'.decision = "full"))
    /\ (timer.proof > 0 => ENABLED (ReadProof(3) /\ timer'.proof = 0 /\ timer'.decision = "bytes"))
    /\ (timer.proof > 0 => ENABLED (Tick /\ timer'.proof = 0 /\ timer'.decision = "deadline"))

DeadlineReleasesLink ==
    scenario = "limits" /\ timer.link =>
        LET reason == CASE timer.write = 1 -> "stall"
                         [] ~timer.pending /\ timer.idle = 1 -> "idle"
                         [] timer.age = 2 -> "lifetime"
                         [] OTHER -> "none"
        IN reason # "none" => ENABLED (Tick /\ ~timer'.link /\ timer'.ended = reason)

CommandEventuallyCloses == (scenario = "limits" /\ timer.link) ~> ~timer.link
=========================================================================
