import SignerCore

extension Phrase {
    static let language = Phrase("Language", "语言")
    static let followSystem = Phrase("Follow System", "跟随系统")
    static let identity = Phrase("Signing Certificate", "签名证书")
    static let localIdentity = Phrase("Ad Hoc", "临时签名（Ad Hoc）")
    static let validSignature = Phrase("Valid signature", "签名完整")

    // MARK: - Navigation and commands
    static let signApp = Phrase("Sign App", "应用签名")
    static let verifyApp = Phrase("Verify Signature", "签名验证")
    static let certificates = Phrase("Certificates", "签名证书")
    static let history = Phrase("History", "操作记录")
    static let openApp = Phrase("Open App…", "打开应用…")
    static let appHelp = Phrase("AppleSigner Help", "AppleSigner 使用帮助")
    static let help = Phrase("Help", "使用帮助")
    static let operationFailed = Phrase("Couldn’t complete the operation", "无法完成操作")
    static let ok = Phrase("OK", "好")
    static let cancel = Phrase("Cancel", "取消")
    static let done = Phrase("Done", "完成")
    static let clearPrompt = Phrase("Clear all history?", "清空全部操作记录？")
    static let clear = Phrase("Clear", "清空")
    static let clearDetail = Phrase(
        "Exported files will be kept. You won’t be able to resume pending notarizations from History.",
        "已导出的文件将保留。清空后将无法从记录中继续未完成的公证。")
    static let clearHistory = Phrase("Clear History", "清空记录")
    static let refresh = Phrase("Refresh", "刷新")
    static let appleNotary = Phrase("Apple Notarization", "Apple 公证服务")
    static let onDevice = Phrase("On This Mac", "本地处理")
    static let choose = Phrase("Choose", "选择")
    static let chooseOutput = Phrase("Choose Output Folder", "选择输出目录")
    static let chooseProfiles = Phrase("Choose Profiles", "选择描述文件")
    static let missingFile = Phrase("File not found. It may have been moved or deleted.", "找不到这个文件，它可能已被移动或删除。")

    // MARK: - Actions and results
    static let verifyHint = Phrase("Verification leaves the file unchanged.", "仅检查签名，不修改文件")
    static let notaryHint = Phrase(
        "Uploads the signed copy to Apple, then attaches and checks the ticket.", "将签名副本上传至 Apple，自动附加并验证票据")
    static let localHint = Phrase("For local testing. The original stays unchanged.", "无需证书，仅供本机测试，保留原文件")
    static let signHint = Phrase("Signs and verifies a copy of the original.", "保留原文件，签名后自动验证")
    static let verificationScope = Phrase("What gets checked", "验证范围")
    static let checkCode = Phrase(
        "Signatures and sealed resources in the app and its components", "检查应用及嵌套组件的代码签名与资源完整性")
    static let checkIPA = Phrase(
        "For IPAs, provisioning profiles, certificates and entitlements", "对 IPA 额外检查描述文件、证书匹配与应用权限")
    static let verifyLimit = Phrase(
        "Local verification can’t confirm notarization, device authorization or installability.",
        "本地验证无法确认公证状态、设备授权或实际可安装性。")
    static let stopLocal = Phrase("Stop Local Task", "停止本机任务")
    static let stillProcessing = Phrase("Apple will continue processing submitted apps.", "已提交的任务仍会在 Apple 继续处理")
    static let signAndNotarize = Phrase("Sign & Notarize", "签名并公证")
    static let startSigning = Phrase("Sign", "开始签名")
    static let startVerifying = Phrase("Verify", "开始验证")
    static let notarized = Phrase("Notarized and verified for distribution", "公证完成，票据与分发验证通过")
    static let signed = Phrase("Signed and verified", "签名完成，验证通过")
    static let verified = Phrase("Signature verified", "签名验证通过")
    static let reveal = Phrase("Show in Finder", "在访达中显示")
    static let chooseAnother = Phrase("Choose Another File…", "选择其他文件…")
    static let replaceFile = Phrase("Change File…", "更换文件…")
    static let remove = Phrase("Remove", "移除")
    static let releaseToAdd = Phrase("Release to add the app", "松开以导入应用")
    static let dropHere = Phrase("Drop an app here", "将应用拖到这里")
    static let formats = Phrase("macOS apps (.app) and iOS packages (.ipa)", "支持 macOS (.app) 和 iOS (.ipa)")
    static let chooseFile = Phrase("Choose File", "选择文件")

    // MARK: - Signing options
    static let settings = Phrase("Signing Options", "签名配置")
    static let refreshIdentities = Phrase("Refresh Certificates", "刷新证书")
    static let signingMode = Phrase("Signing Mode", "签名模式")
    static let adHoc = Phrase("Ad Hoc", "临时签名")
    static let developer = Phrase("Developer", "开发者签名")
    static let notarize = Phrase("Sign & Notarize", "签名 + 自动公证")
    static let notaryProfile = Phrase("Notary Profile", "公证凭据")
    static let configureProfile = Phrase("Set Up Keychain Profile", "配置钥匙串凭据")
    static let output = Phrase("Output Folder", "输出位置")
    static let sameFolder = Phrase("Same as Original", "原文件所在目录")
    static let otherFolder = Phrase("Choose Another Folder…", "选择其他目录…")
    static let outputHint = Phrase(
        "Save a copy with the -signed suffix next to the original.", "在原文件旁生成带有 -signed 后缀的副本")
    static let profiles = Phrase("Provisioning Profiles", "描述文件")
    static let embeddedProfiles = Phrase("Use Embedded Profiles", "使用内嵌描述文件")
    static let selectProfiles = Phrase("Choose One or More Profiles…", "选择描述文件（可多选）…")
    static let uploadOnDrop = Phrase("Sign and upload on drop", "拖入后自动签名并上传")
    static let signOnDrop = Phrase("Sign on drop", "拖入后自动签名")
    static let autoSubmit = Phrase("Submit to Apple automatically", "自动提交 Apple 公证")
    static let uploadHelp = Phrase(
        "Dropping a Mac app here automatically sends a signed copy to Apple.", "开启后，拖入 .app 会自动上传签名副本至 Apple")
    static let signHelp = Phrase("Sign dropped Mac apps with the selected identity.", "拖入 .app 后，直接用已选身份签名")
    static let showCertificates = Phrase("View Certificates…", "查看签名证书…")
    static let readingKeychain = Phrase("Reading Keychain…", "正在读取钥匙串…")
    static let selectDeveloperID = Phrase("Choose Developer ID Application", "选择 Developer ID Application")
    static let selectCertificate = Phrase("Choose a Certificate", "选择签名证书")
    static let certificateHint = Phrase("Choose a certificate from Keychain.", "从钥匙串选择证书")

    // MARK: - Certificates and history
    static let certificateIntro = Phrase(
        "Choose a default identity for each platform. Your private keys stay in Keychain.",
        "选择默认签名证书后，AppleSigner 会记住对应平台的设置。私钥保留在系统钥匙串中。")
    static let noCertificates = Phrase(
        "No valid identities found. Set up a developer account in Xcode or import a certificate with its private key into Keychain, then refresh.",
        "未找到有效签名身份。请在 Xcode 中配置开发者账号，或在钥匙串中导入带私钥的证书，然后刷新。")
    static let developerHelp = Phrase(
        "Enables the hardened runtime and requests a secure timestamp from Apple. Supports notarization.",
        "将启用强化运行时并向 Apple 请求安全时间戳。可用于自动公证。")
    static let localHelp = Phrase("For local testing on this Mac without a developer identity.", "仅限 Mac 本机测试，无开发者身份。")
    static let macDefault = Phrase("macOS Default", "已设为 macOS 默认")
    static let makeMacDefault = Phrase("Set as macOS Default", "设为 macOS 默认")
    static let iosDefault = Phrase("iOS Default", "已设为 iOS 默认")
    static let makeIOSDefault = Phrase("Set as iOS Default", "设为 iOS 默认")
    static let noHistory = Phrase("No History Yet", "暂无操作记录")
    static let historyHint = Phrase(
        "Your last 50 signing and verification results are saved on this Mac.", "最近 50 次签名和验证的结果会保存在本机。")
    static let signAction = Phrase("Signing", "签名")
    static let verifyAction = Phrase("Verification", "验证")
    static let pending = Phrase("Pending", "待继续")
    static let failed = Phrase("Failed", "失败")
    static let passed = Phrase("Passed", "通过")
    static let resume = Phrase("Resume", "继续公证")

    // MARK: - Help
    static let guideTitle = Phrase("Using AppleSigner", "使用 AppleSigner")
    static let guideKeys = Phrase(
        "Set a default identity for each platform in Certificates. Use Apple Development for testing and Developer ID Application for direct Mac distribution. Developer ID requires internet access for timestamping.",
        "在「签名证书」中为各平台选择默认身份。Apple Development 用于开发测试，Developer ID Application 用于 Mac 外部分发签名，需要联网获取时间戳。")
    static let guideDrop = Phrase(
        "Only sign apps you trust and have permission to sign. With Sign on drop enabled, dropping a Mac app immediately signs a copy with the selected identity. The copy has a -signed suffix.",
        "将你有权签名且信任的应用拖到签名页。开启自动签名后，拖入 .app 会立即调用所选身份。输出文件带有 -signed 后缀。")
    static let guideNotarize = Phrase(
        "Sign & Notarize is for Mac apps. Set up a Keychain profile first. Signing and notarizing uploads a copy to Apple. Upload on drop is a separate option. You can resume submissions in History.",
        "「签名 + 自动公证」仅用于 macOS。首次使用请配置钥匙串凭据。点击「签名并公证」会上传副本，拖入自动上传需单独开启。中断后可在「操作记录」继续已提交的任务。")
    static let guideIPA = Phrase(
        "Use an unencrypted iOS development package with matching profiles. Select profiles for the app and its extensions together. AppleSigner checks embedded profiles if needed.",
        "iOS 需提供未加密的开发包及匹配的描述文件。主应用与扩展的描述文件可一次多选，未匹配的目标会尝试使用内嵌文件。")
    static let guideVerify = Phrase(
        "Verify Signature checks code integrity. Notarization also checks the ticket and Gatekeeper. History includes file paths and can be cleared.",
        "「签名验证」单独检查代码完整性。自动公证还会检查票据和本机 Gatekeeper 结果。操作记录包含文件路径，可在记录页清空。")

    // MARK: - Keychain profile
    static let profileTitle = Phrase("Set Up Apple Notarization", "配置 Apple 公证")
    static let profileIntro = Phrase(
        "Enter a Keychain profile saved by notarytool. Verification checks your submission history with Apple without uploading an app.",
        "填写 notarytool 已保存的钥匙串配置名称。验证时会向 Apple 查询提交历史，不会上传应用。")
    static let profileName = Phrase("Keychain profile name", "钥匙串配置名称")
    static let firstTime = Phrase("First-time setup", "首次使用")
    static let profileInstructions = Phrase(
        "Run this command in Terminal. Follow the prompts for your Apple Account, Team ID and app-specific password, then return here to verify.",
        "将下方命令复制到「终端」运行，按提示输入 Apple 账户、团队 ID 和 App 专用密码。完成后回到这里验证。")
    static let copied = Phrase("Copied", "已复制")
    static let copyCommand = Phrase("Copy Command", "复制命令")
    static let manageAccount = Phrase("Manage Apple Account and app-specific passwords", "管理 Apple 账户与 App 专用密码")
    static let saveNameOnly = Phrase("Only the profile name is saved.", "AppleSigner 只保存配置名称。")
    static let verifyAndSave = Phrase("Verify & Save", "验证并保存")

    // MARK: - Task status and validation
    static let preparing = Phrase("Preparing…", "正在准备…")
    static let submitted = Phrase("Submitted to Apple", "已提交至 Apple")
    static let checkingProfile = Phrase("Checking notarization credentials…", "正在验证公证凭据…")
    static let singleInput = Phrase(
        "Choose one macOS .app or iOS .ipa file at a time.", "请一次选择一个 macOS .app 或 iOS .ipa 文件。")
    static let checkSettings = Phrase(
        "Couldn’t start automatically. Check your signing settings, then start manually.", "未自动开始，请检查证书和签名配置后手动开始。")
    static let stopped = Phrase("Local task stopped.", "已停止本机任务。")
    static let resumeHint = Phrase("Resume notarization from History without uploading again.", "可在「操作记录」继续公证，无需再次上传。")

    static func savedCopy(_ file: String) -> Phrase {
        Phrase("Signed copy saved as \(file)", "保留已签名副本 \(file)")
    }

    static func components(_ count: Int) -> Phrase {
        Phrase(count == 1 ? "1 signed component" : "\(count) signed components", "\(count) 个签名组件")
    }

    static func selectedFiles(_ count: Int) -> Phrase {
        Phrase("\(count) files selected", "已选 \(count) 个文件")
    }
}

extension Report {
    func displayAuthority(in language: AppLanguage) -> String {
        switch authority {
        case Identity.local.name: language(.localIdentity)
        case Report.validSignature: language(.validSignature)
        default: authority
        }
    }
}

extension SigningMode {
    var title: Phrase {
        switch self {
        case .local: .adHoc
        case .developer: .developer
        case .notarize: .notarize
        }
    }
}
