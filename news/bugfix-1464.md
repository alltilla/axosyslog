`filterx`: Fixed stale errors after `isset()`, `switch`, `set_fields()`, `update_metric()` and the regexp expressions:
`failure_info()` could list unrelated errors for a failing block, and many of these in one block could hide the real
error.
