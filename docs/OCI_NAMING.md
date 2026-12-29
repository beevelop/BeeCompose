# BeeCompose OCI tags

A BeeCompose artifact is a Docker Compose definition. Its name matches the
directory under `services/`. Find the exact path in the
[service catalog](../README.md#select-a-service-to-deploy).

| Reference | What it selects |
|---|---|
| `oci://ghcr.io/beevelop/metabase:latest` | The most recently published Metabase stack |
| `oci://ghcr.io/beevelop/metabase:v26.12.1` | The stack from BeeCompose release `v26.12.1` |
| `metabase/metabase:v0.66.3.4` | An application container image used by a stack |

The [publisher](../.github/workflows/publish-oci.yml) updates `latest` after
successful main CI. Publishing a GitHub release updates both its release tag
and `latest`. A maintainer can also dispatch publication manually for a chosen
stack or tag. Application versions and private environment files do not set
the artifact tag.

## Choose a release

Use the [BeeCompose release list](https://github.com/beevelop/BeeCompose/releases)
and check that the stack existed under that name at that release. For example,
use `silo` only on revisions that include the [rename and volume migration](../services/silo/README.md#upgrading-an-existing-store).
Use the old artifact and environment file to stop an existing `minio` project.

Inspect the images before starting. The example below compares release
`v26.12.1` with `latest` without starting containers or printing credentials.
Use your actual private environment file.

```bash
for tag in v26.12.1 latest; do
  printf '%s\n' "$tag"
  docker compose -f "oci://ghcr.io/beevelop/metabase:$tag" \
    --env-file .env.metabase --profile '*' config --images
done
```

Image defaults and override names can change across releases.
[Review the migration table](IMAGE_OVERRIDES.md) before switching.
Pinning an artifact selects a Compose definition. Images using rolling
tags such as `latest` can still change. Record the deployed image digests
and back up state before an upgrade.

## Pin the CLI

In a deployment directory, `bc init v26.12.1` creates a `.beecompose` file
if none exists. Edit its `BEECOMPOSE_VERSION` to change an existing pin.
An exported `BEECOMPOSE_VERSION` overrides the file, and `-v` takes priority
over both. With neither, the CLI uses `latest`.

```bash
bc -v latest metabase config --images
bc -v v26.12.1 metabase config --images
```

## Keep the right volumes

Keep the same project name and check the resolved Docker volume names
before recreating a service. Moving a project or changing a volume override
can make an existing database appear empty. Compare the configured names
with the volumes mounted in the running deployment.

```bash
docker compose -f oci://ghcr.io/beevelop/metabase:latest \
  --env-file .env.metabase config --format json |
  jq '{name, volumes: (.volumes | map_values(.name))}'
docker inspect metabase-postgres \
  --format '{{range .Mounts}}{{println .Destination .Name}}{{end}}'
```

A matching volume name does not make a database major upgrade safe.
Read the [upgrade notes](../README.md#upgrade-notes) and rehearse a restore
on a separate volume first.
