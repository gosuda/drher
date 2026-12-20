--------------------------- MODULE Visibility ---------------------------
EXTENDS Naturals, FiniteSets, Sequences

CONSTANTS Slots, Creations, MaxLayout
VARIABLES left, right, scenario
vars == <<left, right, scenario>>

Visible == {"/a/x", "/a/y"}
HiddenFolder == "/b/x"
Spellings == Visible \cup {"/a/alias", "/b/x", "/b/alias", "/b/x/../../a/x", "/a/cross", "/u/x"}
Layouts == {"zero", "current", "stale", "wrong"}
ObjectMax == 3 * Creations - 1
IDs == 1..ObjectMax
EmptyScope == [projects |-> {}, created |-> 0, next |-> 1,
               issued |-> {}, reused |-> FALSE, layout |-> 1, public |-> 1, epoch |-> 1,
               result |-> <<"OK", 0>>]
Empty == [scopes |-> [n \in 0..1 |-> EmptyScope], queue |-> <<>>, files |-> {0},
          result |-> <<"OK", 0>>,
          bindings |-> [n \in {"cli", "persistent"} |-> 0],
          nextHandle |-> [n \in {"cli", "persistent"} |-> 1], streams |-> {1, 2}, policy |-> 1, subject |-> 1]
Init == left = Empty /\ right = Empty /\ scenario \in {"layout", "shared", "namespace"}

Project == [id : IDs, folder : Visible \cup {HiddenFolder}, extra : IDs \cup {0}, park : IDs \cup {0}, kind : 0..2]
Scope == [projects : SUBSET Project,
          created : 0..Creations, next : 1..(ObjectMax + 1), issued : SUBSET IDs,
          reused : BOOLEAN, layout : 1..MaxLayout, public : 1..MaxLayout, epoch : 1..2,
          result : {"OK", "Denied", "Conflict", "Invalid", "Limit"} \X (0..ObjectMax)]
World == [scopes : [0..1 -> Scope], queue : Seq(0..1), files : SUBSET (0..1),
          result : {"OK", "Denied", "Conflict", "Invalid", "Limit"} \X (0..ObjectMax),
          bindings : [{"cli", "persistent"} -> 0..ObjectMax],
          nextHandle : [{"cli", "persistent"} -> 1..(ObjectMax + 1)], streams : SUBSET {1, 2}, policy : 1..2, subject : 1..2]
TypeOK == left \in World /\ right \in World /\ scenario \in {"layout", "shared", "namespace"}

LexicalScope(name) == CASE name \in Visible \cup {"/a/alias", "/a/cross"} -> 0
                       [] name \in {"/b/x", "/b/alias"} -> 1 [] OTHER -> 2
Clean(name) == name # "/b/x/../../a/x"
Resolve(t, name) == CASE name = "/a/alias" -> "/a/x"
                     [] name \in {"/b/alias", "/b/x/../../a/x"} -> IF 1 \in t.files THEN "/a/x" ELSE ""
                     [] name = "/a/cross" -> IF 1 \in t.files THEN HiddenFolder ELSE ""
                     [] name = HiddenFolder /\ 1 \notin t.files -> ""
                     [] OTHER -> name
Find(t, name) == {p \in t.projects : p.folder = name}
Parked(t) == {p \in t.projects : p.park # 0}
Panes(p) == {p.id + 2, p.extra} \ {0}
Used(t) == Cardinality(UNION {Panes(p) : p \in t.projects})
Claims(t) == Cardinality(Parked(t))
Room(t, ids, claims) == t.next + ids <= ObjectMax + 1 /\ t.layout + 1 + Claims(t) + claims <= MaxLayout
Refuse(t, code) == [t EXCEPT !.result = <<code, 0>>]

Issue(t, count) ==
    LET batch == t.next..(t.next + count - 1)
    IN [t EXCEPT !.issued = @ \cup batch, !.reused = @ \/ batch \cap t.issued # {},
                 !.next = @ + count, !.result = <<"OK", t.next>>, !.layout = @ + 1, !.public = @ + 1]

Open(t, name, layout, total) ==
    LET hits == Find(t, name)
    IN CASE layout = "wrong" -> Refuse(t, "Invalid")
         [] hits \cap Parked(t) # {} -> Refuse(t, "Denied")
         [] layout = "stale" -> Refuse(t, "Conflict")
         [] hits # {} -> [t EXCEPT !.result = <<"OK", (CHOOSE p \in hits : TRUE).id>>]
         [] t.created = Creations \/ Used(t) = Slots \/ total = 2 * Slots \/ ~Room(t, 3, 0) -> Refuse(t, "Limit")
         [] OTHER -> LET p == [id |-> t.next, folder |-> name, extra |-> 0, park |-> 0, kind |-> 0]
                     IN [Issue(t, 3) EXCEPT !.projects = @ \cup {p}, !.created = @ + 1]

Replace(t, p, q) == [t EXCEPT !.projects = (@ \ {p}) \cup {q}]
Divide(t, p, total) ==
    IF total < 2 * Slots /\ Used(t) < Slots /\ Room(t, 1, 0)
    THEN Replace(Issue(t, 1), p, [p EXCEPT !.extra = t.next]) ELSE Refuse(t, "Limit")

Close(t, p, kind) ==
    IF Room(t, 1, 1) THEN Replace(Issue(t, 1), p, [p EXCEPT !.park = t.next, !.kind = kind])
    ELSE Refuse(t, "Limit")

Release(t) == [t EXCEPT !.layout = @ + 1, !.public = @ + 1]
Restore(t, p) ==
    [Replace(Release(t), p, [p EXCEPT !.park = 0, !.kind = 0]) EXCEPT !.result = <<"OK", IF p.kind = 2 THEN p.id ELSE p.id + 1>>]
Expire(t, p) == [Release(t) EXCEPT !.projects = @ \ {p}]
NoOp(t) == Refuse(t, IF Room(t, 0, 0) THEN "OK" ELSE "Limit")
Resume(t) == [Refuse(t, "OK") EXCEPT !.epoch = 2, !.public = 1]

Namespace(stream) == IF stream = 3 THEN "persistent" ELSE "cli"
Authorized(stream, t) == stream = 3 \/ stream \in t.streams
Disclose(t, stream) ==
    LET n == Namespace(stream)
    IN IF ~Authorized(stream, t) THEN Refuse(t, "Denied")
       ELSE IF t.bindings[n] # 0 THEN [t EXCEPT !.result = <<"OK", t.bindings[n]>>]
       ELSE [t EXCEPT !.bindings[n] = t.nextHandle[n], !.nextHandle[n] = @ + 1,
                      !.result = <<"OK", t.nextHandle[n]>>]

Import(t, source, target) ==
    IF Namespace(source) = Namespace(target) /\ Authorized(target, t) /\ t.bindings[Namespace(source)] # 0
    THEN [t EXCEPT !.result = <<"OK", t.bindings[Namespace(source)]>>] ELSE Refuse(t, "Denied")

Total(t) == Used(t.scopes[0]) + Used(t.scopes[1])
Apply(t, scope, changed, queue) ==
    [t EXCEPT !.scopes[scope] = changed, !.queue = queue,
              !.result = IF scope = 0 THEN changed.result ELSE @]
OpenAt(t, authorized, name, layout) ==
    LET scope == LexicalScope(name)
    IN IF ~Clean(name) THEN Refuse(t, "Invalid")
       ELSE IF scope \notin authorized THEN Refuse(t, "Denied")
       ELSE LET path == Resolve(t, name)
            IN IF LexicalScope(path) # scope THEN Refuse(t, "Denied")
               ELSE Apply(t, scope, Open(t.scopes[scope], path, layout, Total(t)), t.queue)

CloseAt(t, n, p, kind) ==
    LET scope == Close(t.scopes[n], p, kind)
    IN Apply(t, n, scope, IF Claims(scope) > Claims(t.scopes[n]) THEN Append(t.queue, n) ELSE t.queue)

RestoreAt(t, n, p) == Apply(t, n, Restore(t.scopes[n], p), SelectSeq(t.queue, LAMBDA q : q # n))

ExpireDue(t) ==
    IF t.queue = <<>> THEN t
    ELSE LET n == Head(t.queue)
             p == CHOOSE p \in Parked(t.scopes[n]) : TRUE
         IN [t EXCEPT !.scopes[n] = Expire(t.scopes[n], p), !.queue = Tail(t.queue)]

RECURSIVE Drain(_)
Drain(t) == IF t.queue = <<>> THEN t ELSE Drain(ExpireDue(t))

Effect(t, n, p, op) ==
    CASE op = "divide" -> Apply(t, n, Divide(t.scopes[n], p, Total(t)), t.queue)
      [] op = "view" -> CloseAt(t, n, p, 1)
      [] op = "project" -> CloseAt(t, n, p, 2)
      [] OTHER -> RestoreAt(t, n, p)

Ops(p, scope) ==
    IF p.park # 0 THEN {"restore"}
    ELSE (IF p.extra = 0 THEN {"divide"} ELSE {}) \cup
         (IF Claims(scope) = 0 THEN {"view", "project"} ELSE {})

VisibleWork ==
    \/ \E name \in Spellings, layout \in Layouts :
          /\ scenario = "layout" \/ name # "/a/y"
          /\ left' = OpenAt(left, {0}, name, layout) /\ right' = OpenAt(right, {0}, name, layout)
    \/ /\ scenario = "layout" /\ left.scopes[0].epoch = 1
       /\ left' = Apply(left, 0, Resume(left.scopes[0]), left.queue)
       /\ right' = Apply(right, 0, Resume(right.scopes[0]), right.queue)
    \/ /\ scenario = "layout"
       /\ left' = Apply(left, 0, NoOp(left.scopes[0]), left.queue)
       /\ right' = Apply(right, 0, NoOp(right.scopes[0]), right.queue)
    \/ \E p \in left.scopes[0].projects : \E op \in Ops(p, left.scopes[0]) :
          left' = Effect(left, 0, p, op) /\ right' = Effect(right, 0, p, op)
    \/ left' = Drain(left) /\ right' = Drain(right)

Hidden(t, u) ==
    \/ t.scopes[1].created = 0 /\ u = [t EXCEPT !.files = {0, 1}]
    \/ t.scopes[1].created = 0 /\ 1 \in t.files /\ u = OpenAt(t, {1}, HiddenFolder, "zero")
    \/ \E p \in t.scopes[1].projects : \E op \in Ops(p, t.scopes[1]) \ {"view", "restore"} :
          u = Effect(t, 1, p, op)

RetireBinding(t) == [t EXCEPT !.subject = 2, !.bindings = [n \in DOMAIN t.bindings |-> 0]]
Join(t, stream, equalRead) ==
    IF equalRead THEN [t EXCEPT !.streams = @ \cup {stream}] ELSE Refuse(t, "Denied")
LoseGrants(t) == [t EXCEPT !.policy = 2, !.streams = {}]
NamespaceWork ==
    \/ left.subject = 1 /\ left' = RetireBinding(left) /\ right' = RetireBinding(right)
    \/ \E s \in 1..4 : left' = Disclose(left, s) /\ right' = Disclose(right, s)
    \/ \E s \in 1..3, t \in 1..4 : left' = Import(left, s, t) /\ right' = Import(right, s, t)
    \/ \E s \in {1, 2} :
          \/ left' = [left EXCEPT !.streams = @ \ {s}] /\ right' = [right EXCEPT !.streams = @ \ {s}]
          \/ \E equalRead \in BOOLEAN : left' = Join(left, s, equalRead) /\ right' = Join(right, s, equalRead)
    \/ left.policy = 1 /\ left' = LoseGrants(left) /\ right' = LoseGrants(right)

Next ==
    /\ UNCHANGED scenario
    /\ \/ /\ scenario = "shared"
          /\ \/ Hidden(left, left') /\ UNCHANGED right
             \/ Hidden(right, right') /\ UNCHANGED left
       \/ scenario \in {"layout", "shared"} /\ VisibleWork
       \/ scenario = "namespace" /\ NamespaceWork
       \/ UNCHANGED vars
Spec == Init /\ [][Next]_vars

Charge(p) == [projects |-> IF p.kind = 2 THEN 1 ELSE 0, views |-> 1,
              panes |-> Cardinality(Panes(p)), parks |-> 1]
Park(p) == [id |-> p.park, target |-> IF p.kind = 2 THEN p.id ELSE p.id + 1, kind |-> p.kind, charge |-> Charge(p)]
Tree(t) == [layout |-> t.public, projects |-> {[id |-> p.id, view |-> p.id + 1,
            panes |-> Panes(p)] : p \in t.projects}, parks |-> {Park(p) : p \in Parked(t)}]
Observation(t) == [epoch |-> t.scopes[0].epoch, tree |-> Tree(t.scopes[0]), result |-> t.result,
                   next |-> t.nextHandle, bindings |-> t.bindings]
HiddenItemsUnobservable == Observation(left) = Observation(right)

Scopes == {t.scopes[n] : t \in {left, right}, n \in 0..1}
AllParksDisclosed ==
    \A s \in Scopes : {r.id : r \in Tree(s).parks} = {p.park : p \in Parked(s)}

ParkChargesMatch ==
    \A s \in Scopes :
        /\ Used(s) <= Slots
        /\ \A p \in Parked(s) : \A r \in Tree(s).parks : r.id = p.park =>
              /\ r.charge.panes = IF p.extra = 0 THEN 1 ELSE 2
              /\ r.charge.projects = p.kind - 1
              /\ r.charge.views = 1 /\ r.charge.parks = 1

NoHandleReuse == \A s \in Scopes : ~s.reused
ExpiryRequiresPark ==
    [][\A n \in 0..1 : \A p \in left.scopes[n].projects :
        p.id \notin {q.id : q \in left'.scopes[n].projects} => p.park # 0]_vars
CleanupHeadroom == \A s \in Scopes : s.layout + Claims(s) <= MaxLayout
SessionTotalBound == \A t \in {left, right} : Total(t) <= 2 * Slots
GlobalExpiryOrder == \A t \in {left, right} :
    /\ Len(t.queue) = Cardinality({n \in 0..1 : Parked(t.scopes[n]) # {}})
    /\ (Len(t.queue) = 2 => t.queue[1] # t.queue[2])
    /\ (t.queue # <<>> => LET expired == ExpireDue(t) IN
          expired.queue = Tail(t.queue) /\ Parked(expired.scopes[Head(t.queue)]) = {} /\
          expired.scopes[1-Head(t.queue)] = t.scopes[1-Head(t.queue)])
CloseAppendsToExpiryOrder ==
    [][\A n \in 0..1 : (Parked(left.scopes[n]) = {} /\ Parked(left'.scopes[n]) # {}) =>
        left'.queue = Append(left.queue, n)]_vars

GrantChangeEndsMembers ==
    [][left'.policy # left.policy => left'.streams = {} /\ UNCHANGED left.bindings]_vars

NarrowTransportDenied ==
    \A s \in {1, 2} : LET j == Join(left, s, FALSE) IN
        j.streams = left.streams /\ j.result = <<"Denied", 0>>

SurvivingBindings ==
    [][\A n \in {"cli", "persistent"} :
        (left.subject' = left.subject /\ left.bindings[n] # 0) => left'.bindings[n] = left.bindings[n]]_vars

NewDisclosureUsesFreshHandle ==
    [][\A n \in {"cli", "persistent"} : left.bindings[n] = 0 /\ left'.bindings[n] # 0 =>
        left'.bindings[n] = left.nextHandle[n] /\ left'.nextHandle[n] = left.nextHandle[n] + 1]_vars

RetirementKeepsHandleSerial ==
    [][left.subject' # left.subject =>
        UNCHANGED left.nextHandle /\ \A n \in {"cli", "persistent"} : left'.bindings[n] = 0]_vars
NamespaceIsolation ==
    /\ \A s \in 1..3, t \in 1..4 : Namespace(s) # Namespace(t) => Import(left, s, t).result = <<"Denied", 0>>
    /\ \A s \in 1..4 : ~Authorized(s, left) => Disclose(left, s).result = <<"Denied", 0>>
    /\ \A s \in {1, 2} : Authorized(s, left) =>
          Disclose(left, s).result = <<"OK", IF left.bindings.cli # 0 THEN left.bindings.cli ELSE left.nextHandle.cli>>

NoOpUsesNoRevision ==
    \A s \in Scopes : LET result == NoOp(s) IN
        /\ result.layout = s.layout /\ result.next = s.next
        /\ result.result = <<IF s.layout = MaxLayout - Claims(s) THEN "Limit" ELSE "OK", 0>>

PrivateRefusalsAreInert ==
    [][(scenario = "layout" /\ left'.result[1] # "OK" /\ left'.result # left.result) =>
        UNCHANGED <<left.scopes[0].projects, left.scopes[0].next, left.scopes[0].layout>>]_vars

RestoreReturnsTarget ==
    [][\A p \in Parked(left.scopes[0]) :
        (\E q \in left'.scopes[0].projects : q.id = p.id /\ q.park = 0) =>
        left'.result = <<"OK", Park(p).target>>]_vars
=========================================================================
