---- MODULE ProtocolFaultyWitness ----
EXTENDS Protocol

ReachThreeStartsUndelivered == ~(Len(pipe[1]) = 3 /\ watch[1] = 1 /\ replica[1] = 0)

ReachBackpressure == ~(Len(pipe[1]) = Cap /\ flight[1] = {} /\ base[1] < revision)

ReachEarlyAckNamesFlight == [][~(base'[1] > base[1] /\ pipe[1] # <<>> /\ ~pipe[1][Len(pipe[1])].done)]_vars

ReachPatchOverUndeliveredFull ==
    [][~(overlap /\ pipe[1] # <<>> /\ Head(pipe[1]).from > 0 /\ Head(pipe[1]).done /\
         pipe'[1] = Tail(pipe[1]) /\ replica'[1] = Head(pipe[1]).target /\ intact'[1])]_vars

ReachInputBeforeDelivery == ~(typed[1] /\ 1 \notin fresh)

ReachCommitBeforeDelivery == ~(commit[1] /\ 1 \notin fresh)

ReachUngrantedInputBlocked == ~(typed[1] /\ ~grant[1] /\ ~commit[1])

ReachDuplicateFullAckInert == [][~(ready[1] /\ back[1] # <<>> /\ Head(back[1]).kind = "Ack" /\ Head(back[1]).from = 0 /\ ~MatchingDescriptor(Head(back[1])) /\ back'[1] = Tail(back[1]) /\ ready'[1])]_vars

ReachFatalLatchesBehindWriter == [][~(delayed # None /\ delayed' = None /\ MatchingFullReject(delayed) /\ end'[1] = "latched" /\ pipe[1] # <<>> /\ ~WriterIdle(1))]_vars

ReachFatalWaitsForFinish == [][~(end[1] = "latched" /\ pipe[1] # <<>> /\ ~WriterIdle(1) /\ pipe'[1] # pipe[1] /\ pipe'[1][Len(pipe'[1])].done /\ end'[1] = "latched")]_vars

ReachFatalReplyDelivered == ~(end[1] = "replied")

ReachFatalAborted == ~(end[1] = "aborted")

ReachZeroAcceptStart == ~(\E p \in Peers : pipe[p] # <<>> /\ ~pipe[p][Len(pipe[p])].done /\ flight[p] # {})

ReachHonestInputApplied == ~(\E p \in Honest : typed[p] /\ p \in fresh)

ReachFatalRejectConsumed == [][~(\E p \in Peers : back[p] # <<>> /\ MatchingFullReject(Head(back[p])) /\ back'[p] = Tail(back[p]) /\ end'[p] = "latched")]_vars
=============================================================================
