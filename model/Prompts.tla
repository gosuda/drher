----------------------------- MODULE Prompts -----------------------------
EXTENDS Naturals, FiniteSets

People == {1, 2}
Runs == 1..2
Serials == 1..2
Pairs == Runs \X Serials
Absent == <<0, 0>>
Labels == {"working", "blocked", "done"}
Launched == [number |-> 7, incarnation |-> 1]
Senders == {Launched, [number |-> 7, incarnation |-> 2], [number |-> 8, incarnation |-> 1]}
NoQuestion == <<0,0,0>>
Questions == {<<1,0,0>>, <<1,1,1>>, <<2,1,1>>}
Decisions == {<<1,2,2>>, <<1,2,4>>, <<1,2,6>>}
ReplyChoices == {<<1,0,TRUE>>, <<1,1,FALSE>>, <<2,0,FALSE>>, <<2,1,FALSE>>, <<2,2,FALSE>>, <<2,1,TRUE>>, <<2,2,TRUE>>}
NoAnswer == [pair |-> Absent, kind |-> 0, action |-> 0, body |-> FALSE, prompt |-> NoQuestion]
Empty == [run |-> 0, owner |-> "none", active |-> FALSE, auth |-> FALSE, label |-> "unknown", prompt |-> 0,
          completion |-> 0, lastPrompt |-> 0, question |-> NoQuestion, structured |-> FALSE, published |-> FALSE, seen |-> {}]
NoAttempt == [sender |-> Launched, run |-> 0, label |-> "none", question |-> NoQuestion, person |-> 0, serial |-> 0,
              kind |-> 0, action |-> 0, body |-> FALSE]
NoRecovery == [lost |-> Absent, phase |-> 0]
VARIABLES slot, approved, channel, parked, cool, hidden, delivered, request, response, input,
          client, notified, recovery, test, event, attempt, answer, rang, mark
pane == <<slot, approved, channel, parked, cool, hidden>>
commands == <<delivered, request, response, input>>
reader == <<client, notified, recovery>>
Core == <<pane, commands, reader, test>>
State == <<Core, mark>>
vars == <<State, event, attempt, answer, rang>>
Current(s) == IF s.prompt = 0 THEN Absent ELSE <<s.run, s.prompt>>
Completion(s) == IF s.completion = 0 THEN Absent ELSE <<s.run, s.completion>>
Live == slot.label # "exited"
Survives == slot.prompt # 0 /\ ~slot.published
Eligible == Survives /\ cool /\ client.included
Init ==
    /\ test \in {"delivery", "commands", "reports", "input", "decision"}
    /\ IF test = "reports" THEN approved \in BOOLEAN /\ channel \in BOOLEAN /\ (channel => approved)
       ELSE approved = TRUE /\ channel = TRUE
    /\ slot = Empty /\ parked = FALSE /\ delivered = {} /\ request = NoAnswer /\ response = "none" /\ input = "idle"
    /\ event = "other" /\ answer = NoAnswer /\ rang = FALSE /\ attempt = NoAttempt /\ cool = TRUE /\ hidden = {}
    /\ client = [pending |-> FALSE, frame |-> Absent, included |-> TRUE, confirmed |-> Absent]
    /\ notified = {} /\ recovery = NoRecovery /\ mark = "none"

Begin(s, owner) == [Empty EXCEPT !.run = s.run + 1, !.owner = owner,
                               !.active = owner = "channel", !.auth = owner = "channel", !.label = "working"]
Report(s, label, question) ==
    LET ask == label = "blocked" /\ s.owner = "channel"
        fresh == ask /\ (s.prompt = 0 \/ s.question # question)
        next == s.lastPrompt + (IF fresh THEN 1 ELSE 0)
        done == label = "done" /\ s.owner = "channel"
    IN [s EXCEPT !.label = label, !.lastPrompt = next,
                 !.prompt = IF ask THEN next ELSE 0, !.question = IF ask THEN question ELSE NoQuestion,
                 !.structured = ask /\ question[2] # 0, !.completion = IF done THEN 1 ELSE 0,
                 !.published = ask /\ ~fresh /\ s.published, !.active = @ /\ ~done, !.seen = {}]
Hide == hidden' = IF test = "reports" /\ Survives /\ Current(slot') # Current(slot)
                  THEN hidden \cup {Current(slot)} ELSE hidden
Start(who) ==
    /\ event' = "Start" /\ attempt' = [NoAttempt EXCEPT !.sender = who]
    /\ IF Live /\ channel /\ who = Launched /\ ~slot.active /\ slot.run < 2
       THEN slot' = Begin(slot, "channel") ELSE UNCHANGED slot
    /\ Hide /\ UNCHANGED <<channel, parked, approved, cool, commands, reader, test>>
Terminal(label) ==
    /\ event' = "Terminal" /\ attempt' = NoAttempt
    /\ IF Live /\ approved /\ slot.owner # "channel"
       THEN IF label = "clear"
            THEN slot' = [Empty EXCEPT !.run = slot.run]
            ELSE LET fresh == IF slot.owner = "terminal" THEN slot ELSE Begin(slot, "terminal")
                 IN fresh.run \in Runs /\ slot' = Report(fresh, label, NoQuestion)
       ELSE UNCHANGED slot
    /\ UNCHANGED <<channel, parked, approved, cool, hidden, commands, reader, test>>
ChannelUpdate(who, run, label, question) ==
    /\ event' = "Update" /\ attempt' = [NoAttempt EXCEPT !.sender = who, !.run = run, !.label = label, !.question = question]
    /\ IF channel /\ who = Launched /\ run = slot.run /\ slot.owner = "channel" /\ Live /\ slot.active
       THEN LET updated == Report(slot, label, question)
            IN updated.lastPrompt <= 2 /\ slot' = updated
       ELSE UNCHANGED slot
    /\ response' = IF response = "pending" /\ Current(slot') # request.pair THEN "StaleReply" ELSE response
    /\ Hide /\ UNCHANGED <<channel, parked, approved, cool, request, delivered, input, reader, test>>
ChannelClear(who, run) ==
    /\ event' = "Clear" /\ attempt' = [NoAttempt EXCEPT !.sender = who, !.run = run]
    /\ IF channel /\ who = Launched /\ run = slot.run /\ slot.owner = "channel" /\ Live
       THEN /\ slot' = [Empty EXCEPT !.run = slot.run]
            /\ response' = IF response = "pending" THEN "StaleReply" ELSE response
       ELSE UNCHANGED <<slot, response>>
    /\ Hide /\ UNCHANGED <<channel, parked, approved, cool, request, delivered, input, reader, test>>
EndChannel ==
    /\ channel /\ Live /\ channel' = FALSE /\ event' = "EOF"
    /\ slot' = IF slot.owner = "channel" THEN [Empty EXCEPT !.run = slot.run] ELSE slot
    /\ response' = IF response = "pending" THEN "StaleReply" ELSE response
    /\ Hide /\ UNCHANGED <<parked, approved, cool, request, delivered, input, reader, test>>
Exit ==
    /\ Live /\ event' = "Exit" /\ channel' = FALSE
    /\ slot' = [Empty EXCEPT !.run = slot.run, !.label = "exited"] /\ Hide
    /\ response' = IF response = "pending" THEN "Exited"
                    ELSE IF response = "none" /\ input = "pending" THEN "Exited" ELSE response
    /\ input' = IF input = "pending" THEN "refused" ELSE input
    /\ UNCHANGED <<parked, approved, cool, request, delivered, reader, test>>
Park ==
    /\ event' = "Park" /\ parked' = ~parked
    /\ response' = IF ~parked /\ response = "pending" THEN "Denied" ELSE response
    /\ UNCHANGED <<slot, channel, approved, cool, hidden, request, delivered, input, reader, test>>

AdmitInput ==
    /\ input = "idle" /\ Live /\ event' = "Input"
    /\ input' = IF slot.structured THEN "refused" ELSE "pending"
    /\ UNCHANGED <<pane, delivered, request, response, reader, test>>
CommitInput ==
    /\ input = "pending" /\ event' = "Commit"
    /\ input' = IF ~Live \/ slot.structured THEN "refused" ELSE "written"
    /\ UNCHANGED <<pane, delivered, request, response, reader, test>>
Permitted(a) ==
    /\ slot.structured /\ slot.published /\ a.pair = Current(slot) /\ a.kind = slot.question[2]
    /\ (slot.question[3] \div (2 ^ a.action)) % 2 = 1
QueueReply(pair, choice) ==
    /\ request = NoAnswer /\ event' = "Reply"
    /\ answer' = [pair |-> pair, kind |-> choice[1], action |-> choice[2], body |-> choice[3], prompt |-> slot.question]
    /\ response' = IF parked THEN "Denied" ELSE IF ~Live THEN "Exited"
                   ELSE IF answer'.kind = 2 /\ answer'.body THEN "Invalid"
                   ELSE IF Permitted(answer') THEN "pending" ELSE "StaleReply"
    /\ request' = IF response' = "pending" THEN answer' ELSE NoAnswer
    /\ UNCHANGED <<pane, delivered, input, reader, test>>
CommitReply ==
    /\ event' = "Answer" /\ request # NoAnswer /\ request' = NoAnswer
    /\ IF response # "pending" THEN UNCHANGED <<response, slot, delivered>>
       ELSE IF Permitted(request) THEN
           /\ response' = "OK"
           /\ LET payload == [field \in {"pair", "kind", "action", "body"} |-> request[field]]
              IN delivered' = delivered \cup {payload}
           /\ slot' = Report(slot, "working", NoQuestion)
       ELSE /\ response' = "StaleReply" /\ UNCHANGED <<slot, delivered>>
    /\ UNCHANGED <<parked, channel, approved, cool, hidden, input, reader, test>>
See(p, pair) ==
    /\ event' = "Seen"
    /\ attempt' = [NoAttempt EXCEPT !.person = p, !.run = pair[1], !.serial = pair[2]]
    /\ slot' = IF slot.label = "done" /\ pair = Completion(slot)
               THEN [slot EXCEPT !.seen = @ \cup {p}] ELSE slot
    /\ UNCHANGED <<parked, channel, approved, cool, hidden, commands, reader, test>>

StartTree ==
    /\ ~client.pending /\ event' = "Tree"
    /\ LET first == client.included /\ slot.prompt # 0 /\ ~slot.published /\ cool
           frame == IF client.included /\ (first \/ slot.published) THEN Current(slot) ELSE Absent
       IN /\ slot' = IF first THEN [slot EXCEPT !.published = TRUE] ELSE slot
          /\ cool' = IF first THEN FALSE ELSE cool
          /\ client' = IF test = "delivery" THEN [client EXCEPT !.pending = TRUE, !.frame = frame] ELSE client
    /\ UNCHANGED <<parked, channel, approved, hidden, commands, notified, recovery, test>>
Elapse ==
    /\ ~cool /\ cool' = TRUE /\ event' = "Elapsed"
    /\ UNCHANGED <<slot, parked, channel, approved, hidden, commands, reader, test>>
InterruptAndResume ==
    /\ client.pending /\ event' = "Interrupt"
    /\ client' = [client EXCEPT !.pending = FALSE, !.frame = Absent, !.included = FALSE]
    /\ recovery' = IF client.frame # Absent THEN [lost |-> client.frame, phase |-> 1] ELSE recovery
    /\ UNCHANGED <<pane, commands, notified, test>>
ProcessTree ==
    /\ client.pending /\ event' = "Process"
    /\ client' = [client EXCEPT !.pending = FALSE, !.frame = Absent,
                              !.confirmed = IF client.included THEN client.frame ELSE @]
    /\ rang' = (client.included /\ client.frame # Absent /\ client.frame # client.confirmed)
    /\ notified' = IF rang' THEN notified \cup {client.frame} ELSE notified
    /\ recovery' = IF ~client.included /\ recovery.phase = 1 THEN [recovery EXCEPT !.phase = 2] ELSE recovery
    /\ UNCHANGED <<pane, commands, test>>
Regain ==
    /\ ~client.pending /\ ~client.included /\ event' = "Regain"
    /\ client' = [client EXCEPT !.included = TRUE]
    /\ recovery' = IF recovery.phase = 2 THEN [recovery EXCEPT !.phase = 3] ELSE recovery
    /\ UNCHANGED <<pane, commands, notified, test>>

Local ==
    \/ Exit \/ EndChannel \/ StartTree \/ Elapse
    \/ test = "input" /\ (AdmitInput \/ CommitInput)
    \/ test = "commands" /\ Park
    \/ test \in {"commands", "decision"} /\ CommitReply
    \/ test = "delivery" /\ (InterruptAndResume \/ Regain)
ChannelReport(who, run) ==
    \/ ChannelClear(who, run)
    \/ \E l \in {"working", "done"} : ChannelUpdate(who, run, l, NoQuestion)
    \/ \E q \in IF test = "decision" THEN Decisions ELSE IF test = "input" THEN Questions \cup Decisions ELSE Questions : ChannelUpdate(who, run, "blocked", q)
Other ==
    \/ attempt' = NoAttempt /\ Local
    \/ test = "reports" /\ (\E pair \in Pairs, p \in People : See(p, pair))
    \/ test = "reports" /\ (\E l \in Labels \cup {"clear"} : Terminal(l))
    \/ \E who \in IF test = "reports" THEN Senders ELSE {Launched} :
        \/ (test \notin {"delivery","decision"} \/ slot.run = 0) /\ Start(who)
        \/ \E run \in Runs : ChannelReport(who, run)
Step ==
    \/ answer' = NoAnswer /\ rang' = FALSE /\ Other
    \/ answer' = NoAnswer /\ attempt' = NoAttempt /\ test = "delivery" /\ ProcessTree
    \/ test \in {"commands","decision"} /\ rang' = FALSE /\
        \E pair \in Pairs, choice \in ReplyChoices :
            /\ attempt' = [NoAttempt EXCEPT !.run = pair[1], !.serial = pair[2],
                                            !.kind = choice[1], !.action = choice[2], !.body = choice[3]]
            /\ QueueReply(pair, choice)
DeliveryMark ==
    IF test = "delivery" /\ event' = "Tree" /\ client.included /\ slot.published /\ cool /\ slot.prompt = 1 THEN "redisclosed"
    ELSE IF mark = "redisclosed" /\ event' = "Update" /\ slot'.prompt = 2 THEN "replaced"
    ELSE IF mark \in {"redisclosed","replaced"} /\ event' = "Process" THEN mark
    ELSE "none"
Observe ==
    mark' = IF test = "commands" /\ event' = "Start" /\ slot.completion # 0 /\ slot'.run = 2 THEN "restarted"
            ELSE IF mark = "restarted" /\ event' = "Clear" /\ attempt'.run = 1 /\ response = "pending" /\ request.pair = Current(slot) THEN "stale"
            ELSE IF mark = "restarted" /\ slot'.active THEN mark
            ELSE DeliveryMark
Next == Step /\ Observe
Spec == Init /\ [][Next]_vars /\ WF_Core(Elapse) /\ WF_Core(StartTree) /\ WF_Core(ProcessTree)

TypeOK ==
    /\ slot \in [run : 0..2, owner : {"none", "terminal", "channel"}, active : BOOLEAN, auth : BOOLEAN,
               label : Labels \cup {"exited", "unknown"}, prompt : 0..2, completion : 0..1,
               lastPrompt : 0..2, question : (Questions \cup Decisions) \cup {NoQuestion}, structured : BOOLEAN,
               published : BOOLEAN, seen : SUBSET People]
    /\ approved \in BOOLEAN /\ channel \in BOOLEAN /\ parked \in BOOLEAN
    /\ delivered \subseteq [pair : Pairs, kind : 1..2, action : 0..2, body : BOOLEAN]
    /\ cool \in BOOLEAN /\ hidden \subseteq Pairs /\ input \in {"idle", "pending", "written", "refused"}
    /\ request.pair \in Pairs \cup {Absent} /\ response \in {"none", "pending", "OK", "Invalid", "StaleReply", "Denied", "Exited"}
    /\ client \in [pending : BOOLEAN, frame : Pairs \cup {Absent}, included : BOOLEAN, confirmed : Pairs \cup {Absent}]
    /\ notified \subseteq Pairs /\ recovery \in [lost : Pairs \cup {Absent}, phase : 0..3]
    /\ test \in {"delivery", "commands", "reports", "input", "decision"}
StatusCannotAuthorizeReply ==
    slot.owner = "terminal" => approved /\ ~slot.structured /\ slot.prompt = 0 /\ slot.completion = 0
StatusExitPermanent == [][~Live => ~Live' /\ UNCHANGED slot]_vars
TerminalDoesNotChangeReport == [][(slot.owner = "channel" /\ event' = "Terminal") => UNCHANGED slot]_vars
AuthenticationExactlyChannel == slot.auth = (slot.owner = "channel") /\ (slot.auth => approved /\ channel)
OnlyLaunchedProgramReports ==
    [][(event' \in {"Start", "Update", "Clear"} /\ (attempt'.sender # Launched \/ ~channel)) => UNCHANGED Core]_vars
StartIsExclusive ==
    [][(event' = "Start" /\ attempt'.sender = Launched /\ channel /\ Live) =>
        IF slot.active THEN UNCHANGED slot
        ELSE slot.run = 2 \/ (slot'.run > slot.run /\ slot'.label = "working" /\
             slot'.prompt = 0 /\ slot'.completion = 0 /\ slot'.seen = {})]_vars
ChannelEndClearsAuthority ==
    [][event' = "EOF" =>
        /\ ~channel' /\ Live' /\ slot'.owner # "channel" /\ slot'.prompt = 0
        /\ ~slot'.auth /\ ~slot'.active
        /\ (slot.owner = "channel" => slot'.owner = "none" /\ slot'.label = "unknown" /\ slot'.completion = 0)
        /\ (response = "pending" => response' = "StaleReply")
        /\ (response # "pending" => response' = response)
        /\ UNCHANGED delivered]_vars
ActivationFencesInput ==
    [][(event' \in {"Input", "Commit"} /\ slot.prompt # 0 /\ slot.question[2] \in {1,2}) => input' = "refused"]_vars
InputCommitChecked ==
    [][(input = "pending" /\ event' = "Commit") =>
        (input' = "written") = (Live /\ slot.question[2] = 0)]_vars
ReplyNeedsPublication ==
    [][(request = NoAnswer /\ request' # NoAnswer) => slot.published /\ request'.pair = Current(slot)]_vars
NewestUnpublishedWins ==
    [][(test = "reports" /\ Survives /\ Current(slot') # Current(slot)) => Current(slot) \in hidden' /\ ~slot'.published]_vars
AcceptedPromptIsNewest ==
    [][(event' = "Update" /\ attempt'.label = "blocked" /\ attempt'.sender = Launched /\ attempt'.run = slot.run /\ slot.active) =>
        /\ slot'.question = attempt'.question /\ slot'.prompt = slot'.lastPrompt /\ slot'.prompt # 0
        /\ (slot.question = attempt'.question => UNCHANGED <<slot.prompt, slot.published>>)]_vars
DoneWithdrawsPending ==
    [][(event' = "Update" /\ attempt'.label = "done" /\ attempt'.sender = Launched /\
        channel /\ Live /\ slot.owner = "channel" /\ slot.active /\ attempt'.run = slot.run) =>
        /\ slot'.owner = "channel" /\ slot'.run = slot.run /\ ~slot'.active
        /\ slot'.label = "done" /\ slot'.completion = 1 /\ slot'.prompt = 0
        /\ ~slot'.structured /\ ~slot'.published /\ slot'.question = NoQuestion
        /\ (response = "pending" => response' = "StaleReply")]_vars
WorkingWithdrawsPending == [][(event' = "Update" /\ attempt'.sender = Launched /\ channel /\ Live /\ slot.owner = "channel" /\ slot.active /\ attempt'.run = slot.run /\ attempt'.label = "working" /\ response = "pending") => response' = "StaleReply"]_vars
ClearPreservesFixed == [][(event' = "Clear" /\ response # "pending") => UNCHANGED response]_vars
ExitResolvesInput == [][(event' = "Exit" /\ input = "pending") => (input' = "refused" /\ ((response \in {"none", "pending"}) => response' = "Exited"))]_vars
NewPromptUnpublished == [][(slot'.prompt # 0 /\ Current(slot') # Current(slot)) => ~slot'.published]_vars
Publication == slot'.published /\ ~slot.published
ReplacedNeverPublished == [][Publication => Current(slot) \notin hidden]_vars
PublicationSpacing == [][Publication => event' = "Tree" /\ Eligible /\ ~cool']_vars
TreeCarriesCurrent ==
    [][event' = "Tree" =>
        /\ Eligible => Publication
        /\ test = "delivery" => client'.frame = (IF client.included /\ (slot.published \/ Eligible) THEN Current(slot) ELSE Absent)]_vars
TimerOnly == [][(~cool /\ cool') => event' = "Elapsed"]_vars
PublicationProgress ==
    \A pair \in Pairs : (client.included /\ Current(slot) = pair /\ ~slot.published) ~>
        (~client.included \/ Current(slot) # pair \/ slot.published)
AllowedReply(a) ==
    /\ a.pair = <<slot.run, slot.prompt>> /\ slot.published /\ slot.owner = "channel"
    /\ a.kind = slot.question[2]
    /\ IF a.kind = 1 THEN a.action = 0 /\ slot.question[3] = 1
       ELSE ~a.body /\ <<slot.question[3], a.action>> \in {<<2,1>>, <<4,2>>, <<6,1>>, <<6,2>>}
AdmissionChecksCurrentPrompt ==
    [][event' = "Reply" =>
        LET inp == [pair |-> <<attempt'.run, attempt'.serial>>, kind |-> attempt'.kind,
                    action |-> attempt'.action, body |-> attempt'.body]
        IN /\ answer'.pair = inp.pair /\ answer'.kind = inp.kind /\ answer'.action = inp.action /\ answer'.body = inp.body
           /\ (request' # NoAnswer) = (~parked /\ Live /\ AllowedReply(inp))
           /\ (request' # NoAnswer =>
                   request'.pair = inp.pair /\ request'.kind = inp.kind /\
                   request'.action = inp.action /\ request'.body = inp.body /\
                   request'.prompt = slot.question)
           /\ (response' = "Denied") = parked
           /\ (response' = "Exited") = (~parked /\ ~Live)
           /\ (response' = "Invalid") = (~parked /\ Live /\ inp.kind = 2 /\ inp.body)
           /\ (response' = "pending") = (request' # NoAnswer)
           /\ response' \in {"Denied","Exited","Invalid","pending","StaleReply"}
           /\ UNCHANGED <<slot, delivered>>]_vars
MatchingClearWithdraws ==
    [][(event' = "Clear" /\ attempt'.sender = Launched /\ attempt'.run = slot.run /\ slot.owner = "channel") =>
        /\ slot'.owner = "none" /\ ~slot'.active /\ slot'.prompt = 0 /\ ~slot'.structured /\ slot'.completion = 0
        /\ UNCHANGED <<delivered, request>>
        /\ (response = "pending" => response' = "StaleReply")]_vars
StaleRunDoesNotUpdate ==
    [][(event' = "Update" /\ (attempt'.run # slot.run \/ slot.owner # "channel" \/ ~Live \/ ~slot.active)) => UNCHANGED Core]_vars
StaleClearIgnored == [][(event' = "Clear" /\ (attempt'.run # slot.run \/ slot.owner # "channel" \/ attempt'.sender # Launched)) => UNCHANGED Core]_vars
FreshPrompt ==
    [][(slot'.prompt # 0 /\ slot'.run = slot.run /\ (slot.prompt = 0 \/ slot.question # slot'.question)) =>
        slot'.prompt > slot.lastPrompt]_vars
RunNotReused ==
    [][slot'.run >= slot.run /\ ((slot'.owner # "none" /\ slot'.owner # slot.owner) => slot'.run > slot.run)]_vars
DuplicateCompletionStable ==
    [][(slot.completion # 0 /\ event' = "Update" /\ attempt'.label = "done" /\ attempt'.run = slot.run) =>
        slot'.completion = slot.completion /\ UNCHANGED slot.seen]_vars
SeenDoesNotRetireCompletion ==
    [][event' = "Seen" =>
        LET matches == slot.completion # 0 /\ attempt'.run = slot.run /\ attempt'.serial = slot.completion
        IN slot' = IF matches THEN [slot EXCEPT !.seen = slot.seen \cup {attempt'.person}] ELSE slot]_vars
ReplyExactlyOnce ==
    [][(request # NoAnswer /\ request' = NoAnswer) =>
       IF response = "pending" /\ ~parked /\ Live /\ AllowedReply(request) /\ request.prompt = slot.question
       THEN /\ response' = "OK"
            /\ \A d \in delivered : d.pair # request.pair
            /\ \E d \in delivered' :
                /\ DOMAIN d = (DOMAIN request \ {"prompt"})
                /\ d.pair = request.pair /\ d.kind = request.kind
                /\ d.action = request.action /\ d.body = request.body
                /\ delivered' = delivered \cup {d}
            /\ slot'.prompt = 0
       ELSE UNCHANGED <<delivered, slot>> /\ response' = (IF response = "pending" THEN "StaleReply" ELSE response)]_vars
ReplyLossIsPermanent ==
    [][(request # NoAnswer /\ request' # NoAnswer /\ response \in {"Denied", "Exited", "StaleReply"}) => UNCHANGED response]_vars
ReplyChecksParkAndExit ==
    [][(request # NoAnswer /\ response = "pending" /\ (parked' \/ ~Live')) =>
        response' = (IF parked' THEN "Denied" ELSE "Exited")]_vars
ConfirmationReplacesScope ==
    [][event' = "Process" => client'.confirmed = (IF client.included THEN client.frame ELSE client.confirmed)]_vars
ConfirmationSurvivesInterruption ==
    [][(event' = "Interrupt" \/ (event' = "Process" /\ ~client.included)) => UNCHANGED <<client.confirmed, notified>>]_vars
FirstProcessedPromptNotified ==
    [][event' = "Process" =>
        /\ rang' = (client.included /\ client.frame # Absent /\ client.frame \notin notified)
        /\ notified' = IF client.included /\ client.frame # Absent THEN notified \cup {client.frame} ELSE notified]_vars
AnswerRemainsBound ==
    [][(request # NoAnswer /\ event' # "Answer") =>
        /\ UNCHANGED <<request, delivered>>
        /\ (event' = "Update" /\ response = "pending" =>
              response' = IF slot'.question = request.prompt /\ slot'.prompt = request.pair[2] /\ slot'.run = request.pair[1]
                          THEN "pending" ELSE "StaleReply")]_vars
SuccessfulAnswerWorks ==
    [][(event' = "Answer" /\ response' = "OK") =>
        /\ UNCHANGED <<slot.run, slot.lastPrompt, slot.owner, slot.auth, slot.active>>
        /\ slot'.active /\ slot'.auth /\ slot'.owner = "channel" /\ slot'.label = "working"
        /\ slot'.prompt = 0 /\ slot'.question = NoQuestion /\ ~slot'.published /\ ~slot'.structured
        /\ slot'.completion = 0 /\ slot'.seen = {}]_vars
OnlyFirstStartsCooldown == [][(cool /\ ~cool') => event' = "Tree" /\ ~slot.published /\ slot'.published]_vars
ActionFrame ==
    [][/\ UNCHANGED <<test, approved>>
       /\ (event' # "Answer" => UNCHANGED delivered)
       /\ (event' \notin {"Reply","Answer"} => UNCHANGED request)
       /\ (event' \notin {"Input","Commit","Exit"} => UNCHANGED input)
       /\ (event' \notin {"EOF","Exit"} => UNCHANGED channel)
       /\ (event' # "Park" => UNCHANGED parked)
       /\ (event' \notin {"Reply","Answer","Update","Clear","EOF","Exit","Park"} => UNCHANGED response)
       /\ (event' # "Process" => UNCHANGED <<client.confirmed, notified>>)
       /\ (event' \notin {"Interrupt","Regain","Process"} => UNCHANGED <<client.included, recovery>>)
       /\ (event' \notin {"Tree","Interrupt","Process"} => UNCHANGED <<client.pending, client.frame>>)
       /\ (event' \in {"Input","Commit","Reply","Park","Process","Regain","Interrupt","Elapsed"} => UNCHANGED slot)
       /\ (event' = "Tree" => slot' = [slot EXCEPT !.published = slot.published \/ Eligible])]_vars
==========================================================================
