------------------------------ MODULE Ingress ------------------------------
EXTENDS Integers, Sequences

Ranges == {<<0,1>>, <<1,0>>, <<1,1>>, <<1,256>>, <<2,2>>, <<256,256>>}
Lengths == {43, 44, 69, 70, 73, 76}
Statuses == {"active", "parked", "absent"}
CONSTANT MaxRect
RectSamples == {-1, 0, 1, 2, MaxRect - 1, MaxRect, MaxRect + 1}
KeyNames == {"KeyA", "Unidentified", "keya", "Bogus"}
Canonical == {"KeyA", "Unidentified"}
ModSets == {{}, {0}, {4}, {10}}
Consumed == {{}, {0}, {2}, {10}}
Texts == {"", "a", "control"}
Scalars == {0, 97, 1072, 55296, 1114112}
Positions == {[finite |-> FALSE, v |-> 0]} \cup
             {[finite |-> TRUE, v |-> n] : n \in {-65536, -65535, -1, 0, 1024, 65535, 65536}}
Peers == {1, 2}
Moves == (Peers \X {0,1} \X {2,3}) \cup (Peers \X {3} \X {0}) \cup
         {<<1,0,5>>, <<1,2,2>>, <<1,0,0>>, <<1,1,0>>}
Systems == {"linux", "macos", "windows"}
PaneModes == {"default", "application"}
ReqClasses == {"zero", "outstanding", "unknown"}
VARIABLES kind, args, outcome
vars == <<kind, args, outcome>>
Init == kind = "initial" /\ args = <<>> /\ outcome = <<>>

U16(n) == <<n % 256, n \div 256>>
U32(n) == <<n % 256, (n \div 256) % 256, (n \div 65536) % 256, n \div 16777216>>
HeaderOp(n, op) == U32(n) \o <<0,0>> \o U16(op) \o <<0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0>>
Header(n) == HeaderOp(n, 1)
Token == <<1,44,0,1,0,0,1,0,0,0,0,0,0,0,0,0>>
Limits == <<0,0,32,0, 1,0, 1,0, 1, 0,0, 1,0,0,0, 1,0>>
HeaderFaults == {1, 5, 7, 9, 17}
Faults == HeaderFaults \cup {0, 55, 70, 71}
Persistent == [mode |-> 0, zero |-> FALSE, tag |-> 1, declared |-> 0, second |-> 0]
OfferSamples == {<<n, Persistent>> : n \in Lengths} \cup
    {<<70, [Persistent EXCEPT !.mode = m, !.zero = z]>> : m \in 0..2, z \in BOOLEAN} \cup
    {<<77, [Persistent EXCEPT !.tag = t, !.declared = d]>> : t \in 1..2, d \in 0..2} \cup
    {<<82 + d, [Persistent EXCEPT !.tag = t, !.declared = d, !.second = u]>> : t, u \in 1..2, d \in 0..1}
CapSamples == {<<4166, [Persistent EXCEPT !.second = 2]>>, <<4167, [Persistent EXCEPT !.second = 2]>>}
ZeroTail(k) == [i \in 1..k |-> 0]
FailureFirstFrame ==
    HeaderOp(53, 3) \o <<3,0,23,0,0,0,84,104,101,32,109,101,115,115,97,103,101,32,105,115,32,105,110,118,97,108,105,100,46>>
FirstOpSamples == {<<53, 3, 0>>, <<53, 3, 5>>, <<53, 3, 9>>, <<70, 2, 0>>}
FirstFrameBytes(sample) ==
    LET base == IF sample[2] = 3 THEN FailureFirstFrame
                ELSE HeaderOp(70, sample[2]) \o ZeroTail(46)
        fault == sample[3]
    IN IF fault = 0 THEN base ELSE [base EXCEPT ![fault] = IF @ = 0 THEN 1 ELSE 0]

PrefixSamples == {
    <<23, 3, <<1,1>>, <<>>>>, <<23, 4, <<1,1>>, <<>>>>, <<70, 3, <<2,2>>, <<>>>>, <<70, 24, <<2,2>>, <<>>>>,
    <<43, 24, <<2,2>>, <<>>>>, <<70, 44, <<2,2>>, <<>>>>, <<70, 44, <<1,1>>, <<>>>>,
    <<70, 44, <<0,1>>, <<>>>>, <<69, 44, <<1,1>>, <<>>>>, <<70, 45, <<2,2>>, <<>>>>,
    <<4167, 44, <<1,1>>, <<>>>>, <<71,44,<<1,1>>,<<1>>>>, <<71,44,<<2,2>>,<<1>>>>,
    <<77,76,<<1,1>>,<<1,0,2,0,0,0>>>>, <<77,76,<<1,1>>,<<1,0,1,0,0,0>>>>,
    <<80,76,<<1,1>>,<<1,0,1,0,0,0>>>>, <<77,76,<<1,1>>,<<2,0,0,0,0,0>>>>,
    <<76,76,<<1,1>>,<<0,0,0,0,0,0>>>>, <<85,83,<<1,2>>,<<1,0,1,0,0,0,42,2,0,3,0,0,0>>>>,
    <<83,83,<<1,2>>,<<1,0,1,0,0,0,42,1,0,0,0,0,0>>>>}
PrefixBytes(sample) ==
    LET decl == sample[1]
        avail == sample[2]
        iv == sample[3]
        sec == sample[4]
        full == Header(decl) \o ZeroTail(16) \o U16(iv[1]) \o U16(iv[2]) \o
                <<1,0,0,0,0,0,0,0>> \o Limits \o <<1>> \o sec
    IN SubSeq(full, 1, avail)

HelloBytes(interval, sample, fault) ==
    LET n == sample[1]
        o == sample[2]
        token == IF o.zero THEN [i \in 1..16 |-> 0] ELSE Token
        first == U16(o.tag) \o U16(o.declared) \o <<0,0>>
        payload == IF n \in {77,83} THEN <<42>> ELSE <<>>
        capLen == n - 82
        section == IF n >= 4166
                   THEN <<1,0,0,0,0,0,2,0>> \o U32(capLen) \o ZeroTail(capLen)
                   ELSE first \o payload \o (IF o.second = 0 THEN <<>> ELSE U16(o.second) \o <<0,0,0,0>>)
        body == Header(n) \o token \o U16(interval[1]) \o U16(interval[2]) \o
                <<1,0,0,0,0,0,0,0>> \o Limits \o <<o.mode>> \o section
        data == SubSeq(body, 1, n)
    IN IF fault = 0 \/ fault > n THEN data ELSE [data EXCEPT ![fault] = IF @ = 0 THEN 1 ELSE 0]

Read16(data, at) == data[at] + 256 * data[at+1]
Read32(data, at) == Read16(data, at) + 65536 * Read16(data, at+2)
RECURSIVE TailWalk(_, _, _, _, _)
TailWalk(data, at, prior, versions, declared) ==
    IF at = declared + 1 THEN "Valid"
    ELSE IF declared - at + 1 \in 1..5 THEN "Invalid"
    ELSE IF Len(data) < at + 5 THEN "Wait"
    ELSE LET tag == Read16(data, at)
             size == Read32(data, at + 2)
         IN IF tag = 0 \/ tag \notin versions \/ tag <= prior \/ size > declared - at - 5 THEN "Invalid"
            ELSE TailWalk(data, at + 6 + size, tag, versions, declared)

NegotiateBody(data, declared, versions, policy, capacity) ==
    IF TailWalk(data, 71, 0, versions, declared) # "Valid" THEN "Invalid"
    ELSE IF data[70] > 1 \/ ((data[70] = 1) # (\A i \in 25..40 : data[i] = 0)) THEN "Invalid"
    ELSE IF ~policy THEN "Denied"
    ELSE IF Read32(data, 53) < 2097152 \/ ~capacity THEN "Limit"
    ELSE "Welcome"

NegotiateLength(data, declared, versions, policy, capacity) ==
    (* The known aggregate excess is checked after version selection and before waiting for the body. *)
    IF declared < 70 \/ declared - 70 > 4096 \/ declared - 70 \in 1..5 THEN "Invalid"
    ELSE IF Len(data) < declared /\ TailWalk(data, 71, 0, versions, declared) = "Invalid" THEN "Invalid"
    ELSE IF Len(data) < declared THEN "Wait"
    ELSE NegotiateBody(data, declared, versions, policy, capacity)

NegotiateVersion(data, declared, policy, capacity) ==
    LET low == Read16(data, 41)
        high == Read16(data, 43)
    IN IF low = 0 \/ high < low THEN "Invalid"
       ELSE IF low > 1 THEN "Version"
       ELSE NegotiateLength(data, declared, low..high, policy, capacity)

NegotiateHeader(data, declared, policy, capacity) ==
    IF Read16(data, 7) = 3 THEN "Close"
    ELSE IF Read16(data, 7) # 1 \/ \E i \in {5,6} \cup 9..24 : data[i] # 0 THEN "Invalid"
    ELSE IF declared < 44 THEN "Invalid"
    ELSE IF Len(data) < 44 THEN "Wait"
    ELSE NegotiateVersion(data, declared, policy, capacity)

Negotiate(data, policy, capacity) ==
    LET avail == Len(data)
        declared == IF avail >= 4 THEN Read32(data, 1) ELSE 0
    IN IF avail < 4 THEN "Wait"
       ELSE IF declared < 24 \/ declared > 8192 \/ avail > declared THEN "Close"
       ELSE IF avail < 24 THEN "Wait"
       ELSE NegotiateHeader(data, declared, policy, capacity)

Open(authorized, foreign, status) ==
    IF ~authorized THEN <<"Denied", FALSE>>
    ELSE IF foreign THEN <<"Invalid", FALSE>>
    ELSE IF status = "parked" THEN <<"Denied", TRUE>> ELSE <<"OK", TRUE>>

Encode(valid, ready, bytes) ==
    IF ~ready THEN <<"NotReady", 0>> ELSE IF ~valid THEN <<"Invalid", 0>> ELSE <<"OK", bytes>>

Rect(origin, extent) ==
    IF origin \in 1..MaxRect /\ extent \in 1..MaxRect /\ origin <= MaxRect - extent + 1
    THEN "OK" ELSE "Invalid"

KeyTextAdmit(e) ==
    IF e.text = "control" \/ ~(e.consumed \subseteq e.mods) THEN "Invalid"
    ELSE IF e.text # "" /\ (e.action = 0 \/ e.composing) THEN "Invalid"
    ELSE "OK"

KeyAdmit(e) ==
    IF \E b \in e.mods \cup e.consumed : b >= 10 THEN "Malformed"
    ELSE IF e.action > 2 \/ e.key \notin Canonical THEN "Invalid"
    ELSE IF e.unshifted \in 55296..57343 \/ e.unshifted > 1114111 THEN "Invalid"
    ELSE KeyTextAdmit(e)

InRange(pos) == pos.finite /\ pos.v >= -65535 /\ pos.v <= 65535
PointerAdmit(e) ==
    IF \E b \in e.mods : b >= 10 THEN "Malformed"
    ELSE IF e.action > 2 \/ e.button > 12 THEN "Invalid"
    ELSE IF ~InRange(e.x) \/ ~InRange(e.y) THEN "Invalid" ELSE "OK"

Held(set, move) ==
    LET peer == move[1]
        button == move[3]
    IN IF move[2] = 3 THEN [set EXCEPT ![peer] = {}]
       ELSE IF button = 0 \/ button \in 5..8 THEN set
       ELSE IF move[2] = 0 THEN [set EXCEPT ![peer] = @ \cup {button}]
       ELSE IF move[2] = 1 THEN [set EXCEPT ![peer] = @ \ {button}] ELSE set

PointerSequence(first, second, third) ==
    LET held == Held(Held(Held([p \in Peers |-> {}], first), second), third)
    IN <<held, UNION {held[p] : p \in Peers} # {}>>

Options(system, modes) ==
    [macosOptionAsAlt |-> FALSE, win32Input |-> FALSE, darwinBranches |-> FALSE, pane |-> modes]

ClientText(ime, legal, size, limit) ==
    IF ~ime THEN <<"Key">> ELSE IF legal /\ size <= limit THEN <<"Commit">> ELSE <<>>
Offer(offer, selected) ==
    LET defined == {}
    IN <<offer \cap defined, selected \subseteq offer /\ selected \subseteq defined>>

RequestOrder(last, req) ==
    IF req = 0 \/ req # last + 1 THEN "Invalid" ELSE "OK"

CreditValidate(obsolete, pane, watch, target) ==
    IF pane = 0 \/ watch = 0 \/ target = 0 THEN "Invalid"
    ELSE IF obsolete THEN "Ignore" ELSE "Match"

ClientRecord(op, reqClass, validRecord) ==
    IF op = 4 THEN IF reqClass = "outstanding" /\ validRecord THEN "Accept" ELSE "Close"
    ELSE IF op = 30 THEN IF reqClass = "zero" /\ validRecord THEN "Accept" ELSE "Close"
    ELSE "Invalid"

ClientHeader(sameEpoch, version, op, reqClass, validRecord) ==
    IF ~sameEpoch THEN "Skip"
    ELSE IF op = 3 THEN
        IF version = 1 /\ reqClass = "outstanding" /\ validRecord THEN "Accept" ELSE "Close"
    ELSE IF version # 1 THEN "Invalid"
    ELSE IF op \in {16, 37} THEN "Unsupported"
    ELSE ClientRecord(op, reqClass, validRecord)

BoundPeer == [t \in 1..3 |-> IF t <= 2 THEN t ELSE 0]
BoundToken == [p \in 1..3 |-> IF p <= 2 THEN p ELSE 0]
MaxEpoch == [p \in 1..3 |-> IF p <= 2 THEN 1 ELSE 0]
InstallPersistent(tok, peer, ep) ==
    IF BoundPeer[tok] # 0 /\ BoundPeer[tok] # peer THEN <<"Discard", BoundPeer, MaxEpoch>>
    ELSE IF BoundToken[peer] # 0 /\ BoundToken[peer] # tok THEN <<"Discard", BoundPeer, MaxEpoch>>
    ELSE IF ep <= MaxEpoch[peer] THEN <<"Discard", BoundPeer, MaxEpoch>>
    ELSE <<"Install", [BoundPeer EXCEPT ![tok] = peer], [MaxEpoch EXCEPT ![peer] = ep]>>

InstallCommand(active, peer, ep) ==
    IF peer < 17 \/ ep # 1 THEN <<"Close", active>>
    ELSE IF peer \in active THEN <<"Discard", active>>
    ELSE <<"Install", active \cup {peer}>>

Next ==
    /\ kind = "initial"
    /\ \/ \E interval \in Ranges, sample \in OfferSamples, policy, capacity \in BOOLEAN :
              \E fault \in IF sample[2] = Persistent THEN Faults ELSE {0} :
                  kind' = "hello" /\ args' = <<interval, sample[1], fault, policy, capacity, sample[2]>> /\
                  outcome' = Negotiate(HelloBytes(interval, sample, fault), policy, capacity)
       \/ \E interval \in {<<1,256>>, <<2,2>>}, sample \in CapSamples, policy, capacity \in BOOLEAN :
              kind' = "hello" /\ args' = <<interval, sample[1], 0, policy, capacity, sample[2]>> /\
              outcome' = Negotiate(HelloBytes(interval, sample, 0), policy, capacity)
       \/ \E sample \in PrefixSamples :
              kind' = "prefix" /\ args' = sample /\
              outcome' = Negotiate(PrefixBytes(sample), TRUE, TRUE)
       \/ \E sample \in FirstOpSamples, policy, capacity \in BOOLEAN :
              kind' = "firstop" /\ args' = <<sample[1], sample[2], sample[3], policy, capacity>> /\
              outcome' = Negotiate(FirstFrameBytes(sample), policy, capacity)
       \/ \E allowed, foreign \in BOOLEAN, status \in Statuses :
              kind' = "open" /\ args' = <<allowed, foreign, status>> /\ outcome' = Open(allowed, foreign, status)
       \/ \E valid, ready \in BOOLEAN, bytes \in {0, 2} :
              kind' = "event" /\ args' = <<valid, ready, bytes>> /\ outcome' = Encode(valid, ready, bytes)
       \/ \E action \in 0..3, name \in KeyNames, mods \in ModSets, consumed \in Consumed,
             composing \in BOOLEAN, text \in Texts, unshifted \in Scalars :
              LET e == [action |-> action, key |-> name, mods |-> mods, consumed |-> consumed,
                        composing |-> composing, text |-> text, unshifted |-> unshifted]
              IN kind' = "key" /\ args' = e /\ outcome' = KeyAdmit(e)
       \/ \E action \in 0..3, button \in {0, 1, 5, 12, 13}, mods \in {{}, {0}, {10}}, x, y \in Positions :
              LET e == [action |-> action, button |-> button, mods |-> mods, x |-> x, y |-> y]
              IN kind' = "pointer" /\ args' = e /\ outcome' = PointerAdmit(e)
       \/ \E first, second, third \in Moves :
              kind' = "pointers" /\ args' = <<first, second, third>> /\ outcome' = PointerSequence(first, second, third)
       \/ \E system \in Systems, modes \in PaneModes :
              kind' = "options" /\ args' = <<system, modes>> /\ outcome' = Options(system, modes)
       \/ \E ime, legal \in BOOLEAN, n, limit \in {1,3} :
              kind' = "ime" /\ args' = <<ime, legal, n, limit>> /\ outcome' = ClientText(ime,legal,n,limit)
       \/ \E offer, selected \in SUBSET {0,1} :
              kind' = "features" /\ args' = <<offer, selected>> /\ outcome' = Offer(offer, selected)
       \/ \E origin, extent \in RectSamples :
              kind' = "rect" /\ args' = <<origin, extent>> /\ outcome' = Rect(origin, extent)
       \/ \E last \in 0..2, req \in 0..4 :
              kind' = "reqorder" /\ args' = <<last, req>> /\ outcome' = RequestOrder(last, req)
       \/ \E obsolete \in BOOLEAN, pane, watch, target \in {0, 1} :
              kind' = "credit" /\ args' = <<obsolete, pane, watch, target>> /\
              outcome' = CreditValidate(obsolete, pane, watch, target)
       \/ \E sameEpoch \in BOOLEAN, version \in {1, 2}, op \in {3, 4, 16, 30, 37},
             reqClass \in ReqClasses, validRecord \in BOOLEAN :
              kind' = "clienthdr" /\ args' = <<sameEpoch, version, op, reqClass, validRecord>> /\
              outcome' = ClientHeader(sameEpoch, version, op, reqClass, validRecord)
       \/ \E tok \in 1..3, peer \in 1..3, ep \in 1..2 :
              kind' = "install0" /\ args' = <<tok, peer, ep>> /\
              outcome' = InstallPersistent(tok, peer, ep)
       \/ \E active \in {{}, {17}, {18}}, peer \in {16, 17, 18}, ep \in {1, 2} :
              kind' = "install1" /\ args' = <<active, peer, ep>> /\
              outcome' = InstallCommand(active, peer, ep)
Spec == Init /\ [][Next \/ UNCHANGED vars]_vars

ExpectedHelloBody(n, fault, validSection, validMode) ==
    IF n - 70 > 4096 \/ ~validSection \/ ~validMode \/ fault = 70 \/ (n > 70 /\ fault = 71) THEN "Invalid"
    ELSE IF ~args[4] THEN "Denied"
    ELSE IF fault = 55 \/ ~args[5] THEN "Limit" ELSE "Welcome"

ResultFollowsPrefix ==
    kind = "hello" =>
        LET n == args[2]
            fault == args[3]
            offer == args[6]
            validMode == <<offer.mode, offer.zero>> \in {<<0,FALSE>>, <<1,TRUE>>}
            validSection == n \in {70,76} \/
                (n = 77 /\ offer.declared = 1 /\ (offer.tag = 1 \/ args[1] = <<1,256>>)) \/
                (n \in {82,83} /\ args[1] = <<1,256>> /\ <<offer.tag,offer.second>> = <<1,2>>) \/
                (n = 4166 /\ args[1] = <<1,256>> /\ <<offer.tag,offer.second>> = <<1,2>>)
        IN outcome = IF fault = 1 THEN "Close"
                     ELSE IF fault \in {5,7,9,17} \/ n = 43 \/ args[1] \in {<<0,1>>, <<1,0>>} THEN "Invalid"
                     ELSE IF args[1] \in {<<2,2>>, <<256,256>>} THEN "Version"
                     ELSE ExpectedHelloBody(n, fault, validSection, validMode)

PrefixDecisionOrder ==
    kind = "prefix" =>
        /\ (outcome = "Wait") = (args \in {
                <<23, 3, <<1,1>>, <<>>>>,
                <<70, 3, <<2,2>>, <<>>>>,
                <<70, 24, <<2,2>>, <<>>>>,
                <<70, 44, <<1,1>>, <<>>>>,
                <<77,76,<<1,1>>,<<1,0,1,0,0,0>>>>})
        /\ (outcome = "Close") = (args \in {<<23, 4, <<1,1>>, <<>>>>})
        /\ (outcome = "Version") = (args \in {
                <<70, 44, <<2,2>>, <<>>>>,
                <<70, 45, <<2,2>>, <<>>>>,
                <<71,44,<<2,2>>,<<1>>>>})
        /\ (outcome = "Invalid") = (args \in {
                <<43, 24, <<2,2>>, <<>>>>,
                <<70, 44, <<0,1>>, <<>>>>,
                <<69, 44, <<1,1>>, <<>>>>,
                <<4167, 44, <<1,1>>, <<>>>>,
                <<71,44,<<1,1>>,<<1>>>>,
                <<77,76,<<1,1>>,<<1,0,2,0,0,0>>>>,
                <<80,76,<<1,1>>,<<1,0,1,0,0,0>>>>,
                <<77,76,<<1,1>>,<<2,0,0,0,0,0>>>>,
                <<76,76,<<1,1>>,<<0,0,0,0,0,0>>>>,
                <<85,83,<<1,2>>,<<1,0,1,0,0,0,42,2,0,3,0,0,0>>>>,
                <<83,83,<<1,2>>,<<1,0,1,0,0,0,42,1,0,0,0,0,0>>>>})

FirstOpRule ==
    kind = "firstop" => outcome = IF args[2] = 3 THEN "Close" ELSE "Invalid"

LegalWelcome ==
    kind = "hello" /\ outcome = "Welcome" =>
        LET bytes == HelloBytes(args[1], <<args[2], args[6]>>, args[3])
            blank == SubSeq(bytes, 25, 40) = <<0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0>>
        IN /\ SubSeq(bytes, 53, 69) = <<0,0,32,0,1,0,1,0,1,0,0,1,0,0,0,1,0>>
           /\ <<bytes[70], blank>> \in {<<0,FALSE>>, <<1,TRUE>>}
           /\ Len(bytes) - 70 <= 4096
           /\ Len(bytes) = 70 \/ Len(bytes) = 4166 \/ SubSeq(bytes, 71, Len(bytes)) \in
                  {<<1,0,0,0,0,0>>, <<1,0,1,0,0,0,42>>, <<2,0,1,0,0,0,42>>,
                   <<1,0,0,0,0,0,2,0,0,0,0,0>>, <<1,0,1,0,0,0,42,2,0,0,0,0,0>>}

ScopeErrorPrecedesLookup ==
    kind = "open" =>
        /\ outcome[2] = (args[1] /\ ~args[2])
        /\ outcome[1] = IF ~args[1] THEN "Denied" ELSE IF args[2] THEN "Invalid"
                         ELSE IF args[3] = "parked" THEN "Denied" ELSE "OK"

EventResultFollowsEncoder ==
    kind = "event" => outcome = IF ~args[2] THEN <<"NotReady",0>>
                               ELSE IF args[1] THEN <<"OK",args[3]>> ELSE <<"Invalid",0>>
RectUsesFixedDomain ==
    kind = "rect" =>
        LET last == args[1] + args[2] - 1
        IN outcome = IF args[1] > 0 /\ args[2] > 0 /\ last <= MaxRect THEN "OK" ELSE "Invalid"
KeyAdmissionMatchesReferenceDomain ==
    kind = "key" =>
        LET e == args
            reserved == \E b \in e.mods \cup e.consumed : b > 9
            holdable == e.action \in 0..2 /\ (e.key = "KeyA" \/ e.key = "Unidentified") /\ e.text \in {"", "a"} /\
                        (e.unshifted < 55296 \/ (e.unshifted > 57343 /\ e.unshifted < 1114112))
            combined == e.consumed \subseteq e.mods /\ (e.text = "a" => e.action # 0 /\ ~e.composing)
        IN outcome = IF reserved THEN "Malformed" ELSE IF holdable /\ combined THEN "OK" ELSE "Invalid"

EveryReferenceTupleAdmitted ==
    kind = "pointer" =>
        LET e == args
            valid == e.action <= 2 /\ e.button <= 12 /\
                     (\A p \in {e.x, e.y} : p.finite /\ p.v \in -65535..65535)
        IN outcome = IF ~(e.mods \subseteq 0..9) THEN "Malformed" ELSE IF valid THEN "OK" ELSE "Invalid"

HeldStateFollowsLastEvent ==
    kind = "pointers" =>
        LET pressed(p, b, i) == args[i] = <<p,0,b>>
            released(p, b, j) == args[j] \in {<<p,1,b>>, <<p,3,0>>}
            down(p, b) == \E i \in 1..3 : pressed(p,b,i) /\ (\A j \in (i+1)..3 : ~released(p,b,j))
        IN /\ \A p \in Peers : outcome[1][p] = {b \in {2,3} : down(p,b)}
           /\ outcome[2] = (\E p \in Peers, b \in {2,3} : down(p,b))

CommitExcludesKey ==
    kind = "ime" =>
        /\ (outcome = <<"Key">>) = ~args[1]
        /\ (outcome = <<>>) = (args[1] /\ (~args[2] \/ args[3] > args[4]))
        /\ outcome \in {<<>>, <<"Key">>, <<"Commit">>}
VersionOneMasks == kind = "features" => outcome = <<{}, args[2] = {}>>
OptionsIgnoreHostSystem ==
    kind = "options" => outcome = [macosOptionAsAlt |-> FALSE, win32Input |-> FALSE, darwinBranches |-> FALSE, pane |-> args[2]]

RequestOrderExact ==
    kind = "reqorder" => outcome = IF args \in {<<0,1>>, <<1,2>>, <<2,3>>} THEN "OK" ELSE "Invalid"

ValidationPrecedesObsolete ==
    kind = "credit" =>
        outcome = IF <<args[2], args[3], args[4]>> # <<1, 1, 1>> THEN "Invalid"
                  ELSE IF args[1] THEN "Ignore" ELSE "Match"

ExpectedClientRecord(op, req, ok) ==
    IF op \in {16, 37} THEN "Unsupported"
    ELSE IF (op = 4 /\ req = "outstanding" /\ ok) \/ (op = 30 /\ req = "zero" /\ ok) THEN "Accept"
    ELSE "Close"

VersionPrecedesPictureSilentClose ==
    kind = "clienthdr" =>
        LET same == args[1]
            ver == args[2]
            op == args[3]
            req == args[4]
            ok == args[5]
        IN outcome =
           IF ~same THEN "Skip"
           ELSE IF op = 3 /\ ver = 1 /\ req = "outstanding" /\ ok THEN "Accept"
           ELSE IF op = 3 THEN "Close"
           ELSE IF ver # 1 THEN "Invalid"
           ELSE ExpectedClientRecord(op, req, ok)

PersistentBindingStable ==
    kind = "install0" =>
        LET tok == args[1]
            peer == args[2]
            ep == args[3]
            legal == <<tok, peer, ep>> \in {<<1,1,2>>, <<2,2,2>>, <<3,3,1>>, <<3,3,2>>}
        IN IF legal
           THEN outcome = <<"Install", [BoundPeer EXCEPT ![tok] = peer], [MaxEpoch EXCEPT ![peer] = ep]>>
           ELSE outcome = <<"Discard", BoundPeer, MaxEpoch>>

CommandStreamUniqueActive ==
    kind = "install1" =>
        LET active == args[1]
            peer == args[2]
            ep == args[3]
        IN IF peer \notin {17, 18} \/ ep # 1 THEN outcome = <<"Close", active>>
           ELSE IF peer \in active THEN outcome = <<"Discard", active>>
           ELSE outcome = <<"Install", active \cup {peer}>>
=============================================================================
