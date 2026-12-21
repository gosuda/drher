---- MODULE LeaseWitness ----
EXTENDS Lease

ReachLiveOnly == ~(~Live)

ReachExitDuringPark == ~(phase.parked /\ ~phase.exited)

ReachExitedAcquire == ~(\E p \in online \cap authorized : phase.exited /\ ~phase.parked /\ result[p] = "None" /\ token[p] < TokenLimit)

ReachParkedAcquire == ~(\E p \in online \cap authorized : phase.parked /\ result[p] = "None" /\ token[p] < TokenLimit)

ReachReauthorizationEnabled == ~(Peers \ authorized # {})

ReachNoIdleWait == ~(waiting # {})

ReachExitPermanent == [][~(phase.exited)]_vars

ReachFreshAcquireRequired == [][~((holders' \cup waiting') \ (holders \cup waiting) # {})]_vars

ReachReauthorizationPreservesDelivery == [][~(authorized' \ authorized # {})]_vars

ReachPendingResult == [][~((waiting \ (waiting' \cup holders')) \cap online' # {})]_vars

ReachStartedWithRight == [][~(\E p \in Peers : result[p] # "Started" /\ result'[p] = "Started")]_vars

ReachGrantEnd == [][~((holders \ holders') \cap online' # {})]_vars

ReachPreserveObligation == [][~(\E p \in online \cap online' : result[p] # "None")]_vars

ReachOrderedDelivery == [][~(sent' # NoFrame)]_vars

ReachResponsiveWriter == ~(\E p \in Peers : result[p] \in Pending)

ReachAdmissionOrder == [][~(\E p \in Peers : token'[p] > token[p] /\ holders # {} /\ Live)]_vars

ReachGrantInOrder == [][~(waiting # {} /\ holders' # holders /\ Live')]_vars

ReachCancelPreservesOrder == [][~(Live' /\ waiting \ waiting' # {} /\ holders' = holders)]_vars

ReachSizeRequiresLease == [][~(wide' # wide)]_vars

ReachStaleEpochIgnored == [][~(submitted' # None /\ submitted'.epoch # epoch[submitted'.peer])]_vars

ReachLeaseHandoff == ~(Len(queue) >= 2)

ReachResizeBeforeHeld == [][~(wide' # wide /\ result[submitted'.peer] = "Started")]_vars

ReachAcquireWhileNoticeInWriter == ~(\E p \in Peers : writer[p] = "final" /\ result[p] = "Unsent" /\ p \in holders)

ReachStartWaitsForFinalFinish == [][~(\E p \in Peers : writer[p] = "final" /\ result[p] = "Unsent" /\ sent'.op = "FinishFinal" /\ sent'.peer = p /\ writer'[p] = "idle")]_vars
====
