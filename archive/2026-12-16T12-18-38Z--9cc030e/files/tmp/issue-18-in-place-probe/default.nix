let
  revision = "9cc030e344c1b4d44ade0f6ca482751da951e946";
  repo = toString ../../.;
  project = builtins.getFlake "git+file://${repo}?rev=${revision}";
  system = builtins.currentSystem;
  emacs = builtins.storePath /nix/store/b69g6pvm61q2jf1ym4wixwb7x9cbjl79-emacs-with-packages-31.1;
  bash = builtins.storePath /nix/store/61z0zdj4m8sblxdzslgdgg8bsrvzl2il-bash-interactive-5.3p20;
  coreutils = builtins.storePath /nix/store/g57zg1bh6jvpzvzdpn0x6dlkcdfh55wm-coreutils-9.12;
in
assert project.rev == revision;
builtins.derivation {
  name = "org-texmacs-issue-18-in-place-${builtins.substring 0 7 revision}";
  inherit system;
  builder = "${bash}/bin/bash";
  args = [ "-euc" ''
    export HOME="$TMPDIR"
    ${coreutils}/bin/mkdir -p "$out"
    printf 'project=%s\nsystem=%s\nruntime=%s\n' '${revision}' '${system}' '${emacs}' > "$out/report.txt"
    export PROBE_SOURCE=${project.outPath}/elisp/src
    export PROBE_EDITING_TESTS=${project.outPath}/elisp/tests/ert-core/lisp/editing.el
    export PROBE_FIXTURE=${./fixture.org}
    ${emacs}/bin/emacs --batch -Q -L "$PROBE_SOURCE" --load ${./probe-base.el} --load ${./fixture-support.el} --load ${./matcher-support.el} --load ${./direct-support.el} --load ${./probe.el} >> "$out/report.txt" 2> "$out/diagnostics.txt" || {
      ${coreutils}/bin/cat "$out/report.txt" "$out/diagnostics.txt"
      exit 1
    }
    ${coreutils}/bin/cat "$out/report.txt" "$out/diagnostics.txt"
  '' ];
}
