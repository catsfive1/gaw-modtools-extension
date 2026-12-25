# GAW ModTools

GAW ModTools is a Chrome Manifest V3 extension for moderators of greatawakening.win. It includes a moderation console, shared flags, an audit log, user triage and a review queue.

The [release record](../release/current.json) identifies the version and SHA-256 of every distributable file. See the [changelog](../CHANGELOG.md), [privacy notice](../PRIVACY.md) and [security policy](../SECURITY.md). The [README inside the extension](../README.md) is retained byte for byte with the release, including its historical version label.

## Verify a checkout

Use a full clone with Git, Node.js 22+ and PowerShell 7. No npm dependencies are required for these checks.

```powershell
node scripts/release.mjs verify
node --test scripts/release.test.mjs
./scripts/test-release-archive.ps1
```

Use `node scripts/release.mjs verify --published --dir <unpacked-folder>` for a read-only comparison with GitHub master and an unpacked installation. This checks the extension ID, manifest, JavaScript syntax, exact file list and every checksum. The release workflow also runs the regression suites on pull requests and master.

## Ship a change

1. Branch from the current GitHub master. Keep unfinished edits in their own checkout. Never patch an installation or build from an unrelated source folder.
2. Update the release files, bump the manifest version and run `node scripts/release.mjs record`. Review the changed checksums. Commit the release record with the corresponding files, update the changelog and open a pull request. Changes to the file list or extension identity require an explicit review of the verifier.
3. Wait for **GAW release integrity** and merge. In a clean, up-to-date checkout run `node scripts/release.mjs verify --published`. The release commands stop if GitHub is unreachable, HEAD differs from master, or tracked files are dirty.
4. Use `scripts/build-zip.ps1` for the verified distribution ZIP. Use `scripts/deploy-unpacked.ps1` separately for the existing local installation. It checks the previous install against recorded history, backs it up, copies only the release files and verifies the result. Reload the existing extension after deployment. Use `scripts/publish-to-drive.ps1` only for an authorized distribution.
5. Compare the unpacked folder and the ZIP with the release record before closing a release. Archive the verified package and retain independent release evidence. GitHub source archives include development files and are unsuitable for installation.

## December 6, 2026 archive

The verified 10.50.8 source archive, `GAW-ModTools-src-v10.50.8.zip`, had SHA-256 `c54d1925fffe568cdf7a2c29c24dfbe371aab61671d322b4226b6330462e15a6`. The import preserves all 11 entries beneath its extension-ID directory. Repackaging can change ZIP metadata, so compare the individual file hashes for rebuilt packages.
