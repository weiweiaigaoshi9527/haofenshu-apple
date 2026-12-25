# 好分数 · Mac / iPhone 原生版

用 SwiftUI 复刻 `D:\好分数` 里的第三方好分数客户端，一套代码同时产出 macOS 与 iOS 两个原生 App：

- **Mac**：深色 + 金色，左侧栏导航，宽表格式成绩详情
- **iPhone**：浅色 + 橙色，底部四标签，卡片式布局

数据直接来自好分数官方接口 `https://hfs-be.yunxiao.com`，不经过任何中转服务器。

---

## 一、运行

环境要求：macOS 14 Sonoma 或更高、Xcode 15 或更高。

1. 把整个 `apple` 文件夹拷到 Mac 上（保持 `HaoFenShu.xcodeproj` 与 `HaoFenShu` 同级）。
2. 双击 `HaoFenShu.xcodeproj`，等待 Xcode 建立索引。
3. 顶部 Scheme 选择 `HaoFenShu`：
   - 跑 Mac：运行目标选 **My Mac**，⌘R。
   - 跑 iPhone：运行目标选任意 iPhone 模拟器，⌘R。
4. 如果提示签名：
   - Mac 本地运行：Signing & Capabilities 里 Team 选 `None`，勾选 **Sign to Run Locally** 即可。
   - iPhone 真机：选自己的 Apple ID Team，并把 Bundle Identifier 改成唯一值（默认 `com.haofenshu.apple`）。

也可以直接用命令行（在 Mac 的终端里、`apple` 目录下）：

```bash
bash scripts/build-mac.sh          # 产出 build/Build/Products/Release/HaoFenShu.app
bash scripts/build-ios-device.sh   # 产出未签名 HaoFenShu-iOS-iPadOS-unsigned.ipa（通用 iPhone / iPad）
bash scripts/build-ios-sim.sh      # 产出模拟器 App，不依赖签名
```

### 云端编译（已跑通）

工程已托管在 GitHub：<https://github.com/weiweiaigaoshi9527/haofenshu-apple>，每次推送 `main` 会自动运行 **Actions → Build Apple Apps**，也可手动 `Run workflow`。Runner 为 `macos-15`（Xcode 16，iphoneos SDK 18.5）。

一次完整运行会产出 3 个 artifact：

| Artifact | 内容 | 安装方式 |
| --- | --- | --- |
| `HaoFenShu-macOS` | `HaoFenShu-macOS.zip`（ad-hoc 签名，Intel + Apple 芯片通用） | 解压后把 `HaoFenShu.app` 拖进「应用程序」，首次启动右键 → 打开 |
| `HaoFenShu-macOS-dmg` | `HaoFenShu-macOS.dmg`（同一个 App 的磁盘映像） | 打开 dmg，拖进「应用程序」，首次启动右键 → 打开 |
| `HaoFenShu-iOS-iPadOS-unsigned-ipa` | `HaoFenShu-iOS-iPadOS-unsigned.ipa`（未签名，arm64，`UIDeviceFamily = [1,2]`） | 用爱思助手 / Sideloadly / AltStore 登录自己的 Apple ID 自签安装 |

> Mac 版最低 macOS 14 Sonoma；iPhone / iPad 版最低 iOS / iPadOS 17.0。
>
> 未签名 IPA 不能在「文件」里直接点开安装：必须借助自签工具用你自己的 Apple ID 重签（免费 ID 有效期 7 天，到期重签即可）。如果以后有 99 美元的 Apple Developer 账号，用 Xcode 打开工程选自己的 Team 即可导出正式签名包 / 上架 TestFlight。

### 已经做过的编译验证

- 2026-12-25 GitHub Actions `macos-15` 云端编译 **macOS Release 与 iOS/iPadOS Release 均一次通过**：
  - `HaoFenShu.app`：Mach-O 通用二进制（x86_64 + arm64），ad-hoc 签名校验通过，6.9 MB 可执行文件。
  - `HaoFenShu.app`（iphoneos）：arm64，3.2 MB 可执行文件，`MinimumOSVersion = 17.0`，`CFBundleIdentifier = com.haofenshu.apple`，支持 iPhone 与 iPad 四种方向。
- 17 个 `.swift` 文件此前已通过 Swift 6.0.3 编译器 `-parse` 语法检查；数据层与状态层（`JSON` / `Models` / `HfsAPI` / `Archive` / `AppState`）在 Linux Swift 6.0.3 下通过 `-typecheck`。
- 核心算法用真实 Swift 跑过 29 项断言：考试解析、满分归一、同分并列、缺考排除、班级均分榜、单科排名、分数段估算、答题卡补 id、本地建议、存档往返，全部通过。

> 工程文件是脚本生成的，若 Xcode 提示工程损坏，可新建一个 iOS App 工程（Interface 选 SwiftUI），把 `HaoFenShu` 里的 17 个 `.swift` 与 `Assets.xcassets` 拖进去，删除自动生成的 `ContentView.swift` 与 `xxxApp.swift`，再把 `HaoFenShuApp.swift` 设为入口即可，代码本身不依赖工程配置。

---

## 二、功能

| 模块 | 说明 |
| --- | --- |
| 登录 | 手机号 / 账号 + 密码，家长（roleType 2）/ 学生（1）身份，钥匙串记住密码 |
| 我的成绩 | 历次考试、最新总分、最强 / 待提升科目、迷你走势、搜索 |
| 考试详情 | 概览、科目、试题 / 答题卡、错题整理、分析建议 五个页签 |
| 成绩趋势 | 总分与单科折线图（Swift Charts）、环比、历次明细 |
| 全校排名 | 先取班级列表，再逐班逐人查分，本机排序生成总分榜 / 班级均分榜，可导出 CSV |
| 多孩子 | 读取账号关联学生，一键切换；切换后只显示官方开放的本人数据 |
| 离线存档 | 考试列表与打开过的详情存到 Application Support，断网可看 |
| 导出 | 单场成绩 CSV、排名 CSV、复制文字摘要 |
| 设置 | 当前账号、孩子列表、缓存大小与清理、版本与免责声明、退出登录 |

排名抓取沿用安卓原生版 `GradeRankFetcher` 的思路：班级列表 → 并发拉名单（每批 8 个班）→ 并发逐人查分（每批 32 人）→ 按总分降序、同分并列、缺考不计。一个年级 600–800 人约需 30–90 秒。

---

## 三、代码结构

```
apple/
├── HaoFenShu.xcodeproj/          手写工程（objectVersion 56，含共享 scheme）
├── HaoFenShu/                    17 个 Swift 文件 + Assets.xcassets
│   ├── HaoFenShuApp.swift        入口，mac 窗口尺寸 / iOS 单窗口
│   ├── Theme.swift               深色 / 浅色语义色、卡片与输入框样式、格式化
│   ├── JSON.swift                JSONSerialization 取值helpers（兼容数字/字符串/"**"）
│   ├── Models.swift              Student / Exam / PaperScore / 排名 / 分布 / 趋势 / 建议
│   ├── HfsAPI.swift              官方接口客户端（URLSession + hfs-token）
│   ├── Keychain.swift            钥匙串读写
│   ├── Archive.swift             本地存档（最多保留 60 场详情）
│   ├── AppState.swift            全局状态与业务流程（@MainActor ObservableObject）
│   ├── Components.swift          卡片、统计块、进度条、标签、空状态等
│   ├── LoginView.swift           登录页
│   ├── RootView.swift            Mac 侧栏 / iOS 四标签 + Toast
│   ├── ExamListView.swift        成绩列表
│   ├── ExamDetailView.swift      详情五页签、答题卡、错题、建议、导出
│   ├── TrendView.swift           趋势图
│   ├── RankView.swift            全校排名抓取与榜单
│   ├── SettingsView.swift        设置 + 孩子选择弹窗
│   ├── Export.swift              CSV FileDocument 与导出内容
│   └── Assets.xcassets           AppIcon（iOS 1024 + mac 全尺寸）、Logo、AccentColor
├── scripts/                      命令行构建脚本
│   ├── build-mac.sh
│   ├── build-ios-device.sh       未签名 IPA（iPhone + iPad 通用）
│   └── build-ios-sim.sh
├── .github/workflows/build.yml   GitHub Actions 云编译（macOS zip/dmg + iOS/iPadOS 未签名 IPA）
└── README.md
```

主题色集中在 `Theme.swift` 的 `HFTheme`：改 `accent` 就能换主色；`Fmt` 负责分数、百分比、排名、日期的统一格式。

---

## 四、接口约定

- Base：`https://hfs-be.yunxiao.com`
- 登录：`POST /v2/users/sessions`，body `{loginName, password, roleType, rememberMe}`
- 鉴权：请求头 `hfs-token`
- 响应：`{code, msg, data}`，`code == 0` 成功
- 主要错误码：`2001` 会员墙、`3001` 账号密码错误、`3002` 登录过期、`4046` 密码冻结、`9104` 考试不匹配、`9937` 科目锁定

用到的接口：`/v2/user-center/user-snapshot`、`/v2/user-center/related-students`、`/v3/exam/list`、`/v4/exam/overview`、`/v3/exam/{id}/brief`、`/v3/exam/{id}/overview`、`/v4/exam/paper/overview`、`/v4/exam/same-level-analysis`、`/v3/exam/{id}/same-group-analysis`、`/v3/exam/{id}/papers/{paperId}/answer-picture`、`/v2/wrong-items/overview`、`/v2/wrong-items/exam-items`、`/v2/exam/last-significant-exam/defeat-ratio`、`/v2/exam/{id}/pk-classes`、`/v2/exam/{id}/pk-students`、`/v4/exam/student-exam-score`。

接口字段在不同学校 / 学期会略有差异，`JSON.swift` 里大量 `ss([...])`、`dd([...])` 就是为此做的多字段兼容。

---

## 五、已知限制

- 已在 Xcode 16（macos-15 Runner）下实际编译通过 macOS 与 iOS/iPadOS 两套目标；真机安装需要自行用 Apple ID 重签（见上）。
- GitHub Actions 的 macOS Runner 需要仓库有 Actions 权限；公司/学校网络限制导致无法访问 GitHub 时，仍需本地 Mac。
- 排名、答题卡、逐题作答、错题本官方只对账号本人开放；切换到其他孩子时这些页签会显示受限提示，只保留总分与各科。
- 部分科目 / 答题卡需要好分数会员，接口会返回 `2001`，界面按「需要会员」提示。
- 全校排名是逐人请求，人数多时耗时较长，且可能触发官方限流；请控制频率。
- App 图标由 `图标-当前使用.png` 生成；如需上架 App Store，建议重新导出无圆角、无 alpha 的 1024 图标。

---

## 六、免责声明

本项目是第三方客户端，只代你向好分数官方服务器发起与你账号手机 App 相同的查询请求，不修改任何成绩，也不会上传数据到其它服务。请使用自己的账号，控制请求频率；因使用本项目产生的账号风险由使用者自行承担。
