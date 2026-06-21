# Default to incremental branch extraction for credential search

`auth-source-sops-search-method` defaults to `:incremental`: the search reads the
*still-encrypted* file structure, matches the requested host against the plaintext
top-level keys, and only then runs `sops decrypt --extract` on the matching branch —
so only the credentials actually being looked up are ever decrypted. The alternative,
`:full`, decrypts the entire file once and searches in memory.

We default to incremental primarily to **minimise the amount of decrypted secret
material resident in Emacs memory** — a single lookup should never force the whole
credential store to be decrypted and held in a buffer. Reduced full-file decryption
cost on large files is a secondary benefit. The accepted cost is one `sops`
subprocess per matching branch instead of a single decrypt; `:full` remains available
for callers who prefer fewer subprocess invocations over a smaller decrypted footprint.
