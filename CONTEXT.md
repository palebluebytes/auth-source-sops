# auth-source-sops

Glossary for the integration between Emacs `auth-source` and `sops`-encrypted
credential files. Terms here are the canonical vocabulary for this project; prefer them
over the listed synonyms in code, docs, and issues.

## Language

**Entry**:
A single normalised credential record resolved from the file, carrying host, user,
port, and secret. One lookup returns zero or more entries.
_Avoid_: record, item.

**Credential set**:
One user/secret (optionally port) grouping stored under a host. A host may hold several
credential sets, represented as a sequence.
_Avoid_: account, login.

**Branch**:
The value subtree stored under one top-level key in the sops file. It is the unit of
incremental decryption — `sops --extract` decrypts a single branch at a time.
_Avoid_: section, node, subtree.

**Search index**:
The unencrypted top-level key of the file, matched against the requested host to locate
a branch *without* decrypting anything first. Relies on sops leaving keys in cleartext.
_Avoid_: lookup key.

**Search method**:
The strategy used to query the file: *incremental* (locate and decrypt only matching
branches, the default) or *full* (decrypt the whole file once, then search in memory).
_Avoid_: search mode, query strategy.

**Key source**:
Where the Age private key is obtained for sops: from the environment, from a file, or
derived from an SSH key. Selects the mechanism, not the key itself.
_Avoid_: key provider, key backend.
