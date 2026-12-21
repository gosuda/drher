---- MODULE PromptsWitness ----
EXTENDS Prompts

ReachFirstProcessedPromptNotified == [][~(event' = "Process" /\ client.included /\ client.frame # Absent /\ rang')]_vars
ReachInterruptedRedelivery == [][~(event' = "Process" /\ recovery.phase = 3 /\ client.included /\
    recovery.lost # Absent /\ client.frame = recovery.lost /\ client.frame = client.confirmed /\ client.frame \in notified)]_vars
ReachConfirmationSurvivesInterruption == [][~(event' = "Interrupt" /\ client.frame = client.confirmed /\ client.frame # Absent)]_vars
ReachOmittedScope == [][~(event' = "Process" /\ ~client.included /\ client.confirmed # Absent)]_vars
ReachStatusCannotAuthorizeReply == ~(slot.owner = "terminal" /\ slot.label = "blocked")
ReachAuthenticationExactlyChannel == ~(slot.owner = "channel" /\ slot.completion # 0)
ReachReplacedNeverPublished == [][~(Publication /\ hidden # {})]_vars
ReachPublicationProgress == ~(client.included /\ Survives /\ ~cool)
ReachTerminalDoesNotChangeReport == [][~(slot.owner = "channel" /\ event' = "Terminal" /\ approved /\ Live /\ slot.prompt # 0)]_vars
ReachOnlyLaunchedProgramReports == [][~(event' = "Update" /\ attempt'.label = "blocked" /\ attempt'.question[2] = 1 /\
    attempt'.sender # Launched /\ attempt'.sender.number = Launched.number /\ attempt'.run = slot.run /\ slot.active /\
    slot.label = "working" /\ UNCHANGED slot)]_vars
ReachUnavailableChannel == [][~(event' = "Start" /\ attempt'.sender = Launched /\ approved /\ ~channel /\ Live /\ slot.run = 0)]_vars
ReachChannelEndClearsAuthority == [][~(event' = "EOF" /\ slot.structured /\ response = "pending" /\ Live')]_vars
ReachUnpublishedChannelEnd == [][~(event' = "EOF" /\ slot.structured /\ ~slot.published /\ Live')]_vars
ReachStartIsExclusiveOpen == [][~(event' = "Start" /\ attempt'.sender = Launched /\ channel /\ Live /\ slot.active)]_vars
ReachStartIsExclusiveAfterSeen == [][~(event' = "Start" /\ attempt'.sender = Launched /\ channel /\ slot.run = 1 /\ slot.completion # 0 /\ slot.seen # {})]_vars
ReachActivationFencesInput == [][~(event' = "Input" /\ Live /\ slot.structured /\ ~slot.published)]_vars
ReachInputCommitChecked == [][~(event' = "Commit" /\ input = "pending" /\ Live /\ slot.structured /\ ~slot.published /\ input' = "refused")]_vars
ReachInputWritten == [][~(event' = "Commit" /\ input' = "written")]_vars
ReachReplyNeedsPublication == [][~(request = NoAnswer /\ request' # NoAnswer)]_vars
ReachReplyRefusedBeforePublication == [][~(event' = "Reply" /\ answer'.pair = Current(slot) /\ answer'.kind = 1 /\ answer'.action = 0 /\ slot.question[2] = 1 /\ slot.structured /\ ~slot.published /\ ~parked /\ Live /\ response' = "StaleReply")]_vars
ReachNewestUnpublishedWins == [][~(test = "reports" /\ Survives /\ Current(slot') # Current(slot) /\ slot'.prompt # 0)]_vars
ReachPublicationSpacing == [][~(event' = "Tree" /\ Publication /\ test = "delivery" /\ slot.prompt = 2 /\
    client.confirmed = <<slot.run, 1>> /\ client'.frame = Current(slot))]_vars
ReachTimerOnly == [][~(~cool /\ cool' /\ Survives)]_vars
ReachTreeCarriesCurrent == [][~(Eligible /\ event' = "Tree" /\ test = "delivery" /\ client'.frame # Absent)]_vars
ReachAdmissionChecksCurrentPromptAdmit == [][~(event' = "Reply" /\ request' # NoAnswer)]_vars
ReachAdmissionChecksCurrentPromptRefuse == [][~(event' = "Reply" /\ answer'.pair = Current(slot) /\ answer'.kind = 1 /\ answer'.action = 1 /\ ~parked /\ Live /\ slot.structured /\ slot.published /\ request' = NoAnswer)]_vars
ReachRunNotReused == [][~(test = "commands" /\ channel /\ slot.owner = "none" /\ slot.run = 1 /\ event' = "Start" /\ slot'.run = 2)]_vars
ReachStaleRunDoesNotUpdate == [][~(event' = "Update" /\ attempt'.sender = Launched /\ attempt'.run # slot.run /\ slot.active)]_vars
ReachStaleClearIgnored == [][~(event' = "Clear" /\ attempt'.sender = Launched /\ attempt'.run # slot.run /\ slot.owner = "channel" /\ Live)]_vars
ReachFreshPrompt == [][~(slot.prompt = 0 /\ slot.lastPrompt > 0 /\ slot'.prompt # 0 /\ slot'.run = slot.run)]_vars
ReachDuplicateCompletionStable == [][~(slot.completion # 0 /\ slot.seen # {} /\ event' = "Update" /\ attempt'.label = "done" /\
    attempt'.sender = Launched /\ attempt'.run = slot.run /\ UNCHANGED <<slot.completion, slot.seen>>)]_vars
ReachSeenDoesNotRetireCompletion == [][~(event' = "Seen" /\ slot.completion # 0 /\ slot'.seen # slot.seen)]_vars
ReachReplyExactlyOnceDelivered == [][~(request # NoAnswer /\ request' = NoAnswer /\ response' = "OK")]_vars
ReachReplyExactlyOnceStale == [][~(request # NoAnswer /\ request' = NoAnswer /\ response = "StaleReply" /\ response' = "StaleReply")]_vars
ReachReplyLossIsPermanent == [][~(request # NoAnswer /\ request' # NoAnswer /\ response = "Denied" /\ parked /\ ~parked')]_vars
ReachReplyChecksParkAndExit == [][~(request # NoAnswer /\ response = "pending" /\ ~Live')]_vars
ReachConfirmationReplacesScope == [][~(event' = "Process" /\ client.included /\ client.frame = Absent /\ client.confirmed # Absent)]_vars
ReachStatusExitPermanent == [][~(~Live /\ event' = "Start")]_vars
ReachAcceptedPromptIsNewest == [][~(event' = "Update" /\ attempt'.label = "blocked" /\ attempt'.sender = Launched /\
    attempt'.run = slot.run /\ slot.active /\ Survives /\ attempt'.question[1] = slot.question[1] /\ attempt'.question[2] # slot.question[2])]_vars
ReachRepeatedPrompt == [][~(event' = "Update" /\ attempt'.label = "blocked" /\ attempt'.sender = Launched /\
    attempt'.run = slot.run /\ slot.active /\ slot.published /\ attempt'.question = slot.question)]_vars
ReachNewPromptUnpublished == [][~(slot'.prompt # 0 /\ Current(slot') # Current(slot) /\ slot.published)]_vars
ReachMatchingClearWithdraws == [][~(event' = "Clear" /\ attempt'.sender = Launched /\ attempt'.run = slot.run /\
    slot.active /\ slot.published /\ response = "pending" /\ request.pair = Current(slot) /\ response' = "StaleReply")]_vars
ReachRefusedAfterClear == [][~(event' = "Answer" /\ channel /\ Live /\ slot.owner = "none" /\
    slot.run = request.pair[1] /\ response = "StaleReply" /\ response' = "StaleReply" /\ UNCHANGED delivered)]_vars
ReachApprove == [][~(event' = "Answer" /\ request.kind = 2 /\ request.action = 1 /\ ~request.body /\ response' = "OK")]_vars
ReachDeny == [][~(event' = "Answer" /\ request.kind = 2 /\ request.action = 2 /\ ~request.body /\ response' = "OK")]_vars
ReachMaskOnlyReplacement == [][~(event' = "Answer" /\ response = "StaleReply" /\ request.action = 1 /\ ~request.body /\
    request.prompt = <<1,2,6>> /\ request.pair = <<1,1>> /\ slot.question = <<1,2,4>> /\ Current(slot) = <<1,2>> /\
    slot.published /\ response' = "StaleReply" /\ UNCHANGED delivered)]_vars
ReachForbiddenDecision == [][~(event' = "Reply" /\ slot.question = <<1,2,4>> /\ slot.published /\ answer'.pair = Current(slot) /\
    answer'.kind = 2 /\ answer'.action = 1 /\ ~answer'.body /\ response' = "StaleReply")]_vars
ReachInvalidDecisionText == [][~(event' = "Reply" /\ slot.published /\ slot.question = <<1,2,6>> /\ answer'.pair = Current(slot) /\
    answer'.kind = 2 /\ answer'.action = 1 /\ answer'.body /\ request' = NoAnswer /\ response' = "Invalid")]_vars
ReachAnswerRemainsBound == [][~(event' = "Update" /\ request.prompt = <<1,2,6>> /\ request.action = 1 /\ response = "pending" /\
    slot'.question = <<1,2,2>> /\ response' = "StaleReply" /\ UNCHANGED request)]_vars
ReachStillAllowedButReplaced == [][~(event' = "Answer" /\ request.prompt = <<1,2,6>> /\ request.action = 1 /\ request.pair = <<1,1>> /\
    slot.published /\ slot.question = <<1,2,2>> /\ Current(slot) = <<1,2>> /\ response' = "StaleReply" /\ UNCHANGED delivered)]_vars
ReachDeliveryAfterStaleClear == [][~(mark = "stale" /\ event' = "Answer" /\ slot.run = 2 /\ response' = "OK" /\
    \E d \in delivered' : d.pair = request.pair)]_vars
ReachOnlyFirstStartsCooldown == [][~(cool /\ ~cool' /\ event' = "Tree" /\ Publication)]_vars
ReachRediscloseAndReplace == [][~(mark = "replaced" /\ event' = "Tree" /\ slot.prompt = 2 /\ client'.frame = <<1,2>> /\ Publication)]_vars
ReachSuccessfulAnswerWorks == [][~(event' = "Answer" /\ request.kind = 2 /\ request.action = 1 /\ response' = "OK" /\ slot'.label = "working" /\ slot'.active)]_vars
ReachEofAfterCommittedReply == [][~(event' = "EOF" /\ response = "OK" /\ slot.owner = "channel" /\ slot.label = "working" /\
    slot'.owner = "none" /\ slot'.label = "unknown" /\ response' = "OK" /\ delivered # {})]_vars
ReachDenyOnMaskSix == [][~(event' = "Answer" /\ request.prompt = <<1,2,6>> /\ request.kind = 2 /\ request.action = 2 /\ ~request.body /\
    response' = "OK" /\ [pair |-> request.pair, kind |-> 2, action |-> 2, body |-> FALSE] \in delivered')]_vars
ReachInvalidDenialText == [][~(event' = "Reply" /\ slot.published /\ slot.question = <<1,2,6>> /\ attempt'.run = slot.run /\
    attempt'.serial = slot.prompt /\ attempt'.kind = 2 /\ attempt'.action = 2 /\ attempt'.body /\
    request' = NoAnswer /\ response' = "Invalid")]_vars
ReachDoneWithdrawsPending == [][~(event' = "Update" /\ attempt'.label = "done" /\ attempt'.sender = Launched /\ slot.active /\
    slot.published /\ response = "pending" /\ request.pair = Current(slot) /\ ~slot'.active /\ slot'.completion = 1 /\ response' = "StaleReply")]_vars
ReachWorkingWithdrawsPending == [][~(event' = "Update" /\ attempt'.sender = Launched /\ slot.active /\ slot.published /\ response = "pending" /\ request.pair = Current(slot) /\ attempt'.run = slot.run /\ attempt'.label = "working" /\ response' = "StaleReply")]_vars
ReachExitResolvesPendingInput == [][~(event' = "Exit" /\ input = "pending" /\ input' = "refused" /\ response' = "Exited")]_vars
ReachClearAfterOkPreserves == [][~(event' = "Clear" /\ response = "OK" /\ response' = "OK")]_vars
ReachRefusedAfterDone == [][~(event' = "Answer" /\ slot.owner = "channel" /\ ~slot.active /\ slot.completion = 1 /\
    slot.run = request.pair[1] /\ response = "StaleReply" /\ response' = "StaleReply" /\ UNCHANGED delivered)]_vars
ReachSecondPromptRingsOnProcess == [][~(event' = "Process" /\ client.included /\ client.confirmed = <<1, 1>> /\
    client.frame = <<1, 2>> /\ <<1, 2>> \notin notified /\ rang' /\ client'.confirmed = <<1, 2>> /\ <<1, 2>> \in notified')]_vars
====
