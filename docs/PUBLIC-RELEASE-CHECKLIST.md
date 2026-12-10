# Public release readiness

Trevor authorized publishing the native implementations as the default `main`
branches on 2026-12-10, with old GitHub source versions preserved on `deprecated`.
This is a development-source publication, not a claim of stable-release readiness.
The checks below remain the gate for a tagged stable release.

## Verified locally and on archultra

- Original vendored source inventory and documented runtime patch hashes pass.
- Private-player tests cover transport, artwork, Raise and concrete bar styling.
- Real Omarchy wrapper tests cover geometry, fixed width, click registration and
  queued host actions. Native compact input is transparent to host gestures.
- Reload stacking is independent of surface creation order; bar surfaces are
  slot-sized overlays. The popup retains native input.
- Slim workspace model and wrapper checks pass. Installed state was compared
  against compositor state, not inferred from runtime readiness.

## Before a tagged stable release

1. Exercise an actual drag/drop across sections, cancellation and removal;
   click-target registration is tested, but a live pointer drag and its ghost
   preview have not been verified. Apply the same integration to workspace
   controls if they should be host-draggable.
2. Test clean install, upgrade, disable, uninstall and rollback on a fresh
   Omarchy profile with no legacy widget. Replace the manual shared-runtime
   staging/provenance steps with a version-checked, idempotent integration path.
3. Test multiple monitors, scale changes, vertical/bottom bars, resource-meter
   growth, no-player/player exit, long titles and host/runtime restart order.
4. Package one shared runtime with explicit component/dependency versions and
   notification ownership handoff; avoid several independently copied runtimes.
5. Review license/attribution for the complete distribution, publish matching
   source and patches, and exclude rollback directories, personal configs,
   credentials, profiles and screenshots. The MPRIS tracked-file spot check
   found no personal runtime artifacts; that is not a full distribution audit.
6. Update names, installation instructions, supported interactions and known
   limitations. Build an archive and run source-hash verification on that archive.

The concrete host input, width setting and documentation gaps found during
this review are fixed in development source. Source publication is authorized; these remaining release gaps are not waived.

Publication packaging check (2026-12-10): current Omarchy validation rejects
internal symlinks. Native namespace modules are now packaged as ordinary
directories, byte-checked against canonical `native/` adapters. Refresh them
with `python3 bin/sync-native-modules` after changing native adapter sources.

Archive verification (2026-12-10): all three packages pass current Omarchy
plugin validation. Source hashes, profile/installer tests, colors, Wi-Fi QML,
passive dialog construction, MPRIS fixture transport/style/Raise, and workspace
model/wrapper checks pass. The Control Center wrapper test's error matcher was
corrected so its intentional `WRAPPER_PROCESS_FAILURE_COUNT` result is not
misclassified as a compile/create failure. The archive runtime loads and reports
ready, but the full panel smoke test failed its assertion that the panel remain
open two seconds after opening. No QML load exception appeared in that run;
the cause is unresolved. Sustained-open/focus behavior and the remainder of that
full smoke test must be rechecked before calling this a stable release.

The archive MPRIS fixture also reported zero Cava points on its final run,
although title/style, transport and artwork activation completed; the earlier
development-checkout run reported 50 points. Cava/popup timing in archive runs
remains unverified. Neither the full-panel assertion nor visualizer failure is
being treated as a stable-release pass.

Branding: plugin IDs now use `omarchical-impulse.control-center`,
`omarchical-impulse.mpris`, and `omarchical-impulse.workspaces`. These repositories
are GitHub source distributions; none has been published to the plugin store.
Existing private profile data paths are intentionally unchanged.
