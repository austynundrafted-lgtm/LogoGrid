<!-- shared-workspace-2026 -->
## LogoGrid release guide

Open the repository root. Use `austynundrafted-lgtm/LogoGrid` on GitHub. The default branch at setup was `logogrid-app`.

**Destination** — Use com.austyn.logogrid. Distinguish the direct Mac build from the sandboxed Mac App Store build. Confirm the App Store checklist is available before preparing a store build.

**Before building** — Record the intended change, screen or output and user role. Check the exact source revision, pending files and production settings. A data correction and an application release are different tasks.

**Checks** — Run the seven Node engine suites. Verify both variants, app entitlements and version before distribution. Use native CPU optimizations only for local tests.

**When authorized** — Record the revision, version and build number. Test the signed Mac package for the intended channel and verify the published install.

**Release log** — For each release record the date, revision, environment, build or deployment ID, device or preview checks, approval and live verification. Keep local, uploaded, approved and live states distinct.
<!-- /shared-workspace-2026 -->
