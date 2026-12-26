<div align="center">
  <img src="Cove.png" width="88" alt="Cove">
  <h1>Cove</h1>
  <p><a href="LICENSE"><img alt="GPL-3.0-only" src="https://img.shields.io/badge/license-GPL--3.0--only-FFD34E"></a></p>
  <p>在两个目录之间整理文件，找出磁盘空间用在了哪里。</p>
  <p><strong>简体中文</strong> · <a href="README.en.md">English</a></p>
  <p><a href="https://github.com/DoubleYellow-key/Cove/releases/latest">下载 Mac 版</a> · <a href="#快捷键">快捷键</a> · <a href="#从源码构建">从源码构建</a> · <a href="https://github.com/DoubleYellow-key/Cove/issues">反馈问题</a></p>
</div>

Cove 是一款原生 macOS 文件管理器。你可以在左栏按名称浏览项目，在右栏用图标视图整理素材，按空格预览选中的文件。需要腾出磁盘空间时，直接分析当前目录，逐级找到大文件、重复副本和开发缓存。

**macOS 14 及以上 · Apple Silicon · 简体中文 / English · SwiftUI + AppKit + Rust**

![Cove 双栏示例，左侧按列表浏览项目，右侧以图标查看 Sources](docs/images/Cove-zh-Hans.png)

## 安装与更新

1. 打开 [GitHub Releases](https://github.com/DoubleYellow-key/Cove/releases/latest)，在 Assets 中下载名称以 `macOS-arm64.zip` 结尾的应用包。GitHub 提供的 Source code 是源码。
2. 解压，把 `Cove.app` 拖入「应用程序」。如果正在升级，先等文件操作完成，再退出旧版并替换应用。
3. 双击打开。首次访问桌面、文稿、下载、外接磁盘或网络共享时，macOS 可能会询问权限。按使用需要授权即可。

发布包已包含 Rust 扫描器，使用时无需安装开发工具。Cove 可以与访达同时使用，不会接管系统默认文件管理器。

> 当前发布包使用本地临时签名，未经 Apple 公证。若 macOS 阻止打开，请先核对来源与文件校验值。也可以按下文说明自行构建。

在下载目录执行以下命令，将输出与 [v1.2.1 发布页](https://github.com/DoubleYellow-key/Cove/releases/tag/v1.2.1) 列出的 SHA-256 比较。

```sh
shasum -a 256 Cove-1.2.1-macOS-arm64.zip
```

## 切换语言

从 v1.2.0 开始，在窗口右上角点击 **… → 语言 / Language**，选择「跟随系统」「简体中文」或「English」。Cove 会记住选择。切换时保留已打开的标签页、路径和选区，现有文件名不会改变。

「跟随系统」按 macOS 的首选语言顺序选用中文或英文，若两者都没有则使用英文。系统权限提示、访达、终端和部分系统错误文字由 macOS 决定。外观也可在 **…** 菜单中切换。

## 日常操作

### 用双栏整理项目

1. 在左侧「常用位置」打开下载目录，按 <kbd>⌘</kbd> + <kbd>T</kbd> 建立第二个标签页，再打开目标目录。
2. 按 <kbd>⌘</kbd> + <kbd>\</kbd> 并排查看两个目录。只有一个标签页时，Cove 会在另一栏打开同一路径。黄色标记指示当前栏，路径栏与搜索框跟随它。
3. 选中文件，按空格快速查看。拖到另一栏会**复制到该栏当前目录**。要移动，请右键选择「移动到另一栏」，或先复制，再在目标栏按 <kbd>⌥</kbd> + <kbd>⌘</kbd> + <kbd>V</kbd>。
4. 点击文件夹名旁的星标加入收藏。再次关闭双栏时保留当前栏，另一目录仍可从标签页切回。

| 情况 | Cove 的处理方式 |
| --- | --- |
| 复制时目标已有同名文件 | 为新副本添加「副本」或 `copy` 后缀，必要时加编号 |
| 移动时目标已有同名文件 | 停止操作并保留原文件 |
| 批量操作中途出错 | 告知完成数量和出错项目，已完成的部分不会自动回滚 |
| 所在磁盘不支持废纸篓 | 报告错误，不会改为永久删除 |

### 搜索与预览

按 <kbd>⌘</kbd> + <kbd>F</kbd> 输入文件名的一部分，例如 `report`。默认只搜索当前目录。选择「含子文件夹」可递归搜索，结果会显示父路径，最多收集 10,000 项。用 <kbd>⇧</kbd> + <kbd>⌘</kbd> + <kbd>.</kbd> 将隐藏文件纳入浏览与搜索。

文件名搜索按需运行，不建立全盘索引，也不检索正文。当前文件夹发生变化时会自动刷新。如果深层目录的结果尚未更新，按 <kbd>⌘</kbd> + <kbd>R</kbd>。空格预览使用系统 Quick Look，可预览的格式取决于本机支持。

### 终端与会话

- 右上角的终端按钮在当前目录打开 Terminal。右键单个文件夹也可直接打开终端。
- 用「复制路径」获取所选项目的完整路径。多条路径以换行分隔。
- 每个标签页独立保留本次会话的浏览历史、搜索与排序。重启时恢复最多 30 个标签页的路径、视图模式、双栏状态、收藏、外观和语言偏好。

## 空间分析

在目标目录按 <kbd>⇧</kbd> + <kbd>⌘</kbd> + <kbd>D</kbd>，或点击侧栏的「空间分析」。可用「选择目录」切换扫描范围，或随时停止扫描。以下界面使用示例数据。

![空间分析示例，左侧为占用矩形图，右侧按目录列出大小和占比](docs/images/Usage-zh-Hans.png)

| 视图 | 怎么用 |
| --- | --- |
| 空间分布 | 矩形面积代表占用估算，最大的八项单独显示，其余合并。点击文件夹查看下一级，点击普通文件在访达中定位 |
| 大文件 | 按磁盘占用排序，默认至少 100 MB，最小可选 1 MB |
| 重复文件 | 点击「查找重复文件」才开始读取内容。默认比较长度至少 1 MB 的文件，最小可选 1 B |
| 开发缓存 | 汇总常见构建缓存和依赖。依赖目录及未完整读取的缓存只供查看 |

### 为什么整盘已用和扫描结果不同？

**整盘已用**是 macOS 返回的卷容量减去可用空间，包含当前目录以外的占用。**扫描文件占用估算**只累计扫描范围内可读取文件已分配的磁盘块。

例如，一份标称 200 GB 的稀疏磁盘镜像可能只分配了 18 GB。普通文件列表显示文件长度，空间分析按约 18 GB 统计。扫描包含隐藏文件，硬链接只计一次，跳过系统数据卷的重复入口，不跟随符号链接或跨入其他挂载卷。APFS 克隆共享的磁盘块可能重复计入，快照、元数据和无权访问的文件也会影响差值。

### 如何检查并清理

1. **比对副本。** 扫描器先按内容长度分组，再检查前 64 KiB，最后逐字节比较。云端文件可能因此下载到本机。内容相同的文件可能具有不同的标签、扩展属性或用途。
2. **选择保留项。** 每组至少保留一份。用「保留这份」更换保留项，逐个勾选要移除的副本。切换分类或重新扫描会清空勾选。
3. **核对完整路径。** 点击「检查并清理」，确认保留项和移除项后再移到废纸篓。Cove 会再次检查文件身份、大小和时间戳，重新遍历缓存目录，发现变化时停止。

识别范围包括 Python 的 `__pycache__`、`.pytest_cache`、`.mypy_cache`、`.ruff_cache`、Next.js 的 `.next/cache`、Xcode 的 `DerivedData`，以及带 `CACHEDIR.TAG` 且上级有 `Cargo.toml` 的 Rust `target`。Cove 只展示 `node_modules` 和识别出的 SwiftPM `.build` 的大小。已识别的缓存及依赖不会再拆成单个文件供清理。

> 扫描和比对不会自动删除文件。移到废纸篓不会立即释放磁盘空间，勾选合计也不等于最终能释放的空间。

## 快捷键

下表以文件区获得焦点为准。编辑文本时，复制、粘贴等快捷键作用于输入框。

| 快捷键 | 操作 |
| --- | --- |
| `⌘T` / `⌘W` | 新建 / 关闭标签页 |
| `⌘\` / `Tab` | 切换双栏 / 切换当前栏 |
| `⌃⌘S` | 显示或隐藏侧栏 |
| `⌘1` / `⌘2` | 图标 / 列表 |
| `⌘[` / `⌘]` / `⌘↑` | 后退 / 前进 / 上一级 |
| `⌘↓` / 双击 | 打开选中的单个项目 |
| `⇧⌘G` | 前往目录，支持 `~/Downloads` 和相对路径 |
| `⌘F` / `⌘R` | 搜索 / 刷新 |
| `⇧⌘.` / `⇧⌘D` | 显示隐藏文件 / 空间分析 |
| `Space` / `Esc` | 快速查看 / 关闭预览 |
| `⌃⌘T` | 在当前目录打开终端 |
| `⇧⌘N` / `Return` | 新建文件夹 / 重新命名 |
| `⌘A` / `Esc` | 全选 / 取消选择 |
| `⌘C` / `⌘V` | 复制 / 粘贴 |
| `⌥⌘C` / `⌥⌘V` | 复制路径 / 将剪贴板中的项目移到这里 |
| `⌘Delete` | 确认后移到废纸篓 |

## 从源码构建

准备好 macOS、Apple Command Line Tools 和近期稳定版 Rust。构建脚本使用 `swiftc` 和 `rustc`，无需创建 Xcode 工程。重新构建前请退出旧版，脚本会更新仓库根目录下的 `Cove.app`。

```sh
git clone https://github.com/DoubleYellow-key/Cove.git
cd Cove
swiftc --version
rustc --version
./test.sh
./build.sh
open ./Cove.app
```

| 位置 | 内容 |
| --- | --- |
| [Sources](Sources) | SwiftUI 主界面、AppKit 文件视图、目录监听和文件操作 |
| [Engine/scan.rs](Engine/scan.rs) · [Engine/Scan.h](Engine/Scan.h) | Rust 扫描器及向 Swift 传递结果和取消信号的 C 接口 |
| [Sources/Analysis.swift](Sources/Analysis.swift) · [Sources/SpaceView.swift](Sources/SpaceView.swift) | 空间统计、重复分组、清理前检查与可视化 |
| [Resources](Resources) · [Sources/Language.swift](Sources/Language.swift) | 中英文界面文案、权限说明和偏好设置 |
| [Tests](Tests) · [test.sh](test.sh) | 文件操作、扫描器、跨语言调用、清理保护和翻译一致性测试 |
| [Tools/Icon.swift](Tools/Icon.swift) · [build.sh](build.sh) | 图标生成、静态链接、应用打包和签名校验 |

## 相关应用

想在整理照片时快速选片？[Luma](https://github.com/DoubleYellow-key/Luma) 是一款独立的 macOS 图片查看器。打开一张图片就能用方向键浏览同一文件夹，按 **C** 并排比较两张照片，按 **P** 保留，再按 **⇧⌘E** 导出选中的原图。

## 反馈问题

在 [Issues](https://github.com/DoubleYellow-key/Cove/issues) 中附上 Cove 版本、macOS 版本、界面语言、复现步骤、预期与实际结果。如果是磁盘占用问题，请说明是内置盘、外接盘还是网络共享，并注明所看的统计字段。上传截图前请遮住私人路径和文件名。

## 许可证

Copyright © 2026 DoubleYellow-key

Cove 采用 [GNU 通用公共许可证第 3 版（GPL-3.0-only）](LICENSE)，不提供任何担保。你可以使用、修改和销售 Cove。分发修改版时，须保留版权和许可声明，注明修改及日期，并按同一许可证向接收者提供对应源码。

在 Mac 菜单栏选择 **Cove → 查看许可证…** 可离线阅读原文。每个版本的对应源码可在 [发布页](https://github.com/DoubleYellow-key/Cove/releases) 的 **Source code** 下下载。
