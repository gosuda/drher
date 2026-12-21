---- MODULE IngressWitness ----
EXTENDS Ingress

ReachResultFollowsPrefixVersion == ~(kind = "hello" /\ outcome = "Version")

ReachResultFollowsPrefixWelcome == ~(kind = "hello" /\ args = <<<<1,1>>,70,0,TRUE,TRUE,Persistent>> /\ outcome = "Welcome")
ReachLegalWelcome == ~(kind = "hello" /\ args = <<<<1,256>>,76,0,TRUE,TRUE,Persistent>> /\ outcome = "Welcome")
ReachPolicyBeforeCapacity == ~(kind = "hello" /\ args = <<<<1,1>>,70,0,FALSE,FALSE,Persistent>> /\ outcome = "Denied")
ReachBadHeaderBeforeVersion == ~(kind = "hello" /\ args = <<<<2,2>>,70,7,TRUE,TRUE,Persistent>> /\ outcome = "Invalid")

ReachResultFollowsPrefixShortBody == ~(kind = "hello" /\ args[2] = 69 /\ args[1] = <<1, 1>>)

ReachScopeErrorPrecedesLookup == ~(kind = "open" /\ args = <<TRUE, TRUE, "parked">>)

ReachEventResultFollowsEncoder == ~(kind = "event" /\ args = <<TRUE, TRUE, 0>>)

ReachRectUsesFixedDomainOverflow == ~(kind = "rect" /\ args = <<MaxRect, 2>>)

ReachRectUsesFixedDomainLastCell == ~(kind = "rect" /\ outcome = "OK" /\ args[1] + args[2] - 1 = MaxRect)

ReachKeyAdmissionMalformed == ~(kind = "key" /\ outcome = "Malformed")

ReachKeyAdmissionReleaseText == ~(kind = "key" /\ args.text = "a" /\ args.action = 0 /\ args.consumed = {} /\ args.key = "KeyA" /\ args.unshifted = 97 /\ args.mods = {})

ReachKeyAdmissionComposing == ~(kind = "key" /\ args.composing /\ outcome = "OK")

ReachEveryReferenceTupleAdmittedNone == ~(kind = "pointer" /\ args.action = 0 /\ args.button = 0 /\ outcome = "OK")

ReachEveryReferenceTupleAdmittedOffGrid == ~(kind = "pointer" /\ args.x.v = -1 /\ outcome = "OK")

ReachHeldStateWheel == ~(kind = "pointers" /\ args[1] = <<1, 0, 5>>)

ReachHeldStateAfterUpdate == ~(kind = "pointers" /\ args = <<<<1,0,2>>, <<1,0,3>>, <<1,1,3>>>> /\ outcome[1][1] = {2})
ReachPeerCleanup == ~(kind = "pointers" /\ args = <<<<1,0,2>>, <<2,0,2>>, <<1,3,0>>>> /\ outcome[1][1] = {} /\ outcome[1][2] = {2})

ReachEventResultRefusal == ~(kind = "event" /\ args = <<FALSE, TRUE, 2>>)

ReachEventResultNotReady == ~(kind = "event" /\ args = <<TRUE, FALSE, 2>>)

ReachOptionsOnMacOS == ~(kind = "options" /\ args[1] = "macos")

ReachCommitExcludesKey == ~(kind = "ime" /\ args = <<TRUE,TRUE,3,3>> /\ outcome = <<"Commit">>)
ReachOversizeCommit == ~(kind = "ime" /\ args = <<TRUE,TRUE,3,1>> /\ outcome = <<>>)
ReachIllegalCommit == ~(kind = "ime" /\ args = <<TRUE,FALSE,1,3>> /\ outcome = <<>>)
ReachUndefinedSelection == ~(kind = "features" /\ args = <<{0},{0}>> /\ outcome = <<{},FALSE>>)

ReachCommandStream == ~(kind = "hello" /\ args[2] = 70 /\ args[6].mode = 1 /\ args[6].zero /\ outcome = "Welcome")
ReachWrongCommandToken == ~(kind = "hello" /\ args = <<<<1,1>>,70,0,TRUE,TRUE,[Persistent EXCEPT !.mode = 1]>> /\ outcome = "Invalid")
ReachBlankPersistent == ~(kind = "hello" /\ args = <<<<1,1>>,70,0,TRUE,TRUE,[Persistent EXCEPT !.zero = TRUE]>> /\ outcome = "Invalid")
ReachNonemptySection == ~(kind = "hello" /\ args[2] = 77 /\ args[6].tag = 2 /\ outcome = "Welcome")
ReachBadSectionLength == ~(kind = "hello" /\ args = <<<<1,1>>,77,0,TRUE,TRUE,[Persistent EXCEPT !.declared = 2]>> /\ outcome = "Invalid")
ReachUnrequestedSection == ~(kind = "hello" /\ args = <<<<1,1>>,77,0,TRUE,TRUE,[Persistent EXCEPT !.tag = 2, !.declared = 1]>> /\ outcome = "Invalid")

ReachUnidentified == ~(kind = "key" /\ args = [action |-> 1, key |-> "Unidentified", mods |-> {}, consumed |-> {}, composing |-> FALSE, text |-> "a", unshifted |-> 0] /\ outcome = "OK")
ReachWrongCase == ~(kind = "key" /\ args = [action |-> 1, key |-> "keya", mods |-> {}, consumed |-> {}, composing |-> FALSE, text |-> "a", unshifted |-> 0] /\ outcome = "Invalid")
ReachTwoSections == ~(kind = "hello" /\ args[1] = <<1,256>> /\ args[2] = 82 /\ outcome = "Welcome")
ReachPayloadThenSection == ~(kind = "hello" /\ args[1] = <<1,256>> /\ args[2] = 83 /\ outcome = "Welcome")
ReachDuplicateTags == ~(kind = "hello" /\ args = <<<<1,256>>,82,0,TRUE,TRUE,[Persistent EXCEPT !.second = 1]>> /\ outcome = "Invalid")
ReachReverseTags == ~(kind = "hello" /\ args = <<<<1,256>>,82,0,TRUE,TRUE,[Persistent EXCEPT !.tag = 2, !.second = 1]>> /\ outcome = "Invalid")

ReachOptionalCapExact == ~(kind = "hello" /\ args[1] = <<1,256>> /\ args[2] = 4166 /\ args[4] /\ args[5] /\ outcome = "Welcome")
ReachOptionalCapOverflow == ~(kind = "hello" /\ args[1] = <<1,256>> /\ args[2] = 4167 /\ args[4] /\ args[5] /\ outcome = "Invalid")
ReachVersionBeforeOptionalCap == ~(kind = "hello" /\ args[1] = <<2,2>> /\ args[2] = 4167 /\ args[4] /\ args[5] /\ outcome = "Version")
ReachFirstFrameFailureSilentClose == ~(kind = "firstop" /\ args[2] = 3 /\ args[3] = 0 /\ outcome = "Close")
ReachFirstFrameWrongOpInvalid == ~(kind = "firstop" /\ args[2] = 2 /\ args[3] = 0 /\ outcome = "Invalid")
ReachFirstCommandTwoInvalid == ~(kind = "reqorder" /\ args = <<0, 2>> /\ outcome = "Invalid")
ReachCommandGapInvalid == ~(kind = "reqorder" /\ args = <<1, 3>> /\ outcome = "Invalid")
ReachFirstCommandOneOK == ~(kind = "reqorder" /\ args = <<0, 1>> /\ outcome = "OK")
ReachObsoleteMalformedTargetZero == ~(kind = "credit" /\ args = <<TRUE, 1, 1, 0>> /\ outcome = "Invalid")
ReachObsoleteValidIgnored == ~(kind = "credit" /\ args = <<TRUE, 1, 1, 1>> /\ outcome = "Ignore")
ReachVersionTwoOp30Invalid == ~(kind = "clienthdr" /\ args = <<TRUE, 2, 30, "zero", FALSE>> /\ outcome = "Invalid")
ReachVersionOneBadPictureClose == ~(kind = "clienthdr" /\ args = <<TRUE, 1, 30, "zero", FALSE>> /\ outcome = "Close")
ReachVersionTwoFailureClose == ~(kind = "clienthdr" /\ args = <<TRUE, 2, 3, "outstanding", TRUE>> /\ outcome = "Close")
ReachUnassignedOp16Unsupported == ~(kind = "clienthdr" /\ args = <<TRUE, 1, 16, "zero", TRUE>> /\ outcome = "Unsupported")
ReachNumberedFailureKeepsStream == ~(kind = "clienthdr" /\ args = <<TRUE, 1, 3, "outstanding", TRUE>> /\ outcome = "Accept")
ReachFatalFailureCloses == ~(kind = "clienthdr" /\ args = <<TRUE, 1, 3, "zero", TRUE>> /\ outcome = "Close")
ReachUnexpectedFailureCloses == ~(kind = "clienthdr" /\ args = <<TRUE, 1, 3, "unknown", TRUE>> /\ outcome = "Close")
ReachMalformedNumberedFailureCloses == ~(kind = "clienthdr" /\ args = <<TRUE, 1, 3, "outstanding", FALSE>> /\ outcome = "Close")
ReachVersionAtByte44Prefix == ~(kind = "prefix" /\ args = <<70, 44, <<2, 2>>, <<>>>> /\ outcome = "Version")
ReachCommonVersionWaitsAt44 == ~(kind = "prefix" /\ args = <<70, 44, <<1, 1>>, <<>>>> /\ outcome = "Wait")
ReachPrefixLengthNeedsFourBytes == ~(kind = "prefix" /\ args = <<23, 3, <<1, 1>>, <<>>>> /\ outcome = "Wait")
ReachPrefixBadLengthAtFourBytes == ~(kind = "prefix" /\ args = <<23, 4, <<1, 1>>, <<>>>> /\ outcome = "Close")
ReachPrefixOversizeInvalid == ~(kind = "prefix" /\ args = <<4167, 44, <<1, 1>>, <<>>>> /\ outcome = "Invalid")
ReachTailOneInvalidAt44 == ~(kind = "prefix" /\ args = <<71, 44, <<1, 1>>, <<1>>>> /\ outcome = "Invalid")
ReachVersionBeforeTailInvalid == ~(kind = "prefix" /\ args = <<71, 44, <<2, 2>>, <<1>>>> /\ outcome = "Version")
ReachTailTwoInvalidAt76 == ~(kind = "prefix" /\ args = <<77, 76, <<1, 1>>, <<1, 0, 2, 0, 0, 0>>>> /\ outcome = "Invalid")
ReachTailControlWaitsAt76 == ~(kind = "prefix" /\ args = <<77, 76, <<1, 1>>, <<1, 0, 1, 0, 0, 0>>>> /\ outcome = "Wait")
ReachTailRemainderInvalidAt76 == ~(kind = "prefix" /\ args = <<80, 76, <<1, 1>>, <<1, 0, 1, 0, 0, 0>>>> /\ outcome = "Invalid")
ReachSectionRangeInvalidAt76 == ~(kind = "prefix" /\ args = <<77, 76, <<1, 1>>, <<2, 0, 0, 0, 0, 0>>>> /\ outcome = "Invalid")
ReachSectionZeroInvalidAt76 == ~(kind = "prefix" /\ args = <<76, 76, <<1, 1>>, <<0, 0, 0, 0, 0, 0>>>> /\ outcome = "Invalid")
ReachSecondSectionOverflowInvalidAt83 == ~(kind = "prefix" /\ args = <<85, 83, <<1, 2>>, <<1, 0, 1, 0, 0, 0, 42, 2, 0, 3, 0, 0, 0>>>> /\ outcome = "Invalid")
ReachSecondSectionOrderingInvalidAt83 == ~(kind = "prefix" /\ args = <<83, 83, <<1, 2>>, <<1, 0, 1, 0, 0, 0, 42, 1, 0, 0, 0, 0, 0>>>> /\ outcome = "Invalid")
ReachTokenPeerConflictDiscard == ~(kind = "install0" /\ args = <<1, 2, 2>> /\ outcome = <<"Discard", BoundPeer, MaxEpoch>>)
ReachNewTokenExistingPeerDiscard == ~(kind = "install0" /\ args = <<3, 2, 2>> /\ outcome = <<"Discard", BoundPeer, MaxEpoch>>)
ReachPersistentResumeInstall == ~(kind = "install0" /\ args = <<1, 1, 2>> /\ outcome[1] = "Install")
ReachDuplicateMode1Discard == ~(kind = "install1" /\ args = <<{17}, 17, 1>> /\ outcome = <<"Discard", {17}>>)
ReachOutOfOrderMode1Install == ~(kind = "install1" /\ args = <<{18}, 17, 1>> /\ outcome = <<"Install", {17, 18}>>)

====
