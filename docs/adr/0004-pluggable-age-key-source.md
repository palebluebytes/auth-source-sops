# Pluggable Age-key source with optional ssh-to-age derivation

The Age private key that sops needs can be obtained three ways, selected by
`auth-source-sops-age-key-source`: `environment` (use an existing `SOPS_AGE_KEY`),
`file` (read it from a configured path), or `ssh` (derive it from an SSH key via
`ssh-to-age`, cached for the Emacs session).

`environment` remains the default to preserve the package's original zero-config
behavior — it was the only mechanism before this abstraction existed, so keeping it
default means existing setups keep working unchanged.

The `ssh` source exists for **convenience**: it lets users reuse the ed25519 SSH key
they already have instead of provisioning and storing a separate Age key. The accepted
costs are an external dependency on the `ssh-to-age` binary and a shell-out to derive
the key (mitigated by session-level caching, clearable via
`auth-source-sops-clear-ssh-cache`). It is offered as ergonomics, not as a security
improvement over `file`.
