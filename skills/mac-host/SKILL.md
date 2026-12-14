---
name: mac-host
description: >-
  How to work on a shared remote Mac: a machine nobody
  watches, reached through Rex or SSH (files are shown with `rex open`, the
  clipboard is not the user's), and a standard (non-admin) account with no
  sudo, its own Homebrew in ~/homebrew, mise for runtimes, ~/.local for the
  rest; dockhand runs the personal proxy and the Rex server. Use before showing
  the user a file, image or page, or putting text on the clipboard; before
  installing any tool, package, runtime or app; before any sudo; when a write to
  /opt/homebrew, /usr/local or another system directory fails with permission
  denied; when brew, PATH or a missing command behaves unexpectedly; or when
  the user wants their own proxy for a slow network, or Rex on their phone.
---

# 在这台 Mac 上做事

这类机器放在远处，没人看它的桌面，人是通过 Rex 或 SSH 用它的。员工账号是标准账号：没有 root，没有 sudo，东西都装在本人的 home 目录里。机器上没有给员工用的全局 Homebrew：`/opt/homebrew` 要么没有，要么归管理员，员工往里装不了东西。

## 先判断是哪种账号

```sh
dseditgroup -o checkmember -m "$(id -un)" admin
```

- 回答 `NOT a member`：**标准账号**，照下面「标准账号」做。多人共用机器上的员工账号都是这种。
- 回答 `is a member`：admin。只有 `~/.local/bin/askpass` 存在时才用 sudo，而且每条都写成 `SUDO_ASKPASS=$HOME/.local/bin/askpass sudo -A <命令>`（没有 tty）。它会弹窗让人逐条批准；被拒就当失败，不重试。askpass 不存在时，照标准账号的做法装在 home 里。

## 标准账号

装到哪，按东西的种类选，每种只有一条路：

| 要装的 | 怎么装 | 装到哪 |
| --- | --- | --- |
| brew 的命令行软件、cask 应用 | `bash <本 skill 目录>/scripts/homebrew.sh <包名> cask:<包名>` | `~/homebrew`，应用进 `~/Applications` |
| brew 要从源码编译的命令行软件（`homebrew.sh` 拒装并指过来的） | `pixi global install <包>=<版本>`（conda-forge） | `~/.pixi` |
| node、python 这类运行时 | `mise use -g <工具>@<版本>` | mise 的目录 |
| Python 写的命令行工具 | `uv tool install <包>` | `~/.local` |
| npm 全局包 | `npm i -g --prefix ~/.local <包>` | `~/.local` |
| 单个二进制 | 下载并核对 sha，放进 `~/.local/bin` | `~/.local/bin` |

- **brew 只用 `~/homebrew` 这一份。** 先看 `~/homebrew/bin/brew` 在不在：在就直接用，不另装一份；不在就跑本 skill 目录下的 `scripts/homebrew.sh`（不带参数只装 Homebrew 本身），它负责下载源、核对 sha 和 `brew.env`。PATH 由 `~/.zshenv` 的托管段加载，不要再往 shell 配置里加 brew。`~/.homebrew` 不是安装位置，那是 Homebrew 的每用户配置目录。
- **brew 不从源码编。** 很多预编译包写死了 `/opt/homebrew`（13 个字符），只能原地改成不长于它的路径；`~/homebrew` 更长，这些包（postgresql、gettext、krb5……）brew 会退回源码编译，一编几十分钟。`homebrew.sh` 装之前先查，要编的就拒装，提示改用 pixi。conda-forge 的包用超长占位路径打包，装到哪都能直接用；它没有 GUI 应用和闭源软件，那些仍走 cask。
- **pixi**：`~/.pixi/bin/pixi` 不在就从 GitHub release 下载 `pixi-aarch64-apple-darwin.tar.gz`（钉版本，核对同目录的 `.sha256`），解开放进 `~/.pixi/bin`；PATH 由 `~/.zshenv` 里 `export PATH="$PATH:$HOME/.pixi/bin"` 那行加载。装完缺的命令（例如 `pg_config`）用 `pixi global expose add --environment <环境> <命令>=<命令>` 补。
- **会慢的要先估时。**
- **不往系统目录或别人的 home 里写**，也不为了装东西去找 sudo。遇到 permission denied，换成上表里的路，不要提权。
- 网络慢时，用本人的代理只跑那一条命令：`dockhand proxy run -- <命令>`。脚本和 shell 配置都不会自动挂上代理。

## 代理和 Rex 服务端

这两件由 `dockhand` 管，先执行 `dockhand doctor`，用哪个命令前先读它的 `--help`，照它做，不在这里另写一套：

- 本人的代理（mihomo，国内网络用）：`dockhand proxy --help`。
- 本人的 Rex 服务端（电脑关着时手机也能连这台机器）：`dockhand rex --help`。

## 给人看东西

先执行 `scripts/where-is-the-user.sh`，按它打印的第一个词做：

- **`rex`**（这个终端是 Rex 开的）：文件和网址都用 `rex open <绝对路径或网址>`，它在 Rex 客户端所在的电脑上打开，`localhost` 的网址会先转发过去。用法照 `rex open --help`；要看 Rex 的其他用法（开标签页、分屏、`rex cp`），读 `rex skill show`。
  - 多文件的 HTML 页面（引用同目录的脚本、图片）：在页面所在目录后台起 `uv run --no-project python -m http.server <端口> --bind 127.0.0.1`，再 `rex open http://127.0.0.1:<端口>/<文件名>`，用完把服务器停掉。
- **`local`**（人坐在这台机器跟前）：可以用 `open`、`pbcopy`。
- **`remote`**（SSH 进来、没有 Rex）：这台机器的桌面没人看，不要用 `open`、`qlmanage`、Preview、Safari、Finder；文件给出绝对路径，让人自己取。

不论哪种：

- **要到人的电脑上做事**：`~/.ssh/config` 里有 `# >>> ssh-back <名字>` 一段的，`ssh <名字>` 就登到人自己的电脑（人用 `scripts/ssh-back.sh` 接通的）。人的电脑睡眠时连不上，直接告诉人。
- **要人拿去别处发的文本**：在回复里给出全文。除了 `local`，`pbcopy` 放进的都是这台机器的剪贴板，人那边拿不到，不要用它代替全文。
