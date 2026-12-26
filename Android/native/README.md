# 密码集 2.0.0 原生预览版

Android 使用 Kotlin、Jetpack Compose、Android Keystore 和系统自动填充服务。iOS 使用 SwiftUI、CryptoKit 和钥匙串。两端直接连接现有 HTTPS 密码集服务，使用同一份 mimaji-1 加密库，无需重建容器。

## 安装前

1. 先在网页下载加密备份，保留主密码。预览版建议先连接独立的测试库。应用退到后台会锁定并丢弃未保存编辑。
2. Android 覆盖安装需要原签名，升级到版本码 20000 后不能直接覆盖降级。iOS 使用原来的签名团队和应用标识侧载。变更签名或卸载可能会丢失本机设置。
3. 首次输入或确认 HTTPS 地址，使用设备访问码完成授权，再用已有主密码解锁。Android 会记住地址，进程结束后可能需要再次授权。只有已在线解锁并生成缓存的设备才可离线只读。
4. 先核对记录数量，尝试新增一条虚构记录，检查网页能否看见。随后在网页修改并手动同步。遇到冲突请先保留编辑内容，再退出编辑并刷新。

## 版本范围

支持搜索、分组筛选、收藏、查看和编辑、回收站恢复、验证码、密码生成并保存、设备生物识别和锁定。Android 支持系统自动填充，请在确认前核对目标应用和域名。iOS 暂无系统自动填充扩展。批量管理、日志、导入与备份、主密码更换以及复杂自定义字段的管理请继续在网页端操作。现有额外字段随原记录保留。

## 构建

- 在仓库根目录使用 JDK 17、Gradle 8.10.2、Android SDK 35 执行 `gradle -p Android/native assembleRelease`，使用个人密钥给输出 APK 签名。共享 Android/res 资源，不打包 Android/assets。上一级的 build.ps1 仅用于 1.x。
- iOS 在 macOS 和 Xcode 环境中进入 iOS 目录执行 `bash build.sh`，输出未签名 IPA。旧的 LibraryWeb.swift、prepare.py 和 mobile.js 不参与原生构建。
- 测试用 iOS/sample.json 是用随机材料生成的虚构样本，主密码 example-only。模拟器测试通过独立临时目录或测试入口读取它。正式安装包不含样本。
