# Keep entry-parsing stages separate, do not collapse into one module

The functions that turn the sops file into normalised entries are deliberately
left as separate functions rather than consolidated behind a single
`parse-entries` interface. `auth-source-sops-parse-entry` is already the entry
point callers cross; `entry-parse-key`, `entry-parse-value`,
`--normalize-entry-alist`, and `--list-of-alists-p` are its implementation.

They are not merged because they run at three genuinely distinct stages that
ADR-0001 and ADR-0002 require to stay separable:

- `entry-parse-key` runs **before decryption** — it reads host/user/port from
  the unencrypted top-level key so incremental search can decide whether a
  branch is worth decrypting at all (the search index, ADR-0002).
- `auth-source-sops-parse` is a format dispatch (YAML/JSON) shared with the
  persistence path, not specific to entries.
- `auth-source-sops-parse-entry` runs **after decryption** to explode and
  normalise a branch.

Folding these into one module would couple the pre-decryption index check with
post-decryption parsing, breaking the "don't decrypt a branch until its key
matches" guarantee that keeps decrypted material out of memory (ADR-0001).

A 2026-06 architecture review applied the deletion test and confirmed there is
no shallowness to collapse here: callers already cross a single seam
(`parse-entry`), so a consolidation would be a rename at best and a regression
at worst. Recorded so future reviews don't re-suggest it.
