# Issue 18 Org Font Lock matcher prototype

This snapshot preserves historical experiment inputs and results. Current
interpretation belongs in project memory.

- Captured at 2026-12-16T11:42:23Z UTC.
- Capture-context HEAD and tested project Git flake revision are both `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The source root is the ordinary org-texmacs worktree. The report and diagnostic
  stream under `tmp/issue-18-matcher-probe/` were copied byte for byte from the
  successful Nix derivation. The experiment used the prior separately pinned
  Nix Emacs 31.1 / Org 9.8.10 runtime.

The exact probe is needed to distinguish matcher dispatch from the retained
extension and rendering paths. The output preserves the observed JIT bounds,
call counts, timings, and regression outcomes. All five payloads below are
original-byte copies. The earlier trial without refresh-parity instrumentation
and Nix dependencies are omitted.

Reproduction also needs `fixture.org` and `probe-base.el` from the
[previous experiment](../2026-12-16T11-15-15Z--9cc030e/MANIFEST.md), under
`files/tmp/issue-18-complex-probe/` there. The copies used by this run were
verified byte for byte against those archived inputs. Restore the three Nix
and Lisp inputs from this snapshot and those two earlier inputs to
`tmp/issue-18-matcher-probe/` in the ordinary project worktree. Evaluate
`default.nix` there with the pinned store runtime available.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-matcher-probe/default.nix` | `files/tmp/issue-18-matcher-probe/default.nix` | Ignored, untracked | 1381 | `fe8ec840ece8b0be38023545ffe826beaea0c8bf9f358af2f361f090b9465c20` |
| `tmp/issue-18-matcher-probe/fixture-support.el` | `files/tmp/issue-18-matcher-probe/fixture-support.el` | Ignored, untracked | 5088 | `020fc35e9a07c5a0006fdc9b900b31d2d0dbfafc4e11e48d5a03995f6c266d73` |
| `tmp/issue-18-matcher-probe/probe.el` | `files/tmp/issue-18-matcher-probe/probe.el` | Ignored, untracked | 9709 | `5a472926526dda1e585990d844a2825b9f8e28b18078c63fd5785b42d0dac0d6` |
| `tmp/issue-18-matcher-probe/report.txt` | `files/tmp/issue-18-matcher-probe/report.txt` | Ignored, untracked | 4439 | `07d19baf9ef4148a6a1890eae2b4272abde9227185ca8e03a209c5201bdfd1aa` |
| `tmp/issue-18-matcher-probe/diagnostics.txt` | `files/tmp/issue-18-matcher-probe/diagnostics.txt` | Ignored, untracked | 1992 | `b15d6125ac68b7fb9fe077efa51d1f8e469332dbd5bc8833a9c56a1e4f643d37` |

Locate the introducing GAW checkpoint through this manifest's first-parent
history. Its additional project parent supplies the exact source and
maintained Font Lock tests exercised by the probe.
