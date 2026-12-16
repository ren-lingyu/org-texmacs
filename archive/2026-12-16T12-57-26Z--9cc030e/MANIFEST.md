# Issue 18 host-owned Scheme presentation experiment

This snapshot preserves historical experiment inputs and original results.
Current interpretation belongs in project memory.

- Captured at 2026-12-16T12:57:26Z UTC.
- Capture-context HEAD and tested project Git flake revision are both `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The source root is the ordinary org-texmacs worktree. The report and diagnostic
  stream match the successful Nix derivation output. The derivation uses the
  independently pinned Nix Emacs 31.1 / Org 9.8.10 runtime.
- The experiment compares Direct Scheme with a uniform Org face, a Scheme
  classification projected onto Org face, and the same classification with
  controlled Scheme syntax properties. It preserves identical measured JIT
  ranges and span counts across variants. The final probe uses one property
  traversal per classified span and includes explicit unfontification/redraw.

The final probe, derivation, and both output streams are preserved as exact-byte
copies. They retain classification rules and measured behavior and timings.
The preliminary experiment and binary dependencies are omitted. Reproduction
also requires the following earlier inputs, whose in-use copies were verified
byte for byte:

- [`probe-base.el`](../2026-12-16T11-15-15Z--9cc030e/files/tmp/issue-18-complex-probe/probe-base.el)
- [`fixture.org`](../2026-12-16T11-15-15Z--9cc030e/files/tmp/issue-18-complex-probe/fixture.org)
- [`matcher-support.el`](../2026-12-16T12-00-05Z--9cc030e/files/tmp/issue-18-scheme-probe/matcher-support.el)
- [`fixture-support.el`](../2026-12-16T12-00-05Z--9cc030e/files/tmp/issue-18-scheme-probe/fixture-support.el)
- [`direct-support.el`](../2026-12-16T12-18-38Z--9cc030e/files/tmp/issue-18-in-place-probe/direct-support.el)

Restore those inputs and the two new Nix/Lisp inputs to
`tmp/issue-18-host-probe/` in the ordinary worktree. Evaluate `default.nix`
with the independently pinned runtime available.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-host-probe/default.nix` | `files/tmp/issue-18-host-probe/default.nix` | Ignored, untracked | 1439 | `94b53113a405c221eead5382bc906eca1b755efe5c75ea6bc44875afb5916251` |
| `tmp/issue-18-host-probe/probe.el` | `files/tmp/issue-18-host-probe/probe.el` | Ignored, untracked | 10704 | `92d6b835e619db2991baad0acd1f77330216e79d7a8d842669ce1ff27da105d9` |
| `tmp/issue-18-host-probe/report.txt` | `files/tmp/issue-18-host-probe/report.txt` | Ignored, untracked | 9024 | `41711e99a5cec61fb8258b5504566550aa82cb352ca4917081af1c46fca7dc91` |
| `tmp/issue-18-host-probe/diagnostics.txt` | `files/tmp/issue-18-host-probe/diagnostics.txt` | Ignored, untracked | 1393 | `70c8b82b7edad5969ff265a69ee58046c5a5ba73b2603f1b34a046389a4762a9` |

Locate the introducing checkpoint through this manifest's first-parent
history. Its additional project parent supplies the exact production code
and maintained regression tests used by the experiment.
