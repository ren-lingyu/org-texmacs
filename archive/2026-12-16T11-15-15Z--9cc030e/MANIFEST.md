# Issue 18 complex synthetic proof fontification experiments

This snapshot preserves historical experimental evidence. Current findings and
recommendations belong in project memory.

- Captured at 2026-12-16T11:15:15Z UTC.
- Capture-context project HEAD and tested project source revision are both
  `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The source root for all archived files is the ordinary org-texmacs worktree.
  The experiment fixture exactly matches the synthetic fixture prepared for
  this task. It uses invented text and STM payloads. The supplied real text is
  outside the snapshot. The base probe retains shared definitions from the
  earlier issue 18 experiment and is independently necessary to run this driver.
- The successful report is an exact copy of the Nix derivation output. The
  source is the pinned Git flake revision and the runtime is the same separately
  pinned, pre-existing Nix Emacs 31.1 / Org 9.8.10 closure as the prior run.

The exact fixture matters because Org's proof boundaries, line breaks, and
nested expressions affect JIT extension. The probe sources and Nix expression
preserve the measured edits, prototype substitutions and checks. The original
report preserves the observed range traces, timings and property comparisons.
All five files are original-byte copies. The earlier run without extension
tracing, duplicate inputs outside the derivation, the empty diagnostic stream,
and binary dependencies are omitted.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-complex-probe/default.nix` | `files/tmp/issue-18-complex-probe/default.nix` | Ignored, untracked | 1263 | `a6a8be56be5997ce36b346fb9a24c7d3ca4871a25a851b505d5b5c998870150c` |
| `tmp/issue-18-complex-probe/fixture.org` | `files/tmp/issue-18-complex-probe/fixture.org` | Ignored, untracked | 68243 | `dbaadae96ba9facab818e20903f7d469ba18ca3e940deefdb032a1faddbfbed3` |
| `tmp/issue-18-complex-probe/probe-base.el` | `files/tmp/issue-18-complex-probe/probe-base.el` | Ignored, untracked | 5214 | `650884716885404b6d53900d2db4c199e024812a200482abf2ac9fa2c32942d0` |
| `tmp/issue-18-complex-probe/probe.el` | `files/tmp/issue-18-complex-probe/probe.el` | Ignored, untracked | 6342 | `3c8c24edae7fff46c96971b8fcdff89cadc188d832e26cb481fb71304e8be901` |
| `tmp/issue-18-complex-probe/report.txt` | `files/tmp/issue-18-complex-probe/report.txt` | Ignored, untracked | 8417 | `54c32ca1babf40a079b1ca58b2262b005d9f40cf8cb4906e5106f540b37a02ca` |

Locate the introducing checkpoint through this manifest's first-parent history.
Its additional project parent identifies the exact source evaluated by the
experiment. The runtime pin is recorded in the Nix expression.
