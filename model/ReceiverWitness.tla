---- MODULE ReceiverWitness ----
EXTENDS Receiver

ReachHeldBadLengthAbortsWelcome == ~(arrival = 0 /\ welcome = 1 /\ received = 4 /\ length = 0 /\ cause = "silent" /\ state = "closed" /\ trace = <<>>)
ReachHeldByteAdmitted == ~(arrival = 0 /\ state = "admitted" /\ trace = <<answer, "Input">>)
ReachAckThenInput == ~(state = "admitted" /\ received = 102 /\ trace = <<"Ack", "Input">>)
ReachRejectThenInput == ~(state = "admitted" /\ received = 102 /\ trace = <<"Reject", "Input">>)
ReachTimeoutCloses == ~(cause = "timeout" /\ timer = 2 /\ state = "closed" /\ trace = <<>>)
ReachReceiveProgress == ~(state = "checking" /\ elapsed = 1)
ReachHeaderEndsReceipt == ~(length = 25 /\ received = 24 /\ state = "stopped" /\ latched = "Unsupported")
ReachFatalReplyDelivered == ~(cause = "failure" /\ state = "closed" /\ trace = <<"Unsupported">>)
ReachTimeoutAfterAnswerProcessed == [][~(state = "ready" /\ received = 57 /\ timer = 1 /\ Tick /\ cause' = "timeout" /\ trace' = <<answer>>)]_vars
ReachEofAfterCompleteCommand == [][~(state = "admitted" /\ received = 103 /\ Eof /\ cause' = "eof" /\ trace' = <<answer, "Input">> /\ bytes' = 0)]_vars
ReachBackpressure == ~(state = "checking" /\ bytes = FrameLimit + ReadBuffer)
ReachDeadlineAfterProgress == ~(progress = 1 /\ elapsed = 2 /\ received = 24 /\ cause = "timeout" /\ state = "closed")
ReachAnswerConservesInput == [][~(state = "checking" /\ received = 102 /\ state' = "ready" /\ bytes' = 46 /\ consumed' = 56)]_vars
ReachIdleDoesNotAdmit == ~(state = "ready" /\ received = 56 /\ consumed = 56 /\ bytes = 0)
ReachFragment == ~(state = "ready" /\ received = 57 /\ consumed = 56 /\ bytes = 1)
ReachInputProgress == [][~(state = "ready" /\ received = 102 /\ state' = "admitted" /\ bytes' = 0)]_vars
ReachFatalWaitsBehindTree == [][~(wframe = "tree" /\ latched # "none" /\ ~replied /\ wframe' = "none" /\ UNCHANGED <<state, latched, cause>>)]_vars
ReachFatalWaitsBehindWelcome == [][~(wframe = "welcome" /\ latched' = "Unsupported")]_vars
ReachFatalReplyAfterTree == [][~(wframe = "none" /\ latched # "none" /\ wframe' = "failure")]_vars
ReachEofAbortsFatal == [][~(wframe # "none" /\ latched # "none" /\ ~replied /\ Eof /\ cause' = "eof" /\ trace' = trace)]_vars
ReachWriteErrorAbortsFatal == [][~(wframe = "tree" /\ latched # "none" /\ WriteError /\ cause' = "write" /\ trace' = <<>>)]_vars
ReachStallAbortsFatal == [][~(wframe = "tree" /\ latched # "none" /\ stall = 1 /\ Tick /\ cause' = "stall" /\ trace' = <<>>)]_vars
ReachClockFrozenAfterFatal == [][~(latched # "none" /\ timer = 1 /\ Tick /\ UNCHANGED <<timer, cause>>)]_vars
ReachFatalJustBeforeDeadline == ~(cause = "failure" /\ timer = 1 /\ state = "closed")
ReachHeldByteTimesOut == [][~(arrival = 0 /\ welcome = 1 /\ state = "empty" /\ received = 1 /\ timer = 1 /\ Tick /\ cause' = "timeout")]_vars
ReachStallClosesWriter == ~(cause = "stall" /\ latched = "none" /\ state = "closed")
ReachSilentCloseAfterWelcomeFinish == [][~(wframe = "welcome" /\ welcome = 1 /\ state = "empty" /\ received = 4 /\ length' = 0 /\ JudgeLength /\ cause' = "silent")]_vars
ReachJudgeLengthWithWelcomeWriter == [][~(wframe = "welcome" /\ welcome = 1 /\ state = "empty" /\ received = 4 /\ JudgeLength)]_vars
ReachAdmitWhileWriterBusy == [][~(state = "ready" /\ bytes = 46 /\ wframe = "tree" /\ AdmitInput /\ state' = "admitted")]_vars
ReachStartTreeWithPartialInput == [][~(state = "ready" /\ bytes = 1 /\ wframe = "none" /\ wframe' = "tree")]_vars
ReachEofBeforeWelcomeFinishes == [][~(wframe = "welcome" /\ Eof /\ cause' = "eof" /\ trace' = <<>>)]_vars

ReachReversedWelcomes == [][~(owner = 2 /\ att[2].clientPhase = "installed" /\ att[1].epoch = 1 /\ att[2].epoch = 2 /\ att[1].clientPhase = "waiting" /\ att'[1].clientPhase = "arrived")]_vars
ReachLateArrivalDiscarded == [][~(owner = 2 /\ att[1].clientPhase = "arrived" /\ att[1].epoch = 1 /\ att'[1].clientPhase = "discarded" /\ UNCHANGED <<owner, maxEpoch>>)]_vars
ReachIncreasingReconnect == [][~(state = "reconnect" /\ owner = 1 /\ owner' = 2 /\ att[1].inst = 1 /\ att[2].inst = 1 /\ att[2].epoch > att[1].epoch)]_vars
ReachLostWelcomeGap == ~(state = "reconnect" /\ att[1].clientPhase = "lost" /\ att[1].epoch = 1 /\ att[2].clientPhase = "installed" /\ att[2].epoch = 2)
ReachCommitOnDiscarded == ~(state = "reconnect" /\ att[1].committed /\ att[1].clientPhase = "discarded" /\ owner = 2 /\ att[2].clientPhase = "installed")
ReachRestartEpochOne == ~(instance = 2 /\ owner # 0 /\ att[owner].helloInst = 2 /\ currentInst = 2 /\ maxEpoch = 1)
ReachRestartRetiresPendingHello == [][~(instance = 1 /\ att[1].hostPhase = "hello" /\ instance' = 2 /\ att'[1].hostPhase = "retired")]_vars
ReachRestartRetiresStarted == [][~(instance = 1 /\ att[1].hostPhase = "started" /\ instance' = 2 /\ att'[1].hostPhase = "retired")]_vars
ReachSameStampFirstInstance == [][~(state = "reconnect" /\ att[1].stamp = 0 /\ att[2].stamp = 0 /\ att[1].inst = 1 /\ att[2].inst = 1 /\ att[1].epoch = 1 /\ att[2].epoch = 2 /\ owner = 1 /\ att[2].clientPhase = "discarded" /\ source' = 2 /\ UNCHANGED applied)]_vars
ReachUnknownOldInstance == [][~(state = "reconnect" /\ att[1].stamp = 0 /\ att[2].stamp = 0 /\ att[1].inst = 1 /\ att[2].inst = 2 /\ owner = 2 /\ att[1].clientPhase = "discarded" /\ source' = 1 /\ UNCHANGED applied)]_vars
ReachReplacedBufferedTree == [][~(state = "reconnect" /\ owner = 1 /\ buffered = {1} /\ owner' = 2 /\ buffered' = {2})]_vars
ReachDiscardedTree == [][~(state = "reconnect" /\ owner = 2 /\ att[1].clientPhase = "discarded" /\ source' = 1 /\ UNCHANGED applied)]_vars
ReachReconfirmedTree == [][~(state = "reconnect" /\ att[2].stamp = 1 /\ owner = 2 /\ source' = 2 /\ applied' = Append(applied, 2))]_vars
====
