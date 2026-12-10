# Runtime installation lifecycle

Use `bin/install [--packages]` for the shared service and each selected element's
`bin/install` for its bar adapter. `--packages` for the runtime installs only the
shared Qt/font dependencies; Control Center's `bin/install --packages` explicitly
adds its backend/tools/Python dependencies. No packages are installed at startup.

## Existing combined installation

Before removing/updating the old runtime-owning tree, clone the new runtime and
three current adapter checkouts into permanent directories. Then run:

```sh
./bin/migrate --control-center /path/to/control-center \
  --mpris /path/to/mpris --workspaces /path/to/workspaces
```

Only currently enabled elements migrate. This replaces their recognized IDs in
place, preserving positions and inline settings, and adds the runtime service.
The old source/checkouts remain untouched. Existing notification handoff records
are carried forward when verified, so removing Control Center can return
notification ownership without disabling MPRIS or Workspaces.

Config backups and per-element rollback records stay outside watched plugin
folders, under `~/.local/state/omarchical-impulse.installations/`.

Every successful install/update/remove uses the supported restarter, requires a
new host PID, then verifies readiness, runtime source-build identity and element
selection. A failed check retains backups and reports failure. Do not replace a
whole shell.json with a stale backup over newer settings.
