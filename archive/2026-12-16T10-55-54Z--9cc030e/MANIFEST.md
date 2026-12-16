# Issue 18 isolated STM fontification experiments

This snapshot preserves historical experiment inputs and output. Current
interpretation and follow-up are in project memory.

- Captured at 2026-12-16T10:55:54Z UTC.
- Capture-context project HEAD and tested source revision are both `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The two experiment inputs originated in the ordinary project worktree under
  `tmp/issue-18-probe/`. The report there is a verified exact copy of the
  successful Nix derivation output. The project source was taken from the exact
  local Git flake revision. The experiment independently pins an existing Nix
  runtime with Emacs 31.1 / Org 9.8.10 and checks those versions and the loaded
  fontification module. An attempt to build the project lock's complete
  runtime closure timed out during dependency acquisition.

The Nix expression and Emacs Lisp probe preserve the fixture, controls,
prototype substitutions and test selection. The report preserves the observed
counts, timings and regression result. All three files are original-byte
copies. The report interleaves part of one timing record with the ERT
transcript because Emacs wrote to stdout and stderr. Both parts of that
record remain in the report. Failed harness logs, downloaded dependencies and
store binaries are outside this snapshot.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-probe/default.nix` | `files/tmp/issue-18-probe/default.nix` | Ignored, untracked | 1358 | `e285cc6501fc005e518b3a5d1a345e2a99efb8565f30b7287b82dbe9c2d80e4a` |
| `tmp/issue-18-probe/probe.el` | `files/tmp/issue-18-probe/probe.el` | Ignored, untracked | 8929 | `fab086516db5d50e96219465600a443636a7ad1525c3050b0ec0d61a8e4099de` |
| `tmp/issue-18-probe/report.txt` | `files/tmp/issue-18-probe/report.txt` | Ignored, untracked | 7792 | `b2e5b5489ebfac489289b4321cabb4057c2e5854c386acb0fe3f8fc177a46d92` |

Locate the introducing GAW checkpoint from the first-parent history of this
manifest. Its additional project parent supplies the exact source and entry
points exercised by the experimental derivation. The runtime has its own
store pin in the preserved Nix expression.
