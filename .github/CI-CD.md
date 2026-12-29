# BeeCompose automation

## Pull requests and pushes

[CI](workflows/ci-cd.yml) runs for changes to stacks, scripts, workflows,
Dependabot, release tooling, lint configuration and the root README.

- DCLint checks Compose source. The coverage check compares service folders
  with the README, stack dependency table, CLI and per-stack Dependabot directories.
- The CLI job runs release-version tests and the shell test suite.
- [OCI validation](../scripts/validate-all-oci.sh) renders and dry-runs publication for every stack,
  including those with a runtime exclusion. The image inventory includes
  optional profiles. Vulnerability counts are advisory. A missing or
  unreadable scan fails the job so an incomplete report cannot pass.
- Each stack gets a fresh hosted runner. Three credential-dependent stacks
  run only an offline version check. Other stacks must pass their health
  checks and stay up for another 15 seconds. The runner also checks that
  every expected service exists and no daemon restarted. One-shot jobs
  must exit zero. See [testing](../docs/TESTING.md) for limits.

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

[Publication](workflows/publish-oci.yml) runs after the main CI summary
passes. It publishes the tested commit as `latest` and compares each
published stack with the checkout using the example configuration.
A published GitHub release publishes its tag and `latest`. A manual dispatch
can select one stack, leave the field blank for all, supply a tag override or
choose validation only. Only the publish job has package write access.

Review the output of `npm test` before releasing. It previews the next UTC
calendar version without creating a tag or contacting the GitHub release API.
Run `npm run release` only for an intentional release on a clean main branch.
