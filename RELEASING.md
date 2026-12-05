Publishing Releases
===================

1. Pull latest `main` and switch to it.

2. Set the new version in `mix.exs`, update `README.md`, and add its entry to `CHANGELOG.md`.

3. Commit your changes, then tag and push the release. Example:

   ```sh
   release=v0.1.0

   git add mix.exs CHANGELOG.md README.md
   git commit -m "Release $release"
   git tag "$release"
   git push origin main --tags
   ```

4. Wait for the "Build precompiled NIFs" workflow jobs to pass. This will attach the build artifacts
   to the GitHub release.

5. Download the builds, generate the checksum file, and commit it.

   ```sh
   mix release.prepare
   git add checksum-Elixir.YAML.Native.exs
   git commit -m "Generate checksums for $release"
   ```

6. Perform pre-publish checks and publish the package to Hex.

   ```sh
   mix release.publish
   ```
