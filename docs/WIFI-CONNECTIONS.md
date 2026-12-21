# Wi-Fi connection repair — 2026-12-10

Follow-up: the production runtime had been launched from SSH and still belonged
to a remote logind session. NetworkManager rejected joins and radio controls
with "Not authorized to control networking", independent of the password flow.
The launcher now moves a process on the real desktop bus out of a logind session
scope into a transient systemd user scope before starting Quickshell. This uses
the active desktop user's existing policy; it adds no polkit rules or privileges.
Private test buses remain isolated. `tests/test-desktop-scope.py` covers the
remote scope, already-managed scope, and private-bus cases. Read-only
`nmcli general permissions` checks demonstrate the authorization difference;
they do not attempt a physical join or change existing connections.
Installed on archultra and restarted on 2026-12-10: the live runtime is ready
in `user@1000.service/app.slice/run-….scope`; network-control, profile changes,
Wi-Fi radio controls, and scans report `yes` in the desktop user scope.

The upstream password handler modified an existing SSID-named profile, so it
could not create a new connection. It also restarted the previous process after
clearing `wifiConnectTarget`, producing a null-target exception on completion.

The small, provenance-locked integration patch preserves the upstream service
and in-panel dialog. Password submission now runs `nmcli --ask device wifi
connect` with the selected SSID/BSSID and supplies the secret over stdin. No
password is placed in shell text, argv, environment, or application logs. The
selected access point is retained through the operation and temporary password
fields are cleared after submission/cancellation. Empty/multiline inputs are
rejected. Failures show a generic user-visible message without echoing secrets.
Enterprise/802.1X and hidden-network setup remain in the existing Details editor.

The service refreshes access points on NetworkManager events, refreshes on
panel open, and reconciles every five seconds only while the panel is open.
It retries the event subscription if the monitor stops. The Linux monitor
helper ties the subscription to its Quickshell parent, including forced exits.
Empty connection
output clears the last network name and signal. Refresh in the Wi-Fi dialog
requests a scan; ordinary polling only reads cached access points. Opening the
dialog reads current state without changing connectivity. Disconnected Ethernet
is no longer mistaken for connected Ethernet. Pending access points survive
refreshes until the connection/password operation ends.

## Verification

- `node tests/test-network.cjs`: actual service JavaScript, fake processes;
  password submission, retry/null guards, concurrent attempts, errors, SSID
  changes/escaped colons, empty/disconnected state, retained pending objects,
  and refresh wiring.
- `bash tests/network-smoke.sh "$PWD"`: actual Quickshell service on archultra,
  offscreen with isolated D-Bus and fake `nmcli`. Exercises password retry,
  closed-panel event updates without polling, open-panel refresh and fallback
  polling, explicit scans, and monitor cleanup on normal and forced exits.
  No real connectivity changes.
- `bash tests/components-smoke.sh "$PWD"`: actual dialog/tile construction in
  an isolated profile and bus, no device actions.
- Source/provenance, profile, installer, and whitespace checks passed.
- Installed runtime reports ready; installed source/provenance verification
  passes. A read-only QML probe using the installed service matched the actual
  NetworkManager device name and active access-point state. Existing networking
  was left untouched. The pre-existing installed source checker was also updated
  to recognize the already-installed workspace namespace; its old version was
  backed up with the Wi-Fi files.

A physical join to a new access point has not been performed by the agent;
no existing connection was disconnected or password read for testing.
