# Match hosts exactly, like Emacs auth-source

`auth-source-sops--match-p` matches a search host against a stored host by exact
string equality (with `t` matching anything and a list matching by membership) —
the same model as Emacs' built-in `auth-source-search-collection`. It does not do
substring or subdomain matching.

Earlier the scalar case also matched when the search term was a *substring* of the
stored host, so searching `github.com` returned entries stored under
`api.github.com`, and `example.com` would match a stored `example.com.attacker.test`.
For a credentials backend that is a dangerous over-match: a lookup could surface the
secret for a different host than the one requested. It also diverged from how every
other `auth-source` backend matches.

A 2026-06 review found the substring behaviour was an incidental consequence of
reaching for `string-match-p`, not a deliberate feature. The only thing relying on it
was the README's "host may be part of a hierarchical key" note, which had no tests and
no evidence of use; that note was removed along with the substring match. Exact
matching also tightens the incremental search index, so fewer branches are decrypted
(reinforcing ADR-0001).

If hierarchical-key matching is ever wanted, add it explicitly as whole-path-component
matching (so `github.com` matches `team/github.com` but not `github.com.evil`), rather
than reinstating arbitrary substring matching.
