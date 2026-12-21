----------------------------- MODULE Start -----------------------------
\* Model of drher/local startup, election, private installation, the
\* publication gate, and handle ownership.
\* Scope:
\* - Releasing the election is not exit. Abandon and Close release the lock and
\*   leave the daemon alive (stage "released") until Exit. The last open file
\*   description of host.lock is separate again: a pre-exec duplicate of child
\*   1's lock (Dup) keeps the election held after its owner exits and is reaped,
\*   until CloseDup.
\* - The gate: Commit is the compare-and-swap after every fallible preparation
\*   step, Admit the clock sample after it, Publish the one renameat2 attempt
\*   that an on-time sample admits. Before Commit only the watchdog decides, so
\*   a stalled preparation expires. The cutoff may pass between Commit and
\*   Admit (the sample is late) or between Admit and Publish (the admitted
\*   attempt enters or completes after the cutoff).
\* - Installation: the rival may see host.lock absent, stall, create its
\*   private name after a child installed the lock, and crash. Every Claim
\*   removes a private name that lost to the installed one. The directory is
\*   installed by the same protocol and is not modeled separately.
\* - Wait/Release/uses model logical handle disposition (Follow may reap and cache
\*   an OS exit before returning the handle without consuming logical ownership).
\* - State is the view of the main check; events only feed the witnesses.
\* - Every goal predicate is stable (Stable), so the leads-to goals are one
\*   formula, Converges == <>[]Goal.
EXTENDS Naturals, FiniteSets

Callers == 1..2
Children == 1..2
External == 3
Processes == 1..3
Finished == {"attached", "failed"}
Held == {"bound", "stalled", "serving", "drain"}
Running == {"launched", "released"} \cup Held
Stages == Running \cup {"unused", "exited", "reaped"}
Kinds == {"none", "lost", "fail", "ok", "deadline", "publish_fail"}
Dispositions == {"none", "starter", "returned", "waited", "released"}
Decisions == {"none", "pending", "committed", "admitted", "published", "expired", "abandoned", "publish_failed"}
CutoffSeen == {"none", "pending", "committed", "admitted"}
ExpiredBy == {"none", "timer", "stalled", "late"}
Installs == {"none", "absent", "staged", "done"}

VARIABLES run, pc, current, result, handles,
          stage, kind, published, readied, decision, cutoff,
          launcher, disposition, uses,
          dupState,
          install, staging, installed,
          timedOutLive, latePublished, attachedAfterLost, expiredBy,
          launchedWhileServing, failedFollowWhileServing, lostToRetained

call == <<pc, current, result, handles>>
daemon == <<stage, kind, published, readied, decision, cutoff>>
owner == <<launcher, disposition, uses>>
lock == <<dupState>>
names == <<install, staging, installed>>
events == <<timedOutLive, latePublished, attachedAfterLost, expiredBy,
            launchedWhileServing, failedFollowWhileServing, lostToRetained>>
vars == <<run, call, daemon, owner, lock, names, events>>
State == <<run, call, daemon, owner, lock, names>>

Faults == run = "faults"
Holders == {p \in Processes : stage[p] \in Held} \cup (IF dupState = "held" THEN {1} ELSE {})
Answer == published # 0 /\ stage[published] = "serving"
Late(p) == cutoff[p] # "none"

Init ==
    /\ run \in {"success", "faults"}
    /\ pc = [c \in Callers |-> "loop"]
    /\ current = [c \in Callers |-> 0]
    /\ result = [c \in Callers |-> 0] /\ handles = [c \in Callers |-> {}]
    /\ stage = [p \in Processes |-> "unused"] /\ kind = [p \in Processes |-> "none"]
    /\ published = 0 /\ readied = {} /\ decision = [p \in Processes |-> "none"]
    /\ cutoff = [p \in Processes |-> "none"]
    /\ launcher = [p \in Children |-> 0] /\ disposition = [p \in Children |-> "none"]
    /\ uses = [p \in Children |-> 0]
    /\ dupState = "none"
    /\ install = "none" /\ staging = FALSE /\ installed = FALSE
    /\ timedOutLive = {} /\ latePublished = {} /\ attachedAfterLost = {}
    /\ expiredBy = [p \in Processes |-> "none"]
    /\ launchedWhileServing = FALSE /\ failedFollowWhileServing = FALSE /\ lostToRetained = FALSE

Phase(p, s) == stage' = [stage EXCEPT ![p] = s]
Stop(p, k) == Phase(p, "exited") /\ kind' = [kind EXCEPT ![p] = k]
Free(p, k) == Phase(p, "released") /\ kind' = [kind EXCEPT ![p] = k]

Return(c, outcome, target) ==
    LET mine == {p \in Children : launcher[p] = c} IN
    /\ pc' = [pc EXCEPT ![c] = outcome]
    /\ result' = [result EXCEPT ![c] = target]
    /\ handles' = [handles EXCEPT ![c] = mine]
    /\ disposition' = [p \in Children |-> IF p \in mine THEN "returned" ELSE disposition[p]]
    /\ current' = [current EXCEPT ![c] = 0]
    /\ UNCHANGED <<run, daemon, launcher, uses, lock, names>>

Attach(c, p) ==
    /\ pc[c] = "loop" /\ published = p /\ stage[p] = "serving"
    /\ Return(c, "attached", p)
    /\ attachedAfterLost' =
        IF \E q \in Children : launcher[q] = c /\ kind[q] = "lost" /\ current[c] # q
        THEN attachedAfterLost \cup {c}
        ELSE attachedAfterLost
    /\ UNCHANGED <<timedOutLive, latePublished, expiredBy, launchedWhileServing,
                   failedFollowWhileServing, lostToRetained>>

Timeout(c) ==
    /\ Faults /\ pc[c] \notin Finished
    /\ Return(c, "failed", 0)
    /\ timedOutLive' = timedOutLive \cup
        {p \in Children : launcher[p] = c /\ stage[p] \in Running /\ p \notin readied}
    /\ UNCHANGED <<latePublished, attachedAfterLost, expiredBy, launchedWhileServing,
                   failedFollowWhileServing, lostToRetained>>

DialMissFollow(c) ==
    /\ pc[c] = "loop" /\ ~Answer /\ current[c] # 0
    /\ pc' = [pc EXCEPT ![c] = "follow"]
    /\ UNCHANGED <<run, current, result, handles, daemon, owner, lock, names, events>>

FollowContinue(c) ==
    /\ pc[c] = "follow" /\ Answer /\ current[c] # 0 /\ stage[current[c]] \in Running
    /\ pc' = [pc EXCEPT ![c] = "loop"]
    /\ UNCHANGED <<run, current, result, handles, daemon, owner, lock, names, events>>

Follow(c) ==
    /\ pc[c] = "follow" /\ current[c] # 0
    /\ LET p == current[c] IN
        /\ stage[p] = "exited"
        /\ IF kind[p] = "lost"
              THEN /\ current' = [current EXCEPT ![c] = 0]
                   /\ pc' = [pc EXCEPT ![c] = "loop"]
                   /\ UNCHANGED <<run, result, handles, daemon, owner, lock, names, events>>
              ELSE /\ Return(c, "failed", 0)
                   /\ failedFollowWhileServing' = (failedFollowWhileServing \/ Answer)
                   /\ UNCHANGED <<timedOutLive, latePublished, attachedAfterLost, expiredBy,
                                  launchedWhileServing, lostToRetained>>

ProbeFree(c) ==
    /\ pc[c] = "loop" /\ ~Answer /\ current[c] = 0 /\ Holders = {}
    /\ \E p \in Children : stage[p] = "unused"
    /\ pc' = [pc EXCEPT ![c] = "launch"]
    /\ UNCHANGED <<run, current, result, handles, daemon, owner, lock, names, events>>

Launch(c, p) ==
    /\ pc[c] = "launch" /\ current[c] = 0
    /\ stage[p] = "unused" /\ (p = 1 \/ stage[1] # "unused")
    /\ pc' = [pc EXCEPT ![c] = "loop"]
    /\ current' = [current EXCEPT ![c] = p]
    /\ Phase(p, "launched")
    /\ launcher' = [launcher EXCEPT ![p] = c]
    /\ disposition' = [disposition EXCEPT ![p] = "starter"]
    /\ launchedWhileServing' = (launchedWhileServing \/ Answer)
    /\ UNCHANGED <<run, result, handles, kind, published, readied, decision, cutoff, uses, lock, names,
                   timedOutLive, latePublished, attachedAfterLost, expiredBy,
                   failedFollowWhileServing, lostToRetained>>

Create ==
    /\ stage[External] = "launched" /\ install = "absent"
    /\ install' = "staged" /\ staging' = TRUE
    /\ UNCHANGED <<run, call, daemon, owner, lock, installed, events>>

Install ==
    /\ stage[External] = "launched" /\ install = "staged"
    /\ install' = "done" /\ installed' = TRUE /\ staging' = FALSE
    /\ UNCHANGED <<run, call, daemon, owner, lock, events>>

Claim(p) ==
    /\ stage[p] = "launched" /\ (p # External \/ install = "done")
    /\ installed' = TRUE /\ staging' = FALSE
    /\ IF Holders = {}
          THEN /\ Phase(p, "bound")
               /\ decision' = [decision EXCEPT ![p] = "pending"]
               /\ UNCHANGED <<kind, lostToRetained>>
          ELSE /\ Stop(p, "lost")
               /\ lostToRetained' = (lostToRetained \/ (dupState = "held" /\ stage[1] = "reaped"))
               /\ UNCHANGED decision
    /\ UNCHANGED <<run, call, published, readied, cutoff, owner, lock, install,
                   timedOutLive, latePublished, attachedAfterLost, expiredBy,
                   launchedWhileServing, failedFollowWhileServing>>

Dup ==
    /\ Faults /\ dupState = "none" /\ stage[1] = "bound"
    /\ dupState' = "held"
    /\ UNCHANGED <<run, call, daemon, owner, names, events>>

CloseDup ==
    /\ dupState = "held" /\ dupState' = "closed"
    /\ UNCHANGED <<run, call, daemon, owner, names, events>>

PassCutoff(p) ==
    /\ Faults /\ stage[p] \in {"bound", "stalled"} /\ decision[p] \in {"pending", "committed", "admitted"}
    /\ ~Late(p)
    /\ cutoff' = [cutoff EXCEPT ![p] = decision[p]]
    /\ UNCHANGED <<run, call, stage, kind, published, readied, decision, owner, lock, names, events>>

Commit(p) ==
    /\ stage[p] = "bound" /\ decision[p] = "pending"
    /\ decision' = [decision EXCEPT ![p] = "committed"]
    /\ UNCHANGED <<run, call, stage, kind, published, readied, cutoff, owner, lock, names, events>>

Admit(p) ==
    /\ stage[p] = "bound" /\ decision[p] = "committed" /\ ~Late(p)
    /\ decision' = [decision EXCEPT ![p] = "admitted"]
    /\ UNCHANGED <<run, call, stage, kind, published, readied, cutoff, owner, lock, names, events>>

LateExpire(p) ==
    /\ stage[p] = "bound" /\ decision[p] = "committed" /\ Late(p)
    /\ Stop(p, "deadline")
    /\ decision' = [decision EXCEPT ![p] = "expired"]
    /\ expiredBy' = [expiredBy EXCEPT ![p] = "late"]
    /\ UNCHANGED <<run, call, published, readied, cutoff, owner, lock, names,
                   timedOutLive, latePublished, attachedAfterLost,
                   launchedWhileServing, failedFollowWhileServing, lostToRetained>>

Publish(p) ==
    /\ stage[p] = "bound" /\ decision[p] = "admitted"
    /\ Phase(p, "serving") /\ published' = p /\ readied' = readied \cup {p}
    /\ decision' = [decision EXCEPT ![p] = "published"]
    /\ latePublished' = IF p \in timedOutLive THEN latePublished \cup {p} ELSE latePublished
    /\ UNCHANGED <<run, call, kind, cutoff, owner, lock, names,
                   timedOutLive, attachedAfterLost, expiredBy,
                   launchedWhileServing, failedFollowWhileServing, lostToRetained>>

PublishFail(p) ==
    /\ Faults /\ stage[p] = "bound" /\ decision[p] = "admitted"
    /\ Stop(p, "publish_fail")
    /\ decision' = [decision EXCEPT ![p] = "publish_failed"]
    /\ UNCHANGED <<run, call, published, readied, cutoff, owner, lock, names, events>>

Stall(p) ==
    /\ Faults /\ stage[p] = "bound" /\ decision[p] = "pending"
    /\ Phase(p, "stalled")
    /\ UNCHANGED <<run, call, kind, published, readied, decision, cutoff, owner, lock, names, events>>

Expire(p) ==
    /\ Faults /\ stage[p] \in {"bound", "stalled"} /\ decision[p] = "pending" /\ Late(p)
    /\ Stop(p, "deadline")
    /\ decision' = [decision EXCEPT ![p] = "expired"]
    /\ expiredBy' = [expiredBy EXCEPT ![p] = IF stage[p] = "stalled" THEN "stalled" ELSE "timer"]
    /\ UNCHANGED <<run, call, published, readied, cutoff, owner, lock, names,
                   timedOutLive, latePublished, attachedAfterLost,
                   launchedWhileServing, failedFollowWhileServing, lostToRetained>>

Abandon(p) ==
    /\ Faults /\ stage[p] = "bound" /\ decision[p] = "pending"
    /\ Free(p, "fail")
    /\ decision' = [decision EXCEPT ![p] = "abandoned"]
    /\ UNCHANGED <<run, call, published, readied, cutoff, owner, lock, names, events>>

Abort(p) ==
    /\ Faults /\ stage[p] \in {"launched", "bound", "stalled", "serving"} /\ Stop(p, "fail")
    /\ UNCHANGED <<run, call, published, readied, decision, cutoff, owner, lock, names, events>>

Drain(p) ==
    /\ Faults /\ stage[p] = "serving" /\ Phase(p, "drain")
    /\ published' = IF published = p THEN 0 ELSE published
    /\ UNCHANGED <<run, call, kind, readied, decision, cutoff, owner, lock, names, events>>

Close(p) ==
    /\ stage[p] = "drain" /\ Free(p, "ok")
    /\ UNCHANGED <<run, call, published, readied, decision, cutoff, owner, lock, names, events>>

Exit(p) ==
    /\ stage[p] = "released" /\ Phase(p, "exited")
    /\ UNCHANGED <<run, call, kind, published, readied, decision, cutoff, owner, lock, names, events>>

StartExternal ==
    /\ Faults /\ stage[External] = "unused" /\ Phase(External, "launched")
    /\ install' = IF installed THEN "done" ELSE "absent"
    /\ UNCHANGED <<run, call, kind, published, readied, decision, cutoff, owner, lock, staging, installed, events>>

Consume(p, s) ==
    /\ disposition' = [disposition EXCEPT ![p] = s]
    /\ uses' = [uses EXCEPT ![p] = uses[p] + 1]
    /\ UNCHANGED <<run, call, kind, published, readied, decision, cutoff, launcher, lock, names, events>>

Wait(p) ==
    /\ disposition[p] = "returned" /\ stage[p] = "exited"
    /\ Phase(p, "reaped") /\ Consume(p, "waited")

Release(p) ==
    /\ disposition[p] = "returned" /\ UNCHANGED stage /\ Consume(p, "released")

FairStep ==
    \/ \E c \in Callers : Timeout(c) \/ ProbeFree(c) \/ DialMissFollow(c) \/ FollowContinue(c) \/ Follow(c)
    \/ \E c \in Callers, p \in Children : Launch(c, p)
    \/ \E p \in Children : Wait(p) \/ Release(p)
    \/ \E c \in Callers, p \in Processes : Attach(c, p)
    \/ \E p \in Processes : Claim(p) \/ Commit(p) \/ Admit(p) \/ LateExpire(p) \/ Publish(p) \/ Close(p) \/ Exit(p)
    \/ Create \/ Install

FaultStep ==
    \/ StartExternal \/ Dup
    \/ \E p \in Processes : PassCutoff(p) \/ Stall(p) \/ Expire(p) \/ Abandon(p) \/ PublishFail(p) \/ Abort(p) \/ Drain(p)

Step == FairStep \/ FaultStep \/ CloseDup
Next == Step \/ UNCHANGED vars
Spec ==
    /\ Init
    /\ [][Next]_vars
    /\ WF_vars(FairStep)
    /\ WF_vars(CloseDup)
    /\ \A p \in Processes : WF_vars(PassCutoff(p))
    /\ \A p \in Processes : WF_vars(Expire(p))

TypeOK ==
    /\ run \in {"success", "faults"}
    /\ pc \in [Callers -> {"loop", "launch", "follow"} \cup Finished]
    /\ current \in [Callers -> 0..2]
    /\ result \in [Callers -> 0..3] /\ handles \in [Callers -> SUBSET Children]
    /\ stage \in [Processes -> Stages] /\ kind \in [Processes -> Kinds]
    /\ published \in 0..3 /\ readied \subseteq Processes /\ decision \in [Processes -> Decisions]
    /\ cutoff \in [Processes -> CutoffSeen]
    /\ launcher \in [Children -> 0..2] /\ disposition \in [Children -> Dispositions]
    /\ uses \in [Children -> 0..2]
    /\ dupState \in {"none", "held", "closed"}
    /\ install \in Installs /\ staging \in BOOLEAN /\ installed \in BOOLEAN

SingleHolder == Cardinality(Holders) <= 1
OnePublisher == Cardinality({p \in Processes : stage[p] = "serving"}) <= 1
AttachedPublished == \A c \in Callers : pc[c] = "attached" => result[c] \in readied
OwnedByStarter ==
    \A p \in Children :
        /\ disposition[p] = "starter" => launcher[p] \in Callers /\ pc[launcher[p]] \notin Finished
        /\ launcher[p] # 0 => disposition[p] # "none"
HandlesReturned ==
    \A c \in Callers : pc[c] \in Finished => handles[c] = {p \in Children : launcher[p] = c}
UsedOnce ==
    \A p \in Children : uses[p] = IF disposition[p] \in {"waited", "released"} THEN 1 ELSE 0
DecisionSound ==
    \A p \in Processes :
        /\ (p \in readied) = (decision[p] = "published")
        /\ (kind[p] = "deadline") = (decision[p] = "expired")
        /\ (kind[p] = "publish_fail") = (decision[p] = "publish_failed")
        /\ (decision[p] \in {"committed", "admitted"}) => (stage[p] \in {"bound", "exited", "reaped"})
        /\ (decision[p] = "published") => (stage[p] \in {"serving", "drain", "released", "exited", "reaped"})
        /\ (decision[p] \in {"expired", "publish_failed"}) => (stage[p] \in {"exited", "reaped"})
        /\ (decision[p] = "abandoned") => (stage[p] \in {"released", "exited", "reaped"})
NoPublishAfterCutoff == \A p \in Processes : decision[p] = "published" => cutoff[p] \in {"none", "admitted"}

DecisionStep ==
    \A p \in Processes :
        \/ decision'[p] = decision[p]
        \/ (decision[p] = "none" /\ decision'[p] = "pending")
        \/ (decision[p] = "pending" /\ decision'[p] \in {"committed", "abandoned"})
        \/ (decision[p] = "pending" /\ decision'[p] = "expired" /\ Late(p))
        \/ (decision[p] = "committed" /\ decision'[p] = "admitted" /\ ~Late(p))
        \/ (decision[p] = "committed" /\ decision'[p] = "expired" /\ Late(p))
        \/ (decision[p] = "admitted" /\ decision'[p] \in {"published", "publish_failed"})

DecisionTransition == [][DecisionStep]_vars

Reconciled ==
    [][\A p \in Processes : Claim(p) => (staging' => install' = "staged" /\ stage'[External] = "launched")]_vars

NoAttachToExpired ==
    \A c \in Callers : pc[c] = "attached" => kind[result[c]] # "deadline"
NoAttachToPublishFailed ==
    \A c \in Callers : pc[c] = "attached" => kind[result[c]] # "publish_fail"

Settled(p) == p \in readied \/ stage[p] \in {"exited", "reaped"}
Consumed(p) == disposition[p] \in {"waited", "released"}

Goal ==
    /\ \A c \in Callers : pc[c] \in Finished
    /\ (run = "success") => \A c \in Callers : pc[c] = "attached"
    /\ \A p \in Children : launcher[p] # 0 => Settled(p) /\ Consumed(p)

Stable ==
    [][\A c \in Callers, p \in Children :
        /\ pc[c] \in Finished => pc'[c] = pc[c]
        /\ launcher[p] # 0 => launcher'[p] = launcher[p]
        /\ Settled(p) => Settled(p)'
        /\ Consumed(p) => Consumed(p)']_vars

Converges == <>[]Goal

NoLaunch == \A p \in Children : launcher[p] = 0
NoAttach == \A c \in Callers : pc[c] # "attached"
NoFailureWithHandle == \A c \in Callers : pc[c] = "failed" => handles[c] = {}
NoRunningAtFailure == \A c \in Callers, p \in Children :
    pc[c] = "failed" /\ p \in handles[c] => stage[p] \notin Running
NoAttachAfterLost == attachedAfterLost = {}
NoExternalAttach == \A c \in Callers : result[c] # External
NoTwoGenerations == \A c \in Callers : ~(pc[c] = "attached" /\ handles[c] = Children)
NoWait == \A p \in Children : disposition[p] # "waited"
NoRelease == \A p \in Children : disposition[p] # "released"
NoLatePublish == latePublished = {}
NoExpire == \A p \in Processes : expiredBy[p] # "timer"
NoStalledExpire == \A p \in Processes : expiredBy[p] # "stalled"
NoPublishFail == \A p \in Processes : decision[p] # "publish_failed"
NoCommittedCrash == \A p \in Processes : ~(decision[p] = "committed" /\ stage[p] = "exited")
NoLateCommitExpire == \A p \in Processes : ~(expiredBy[p] = "late" /\ cutoff[p] = "committed")
NoCutoffBeforeCommit == \A p \in Processes : ~(expiredBy[p] = "late" /\ cutoff[p] = "pending")
NoCrossCutoffPublish == \A p \in Processes : ~(decision[p] = "published" /\ cutoff[p] = "admitted")
NoLateLaunchAfterPublish == ~launchedWhileServing
NoFollowFailWhileServing == ~failedFollowWhileServing
NoReclaimAfterDup == ~(lostToRetained /\ dupState = "closed" /\ \E q \in Processes : stage[q] = "serving")
NoReleasedSuccessor == ~\E p, q \in Processes : stage[p] = "released" /\ stage[q] = "serving"
NoOrphanAfterInstall == ~(staging /\ installed /\ stage[External] = "exited")
=============================================================================
