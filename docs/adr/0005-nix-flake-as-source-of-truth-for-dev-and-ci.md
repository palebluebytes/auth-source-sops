# Nix flake is the source of truth for dev and CI

The dev environment and CI are both driven by the Nix flake. A single inline
`testScript` is shared between the dev shells (exposed as the `run-tests` alias) and the
CI `checks`, which run it across a matrix of six Emacs versions (28.1 through 30.2 plus
snapshot). GitHub Actions does nothing but install Nix and build those checks.

We chose Nix over conventional Emacs CI tooling (`eldev`, `makem.sh`, `setup-emacs`)
primarily for **reproducibility of the external binaries**: the test suite shells out to
`sops` and `ssh-to-age`, and their exact versions materially affect behavior (see
ADR-0003, where a sops `set` limitation is version-sensitive). Nix pins those binaries —
and Emacs itself — identically across CI and every contributor's machine, which the
conventional tooling cannot guarantee.

The `Makefile` is kept deliberately as a fallback for contributors who have the
dependencies installed and don't want to use Nix; it is not the canonical path and may
drift from the flake's `testScript`.
