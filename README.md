# AppleSigner

**English** · [简体中文](README.zh-CN.md) · [Download and install](#download-and-install) · [Build from source](#build-from-source) · [Report an issue](https://github.com/Yunz93/AppleSigner/issues)

AppleSigner is a native Mac app for signing and verifying macOS apps (`.app`) and iOS development packages (`.ipa`). Drop in a build, choose a signing identity from Keychain, and get a verified copy without changing the original. For Mac apps distributed outside the App Store, AppleSigner can also submit the signed copy to Apple for notarization and attach the ticket.

**Apple silicon (arm64)** · **macOS 14 or later** · **English and Simplified Chinese** · **Apache 2.0**

**[Download AppleSigner 1.2.0 for Mac (DMG)](https://github.com/Yunz93/AppleSigner/releases/download/v1.2.0/AppleSigner-1.2.0-arm64.dmg)** · [Release notes and SHA-256 checksum](https://github.com/Yunz93/AppleSigner/releases/tag/v1.2.0)

<p align="center">
  <img src="Docs/AppleSigner.en.png" alt="Signing window in dark mode with a file drop area, three signing modes, and an output folder selector" width="720">
</p>

## Download and install

1. Download the DMG above for a Mac with Apple silicon running macOS 14 or later. Both the app and disk image are signed with Developer ID and notarized by Apple.
2. Open the DMG and drag **AppleSigner** to **Applications**. If you’re upgrading, quit the previous version first and choose **Replace** when prompted.
3. Eject the disk image and open AppleSigner from Applications. To try it without a developer certificate, open **Verify Signature**, choose a signed app, and click **Verify**.

To sign your own apps, choose a mode from the table below. Automatic notarization also requires Xcode’s `notarytool` and `stapler`.

## Change the language

AppleSigner uses the first supported language in your Mac’s preferred languages and falls back to English. Use the globe menu at the bottom of the sidebar or **AppleSigner → Language** to select **English**, **简体中文** or **Follow System**. Changes take effect immediately and are saved for the next launch. macOS controls and diagnostics from Apple tools may still appear in their original language.

## Sign a Mac app

1. Open **Sign App**. Drag in one `.app` or press **⌘O** to choose it.
2. Choose a mode below. For certificate-based signing, select an identity under **Signing Certificate**. If it is missing, check that Keychain contains both the certificate and its private key, then click **Refresh Certificates**.
3. Choose a writable output folder under **Output Folder**. Click **Sign** or **Sign & Notarize**.
4. Click **Show in Finder**. By default, `Example.app` produces `Example-signed.app` alongside the original. If the name is taken, AppleSigner adds a number.

| Mode in the app | Use it for | What you need |
| --- | --- | --- |
| Ad Hoc | Testing a build on your Mac | No certificate |
| Developer | Signing with a development or distribution identity | A valid signing identity in Keychain |
| Sign & Notarize | Preparing a Mac app for direct distribution | Developer ID Application, a notary profile and internet access |

AppleSigner signs nested components before the main app. Re-signing preserves existing Mac entitlements but does not migrate team-specific capabilities or Keychain groups. Test those features if you change signing teams.

## Set up notarization

Select **Sign & Notarize** and click **Set Up Keychain Profile**. If you already use `notarytool`, enter the name of your existing Keychain profile. Otherwise, copy the setup command from the dialog and run it in Terminal.

```sh
xcrun notarytool store-credentials 'AppleSigner'
```

Follow the prompts for the developer team that issued your certificate. If you use an Apple Account, enter an [app-specific password](https://account.apple.com/) at the secure prompt. Return to AppleSigner and click **Verify & Save**. AppleSigner checks access by querying your team's submission history.

<p align="center">
  <img src="Docs/Notarization.en.png" alt="Notarization settings in dark mode with the Developer ID selector, Keychain profile setup, and automatic upload switched off" width="720">
</p>

After Apple accepts a submission, AppleSigner attaches the ticket to the signed app and checks the ticket, code signature, and Gatekeeper assessment. Wait for these checks to finish before distributing the app.

- **Interrupted submission** — Once Apple returns a submission ID, open **History** and choose **Resume**. Keep the signed copy at its original path. Stopping the local task does not cancel Apple's processing.
- **Rejected submission** — Check the diagnostic in History, fix the reported issue, then sign and submit a new build. See [Apple's notarization guide](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).

## Re-sign an iOS package

Drop an unencrypted development `.ipa` into **Sign App**. Choose a matching Apple Development or Apple Distribution identity. Under **Provisioning Profiles**, use the embedded profiles or select the `.mobileprovision` files for the main app and its extensions together.

AppleSigner keeps the bundle ID, checks profile validity, certificate membership and entitlements, then repacks and verifies the IPA. The archive must contain one main app in `Payload`. Device registration, installation and decryption are outside the scope of this tool.

## Verify without signing

Open **Verify Signature**, choose an app or IPA, and click **Verify**. This checks signed code and sealed resources without changing the input. A valid signature alone does not establish that software is safe, notarized or installable on a specific device.

<p align="center">
  <img src="Docs/Verification.en.png" alt="Verification result in dark mode showing the signed copy, bundle ID, component count, and ad hoc identity" width="720">
</p>

## Build from source

Use Xcode 16 or later with Swift 6. The build has no third-party dependencies.

```sh
git clone https://github.com/Yunz93/AppleSigner.git
cd AppleSigner
./Scripts/build.sh
open dist/AppleSigner.app
```

The script creates an ad hoc signed build for your Mac. To keep it in Applications, quit AppleSigner and drag `dist/AppleSigner.app` into the Applications folder in Finder. You can also open `Package.swift` in Xcode. Run `swift test` from the project root to run the tests.

## Privacy and support

- Only sign software you trust and have permission to sign. Signing runs on your Mac. Private keys stay in Keychain. Developer ID signing requests a secure timestamp from Apple.
- Only notarization uploads the signed app to Apple. **Sign and upload on drop** is separate from automatic local signing and is off by default. Choosing a file with **⌘O** never starts an upload.
- Preferences and the last 50 operations are stored locally. History can include paths, diagnostics and submission IDs. Clearing it also removes saved resume entries.

When [reporting a problem](https://github.com/Yunz93/AppleSigner/issues), include the macOS version, signing mode and steps to reproduce. Remove personal paths and account details. Never attach private keys, passwords or provisioning profiles.

Licensed under the [Apache License 2.0](LICENSE).
