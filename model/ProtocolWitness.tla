---- MODULE ProtocolWitness ----
EXTENDS Protocol

ReachTransmittedBase == ~(\E p \in Peers : \E f \in flight[p] : f.from # 0)

ReachTransmittedBaseFallback == ~(\E p \in Peers : \E f \in flight[p] : f.from = 0 /\ base[p] > 0)

ReachAppliedWidth == ~(\E p \in Peers : replica[p] \in {f.target : f \in flight[p]})

ReachFreshSubscription == ~(\E p \in Honest : p \notin fresh /\ replica[p] # 0)

ReachMismatchedAnswerInert == [][~(delayed # None /\ delayed' = None /\ ~MatchingDescriptor(delayed))]_vars

ReachRejectReturnsCredit == [][~(\E p \in Peers : back[p] # <<>> /\ back'[p] = Tail(back[p]) /\ Head(back[p]).kind = "Reject" /\ Head(back[p]).from > 0 /\ MatchingDescriptor(Head(back[p])) /\ watch'[p] = watch[p] /\ p \in online')]_vars

ReachStaleEpochIgnored == [][~(delayed # None /\ delayed' = None /\ (delayed.peer \notin online \/ delayed.epoch # epoch[delayed.peer]))]_vars

ReachStaleWatchIgnored == [][~(delayed # None /\ delayed' = None /\ delayed.peer \in online /\ delayed.epoch = epoch[delayed.peer] /\ delayed.watch # watch[delayed.peer])]_vars

ReachFreshOnResume == [][~(online' \ online # {})]_vars

ReachPatchOnCorrectBase == [][~(\E p \in Honest : base'[p] > base[p] /\ base[p] > 0)]_vars

ReachWrongBaseNeedsFull == [][~(\E p \in (online \cap online') \cap Honest : watch'[p] = watch[p] /\ flight[p] # {} /\ flight'[p] = {} /\ replica[p] \notin {f.target : f \in flight[p]})]_vars

ReachCreditAfterApply == [][~(\E p \in Honest : base'[p] > base[p])]_vars

ReachAckReturnsCredit == [][~(\E p \in online \cap online' : back[p] # <<>> /\ back'[p] = Tail(back[p]) /\ Head(back[p]).kind = "Ack" /\ MatchingDescriptor(Head(back[p])) /\ watch'[p] = watch[p])]_vars

ReachFullAppliesWithoutBase == [][~(\E p \in Peers : pipe[p] # <<>> /\ pipe'[p] = Tail(pipe[p]) /\ p \in online' /\ watch'[p] = watch[p] /\ Head(pipe[p]).from = 0 /\ base[p] > 0)]_vars

ReachCurrentUntilChange == [][~(\E p \in online \cap online' : Current(p) /\ watch[p] = watch'[p] /\ revision' = revision)]_vars

ReachResponsiveConverges == ~(\E p \in Honest : p \in online /\ ~Current(p))

ReachWatchRecovery == ~(\E p \in online : watch[p] = 0)

ReachCreditReturned == ~(\E p \in Honest : replica[p] \in {f.target : f \in flight[p]} /\ watch[p] # 0)

ReachZeroAcceptStart == ~(\E p \in Peers : pipe[p] # <<>> /\ ~pipe[p][Len(pipe[p])].done /\ flight[p] # {})

ReachCancelKeepsWriter == ~(watch[1] = 0 /\ pipe[1] # <<>> /\ ~WriterIdle(1) /\ 1 \in online /\ flight[1] = {})

ReachObsoleteDiscarded == [][~(watch[1] = 2 /\ pipe[1] # <<>> /\ Head(pipe[1]).watch = 1 /\ Head(pipe[1]).done /\ pipe'[1] = Tail(pipe[1]) /\ UNCHANGED <<replica, width, fresh, back>>)]_vars

ReachReadinessOnFullAck == [][~(back[1] # <<>> /\ Head(back[1]).kind = "Ack" /\ Head(back[1]).from = 0 /\ MatchingDescriptor(Head(back[1])) /\ back'[1] = Tail(back[1]) /\ ~ready[1] /\ ready'[1])]_vars

ReachFatalLatched == [][~(delayed # None /\ delayed' = None /\ MatchingFullReject(delayed) /\ end'[1] = "latched" /\ 1 \in online')]_vars
ReachFatalRejectConsumed == [][~(\E p \in Peers : back[p] # <<>> /\ MatchingFullReject(Head(back[p])) /\ back'[p] = Tail(back[p]) /\ end'[p] = "latched")]_vars

ReachFatalReplyDelivered == ~(end[1] = "replied")

ReachFatalAborted == ~(end[1] = "aborted")

ReachCommitWithGrant == ~(commit[1])

ReachHonestInputApplied == ~(\E p \in Honest : typed[p] /\ p \in fresh)
====
