# Package Factory

Use this guide when changing the package set. An existing signed ISO checkpoint
needs **no** package rebuild. Start with [build storage](build-storage.md)
for that workflow. A Git push alone does not update a device.

## Follow a package from source to client

1. Select a profile under [configs/packages](../configs/packages). `both.list`
   combines the seed and desktop sets. `full-i3.list` describes the desktop.
   `ooonana-cloud.list` and `ooonana-repo.list` are smaller starting points.
2. Use [the builder](../scripts/build-package-repo.sh) in a fresh staging
   directory. Check `bash scripts/build-package-repo.sh --help` for the required
   inputs. Never point `--clean` at a signed generation or a recovery copy.
3. [The importer](../scripts/import-apk-package.sh) converts selected APK
   payloads into Ooonana archives. Keep their userland branch consistent.
   The 0.10 candidate uses Alpine v3.24 payloads. Build native components with
   the pinned sources. [Kernel packaging](../scripts/build-kernel-package.sh)
   and [Qt portal provenance](../packages/qt-portal/README.md) have separate inputs.
4. Verify package metadata, archives, dependencies, hooks, index, manifest and
   signing key. Publish the checked staging directory as an immutable generation
   using [the generation publisher](../scripts/publish-repo-generation.py).
   Keep the private key local. Verify using the independently trusted public key.
5. Confirm `CURRENT` resolves to the intended `generations/<digest>` before
   using it for a build. Never patch a published hardlinked archive in place.
   The ISO check verifies the matching Core and native package provenance.

## Publication options

The [GitHub workflow](../.github/workflows/build-ooonana-packages.yml) has
separate build and distribution options. GitHub Releases can hold the
`ooonana-package-repo.tar.gz` backup. GitHub Pages, GitLab Pages and
Cloudflare R2 can serve repository files directly. Check [GitLab CI](../.gitlab-ci.yml)
for its branch rules and size guard before planning a deployment.
[The R2 publisher](../scripts/publish-r2-repo.sh) needs credentials supplied
outside Git. A successful regression job alone proves no deployment.

## Check a client

```sh
ooonana sources
ooonana repo doctor
ooonana update
ooonana list --upgradeable
ooonana search nano
ooonana show nano
ooonana get nano --dry-run
```

The direct cloud source is `https://ooonana.gitlab.io/ooonana-repo`.
The signed candidate and extras feeds may also be present. Check the actual
source list before changing anything. Archive downloads happen on demand.
After `ooonana get nano`, inspect `ooonana files nano` and `ooonana verify nano`.
An offline refresh may use a previously verified snapshot. Resolve refresh
errors before interpreting an empty plan as a fully current system.

See [updates, signing and recovery](backend-update-policy.md) for source
trust, failure handling and major upgrades.
