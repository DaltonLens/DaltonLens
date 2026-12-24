# Releasing DaltonLens

How to publish a new version on GitHub and in the
[Homebrew tap](https://github.com/DaltonLens/homebrew-tap). The signing of the macOS app is
explained in [macos-release.md](macos-release.md).

The examples use version `2.6`. For a release candidate, use a version like `2.6rc1` in all the
steps, including the tag and the cask.

## 1. Set the version

Change `PROJECT_VERSION_MAJOR` and `PROJECT_VERSION_MINOR` in the main `CMakeLists.txt`. For a
release candidate the minor version is for example `6rc1`. Then commit and push.

The packages contain the version and the commit, so build them after this commit.

## 2. Build the packages

Build all of them from the same commit.

### macOS

The app is built and signed on a Mac, see [macos-release.md](macos-release.md#building-the-app):

```bash
scripts/release-macos.sh <commit>
```

It creates `build/release-macos/DaltonLens-macOS.zip`.

### Windows and Linux

Start the `Build Release Artifacts` workflow on the branch to release. It has to be started
manually, pushing a `release/...` tag does not do it.

```bash
gh workflow run release.yml -R DaltonLens/DaltonLens --ref master
gh run list -R DaltonLens/DaltonLens --workflow release.yml --limit 1
```

Once it is done, download the packages with the ID of that run:

```bash
gh run download <run-id> -R DaltonLens/DaltonLens --dir release-2.6
```

| Folder | Files to publish |
|---|---|
| `DaltonLens for Windows` | `DaltonLens-2.6-win64.exe` |
| `DaltonLens for Linux` | `DaltonLens-2.6-Linux-amd64.tar.gz` and the source package, `DaltonLens-2.6.zip` |

Try the packages on each platform before publishing them.

## 3. Publish the GitHub release

The tag has to be `release/<version>` and the macOS file `DaltonLens-macOS.zip`, because the
Homebrew cask uses them to find the download. Write the release notes in a file first.

```bash
gh release create release/2.6 -R DaltonLens/DaltonLens --target <commit> \
  --title 2.6 --notes-file notes.md <files to publish>
```

`<commit>` is the full hash of the commit that was built. Add `--prerelease` for a release
candidate, so that GitHub keeps showing the previous version as the latest one.

Do not replace the macOS zip of a published release. The cask has its checksum, so the
installation would fail. Publish a new version instead.

## 4. Update the Homebrew cask

Get the checksum of the published file:

```bash
curl -sL https://github.com/DaltonLens/DaltonLens/releases/download/release/2.6/DaltonLens-macOS.zip | shasum -a 256
```

In a clone of [homebrew-tap](https://github.com/DaltonLens/homebrew-tap), update `version` and
`sha256` in `Casks/daltonlens.rb`. Then check it, commit and push:

```bash
brew style Casks/daltonlens.rb
```

Everybody gets the version of the cask with `brew upgrade`, including the release candidates.

## 5. Test the installation

On a Mac, quit DaltonLens first. If `/Applications/DaltonLens.app` was not installed with
Homebrew, move it somewhere else.

```bash
brew update
brew install --cask daltonlens/tap/daltonlens   # or brew upgrade --cask daltonlens
```

Check that:

- The app opens without `Open Anyway`.
- Grabbing a region works. After an upgrade, macOS should not ask for the Screen Recording
  permission again.
- The Help window shows the new version.

Homebrew does not quit the app when it upgrades it. The previous version keeps running until
DaltonLens is restarted.
