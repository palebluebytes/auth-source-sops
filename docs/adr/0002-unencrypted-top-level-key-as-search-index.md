# Use the unencrypted top-level key as the search index

Incremental search (see ADR-0001) selects which branch to decrypt *before* invoking
sops, so it matches the requested host against the file's top-level keys. sops encrypts
values but leaves keys in cleartext by default, so this requires the host to be the
top-level key (optionally with a `user@` prefix and/or `:port` suffix, e.g.
`github.com`, `user@github.com:22`) and means host/user/port identifiers are stored
unencrypted. Matching is exact, not substring — see ADR-0007.

We accept this metadata exposure deliberately: it matches how Emacs `auth-source` and
`.netrc` already work, where the `machine`/`login`/`port` fields are plaintext and only
the secret is protected. Keeping the index in cleartext is what lets a lookup find and
decrypt a single branch without first decrypting the whole file (the memory posture in
ADR-0001). Users who need the host names themselves hidden should encrypt the keys via
sops' own `--encrypted-regex`/`--unencrypted` configuration, accepting that incremental
search can no longer index them and `:full` search must be used instead.
