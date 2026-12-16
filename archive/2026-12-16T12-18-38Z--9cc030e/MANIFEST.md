# Issue 18 in-place Scheme fontification experiment

This snapshot preserves historical experiment inputs and results. Current
interpretation belongs in project memory.

- Captured at 2026-12-16T12:18:38Z UTC.
- Capture-context HEAD and tested project Git flake revision are both `9cc030e344c1b4d44ade0f6ca482751da951e946`.
- The source root for the archived files is the ordinary org-texmacs worktree.
  The successful report and diagnostic stream were copied byte for byte from
  the Nix derivation. The experiment uses the earlier independently pinned
  Emacs 31.1 and Org 9.8.10 runtime. Maintained ERTs come from the project pin.

The exact inputs distinguish a keywords-only negative control, an in-place
syntax-plus-keywords renderer and the existing isolated Scheme renderer. The
output preserves timings, property comparisons, Org buffer-local state changes
and Font Lock or syntax diagnostics. The earlier exploratory run and binary
dependencies are omitted. All five payloads below are original-byte copies.

To reproduce, restore the three Nix/Lisp inputs to `tmp/issue-18-in-place-probe/`
in the ordinary project worktree, along with:

- `fixture.org` and `probe-base.el` from the
  [complex fixture experiment](../2026-12-16T11-15-15Z--9cc030e/MANIFEST.md), under
  `files/tmp/issue-18-complex-probe/`.
- `fixture-support.el` and `matcher-support.el` from the
  [Direct Scheme experiment](../2026-12-16T12-00-05Z--9cc030e/MANIFEST.md), under
  `files/tmp/issue-18-scheme-probe/`.

The copies measured in this run agree byte for byte with those four archived
inputs. Evaluate `default.nix` with the pinned store runtime available.

| Source | Archive path | Source status | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `tmp/issue-18-in-place-probe/default.nix` | `files/tmp/issue-18-in-place-probe/default.nix` | Ignored, untracked | 1443 | `48fe76c1a9e36cf5d84c9bb353304211f0c999c2fa5b96b8c4d63eb94b050a12` |
| `tmp/issue-18-in-place-probe/direct-support.el` | `files/tmp/issue-18-in-place-probe/direct-support.el` | Ignored, untracked | 5739 | `8e45b6f26ed6c2144909512a0104e444748c2a2884eae3d9d6c70155885b5083` |
| `tmp/issue-18-in-place-probe/probe.el` | `files/tmp/issue-18-in-place-probe/probe.el` | Ignored, untracked | 11823 | `c5d785353c94fe5f630274797d54ac398b474e1aec0e0402249aa1cbb996879a` |
| `tmp/issue-18-in-place-probe/report.txt` | `files/tmp/issue-18-in-place-probe/report.txt` | Ignored, untracked | 4194 | `e0fcdfad2e7cec0cc0591fcf015b736b3cf7fb413c04775487b2988dc5fc2aba` |
| `tmp/issue-18-in-place-probe/diagnostics.txt` | `files/tmp/issue-18-in-place-probe/diagnostics.txt` | Ignored, untracked | 5577 | `e5e4c69aecee5a239c87fc11ae470b066c0e553155a998fa998d26aeeb11ae6c` |

Locate the introducing checkpoint through this manifest's first-parent history.
Its additional project parent identifies the source and maintained tests
underlying the experiment.
