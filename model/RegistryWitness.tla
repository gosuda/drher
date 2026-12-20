---- MODULE RegistryWitness ----
EXTENDS Registry

ReachProofLimitsFull == ~(scenario = "limits" /\ timer.proof = ProofCount)

ReachDeadlineReleasesLink == ~(scenario = "limits" /\ timer.link /\ (timer.write = 1 \/ (~timer.pending /\ timer.idle = 1) \/ timer.age = 2))

ReachResumeReserveAvailable == ~(scenario = "reserve" /\ Known \in Registered /\ epoch[Known] < Epochs /\ gate.resume = "hello")

ReachRefusalOnlyAtCapacity == ~(refused # None)

ReachEveryKeyCanNegotiate == ~(\E k \in Keys : CanOffer(k) /\ ~(k \in Registered \/ Cardinality(Owned(k[1])) < Slots))

ReachIndependentAdmission == [][~(instance' = instance /\ \E p \in Persons : commands'.high[p] # commands.high[p])]_vars

ReachNoSeatBeforeWelcome == [][~(instance' = instance /\ commands'.wait \ commands.wait # {})]_vars

ReachCommandCannotTakeResumeSlot == [][~(scenario = "reserve" /\ commands' # commands /\ instance' = instance)]_vars

ReachResetOnRestart == [][~(instance' # instance)]_vars

ReachCommandRefusesOnlyAtLimit == [][~(instance' = instance /\ commands'.refused # 0 /\ commands'.refused \in commands.wait \ commands'.wait)]_vars

ReachTransientNeverResumes == [][~(instance' = instance /\ commands'.live \ commands.live # {})]_vars

ReachNoTransientRecordAfterClose == [][~(instance' = instance /\ release' = 0 /\ commands.live \ commands'.live # {})]_vars

ReachGrantLossReleasesPerson == [][~(release' # 0 /\ Cardinality(LiveFor(release')) >= 2)]_vars

ReachCommandEventuallyCloses == ~(scenario = "limits" /\ timer.link)

ReachStableResume == [][~(instance' = instance /\ Registered # {} /\ \E k \in Registered : epoch'[k] # epoch[k])]_vars

ReachOnlyMatchingEpochReplaced == [][~(instance' = instance /\ \E k \in Keys : epoch'[k] # epoch[k])]_vars
====
