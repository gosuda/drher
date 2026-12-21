---- MODULE VisibilityWitness ----
EXTENDS Visibility

ReachHiddenItemsUnobservable == ~(left.scopes[1] # right.scopes[1] /\ left.files # right.files)

ReachParkChargesMatch == ~(\E s \in Scopes : Parked(s) # {})

ReachGlobalExpiryOrder == ~(\E t \in {left, right} : Len(t.queue) = 2)

ReachNoOpUsesNoRevision == ~(\E s \in Scopes : s.layout = MaxLayout - Claims(s))

ReachNamespaceIsolationRevoked == ~(~({1, 2} \subseteq left.streams))

ReachNamespaceIsolationBound == ~(left.bindings.cli # 0)

ReachExpiryRequiresPark == [][~(\E n \in 0..1 : \E p \in left.scopes[n].projects : p.id \notin {q.id : q \in left'.scopes[n].projects})]_vars

ReachCloseAppendsToExpiryOrder == [][~(\E n \in 0..1 : Parked(left.scopes[n]) = {} /\ Parked(left'.scopes[n]) # {})]_vars

ReachGrantChangeEndsMembers == [][~(left'.policy # left.policy)]_vars

ReachSurvivingBindings == [][~(left'.subject = left.subject /\ left' # left /\ \E n \in {"cli", "persistent"} : left.bindings[n] # 0)]_vars

ReachNewDisclosureUsesFreshHandle == [][~(\E n \in {"cli", "persistent"} : left.bindings[n] = 0 /\ left'.bindings[n] # 0)]_vars

ReachRetirementKeepsHandleSerial == [][~(left'.subject # left.subject)]_vars

ReachPrivateRefusalsAreInert == [][~(scenario = "layout" /\ left'.result[1] # "OK" /\ left'.result # left.result)]_vars

ReachRestoreViewReturnsView == [][~(\E p \in Parked(left.scopes[0]) : p.kind = 1 /\ (\E q \in left'.scopes[0].projects : q.id = p.id /\ q.park = 0) /\ left'.result = <<"OK", p.id + 1>>)]_vars

ReachRestoreProjectReturnsProject == [][~(\E p \in Parked(left.scopes[0]) : p.kind = 2 /\ (\E q \in left'.scopes[0].projects : q.id = p.id /\ q.park = 0) /\ left'.result = <<"OK", p.id>>)]_vars
====
