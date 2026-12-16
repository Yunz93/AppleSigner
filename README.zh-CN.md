# AppleSigner

[English](README.md) · **简体中文** · [下载与安装](#下载与安装) · [从源码构建](#从源码构建) · [反馈问题](https://github.com/Yunz93/AppleSigner/issues)

AppleSigner 是一款原生 Mac 应用，用于签名和验证 macOS 应用（`.app`）与 iOS 开发包（`.ipa`）。拖入文件，选择钥匙串里的签名身份，即可生成通过验证的副本，原文件保持不变。如果你准备在 Mac App Store 之外分发应用，还可以让 AppleSigner 自动提交 Apple 公证并附加票据。

**Apple 芯片（arm64）** · **macOS 14 或更高版本** · **简体中文与英文界面** · **Apache 2.0**

**[下载 AppleSigner 1.2.0（DMG）](https://github.com/Yunz93/AppleSigner/releases/download/v1.2.0/AppleSigner-1.2.0-arm64.dmg)** · [版本说明与 SHA-256 校验值](https://github.com/Yunz93/AppleSigner/releases/tag/v1.2.0)

<p align="center">
  <img src="Docs/AppleSigner.png" alt="深色模式下的应用签名主界面，可拖入文件、切换三种签名模式并选择输出位置" width="720">
</p>

## 下载与安装

1. 下载上方的 DMG，适用于搭载 Apple 芯片、运行 macOS 14 或更高版本的 Mac。应用与磁盘映像均已通过 Developer ID 签名和 Apple 公证。
2. 打开 DMG，将 **AppleSigner** 拖入 **Applications（应用程序）**。升级时请先退出旧版，再选择「替换」。
3. 推出磁盘映像，从「应用程序」打开 AppleSigner。首次使用可在「签名验证」中选择一个已签名的应用，点击「开始验证」，无需自己的开发者证书。

要为自己的应用签名，请根据下表选择所需证书。自动公证还需要 Xcode 提供的 `notarytool` 和 `stapler`。

## 切换界面语言

AppleSigner 默认按 Mac 的首选语言顺序选择中文或英文。如果两者都不在列表中，则使用英文。点击侧栏底部的地球图标，或打开菜单栏的 **AppleSigner → 语言**，可以选择 **跟随系统**、**简体中文** 或 **English**。切换立即生效，下次启动时会保留选择。macOS 系统控件和 Apple 工具返回的诊断信息可能仍会显示原文。

## 签名 Mac 应用

1. 打开「应用签名」，拖入一个 `.app`，或按 **⌘O** 选择文件。
2. 根据下表选择模式。需要证书时，在「签名证书」中选择签名身份。如果没有找到，请确认钥匙串中同时包含证书和对应私钥，然后点击「刷新证书」。
3. 在「输出位置」选择可写入的文件夹，点击「开始签名」或「签名并公证」。
4. 完成后点击「在访达中显示」。默认会在 `Example.app` 旁生成 `Example-signed.app`，同名时自动追加序号。

| 模式 | 适用场景 | 所需条件 |
| --- | --- | --- |
| 临时签名 | 在自己的 Mac 上测试 | 无需证书 |
| 开发者签名 | 使用开发或分发证书签名 | 钥匙串中有有效的签名身份 |
| 签名 + 自动公证 | 准备在 Mac App Store 之外分发 | Developer ID Application 证书、公证凭据和网络连接 |

AppleSigner 会先签名嵌套组件，再签名主应用。重签 Mac 应用时会保留原有权限，但不会迁移绑定原团队的功能或钥匙串访问组。更换签名团队后，请单独测试这些功能。

## 配置自动公证

选择「签名 + 自动公证」，点击「配置钥匙串凭据」。如果之前使用过 `notarytool`，可直接填写已保存的钥匙串配置名称。首次使用时，复制弹窗中的命令到「终端」运行。

```sh
xcrun notarytool store-credentials 'AppleSigner'
```

按照提示选择与证书对应的开发者团队。如果使用 Apple 账户认证，在终端的安全提示中输入 [App 专用密码](https://account.apple.com/)。回到 AppleSigner 点击「验证并保存」，应用会查询团队的公证提交历史，确认凭据可用。

<p align="center">
  <img src="Docs/Notarization.png" alt="深色模式下的自动公证设置，可选择 Developer ID 证书、配置钥匙串凭据，拖入后自动上传默认关闭" width="720">
</p>

Apple 批准后，AppleSigner 会给签名副本附加公证票据，并检查票据、代码签名和 Gatekeeper 评估结果。请等这些检查全部通过后再分发。

- **任务中断**　取得提交编号后，可在「操作记录」点击「继续公证」，无需重复上传。请保留原路径下的签名副本。停止本机任务不会撤回 Apple 正在处理的提交。
- **公证被拒**　在「操作记录」查看错误摘要，修复问题后重新签名提交。可参考 [Apple 公证工作流程](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)。

## 重签 iOS 开发包

在「应用签名」中拖入未加密的 `.ipa` 开发包，选择匹配的 Apple Development 或 Apple Distribution 签名身份。在「描述文件」中选择使用内嵌文件，或一次选中主应用与各扩展对应的 `.mobileprovision` 文件。

AppleSigner 会保留原有 Bundle ID，检查描述文件有效性、证书匹配关系和应用权限，重新打包后再验签。IPA 的 `Payload` 目录中应当只有一个主应用。软件不提供设备注册、安装或解密功能。

## 单独验证签名

打开「签名验证」，选择应用或 IPA，点击「开始验证」。验证过程会检查代码签名和受签名保护的资源，不修改原文件。验签通过不能单独证明软件安全、已获公证或可在指定设备上安装。

<p align="center">
  <img src="Docs/Verification.png" alt="深色模式下的验签结果，显示文件名、应用标识、签名组件数量和临时签名身份" width="720">
</p>

## 从源码构建

使用 Xcode 16 或更高版本和 Swift 6 构建，无需第三方依赖。

```sh
git clone https://github.com/Yunz93/AppleSigner.git
cd AppleSigner
./Scripts/build.sh
open dist/AppleSigner.app
```

脚本会为当前 Mac 构建一个临时签名版本。要长期使用，可退出 AppleSigner，在访达中将 `dist/AppleSigner.app` 拖入「应用程序」文件夹。也可以用 Xcode 打开 `Package.swift`。在项目根目录执行 `swift test` 即可运行测试。

## 隐私与反馈

- 只为你信任且有权签名的软件签名。签名在本机完成，私钥保留在系统钥匙串中。使用 Developer ID 签名时会向 Apple 请求安全时间戳。
- 只有公证会向 Apple 上传签名副本。「拖入后自动签名并上传」与本地自动签名独立控制，默认关闭。用 **⌘O** 选择文件不会自动上传。
- 偏好设置和最近 50 条操作记录保存在本机。记录可能包含文件路径、错误信息和公证提交编号。清空记录也会移除继续公证的入口。

[反馈问题](https://github.com/Yunz93/AppleSigner/issues)时，请提供 macOS 版本、签名模式和复现步骤。请隐去个人路径和账户信息，不要上传私钥、密码或描述文件。

本项目采用 [Apache License 2.0](LICENSE)。
