# GitScope

[English](README.en.md)

GitScope 是一个原生 macOS 应用，用来查看本地 Git 仓库的分支、提交图谱和 worktree 状态。

它的目标很简单：不用读终端输出，也能快速看清一个仓库里有哪些分支、哪些 worktree、它们分别停在哪个提交上，以及是否有本地变更或失效路径。

## 下载安装

下载最新版安装包：

[下载 GitScope v0.1.0 for macOS](https://github.com/Oreo992/GitScope/releases/download/v0.1.0/GitScope-v0.1.0-macOS.dmg)

安装方式：

1. 打开下载的 `.dmg` 文件。
2. 将 `GitScope.app` 拖到 `Applications`。
3. 从应用程序中打开 GitScope。

当前版本使用本地 ad hoc 签名，未做 Apple notarization。如果 macOS 首次打开时拦截，可以在 Finder 中右键 GitScope，选择“打开”。

## 功能

- 原生 SwiftUI macOS 应用
- 可视化 Git 提交图谱
- 在图谱中直接显示分支、远端和 worktree 标记
- 显示 clean、dirty、detached、locked、ahead/behind、路径失效等状态
- 极简 worktree 总览，快速查看分支、路径和状态
- 只提供安全的本地操作：打开、定位、复制路径、创建 worktree、移除干净 worktree

GitScope 不会执行 push、pull、merge、rebase、reset、stash 或删除分支等高风险操作。

## 从源码运行

要求：

- macOS 14 或更新版本
- Xcode Command Line Tools
- `PATH` 中可用的 Git

```bash
swift run GitScope
```

## 从源码构建安装

```bash
scripts/build-app.sh --install --open
```

脚本会构建 release 版本，生成本地签名的 `.app`，优先安装到 `/Applications/GitScope.app` 并打开。

## 测试

```bash
swift test
```

## Fixture 仓库

可以生成一个临时测试仓库，用来验证分支、远端和 worktree 状态：

```bash
scripts/create-fixtures.sh /tmp/gitscope-fixtures
```

然后在 GitScope 中添加 `/tmp/gitscope-fixtures/repo`。

## License

MIT
