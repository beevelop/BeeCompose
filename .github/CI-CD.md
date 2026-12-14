# BeeCompose automation

## Pull requests and pushes

[CI](workflows/ci-cd.yml) runs for changes to stacks, scripts, workflows,
Dependabot, release tooling, lint configuration and the root README.

- DCLint checks Compose source. The coverage check compares service folders
  with the README, CLI and per-stack Dependabot directories.
- The CLI job runs release-version tests and the shell test suite.
- [OCI validation](../scripts/validate-all-oci.sh) renders every stack,
  including those with a runtime exclusion. The image inventory includes
  optional profiles. Trivy results are informational. Review skipped scans
  as gaps in coverage.
- Each stack gets a fresh hosted runner. Four credential-dependent stacks
  run only an offline version check. For other stacks, use the following criteria.
  A failed pull, failed start,
  missing container, unexpected exit, restart or unhealthy status fails its
  smoke test. Completed one-shot jobs must exit zero. The summary checks the
  number of results against discovery. Slow services can still be starting at
  the snapshot. See [testing](../docs/TESTING.md) for readiness checks.

Manual CI accepts a single runtime stack through `specific_service`.
`skip_cve_scan` skips Trivy. Configuration checks always cover the catalog.

## Updates

[Dependabot](dependabot.yml) checks GitHub Actions, npm release dependencies
and Docker Compose stacks weekly. Review changed tags for release tracks,
architecture, storage formats and upgrade order. The read-only
[Sunday check](workflows/check-versions.yml) verifies that registry manifests
for the actual Compose images still resolve. Manual runs accept an optional
stack name. Check registry authentication and rate limits before treating
a failed request as a deleted image.

## Publication

[Publication](workflows/publish-oci.yml) runs independently of CI. Protect
main with required PR checks. A push to main publishes all stacks as `latest`.
A published GitHub release publishes its tag and `latest`. A manual dispatch
can select one stack, leave the field blank for all, supply a tag override or
choose validation only. Only the publish job has package write access.

Review the output of `npm test` before releasing. It previews the next UTC
calendar version without creating a tag or contacting the GitHub release API.
Run `npm run release` only for an intentional release on a clean main branch.
