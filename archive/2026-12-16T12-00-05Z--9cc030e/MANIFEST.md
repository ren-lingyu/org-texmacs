# Issue 18 direct Scheme presentation experiment

This snapshot preserves historical experiment inputs and results. Current
interpretation belongs in project memory.

- Captured at 2026-12-16T12:00:05Z UTC.
- Capture-context HEAD and tested project Git flake revision are both `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The source root for the archived files is the ordinary org-texmacs worktree.
  The report and diagnostic stream were copied byte for byte from the successful
  Nix result. This experiment uses the earlier independently pinned Emacs 31.1
  and Org 9.8.10 runtime. Maintained ERTs are loaded from the pinned project.

The probe records separate render-only and complete local JIT timings for two
backends under the same matcher. The report binds the timing evidence to
observed refresh bounds, span counts, fallback use and property comparisons.
The byte-exact sources show the direct transfer rules and retained fallback.
The diagnostic stream preserves the regression outcomes, including the
intentional failure-mode messages. All six payloads are original-byte copies.

Reproduction also needs `fixture.org` and `probe-base.el` from the
[complex fixture experiment](../2026-12-16T11-15-15Z--9cc030e/MANIFEST.md), under
`files/tmp/issue-18-complex-probe/` there. The two copies used in the run agree
byte for byte with that archive. Restore those two inputs and the four Nix
and Lisp inputs in this snapshot to `tmp/issue-18-scheme-probe/` in the ordinary
project worktree. Evaluate its `default.nix` with the pinned runtime available.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-scheme-probe/default.nix` | `files/tmp/issue-18-scheme-probe/default.nix` | Ignored, untracked | 1411 | `9fc7c5d6dba69cf00a29caed2eb492d2a8fad55d9e7f20da3ffed6cc933c8477` |
| `tmp/issue-18-scheme-probe/fixture-support.el` | `files/tmp/issue-18-scheme-probe/fixture-support.el` | Ignored, untracked | 5135 | `4fa56d787360b58f4a6802b802faf46a676090b43525fffeca67cd0875159c70` |
| `tmp/issue-18-scheme-probe/matcher-support.el` | `files/tmp/issue-18-scheme-probe/matcher-support.el` | Ignored, untracked | 7514 | `e88a2ffb243f4bc02f3dcdec22c7d612f0af79092ae30697d70d025997dca8e3` |
| `tmp/issue-18-scheme-probe/probe.el` | `files/tmp/issue-18-scheme-probe/probe.el` | Ignored, untracked | 8177 | `e9cc981cfa5fb23d13092d22fe9b1b105e35e153b4d9cedea04f53487b6c635d` |
| `tmp/issue-18-scheme-probe/report.txt` | `files/tmp/issue-18-scheme-probe/report.txt` | Ignored, untracked | 4006 | `26075440cf37f273090e3a146265df73b8a7cfa113393571bb11b7510c01c2d6` |
| `tmp/issue-18-scheme-probe/diagnostics.txt` | `files/tmp/issue-18-scheme-probe/diagnostics.txt` | Ignored, untracked | 2100 | `d2b18f58c60f3d894a4276e34acfec6f688edbd27524e782315965499157a638` |

Locate the introducing GAW checkpoint through the first-parent history of this
manifest. Its additional project parent identifies the source and maintained
tests underlying the experiment.
