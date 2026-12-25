# GAW ModTools release rules

Use the [release procedure](.github/README.md) for every extension change.
The default branch of `catsfive1/gaw-modtools-extension` is the release source.

- Start from current GitHub master in a separate clean checkout. Preserve any existing work, including staging and untracked files.
- Never patch an unpacked installation directly, infer a release from a ZIP filename, or publish from another project folder.
- Keep the extension ID stable. Bump the manifest and regenerate `release/current.json` with `node scripts/release.mjs record` when packaged files change. Keep the files, tests and receipt in one pull request.
- Require the GAW release integrity check. Use only the guarded commands from a clean checkout of merged master for authorized build, deployment or distribution.
- Confirm all installed files with `node scripts/release.mjs verify --published --dir <unpacked-folder>` after a deployment. Preserve and investigate discrepancies before replacing anything.
