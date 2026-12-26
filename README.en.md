<div align="center">
  <img src="Cove.png" width="88" alt="Cove">
  <h1>Cove</h1>
  <p><a href="LICENSE"><img alt="GPL-3.0-only" src="https://img.shields.io/badge/license-GPL--3.0--only-FFD34E"></a></p>
  <p>Organize files side by side and see what’s taking up space on your Mac.</p>
  <p><a href="README.md">简体中文</a> · <strong>English</strong></p>
  <p><a href="https://github.com/DoubleYellow-key/Cove/releases/latest">Download for Mac</a> · <a href="#keyboard-shortcuts">Shortcuts</a> · <a href="#build-from-source">Build from source</a> · <a href="https://github.com/DoubleYellow-key/Cove/issues">Report an issue</a></p>
</div>

Cove is a native macOS file manager. Browse a project as a list on the left, organize assets as icons on the right, and press Space to preview a file. When you need more room, scan the current folder to find large files, identical copies and development caches.

**macOS 14 or later · Apple Silicon · English / 简体中文 · SwiftUI + AppKit + Rust**

![Cove showing a project as a list on the left and its Sources folder as icons on the right](docs/images/Cove-en.png)

## Install or update

1. Go to [GitHub Releases](https://github.com/DoubleYellow-key/Cove/releases/latest). Under **Assets**, download the app archive ending in `macOS-arm64.zip`. The separate **Source code** archives contain the project files.
2. Extract the archive and drag `Cove.app` into Applications. To upgrade, wait for file operations to finish, quit the old version and replace it.
3. Open Cove. macOS may ask for permission when you first access Desktop, Documents, Downloads, external drives or network shares. Grant access to the locations you plan to use.

The app includes the Rust scanner. You can use it without installing developer tools. Cove works alongside Finder and leaves the default file manager unchanged.

> The release uses an ad hoc signature and has not been notarized by Apple. If macOS blocks the app, check its source and checksum first. You can also build it locally using the instructions below.

Run the following command in the download folder and compare its output with the SHA-256 value on the [v1.2.1 release page](https://github.com/DoubleYellow-key/Cove/releases/tag/v1.2.1).

```sh
shasum -a 256 Cove-1.2.1-macOS-arm64.zip
```

## Change the language

In Cove 1.2.0 and later, open **… → Language / 语言** in the upper-right corner. Choose **System Default**, **English** or **简体中文**. Cove remembers your choice and keeps your tabs, paths and selection when you switch. Existing file names stay unchanged.

System Default uses the first supported language in your macOS preferences and falls back to English. macOS controls the language of permission prompts, Finder, Terminal and some system error messages. The **…** menu also lets you switch between light and dark appearances.

## Everyday tasks

### Organize a project with two panes

1. Open Downloads under **Places**. Press <kbd>⌘</kbd> + <kbd>T</kbd> to create another tab, then open the destination folder.
2. Press <kbd>⌘</kbd> + <kbd>\</kbd> to see both folders. If you have only one tab, Cove opens the same folder in a second tab. The yellow indicator marks the active pane. The path bar and search field follow it.
3. Select a file and press Space to preview it. Dragging to the other pane **copies the selection into that pane’s current folder**. To move it, right-click and choose **Move to Other Pane**, or copy the selection and press <kbd>⌥</kbd> + <kbd>⌘</kbd> + <kbd>V</kbd> in the destination.
4. Click the star beside the folder name to add it to Favorites. Turning off split view keeps the active pane visible. The other folder stays open in its tab.

| Situation | What Cove does |
| --- | --- |
| A copy would overwrite a file | Adds `copy` or `副本` to the new name and appends a number if necessary |
| A move would overwrite a file | Stops and leaves the source in place |
| An item in a batch fails | Reports the number completed and the item that failed. Earlier changes remain in place |
| The volume has no Trash support | Reports an error and leaves the item in place |

### Search and preview

Press <kbd>⌘</kbd> + <kbd>F</kbd> and enter part of a file name, such as `report`. Search starts in the current folder. Choose **Include Subfolders** to search recursively and see each result’s parent path. Recursive searches collect up to 10,000 matches. Press <kbd>⇧</kbd> + <kbd>⌘</kbd> + <kbd>.</kbd> to include hidden files in browsing and search.

Cove searches names on demand. It does not build a disk-wide index or search document contents. The current folder refreshes when it changes. If changes deeper in the tree are missing, press <kbd>⌘</kbd> + <kbd>R</kbd>. Space opens the system Quick Look preview. Format support depends on your Mac.

### Terminal and saved sessions

- Click the Terminal button to open a shell in the current folder, or right-click a folder and choose **Open in Terminal**.
- **Copy Path** puts the full paths of selected items on the clipboard, one per line.
- Tabs keep independent history, searches and sort settings during a session. On relaunch Cove restores up to 30 tab paths, view modes, split view, favorites, appearance and language preferences.

## Disk Usage

Open a folder and press <kbd>⇧</kbd> + <kbd>⌘</kbd> + <kbd>D</kbd>, or select **Disk Usage** in the sidebar. Use **Choose Folder** to change the scope. You can stop a scan at any time. The preview below uses sample data.

![Disk Usage with a treemap on the left and a ranked list of folders, sizes and percentages on the right](docs/images/Usage-en.png)

| View | How it works |
| --- | --- |
| Overview | Rectangle area represents estimated disk usage. The eight largest entries get their own tiles. Smaller entries share one tile. Click a folder to drill down or a regular file to reveal it in Finder |
| Large Files | Sorts by allocated disk space. The default minimum is 100 MB and can be lowered to 1 MB |
| Duplicates | Click **Find Duplicates** to start reading contents. The default minimum file length is 1 MB and can be lowered to 1 byte |
| Dev Caches | Groups common build caches and dependencies. Dependencies and incomplete scans are view only |

### Why do Volume Used and Scanned differ?

**Volume Used** is the capacity reported by macOS minus available space. It includes data outside the selected folder. **Scanned (est.)** adds up allocated disk blocks for readable files within the scan.

For example, a sparse disk image with a length of 200 GB might occupy only 18 GB. The file browser shows the length, while Disk Usage counts about 18 GB. Scans include hidden files, count hard links once and skip the duplicate Data volume path on the startup disk. They do not follow symbolic links or cross into other mounted volumes. APFS clones can share blocks that show up in more than one file’s total. Snapshots, metadata and inaccessible files also affect the difference.

### Review items before cleanup

1. **Compare copies.** Cove groups files by length, checks the first 64 KiB, then compares the full contents byte by byte. Reading cloud files may download them. Files with identical contents can have different tags, extended attributes or purposes.
2. **Choose what to keep.** Each group retains at least one file. Use **Keep This One** to change the retained copy, then check the other copies you want to remove. Switching categories or starting another scan clears your selection.
3. **Check the paths.** Click **Review Selection** and verify both the retained files and the items going to Trash. Cove rechecks file identity, size and timestamps and rescans cache folders before moving them. If an item has changed, the operation stops.

Cove recognizes Python’s `__pycache__`, `.pytest_cache`, `.mypy_cache` and `.ruff_cache`, Next.js’s `.next/cache`, Xcode’s `DerivedData`, and Rust `target` directories with a `CACHEDIR.TAG` and a parent `Cargo.toml`. It displays the sizes of `node_modules` and recognized SwiftPM `.build` directories for inspection only. Files inside recognized caches and dependencies are excluded from individual cleanup lists.

> Scanning and comparing files never deletes them automatically. Moving items to Trash does not immediately free disk space. The selected total is an estimate of usage, not a guarantee of space recovered.

## Keyboard shortcuts

These shortcuts apply when the file area has focus. While editing text, shortcuts such as Copy and Paste act on the text field.

| Shortcut | Action |
| --- | --- |
| `⌘T` / `⌘W` | New tab / Close tab |
| `⌘\` / `Tab` | Toggle split view / Switch panes |
| `⌃⌘S` | Toggle the sidebar |
| `⌘1` / `⌘2` | Icons / List |
| `⌘[` / `⌘]` / `⌘↑` | Back / Forward / Enclosing folder |
| `⌘↓` / Double-click | Open a single selection |
| `⇧⌘G` | Go to a folder, including `~/Downloads` or a relative path |
| `⌘F` / `⌘R` | Search / Refresh |
| `⇧⌘.` / `⇧⌘D` | Toggle hidden files / Analyze the current folder |
| `Space` / `Esc` | Quick Look / Close preview |
| `⌃⌘T` | Open Terminal here |
| `⇧⌘N` / `Return` | New folder / Rename |
| `⌘A` / `Esc` | Select all / Clear selection |
| `⌘C` / `⌘V` | Copy / Paste |
| `⌥⌘C` / `⌥⌘V` | Copy paths / Move clipboard items here |
| `⌘Delete` | Confirm and move to Trash |

## Build from source

Use macOS with Apple Command Line Tools and a recent stable Rust toolchain. The scripts invoke `swiftc` and `rustc` directly. No Xcode project is required. Quit any running copy before rebuilding, as the script updates `Cove.app` in the repository root.

```sh
git clone https://github.com/DoubleYellow-key/Cove.git
cd Cove
swiftc --version
rustc --version
./test.sh
./build.sh
open ./Cove.app
```

| Location | Responsibility |
| --- | --- |
| [Sources](Sources) | SwiftUI interface, AppKit file views, directory watching and file operations |
| [Engine/scan.rs](Engine/scan.rs) · [Engine/Scan.h](Engine/Scan.h) | Rust scanner and the C interface for results and cancellation |
| [Sources/Analysis.swift](Sources/Analysis.swift) · [Sources/SpaceView.swift](Sources/SpaceView.swift) | Usage estimates, duplicate groups, cleanup checks and visualization |
| [Resources](Resources) · [Sources/Language.swift](Sources/Language.swift) | English and Chinese strings, permission descriptions and language preferences |
| [Tests](Tests) · [test.sh](test.sh) | File operations, scanner tests, Swift–Rust integration, cleanup checks and translation parity |
| [Tools/Icon.swift](Tools/Icon.swift) · [build.sh](build.sh) | Icon generation, static linking, app packaging and signature checks |

## Related app

Use [Luma](https://github.com/DoubleYellow-key/Luma) to review photos while organizing a folder. Open one image and browse its neighbors with the arrow keys. Press **C** to compare two shots, **P** to pick a photo and **⇧⌘E** to export the picked originals. Luma runs independently on macOS.

## Report an issue

Include your Cove and macOS versions, interface language, steps to reproduce, expected behavior and actual result in a [GitHub issue](https://github.com/DoubleYellow-key/Cove/issues). For disk usage questions, mention whether the folder is on an internal drive, external drive or network share and which figure you’re looking at. Redact private paths and file names in screenshots.

## License

Copyright © 2026 DoubleYellow-key

Cove is licensed under the [GNU General Public License, version 3 only (GPL-3.0-only)](LICENSE) and comes without any warranty. You may use, modify and sell Cove. When distributing a modified version, preserve the copyright and license notices, identify and date your changes, and make the corresponding source available to recipients under the same license.

Choose **Cove → View License…** in the Mac menu bar to read the license offline. Each [release](https://github.com/DoubleYellow-key/Cove/releases) includes the matching source under **Source code**.
