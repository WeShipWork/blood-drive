# Release Blood Drive

These steps belong to the owner: they need the owner's Apple account, keychain and GitHub login. `./drive release` makes the files and publishes nothing. Run each command in the folder of the repository.

## Once: the identity

macOS gives the two permissions to a signature. So the first public release decides which signature each later one must have.

1. **Join the Apple Developer Program** at <https://developer.apple.com/programs/>. Only the account holder can make the certificate of the next step.
2. **Make a certificate of the kind "Developer ID Application".** In Keychain Access: Certificate Assistant, Request a Certificate From a Certificate Authority, Saved to disk. Upload that file at <https://developer.apple.com/account/resources/certificates>, download the certificate, and open it.

   ```sh
   security find-identity -v -p codesigning
   ```

   You see one line with `"Developer ID Application: NAME (TEAM)"`. Export this identity with its key from Keychain Access, and keep the file and its password in a safe place.
3. **Save the login for Apple's check** under the name `blood-drive`. It needs an app-specific password from <https://account.apple.com>. The command asks for that password and keeps it in your keychain.

   ```sh
   xcrun notarytool store-credentials blood-drive --apple-id YOUR_APPLE_ID --team-id TEAM
   ```

   You see `Credentials validated`.
4. **Switch on immutable releases** on GitHub: Settings of the repository, section "Releases", "Enable release immutability". From then on, [nobody can change the tag or the files of a published release](https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/immutable-releases), also not with a stolen login. The vision add-on needs this: its only proof is the SHA-256 in the same release. It holds for later releases only, so do it before the first one. A draft stays open for changes until you publish it.

## Once: a signature for Windows

A release works without it. [Smart App Control](https://learn.microsoft.com/en-us/windows/apps/develop/smart-app-control/overview) of Windows 11 blocks "unknown, unsigned code" where it is on, unless Microsoft knows this exact file as good. The installer stops there, changes nothing and repeats the words of Windows.

- **SmartScreen asks about a file that a browser loaded.** The installer loads the archive with PowerShell, which puts no such mark on it. A person who loads the archive in a browser and opens the program sees "Windows protected your PC", and must choose "Run anyway". Without a signature, [each version starts without a reputation](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/smartscreen-reputation).
- **To sign**, get a certificate from an authority that Windows trusts, such as [Artifact Signing](https://learn.microsoft.com/en-us/azure/trusted-signing/) of Microsoft. Write a script that signs the one file it gets, at that place, and name it in `DRIVE_SIGN_WINDOWS` for `./drive release`. The archive and its hash come after the signature.

## Each release

1. **Set the version** in `driver/base/rpc.blood`, the line `pub const VERSION`. It has three numbers, such as `0.2.0`, and no other file repeats it. For the first release, also change the README as [below](#the-readme-on-the-day-of-the-first-release). Commit.
2. **Test.**

   ```sh
   ./drive check
   ./drive app && ./drive vm run './drive-vm-harness installer'
   ./drive linux run '~/drive/bin/linux-harness installer'
   export DRIVE_WINDOWS_HOST=COMPUTER
   ./drive windows build && ./drive windows installer
   ```

   The first command ends without an error. The commands with `installer` print lines that start with `pass`, and none with `FAIL`. The one for Linux needs Docker, and so does the next step: Blood links the programs for Linux only on Linux. COMPUTER is the one that holds the [Windows test machine](windows.md#the-test-machine). The program and the vision add-on for Windows are made there too, so the next step needs the same variable.
3. **Make the package.** macOS can ask for the password of your keychain, and Apple's check takes some minutes.

   ```sh
   DRIVE_SIGN="Developer ID Application: NAME (TEAM)" DRIVE_NOTARY=blood-drive DRIVE_WINDOWS_HOST=COMPUTER ./drive release
   ```

   You see `This is a PUBLIC package`, and `dist/release` is there only when the whole package is. If you see `PRIVATE` or `TEST`, do not publish it. The folder holds `install.sh`, `Blood-Drive-VERSION.zip`, `Blood-Drive-VERSION.zip.sha256`, for Linux `install-linux.sh` and the two archives `Blood-Drive-VERSION-linux-arm64.tar.gz` and `…-x86_64.tar.gz`, for Windows `install.ps1` and `Blood-Drive-VERSION-windows-x64.zip`, and the vision add-on for `macos-arm64`, `linux-arm64`, `linux-x86_64` and `windows-x86_64`: an archive `blood-drive-vision-…zip` and a card `blood-drive-vision-…json` for each. The add-on needs its icon model and its text models in `~/.cache/blood-drive-vision`. [vision.md](vision.md) says how to make one, and `./drive release FOLDER` takes it from another place.

   After the first public package, run the `cp` command that it prints, and commit `driver/app/signer.txt`. From then on, `./drive release` makes no package with another signer, because it would take the permissions of each person who updates.
4. **Try the package on this Mac**, before anybody else gets it.

   ```sh
   BLOOD_DRIVE_DOWNLOADS="file://$PWD/dist/release" sh dist/release/install.sh
   ~/.local/bin/blood-drive permissions
   ```

   You see `Blood Drive VERSION is in /Applications/Blood Drive.app`, and then the two dialogs of macOS. For an update, the second command answers at once that both are on.
5. **Push the commit and the tag.** For the first release, make the repository public first, in its settings on GitHub. The download does not work from a private repository.

   ```sh
   git tag vVERSION
   git push origin HEAD vVERSION
   ```
6. **Upload a draft, read it, then publish it.** A draft is visible to you only.

   ```sh
   gh release create vVERSION --verify-tag --draft --title "Blood Drive VERSION" --generate-notes dist/release/*
   gh release edit vVERSION --draft=false --latest
   ```

   After the first command, open the draft on GitHub. It must hold each file of `dist/release`.
7. **Install it in the way of everybody else.**

   ```sh
   curl -fsSL https://github.com/WeShipWork/blood-drive/releases/download/vVERSION/install.sh | sh
   ~/.local/bin/blood-drive call check_for_update
   ```

   The first command says that the version is already there. The second one says `up_to_date`. An older version says `update_available` and shows this same install command.

   Run the same two commands on a computer with Linux. Nobody signs the programs for Linux: `install.sh` holds the hash of `install-linux.sh`, and that one the hashes of the archives.

   On a computer with Windows, run the first command in PowerShell and the second one in a new terminal:

   ```powershell
   powershell -c "irm https://github.com/WeShipWork/blood-drive/releases/download/vVERSION/install.ps1 | iex"
   & "$env:LOCALAPPDATA\Programs\blood-drive\blood-drive.exe" call check_for_update
   ```

   The first one says "they work" for controls, for pictures, and for clicks and keys. Log out and in again: the app then runs, and no window came up.

Never change the files of a published release. The installer holds the hash of its archive, and people may have read it. Make a new version instead.

## Release through GitHub Actions

`.github/workflows/release.yml` builds all four targets (`macos-arm64`, `linux-arm64`, `linux-x86_64`, `windows-x64`) without local Docker or `DRIVE_WINDOWS_HOST`:

- **`linux-windows` (`ubuntu-24.04`):** builds `linux-arm64`, `linux-x86_64`, and `windows-x64` on one standard x86_64 runner (no ARM Linux or Windows runners needed).
- **`macos` (`macos-26`, in parallel):** builds `Blood Drive.app` and packages `install.sh`. If Apple signing secrets (`APPLE_CERTIFICATE_P12_BASE64`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_SIGN_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD`) are set on the repository, it signs with Developer ID and notarizes; otherwise it signs ad hoc.
- **Vision add-ons (optional):** set repository secret or variable `VISION_WEIGHTS_URL` to a `.tar.gz` or `.zip` archive containing `model-VERSION/` and `text-VERSION/` to bundle `blood-drive-vision-VERSION-*` alongside the core binaries.

Push a tag matching `driver/base/rpc.blood` (e.g. `git tag v0.1.0 && git push origin v0.1.0`) or dispatch the workflow manually. By default it creates a **draft** release; inspect it and publish with `gh release edit vVERSION --draft=false --latest`.

### When GitHub Mac runners queue (or to sign with your local Keychain)

Dispatch the workflow with `skip_macos=true` so `ubuntu-24.04` builds Linux and Windows right away, then finish macOS locally on your Mac:

```sh
gh workflow run release.yml -f skip_macos=true
# once the run finishes:
DRIVE_SIGN="Developer ID Application: NAME (TEAM)" DRIVE_NOTARY=blood-drive \
  sh driver/app/finish-release.sh <run-id>
```

Leave `DRIVE_SIGN` and `DRIVE_NOTARY` unset for an ad-hoc build. `finish-release.sh` puts the complete release into `dist/release` and prints the `gh release create --draft` command.

## When a step fails

- **`Apple refused the app`**: the list above that line names each file and its fault.
- **`the signer is not the one of the last release`**: no package was made. The certificate belongs to another team. A renewed certificate of the same team is fine, because the requirement names the team and not the certificate.
- **A release is bad**: publish a newer version. To take a release away, run `gh release delete vVERSION`. `check_for_update` then finds the one before it.

## The README on the day of the first release

Replace the first paragraph of "Get it" with this text, and put the heading `### Build it yourself` above "You can build what exists today":

````markdown
You need a Mac with Apple silicon and macOS 15 or newer, a computer with Linux and a desktop on X11, or a computer with Windows 10 version 2004 or newer. On arm64 it must be Windows 11.

On a Mac and on Linux:

```sh
curl -fsSL https://github.com/WeShipWork/blood-drive/releases/latest/download/install.sh | sh
~/.local/bin/blood-drive permissions
```

The first command puts the app into Applications, without sudo, and the command `blood-drive` on the PATH of each new terminal. [Read the script](driver/app/install.sh) first if you like. The second command opens the dialogs of macOS for the two permissions, Accessibility and Screen & System Audio Recording. You grant them once, and an update keeps them.

On Linux, the same first command puts one program into `~/.local/bin`, starts it at each login, and says what works. [Read that script](driver/app/install-linux.sh) too. Apps that run already may need a new start, because Chromium and Qt ask only then whether somebody reads their controls.

On Windows:

```powershell
powershell -c "irm https://github.com/WeShipWork/blood-drive/releases/latest/download/install.ps1 | iex"
```

This puts one program into your own folder `%LOCALAPPDATA%\Programs\blood-drive`, without rights of an administrator. It adds that folder to your Path, starts the app at each login, and says what works. [Read that script](driver/app/install.ps1) too. Nobody signed the program yet, so Windows 11 refuses it where Smart App Control is on. Do not open the terminal as administrator: an agent would then reach the windows of administrators too.

**Update:** run the first command again. In a new terminal, `blood-drive call check_for_update` says if there is a newer version.
**Remove on a Mac and on Linux:** `curl -fsSL https://github.com/WeShipWork/blood-drive/releases/latest/download/install.sh | sh -s -- --uninstall`
**Remove on Windows:** `powershell -c "& ([scriptblock]::Create((irm https://github.com/WeShipWork/blood-drive/releases/latest/download/install.ps1))) -Uninstall"`
````

Leave out the sentence about the signature when `DRIVE_SIGN_WINDOWS` signed the program.

More places say that you build from source: the row "Install" of the table in "Beside Cua Driver", and "There is no download yet" in "Get it".
