# InkDesk

macOS 上的中文小说写作与阅读工具。用 SwiftUI 组织工作区，AppKit 负责正文编辑，WKWebView 显示网页和 EPUB 原书排版。写作、保存、书架检索和随读推荐均可离线使用。

[写作与阅读预览](Docs/EPUB.png) · [随读书单](Docs/ReadingList.md) · [EPUB 示例](Tests/InkDeskCoreTests/Fixtures/Sample-v3.epub)

## 运行与构建

在 Finder 中打开 `dist/InkDesk.app`。本地构建版本面向 Apple 芯片和 macOS 15 及以上系统，采用 ad hoc 签名。工程使用 Swift 6 和 Swift Package Manager，可用 Xcode 打开 `Package.swift`。本次构建使用 Swift 6.2。

在工程根目录运行以下命令。

```sh
make prepare   # 首次从 GitHub 和 npm 获取固定版本的依赖
make test      # XCTest
make app       # Release 构建、打包资源、本机签名
make verify    # 测试、构建、校验签名和资源
```

首次构建需要联网。在 Xcode 打开工程前先运行一次 `make prepare`。`make app` 和 `make verify` 也会自动准备依赖。`Package.resolved` 锁定 [ZIPFoundation 0.9.21](https://github.com/weichsel/ZIPFoundation/releases/tag/0.9.21)。SwiftPM 将 ZIP 读取代码编入应用。打包校验会拒绝直接链接 libarchive、动态 ZIPFoundation 或 Homebrew 的产物。构建无需安装 AI 工具。

如果本机已有 ZIPFoundation 缓存但无法连接 npm，可以使用 `make app READER=text` 构建本地版本，缺少 EPUB.js 时自动使用简洁阅读。完整的 `make verify` 要求排版组件和许可证都已打包。

## 边写边读

| 快捷键 | 操作 |
| --- | --- |
| ⌘N | 新建文稿。也可以从「灵感」任选 12 组共 60 个题目中的一篇 |
| ⌘↩ | 评价选中段落。未选中时发送末尾最多 1,800 个字符 |
| ⌘K | 输入资料问题，按回车检索。请求只带检索指令和问题 |
| ⌘, | 分别选择评稿和检索执行器，或手动定位已安装的程序 |
| ⌘O、⌘⇧B | 导入 EPUB、打开书架 |
| Esc、⌘⇧L | 返回文稿、切换侧栏 |
| ⌘⇧E | 导出全部文稿和批注为 Markdown |

随读推荐根据选区或正文末尾最多 900 个字符在本机匹配，点开后在侧栏阅读。三篇内置短篇可以离线阅读。网上读物由原站提供。

评稿和查资料由你主动触发。可选 Codex、Claude Code 和 Antigravity CLI，使用各自的本机登录和额度。评稿会附上写作练习的关注点，结果写入发起请求的文稿批注。失败后不会自动换服务发送。检索结果缺少搜索事件或 HTTPS 链接时会提示待核实。

## 存储与迁移

应用标识符为 `local.inkdesk.mac`。本机数据目录为 `~/Library/Application Support/InkDesk/`。

- `manuscripts.json` 以明文存储稿件、问题、选段和回答，保存时原子替换。原存档解码失败时会保留原件，当前会话另存到 `recovery-<UUID>.json`，可用导出功能取回。
- `library/<摘要>/` 存储 EPUB 副本、元数据、SQLite 索引和阅读位置。导出文稿时不包含书籍。
- 首次发现旧版 `JianghuInk` 时复制缺失的文稿文件和书架条目，完成后写入 `.migration-v1`。已有文件优先，旧目录保持原样。偏好设置按白名单迁移。建议先退出旧版，两版之间不会持续同步。

## 阅读器

简洁模式支持无 DRM、有文字的 EPUB 2 和 3。它按章和滚动比例记录位置，通过 SQLite FTS5 查找正文。文件上限为 120 MB，解压内容上限为 384 MB，单个文本文件上限为 16 MB。纯图片、固定版式和加密书不在支持范围内。

原书排版使用 WKWebView 和 EPUB.js，以 CFI 记录位置。构建前由 `Packaging/prepare-reader.sh` 获取 epubjs 0.3.93，核对 npm 包的 SHA-512 后提取脚本和许可证。也可以通过 `EPUBJS_ARCHIVE` 指定本地 .tgz 文件。EPUB.js 和 JSZip 随应用分发，打开书籍时无需联网或安装命令行工具。

## 代码导览

| 目录 | 职责 |
| --- | --- |
| [Sources/InkDesk](Sources/InkDesk) | 应用入口、工作区状态、编辑视图、书架和阅读界面 |
| [Sources/InkDeskCore/Writing](Sources/InkDeskCore/Writing) | 文稿、批注和练习类型 |
| [Sources/InkDeskCore/Assistant](Sources/InkDeskCore/Assistant) | 请求构造、可注入的 AssistantProvider、CLI 进程和各执行器的编解码 |
| [Sources/InkDeskCore/Storage](Sources/InkDeskCore/Storage) | 路径、迁移、持久化与 Markdown 导出 |
| [Sources/InkDeskCore/Books](Sources/InkDeskCore/Books) | EPUB 解析、索引、阅读位置与本地推荐 |
| [Sources/InkDeskCore/Resources](Sources/InkDeskCore/Resources) | 中文文案、提示词、练习、书目和阅读器资源 |
| [Packaging](Packaging) | 应用元数据和图标 |
| [Tests](Tests) | 临时目录中的数据迁移、工作区和阅读测试，模拟执行器及子进程测试 |

旧版 HTML 练习簿保存在 [Docs/Archive](Docs/Archive)，与应用存档相互独立。
