# Installation and rollback contracts

Run `bin/install` from an ordinary user session with the Omarchy shell running.
The default command does **not** install system packages. It checks `doctor`,
validates the manifest, reads the effective configuration and discovered plugins,
and prepares the private ii runtime before touching the plugin directory or shell
configuration. `bin/install --packages` first invokes `bin/setup-dependencies`
with `--install` as explicit permission to install missing official Arch packages,
pinned user fonts, and the private Python virtual environment. It does not enable
AUR installation automatically.

The checkout stays where it is; installation creates a symlink at
`~/.config/omarchy/plugins/omarchical-impulse.control-center`. A nonmatching
existing file, symlink, or directory is never replaced. Do not move the checkout
while installed.

The installer uses Omarchy's supported `listShellConfig`, `listPlugins`,
`rescanPlugins`, `setPluginEnabled`, and `enablePlugin` IPC methods. A bar layout
reference also enables the new plugin's singleton service entrypoint. The icon
is placed in the right section. The previous attempt's references are removed,
and Omarchy's built-in notification plugin is disabled **only if it was enabled**.
The installer waits until the notification bus name is released before enabling
the new plugin. Another notification daemon prevents completion; it is never
killed automatically. After activation, installation is only marked successful
once the original runtime reports ready (20-second limit), otherwise its log path
and rollback instructions are reported.

This is required: the original upstream ii `NotificationServer` must own
`org.freedesktop.Notifications`; two independent notification daemons cannot
both receive the same notifications. Other Omarchy plugins and settings remain
intact. Some Quickshell builds retain the notification D-Bus registration after
the service object is unloaded. If that happens, the installer verifies the
owner PID and command line belong to the active Omarchy shell, enables the new
service, and runs the standard `omarchy-restart-shell` command. This briefly
restarts the bar, not applications or the desktop session. An unidentified or
unrelated daemon never triggers this fallback. The restart is recorded in the
rollback metadata, and the original runtime must still report ready afterward.

A timestamped shell configuration backup and an incremental rollback record
are stored under `${XDG_STATE_HOME:-~/.local/state}/omarchical-impulse.control-center/`.
If an operation fails after mutation starts, run `bin/uninstall` to finish
rollback; the installation record is deliberately retained. Re-running install
when fully installed preserves the original rollback record.

`bin/uninstall` removes the new plugin's references, stops its private child,
restores notification ownership only when this installer changed it, and restores
the previous plugin's bar placement/settings. An already re-enabled previous
plugin is left in its current user-chosen position. Original unrelated config
is never restored wholesale over newer edits. A previous plugin with extra
`plugins[]` records or duplicate layout entries requires a narrow merge of those
records because the current public host IPC has no API to recreate them; that
merge preserves all unrelated effective configuration and checks for concurrent
file edits. Only a matching symlink created by this installer is removed; the
checkout, runtime configuration, notification history, todos, backups, and user
data are retained. The rollback record is archived after success.

Dependencies and runtime need a supported Arch/Omarchy Linux session. The
installer intentionally fails before plugin/config mutations if dependency or
manifest checks fail. It does not claim a successful live UI check merely
because installation completed.
