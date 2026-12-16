# Issue 18 Direct Scheme property lifecycle audit

This snapshot preserves historical audit inputs and original results. Current
interpretation belongs in project memory.

- Captured at 2026-12-16T12:35:23Z UTC.
- Capture-context HEAD and tested project Git flake revision are both `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The source root is the ordinary org-texmacs worktree. The report and
  diagnostic stream match the successful Nix derivation output. The
  derivation uses the independently pinned Nix Emacs 31.1 / Org 9.8.10 runtime.
- The probe contains synthetic inputs. The raw report records properties before
  and after invalidation, actual tab display, language invisibility and fold
  state, and the scoped and buffer-wide cleanup controls. A PASS means the
  observation or control ran successfully, including observations of stale
  properties. The diagnostic stream includes deliberate mode errors.

All four payloads below are exact byte copies. The preliminary run and binary
dependencies are omitted. Reproducing the audit requires three previously
archived support files whose bytes were verified for this run:

- [`probe-base.el`](../2026-12-16T11-15-15Z--9cc030e/files/tmp/issue-18-complex-probe/probe-base.el)
- [`matcher-support.el`](../2026-12-16T12-00-05Z--9cc030e/files/tmp/issue-18-scheme-probe/matcher-support.el)
- [`direct-support.el`](../2026-12-16T12-18-38Z--9cc030e/files/tmp/issue-18-in-place-probe/direct-support.el)

Restore those support files and the two new Nix and Lisp inputs to
`tmp/issue-18-property-audit/` and evaluate `default.nix` with the pinned
runtime available.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-property-audit/default.nix` | `files/tmp/issue-18-property-audit/default.nix` | Ignored, untracked | 1376 | `c449127e0d0762b38dd037333e62f2c9daf114b69545ee24f3b05ee9f6036c30` |
| `tmp/issue-18-property-audit/probe.el` | `files/tmp/issue-18-property-audit/probe.el` | Ignored, untracked | 13126 | `d14b32a14fa6bc119c719b429d89d755d574b101d223711aabd9607df463dec7` |
| `tmp/issue-18-property-audit/report.txt` | `files/tmp/issue-18-property-audit/report.txt` | Ignored, untracked | 10032 | `a2e6a28840810086a5a2827c47c8953e3a765d76b21c1065bba1ceb5150e2ca5` |
| `tmp/issue-18-property-audit/diagnostics.txt` | `files/tmp/issue-18-property-audit/diagnostics.txt` | Ignored, untracked | 686 | `6a3420546d748c5c518888971bd47d21e58248ddf28e636ae60a7e6fa119ca22` |

Locate the introducing checkpoint through this manifest's first-parent
history. Its additional project parent supplies the exact production
fontification and cleanup code exercised in the audit.
