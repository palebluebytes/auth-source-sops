# Build multi-entry arrays via indexed `sops set` paths

When a host has more than one credential set, `auth-source-sops--save-entry` does not
write the array in a single call. It first `sops unset`s the key, then writes each
element individually with an indexed path: `sops set FILE '["host"][0]' <json>`,
`'["host"][1]' <json>`, and so on.

This works around a hard limitation of the sops CLI: `sops set` rejects a bare JSON
array as its value, failing with `Invalid --set value format`. A single JSON *object*
is accepted, but a top-level *array* is not, so the only way to construct a multi-element
sequence is to set each element by its indexed path. Verified against sops 3.11.0
(original) and still reproduced on sops 3.13.1.

The `unset` that precedes the writes is also deliberate: indexed `set` only touches the
indices it writes, so overwriting an existing N-element array with a shorter one would
leave stale trailing elements (`[N]`, `[N+1]`, …) in place. Clearing the key first
guarantees the array is rebuilt cleanly.

Do not "simplify" this into a single `sops set '["host"]' '[...]'` call — it will fail.
If a future sops version accepts array values directly, this can be revisited.
