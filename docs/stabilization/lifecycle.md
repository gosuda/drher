# Linux processes and local storage

[Plan](README.md) · [Evidence](experiments.md)

Source review of [drher 5282631](https://github.com/gosuda/drher/tree/5282631841a8dc6f325d1783b76e4e9ceacf0896). Driver internals are from [LoGOs 65364ad](https://github.com/gosuda/LoGOs/tree/65364adb3100e9a7e12afa3a86ac03b33b0d1ccc), the revision cited in [PR 11](https://github.com/gosuda/drher/pull/11).

## L1 Reap the PTY child after a failed final wait

**P1 · Source**

[PTY exit observation](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/pty/pty_linux.lgo#L322-L351) falls back to a PID when the pidfd wait is denied or unsupported. That step requests WNOWAIT. It deliberately leaves the child for the subsequent reap. [Wait](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/pty/pty_linux.lgo#L365-L379) caches the result of Cmd.Wait and closes the session pidfd. A failed final wait with no process state can therefore leave the child unreaped. [LoGOs pidfdWait](https://github.com/gosuda/LoGOs/blob/65364adb3100e9a7e12afa3a86ac03b33b0d1ccc/src/os/pidfd_linux.go#L87-L126) returns before releasing the process handle on a waitid error.

Keep a single waiter. If the command has no process state and the error leaves the child owned, finish reaping the same child through wait4. Preserve the first error. Never act again on an externally reaped child's number. Release the separate command handle. If waiting is permanently unavailable, define an explicit failure and ownership policy without blocking every concurrent caller indefinitely.

Adapt the [machine wait failure test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/supervise_test.lgo#L1372-L1391) in a dedicated subprocess. Launch a short-lived PTY child, then make waitid return EPERM while wait4 is available. Check the error cause and verify kernel ECHILD with [checkReaped](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/pty/pty_linux_test.lgo#L181-L194). Check descriptors with the session still reachable. Disable the fallback alone and require the process check to fail.

## L2 Release the supervisor handle on wait failure

**P2 · Source**

The [machine fallback](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/target.lgo#L447-L483) already reaps a child via wait4. A PID argument alone cannot release the process object's separate descriptor. When the launch used a pidfd and Cmd.Wait returned an error before release, [LoGOs registers deferred runtime cleanup](https://github.com/gosuda/LoGOs/blob/65364adb3100e9a7e12afa3a86ac03b33b0d1ccc/src/os/exec.go#L129-L146). Resource release then depends on garbage collection.

Save the PID before calling Process.Release. On the failed-wait path, join the release error before publishing the waiter result and retain the existing fallback. Verify a pidfd-backed launch, inject the wait error after startup, and hold a reference to the command throughout the check. Observe both the end of the child and the disappearance of its descriptor without forcing garbage collection. Remove only the explicit release and show that the second check fails while the first still passes.

## L3 Apply pane size and folder before launch

**P1 · Design**

The [launch plan](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/session/command.lgo#L82-L86) carries a folder and a start size. The [PTY launcher](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/pty/pty_linux.lgo#L189-L237) accepts neither, and the [current test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/pty/pty_linux_test.lgo#L143-L164) reads the dimensions after the parent calls Resize. A program can sample the terminal immediately, before that first resize. This is a library integration gap. The daemon is not present.

Use a single typed PTY launch request. Validate dimensions, apply TIOCSWINSZ before Cmd.Start and set the working directory for this child only. Define the difference between a nil environment and an explicitly empty environment. At present the length check treats them the same. Launch two children with different directories and asymmetric sizes. Have the children immediately report their working directory and dimensions without a readiness handshake or parent resize. Use a harmless parent-only marker to check empty and inherited environments. Mutate by removing the pre-start sizing call and require the first reading to fail.

See the [kernel experiment](experiments.md#linux-pty) for first-read dimensions.

## L4 Expose one nonblocking write attempt

**P1 · Design**

[The pane writer contract](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/input.md#L145-L168) requires a fresh sample after an attempt accepts no bytes. A positive prefix commits the event and freezes the suffix. [Session.Write](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/pty/pty_linux.lgo#L268-L280) calls File.Write. [LoGOs loops internally](https://github.com/gosuda/LoGOs/blob/65364adb3100e9a7e12afa3a86ac03b33b0d1ccc/src/internal/poll/fd_unix.go#L365-L405) while a pollable descriptor is blocked. The outer writer cannot see the initial progress decision until that loop ends.

Expose accepted length, temporary blocking and permanent failure to the sole pane writer. Handle temporary blocking outside the pane state lock. Keep the accepted length authoritative when processing a partial result. Pause a raw-mode reader, change terminal modes after a zero-progress attempt, resume it and check the new encoding. Repeat after partial acceptance and check that the old suffix arrives exactly once before a queued terminal reply. Drain output independently. Mutate by re-encoding the committed suffix. This is a design proposal for integration. See the [kernel experiment](experiments.md#linux-pty) for a short write followed by temporary blocking.

## L5 Share a deadline across both lookup passes

**P2 · Source**

The [verification callback](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/trust.lgo#L126-L141) may consult external files for a port-specific host and then the bare name. Each [scan](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/trust.lgo#L301-L351) creates a fresh five-second context. The budget is shared across files in one scan. One callback can spend two budgets before cleanup. Setup also performs a distinct lookup.

Give the verification invocation one deadline and pass it through both scans. Preserve separate budgets for distinct invocations. With a local substitute for the lookup program, arrange a slow miss followed by a stalled second lookup. Check that the second sees only the remaining budget and both helper processes are reaped. Recreate the timeout for the second pass to prove the check discriminates. File I/O and cleanup time need separate accounting.

## L6 Charge the exact newline count on append

**P2 · Source**

[The private store writer](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/trust.lgo#L181-L208) always charges two newline bytes. It writes just one when the previous content ends with a newline. The [reader](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/trust.lgo#L376-L405) accepts a file of exactly 8,388,608 bytes. For a new line of length L, a prior newline-terminated file of length 8,388,608 minus L minus one fits exactly. The size check rejects it.

Compute the separator once for sizing and writing. Pad the prior file with a valid comment and test both trailing-newline cases at exact fit and one byte over. Reopen successful results, compare the original prefix, and check that rejected appends leave the file intact. Mutate by restoring the constant two-byte charge.

## L7 Report and retry a failed directory sync

**P2 · Source**

[Replacement and retry](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/machine/trust.lgo#L168-L198) have different states before and after rename. When directory synchronization fails after rename, the new file is already visible. The temporary path has been consumed. A later retry can see the matching row and return without another directory sync.

Scope temporary cleanup to the period before rename. Distinguish a published result whose persistence is uncertain from an operation that did not publish. Let a retry establish durability without duplicating a row. Inject a directory sync failure after a real rename in a temporary directory, reopen the file, retry and observe the next sync. Removing the retry sync must fail the check. No crash recovery claim follows from a process-local test.
