---- MODULE WriterWitness ----
EXTENDS Writer

ReachWriteOrder == ~(items = <<"paste", "reply">> /\ stream = <<1,1,2,2>>)
ReachWholeItems == ~(items = <<"paste", "reply">> /\ stream = <<1>> /\ queue = <<1,2>>)
ReachPartialReply == ~(items = <<"reply">> /\ stream = <<1>> /\ HeadID = 1)
ReachNothingLost == ~(writer = "open" /\ Len(queue) = MaxItems)
ReachReplyBacklogBounded == ~(ReplyBytes = Bound /\ phase = "blocked" /\ drained)
ReachOnlyNewestDropped == [][~(ReplyBytes = Bound - 1 /\ phase = "blocked" /\ count' > count /\ items' = <<"paste", "reply", "reply">>)]_vars
ReachWriterProgress == ~(phase = "resumed" /\ count = 1 /\ items = <<"paste", "reply", "reply">> /\ stream = <<1,1,2,2>>)
ReachOutputIndependent == [][~(phase = "blocked" /\ ReplyBytes = Bound /\ Output)]_vars
ReachFullAcceptsQuery == [][~(ReplyBytes = Bound /\ Enter("short") /\ count' > count)]_vars
ReachCommitUsesCurrentSize == ~(narrow /\ 1 \in empty /\ items = <<"pointer", "reply">> /\ stream = <<2,2>>)
ReachBlockedCancellation == [][~(phase = "blocked" /\ HeadID = 1 /\ Cancel(1) /\ HeadID' = 2)]_vars
ReachSkippedNeverWritten == ~(1 \in canceled /\ items = <<"paste", "pointer">> /\ stream = <<2>>)
ReachExitDiscardsPartial == [][~(HeadID = 1 /\ Written(1) = 1 /\ queue = <<1,2>> /\ Close("exit"))]_vars
ReachClosurePermanent == [][~(writer = "failure" /\ child /\ FinalQuery)]_vars
ReachFinalDrain == [][~(writer = "exit" /\ ~child /\ FinalQuery)]_vars
ReachConfirmationOrder == ~(items = <<"paste","reply","pointer">> /\ confirmed = {1,3})
ReachConfirmationProgress == ~(items = <<"paste","pointer">> /\ Committed = {1,2} /\ confirmed = {})
ReachExactFitAfterPartial == [][~(items = <<"reply">> /\ stream = <<1>> /\ items' = <<"reply","reply">> /\ queue' = <<1,2>> /\ count' = 0)]_vars
ReachPasteAfterResize == ~(items = <<"pointer","paste">> /\ narrow /\ phase = "resumed" /\ empty = {1} /\ stream = <<2,2>>)
ReachClosedEmptyAttempt == [][~(writer = "failure" /\ child /\ late' = <<"empty","Failed">>)]_vars
ReachClosedPasteAttempt == [][~(writer = "failure" /\ child /\ late' = <<"paste","Failed">>)]_vars
ReachAfterExitAttempt == [][~(writer = "exit" /\ late' = <<"empty","Exited">>)]_vars
ReachDrainProgress == ~(writer = "exit" /\ ~drained /\ stream = <<1>>)
ReachExitAfterFailure == [][~(writer = "failure" /\ child /\ ~child' /\ ~drained')]_vars
ReachExitedAfterFailureInput == [][~(writer = "failure" /\ ~child /\ drained /\ late' = <<"empty","Exited">>)]_vars
ReachExitIsFinal == [][~(~child /\ FinalQuery)]_vars
ReachBlockedReplyBeforeEmpty == ~(phase = "blocked" /\ narrow /\ items = <<"pointer","reply","pointer">> /\ empty = {1} /\ queue = <<2,3>> /\ stream = <<>>)
ReachReplyThenEmpty == [][~(items = <<"pointer","reply","pointer">> /\ phase = "resumed" /\ stream = <<2,2>> /\ empty = {1} /\ empty' = {1,3})]_vars
ReachNonEntryKeepsDrops == [][~(items = <<"short">> /\ queue = <<1>> /\ stream = <<>> /\ writer' = "exit" /\ UNCHANGED <<drops, count>>)]_vars
ReachFailureDispositionsPreserved ==
    ~(items = <<"paste", "pointer">> /\ stream = <<1>> /\ writer = "failure" /\ ~child /\ 1 \in confirmed /\ closedRes[1] = "none" /\ closedRes[2] = "Failed")
ReachExitDispositions ==
    ~(items = <<"paste", "pointer">> /\ stream = <<1>> /\ writer = "exit" /\ 1 \in confirmed /\ closedRes[1] = "none" /\ closedRes[2] = "Exited")
ReachNonemptyFailurePreservesChild ==
    [][~(writer = "open" /\ queue # <<>> /\ items[1] = "paste" /\ writer' = "failure" /\ child')]_vars
ReachNonemptyFailureLateInput ==
    [][~(writer = "failure" /\ child /\ closedRes[1] = "Failed" /\ late' = <<"empty", "Failed">>)]_vars
ReachEmptyCommitWhileBlocked ==
    [][~(phase = "blocked" /\ narrow /\ HeadID = 1 /\ empty' = empty \cup {1} /\ UNCHANGED stream)]_vars
====
