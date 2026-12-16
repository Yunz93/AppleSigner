# AppleSigner

**English** · [简体中文](README.zh-CN.md) · [Build and install](#build-and-install) · [Report an issue](https://github.com/Yunz93/AppleSigner/issues)

AppleSigner is a native Mac app for signing and verifying macOS apps (`.app`) and iOS development packages (`.ipa`). Drop in a build, choose a signing identity from Keychain, and get a verified copy without changing the original. For Mac apps distributed outside the App Store, AppleSigner can also submit the signed copy to Apple for notarization and attach the ticket.

**macOS 14 or later** · **Simplified Chinese interface** · **Apache 2.0**

<p align="center">
  <img src="Docs/AppleSigner.png" alt="The signing window with a file drop area, three signing modes, and an output folder selector" width="720">
</p>

## Build and install

AppleSigner is currently available as source code. On a Mac with Xcode 16 or later and Swift 6, open Terminal and run the following commands. The build uses no third-party packages.

```sh
git clone https://github.com/Yunz93/AppleSigner.git
cd AppleSigner
./Scripts/build.sh
open dist/AppleSigner.app
```

The script creates an ad hoc signed build for your Mac. To keep it in Applications, quit AppleSigner and drag `dist/AppleSigner.app` into the Applications folder in Finder. You can also open `Package.swift` in Xcode. Run `swift test` from the project root to run the tests.

## Sign a Mac app

1. Open **应用签名** (Sign). Drag in one `.app` or press **⌘O** to choose it.
2. Choose a mode below. For certificate-based signing, select an identity under **签名证书**. If it is missing, check that Keychain contains both the certificate and its private key, then click **刷新证书** (Refresh).
3. Choose a writable output folder under **输出位置**. Click **开始签名** (Sign) or **签名并公证** (Sign and notarize).
4. Click **在访达中显示** (Show in Finder). By default, `Example.app` produces `Example-signed.app` alongside the original. If the name is taken, AppleSigner adds a number.

| Mode in the app | Use it for | What you need |
| --- | --- | --- |
| 临时签名 · Ad hoc | Testing a build on your Mac | No certificate |
| 开发者签名 · Developer | Signing with a development or distribution identity | A valid signing identity in Keychain |
| 签名 + 自动公证 · Sign and notarize | Preparing a Mac app for direct distribution | Developer ID Application, a notary profile and internet access |

AppleSigner signs nested components before the main app. Re-signing preserves existing Mac entitlements but does not migrate team-specific capabilities or Keychain groups. Test those features if you change signing teams.

## Set up notarization

Select **签名 + 自动公证** and click **配置钥匙串凭据** (Configure Keychain credentials). If you already use `notarytool`, enter the name of your existing Keychain profile. Otherwise, copy the setup command from the dialog and run it in Terminal.

```sh
xcrun notarytool store-credentials 'AppleSigner'
```

Follow the prompts for the developer team that issued your certificate. If you use an Apple Account, enter an [app-specific password](https://account.apple.com/) at the secure prompt. Return to AppleSigner and click **验证并保存** (Verify and save). AppleSigner checks access by querying your team's submission history.

<p align="center">
  <img src="Docs/Notarization.png" alt="Notarization mode with the Developer ID selector, Keychain profile setup, and automatic upload switched off" width="720">
</p>

After Apple accepts a submission, AppleSigner attaches the ticket to the signed app and checks the ticket, code signature, and Gatekeeper assessment. Wait for these checks to finish before distributing the app.

- **Interrupted submission** — Once Apple returns a submission ID, open **操作记录** (History) and choose **继续公证** (Resume). Keep the signed copy at its original path. Stopping the local task does not cancel Apple's processing.
- **Rejected submission** — Check the diagnostic in History, fix the reported issue, then sign and submit a new build. See [Apple's notarization guide](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).

## Re-sign an iOS package

Drop an unencrypted development `.ipa` into **应用签名**. Choose a matching Apple Development or Apple Distribution identity. Under **描述文件** (Provisioning profiles), use the embedded profiles or select the `.mobileprovision` files for the main app and its extensions together.

AppleSigner keeps the bundle ID, checks profile validity, certificate membership and entitlements, then repacks and verifies the IPA. The archive must contain one main app in `Payload`. Device registration, installation and decryption are outside the scope of this tool.

## Verify without signing

Open **签名验证** (Verify), choose an app or IPA, and click **开始验证**. This checks signed code and sealed resources without changing the input. A valid signature alone does not establish that software is safe, notarized or installable on a specific device.

<p align="center">
  <img src="Docs/Verification.png" alt="Verification result in dark mode showing the signed copy, bundle ID, component count, and ad hoc identity" width="720">
</p>

## Privacy and support

- Only sign software you trust and have permission to sign. Signing runs on your Mac. Private keys stay in Keychain. Developer ID signing requests a secure timestamp from Apple.
- Only notarization uploads the signed app to Apple. **拖入后自动签名并上传** (Sign and upload on drop) is separate from automatic local signing and is off by default. Choosing a file with **⌘O** never starts an upload.
- Preferences and the last 50 operations are stored locally. History can include paths, diagnostics and submission IDs. Clearing it also removes saved resume entries.

When [reporting a problem](https://github.com/Yunz93/AppleSigner/issues), include the macOS version, signing mode and steps to reproduce. Remove personal paths and account details. Never attach private keys, passwords or provisioning profiles.

Licensed under the [Apache License 2.0](LICENSE).
