# Issue 18 lightweight STM string presentation experiment

This snapshot preserves historical evidence from the batch experiment.
Current interpretation belongs in project memory.

- Captured at 2026-12-16T13:22:08Z UTC.
- Capture-context HEAD and tested project Git flake revision are both `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The source root is the ordinary org-texmacs worktree. The report under
  `tmp/issue-18-string-probe/` matches the successful Nix derivation output
  byte for byte. The derivation uses the earlier pinned Nix Emacs 31.1 /
  Org 9.8.10 runtime.
- The experiment compares uniform Org face, uniform face with STM lexical
  string highlighting, and Direct Scheme. It also exercises the normal
  source editor entry point and write-back in each lightweight variant.

All three payloads below are original-byte copies. The exact probe specifies
the quote and escape cases, editor round-trips and both timing orders. The
original report preserves their outcomes and the measured JIT bounds and
span counts. Preliminary harness runs with fixture expectation mistakes,
the empty diagnostics stream and binary dependencies are omitted.

Restore the two new Nix/Lisp inputs plus the following earlier inputs to
`tmp/issue-18-string-probe/` in the ordinary worktree. The experiment used
byte-identical copies of the archived inputs:

- [`probe-base.el`](../2026-12-16T11-15-15Z--9cc030e/files/tmp/issue-18-complex-probe/probe-base.el)
- [`fixture.org`](../2026-12-16T11-15-15Z--9cc030e/files/tmp/issue-18-complex-probe/fixture.org)
- [`matcher-support.el`](../2026-12-16T12-00-05Z--9cc030e/files/tmp/issue-18-scheme-probe/matcher-support.el)
- [`fixture-support.el`](../2026-12-16T12-00-05Z--9cc030e/files/tmp/issue-18-scheme-probe/fixture-support.el)
- [`direct-support.el`](../2026-12-16T12-18-38Z--9cc030e/files/tmp/issue-18-in-place-probe/direct-support.el)

Evaluate `default.nix` with the independently pinned runtime available.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-string-probe/default.nix` | `files/tmp/issue-18-string-probe/default.nix` | Ignored, untracked | 1441 | `27b458873bf77223ada0388111b4df6ae098a484bcb0337df48933cf6aafa106` |
| `tmp/issue-18-string-probe/probe.el` | `files/tmp/issue-18-string-probe/probe.el` | Ignored, untracked | 11746 | `50aed952f79f89d00d4fb48032d418762b64524d051566885f9c4824c4d2c0da` |
| `tmp/issue-18-string-probe/report.txt` | `files/tmp/issue-18-string-probe/report.txt` | Ignored, untracked | 12543 | `33cc32880c373f81a9dd2438bf36a2bb00ae9053f40a5fdaca8e7d9cbdee27d2` |

Locate the introducing checkpoint through this manifest's first-parent
history. Its additional project parent identifies the exact source,
including the STM lexical syntax table and editing entry points used.
