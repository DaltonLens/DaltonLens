# Signing the macOS app

The macOS app is signed with a self-signed certificate called `DaltonLens Open Source`.
We do not pay for an Apple Developer account, so the app is not notarized and users have
to approve it once after downloading it.

Always sign with the same certificate. macOS ties the Screen Recording permission to it,
so users would have to grant the permission again after a change.

See [releasing.md](releasing.md) for all the steps to publish a new version.

## Verifying a download

The public certificate is [DaltonLens-signing.pem](DaltonLens-signing.pem). Its SHA-1
fingerprint, which macOS uses to identify the signer, is:

```
2802CD1D58D05EF96A177B40AA4F900DB0CADC33
```

To check that an app was signed with it and has not been modified since:

```bash
codesign --verify --strict --verbose=2 \
  -R='identifier "org.daltonlens.DaltonLens" and certificate leaf = H"2802CD1D58D05EF96A177B40AA4F900DB0CADC33"' \
  DaltonLens.app
```

The last line should be `explicit requirement satisfied`. Any other result means that the
app is not an official build, or that it was modified.

To check the fingerprint of the certificate file itself:

```bash
openssl x509 -in docs/DaltonLens-signing.pem -noout -fingerprint -sha1
```

## Opening the app for the first time

1. Open DaltonLens. macOS refuses because it cannot verify the developer.
2. Go to System Settings > Privacy & Security, scroll down to Security and click `Open Anyway`.
3. Grab a screen region, and enable DaltonLens in the Screen Recording settings when asked.

Step 2 can be replaced with a command. It removes the mark that macOS puts on downloads, so
macOS no longer checks this copy of the app. Only do it after [verifying](#verifying-a-download)
the download:

```bash
xattr -dr com.apple.quarantine /Applications/DaltonLens.app
```

This has to be repeated for each new version. There is no command to approve every app signed
with our certificate: trusting the certificate does not replace the notarization by Apple.

## Building the app

The release is built on a Mac that has the private key in its keychain, see
[below](#setting-up-the-key-on-another-mac):

```bash
scripts/release-macos.sh [commit]
```

It builds a clean checkout of the commit for Intel and Apple Silicon, runs the tests, signs the
app, and creates `build/release-macos/DaltonLens-macOS.zip`. Then it extracts the zip and checks
its signature, that both architectures are there, and that the hardened runtime is enabled. This
prevents other programs from using the permissions of DaltonLens.

The script prints the checksum for the Homebrew cask. It does not publish anything.

Do not use the app of a regular build for a release. Unless `DALTONLENS_CODESIGN_IDENTITY` is
set, CMake signs it with an Apple Development certificate if there is one, or with an ad-hoc
signature.

## Setting up the key on another Mac

The private key must never be committed. The maintainer has a backup of the certificate and
its key in a password-protected file, `DaltonLens-signing.p12`. To install it, open Keychain
Access, select the `login` keychain, and use File > Import Items.

Then check that it is there:

```bash
security find-identity -p codesigning | grep "DaltonLens Open Source"
```

`CSSMERR_TP_NOT_TRUSTED` is expected for a self-signed certificate, and signing still works.
The first time, macOS asks whether `codesign` can use the key. Choose `Always Allow`.

The certificate expires in December 2046.
