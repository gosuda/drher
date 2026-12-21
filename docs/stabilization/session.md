# Session and agent status

[Plan](README.md) · [Evidence](experiments.md)

Use cross-package tests at the future host boundary. Keep each package independent under the [current import rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/boundary/boundary_test.lgo#L123-L134).

## A1 Clear the display run on a shell prompt

**P1 · Source**

An approved display-only `Tracker` accepts `state=working:app=pi` at time zero. A mark one dwell period later changes only the label to `Unknown` in [ObserveMark](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/agent/tracker.lgo#L268-L276). The nonzero run and name survive. The [reference model](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/agent/model_test.lgo#L417-L426) makes the same change. Mapping that view directly to `AgentEnc` reaches [checkAgentRun](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/tree.lgo#L127-L165), which rejects label 4 on a positive run. One such pane prevents encoding an otherwise valid tree.

Follow the [display clear path](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/agent/tracker.lgo#L227-L250) for Working and NeedsYou at a shell mark. End that display-only run. Keep the counter and apply normal display coalescing. Call `Tick` at the deadline if the mark came early. Pass `StartTree` results for marks just before and at the 100 ms deadline through `AppendTree` and `DecodeTree` with a live pane. After settling, expect `Unknown`, zero run, and empty name. The next report from the same group must start a higher run. Keep private-channel and completed states unchanged. Restore the label-only assignment as a mutation.

## A2 Align program text checks at admission

**P2 · Source**

[Start.valid](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/session/command.lgo#L144-L146) checks UTF-8, length, and positive dimensions. [The wire argument checks](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/command_layout.lgo#L3-L19) also reject controls. A tab in a program name separates the two results at 80 by 24 with capacity available. A blanket wire precheck would invert the [failure order](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol.md#L33-L59) on stale or over-limit requests.

Specify the program text policy and share its predicate with session at the existing `Invalid` check. Exercise `Open` for a new and existing folder, `NewView`, and `Divide`. Include empty shell, legal multibyte names, tab, DEL, a C1 code point, and positive over-grid sizes. Check for no launch and no ID consumption on refusal. Omit the control check or move it before the geometry check as separate mutations.

## A3 Preserve the root dot on discovered host names

**P2 · Source**

[Machine.DNSName](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tailnet/status_linux.lgo#L100-L107) points users to the machine target parser. The [status decoder](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tailnet/decode_linux.lgo#L386-L405) accepts 253 bytes plus a final dot. [The target parser](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/target.lgo#L59-L111) applies a 253-byte cap to the whole string. The [CLI parser](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/cmd/drher/handle.lgo#L87-L142) repeats this cap. In both packages the predicate covers host and user names.

Apply the host length check to the domain excluding one terminal root dot. Keep that dot in the destination and leave user-name policy unchanged. Build a local status fixture with labels of lengths 63, 63, 63 and 61 followed by a root dot. Pass the returned name through both parsers as a destination with a user and port without dialing. Reject 254 bytes without the dot and 255 with it. Restore the whole-string cap as a mutation.

## A4 Expose the next park expiry to the host

**P2 · Design**

This is preventive work for the host. The [lifecycle rules](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/tree-and-layout.md#L160-L175) require expiry while no commands arrive. [Session](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/session/expiry.lgo#L52-L98) already maintains the minimum deadline privately. Expose a read-only optional deadline so a host can rearm one timer after every step, including a refusal that applies expiry. Use schedule emptiness to decide absence. [An actual deadline can be MaxInt64](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/session/time_test.lgo#L35-L55).

Drive a fake clock and compare the accessor against a scan of live parks in the test only. Include ties across scopes, restoration of the earliest group, expiration during a failed command, and the last representable deadline. The accessor should visit no trie nodes and allocate nothing. Mutate it to report `MaxInt64` as absent.

## A5 Dispatch approved OSC 7501 events before the short cutoff

**P2 · Design**

This is an opt-in integration proposal. The [agent package](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/agent/doc.lgo#L24-L39) records that no production caller exists yet. [The emulator](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_dispatch.lgo#L138-L195) has no 7501 handler. Its generic short-command cutoff would discard a supported message before a new switch case could run. The existing pi fixture measures **2,766 bytes** including framing, or 2,757 bytes of body, within the 4,087-byte parser limit.

```sh
LC_ALL=C awk '/^#/ {next} {print length($0)}' agent/testdata/pi/edge_maxutf8.osc
```

Use a synchronous callback for a complete 7501 event before that cutoff. The [tokenizer](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/tokenizer_strings.lgo#L13-L24) already recognizes the selector. The host can call the agent parser without a new vt-to-agent import. Maintain [display-only isolation](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/agent.md#L26-L34) for approved panes. Ignore observations on every other pane. Keep parser ownership in `agent` and leave default terminal behavior alone. Feed the fixture across every byte boundary. Send a query followed by a device attributes query in one feed. Check local negotiation reply order. No observation can create a prompt or a peer reply path. Reject an over-limit observation without changing display state. Mutate the handler to run after the short-command cutoff. The existing [pi fixture test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/agent/pi_test.lgo#L152-L167) checks the parser directly, so the new check must go through terminal input.
