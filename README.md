# mac-host

给 agent 用的 skill：在一台**多人共用的远程 Mac** 上用**标准账号**（没有 sudo）做事。机器放在远处，没人看它的桌面，人通过 Rex 或 SSH 用它。

skill 本身在 [`skills/mac-host/SKILL.md`](skills/mac-host/SKILL.md)，讲三件事：先判断账号类型；东西装到哪（每种东西只有一条路）；怎么把文件和文本给人看（不用这台机器的桌面和剪贴板）。

## 安装

```sh
npx skills add sunfmin/mac-host -g
```

本人的代理和 Rex 服务端由 [dockhand](https://github.com/sunfmin/dockhand) 管（`brew install sunfmin/tap/dockhand`，用法看 `dockhand proxy --help`、`dockhand rex --help`），skill 只指过去。skill 目录里带着这些脚本，装 skill 时一起装上。`ssh-back.sh` 在人自己的电脑上执行，其余的人和 agent 都在机器上直接执行（见「怎么执行」）：

| 脚本 | 用途 |
| --- | --- |
| `scripts/homebrew.sh` | 自己的 Homebrew，装命令行软件和应用 |
| `scripts/where-is-the-user.sh` | 给人看东西走哪条路：打印 `rex`、`local` 或 `remote`，给人看东西前先执行 |
| `scripts/ssh-back.sh` | 在**自己电脑**上执行：让这台机器 SSH 回自己的电脑（反向隧道，不改 Tailscale 配置，不要 admin） |

## 机器要满足的

skill 和脚本假定机器已经由管理员配好以下几点，它们自己不做：

- 员工账号是标准账号，home 目录归本人。
- `~/.zshenv` 里加载这几项 PATH（经 SSH 或 Rex 起的进程不一定是登录 shell，非交互的 zsh 只读 `.zshenv`）：

  ```sh
  [ -x "$HOME/homebrew/bin/brew" ] && eval "$("$HOME/homebrew/bin/brew" shellenv)"
  export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"
  export PATH="$PATH:$HOME/.pixi/bin"   # brew 要从源码编的命令行软件走 pixi（见 SKILL.md）
  ```
- 装了 Xcode Command Line Tools。
- `~/.zshenv` 里 `export DEV_PORT_BASE=<数字>`：本人的端口段起点，每人 100 个，互不重叠。`dockhand proxy` 用最后两个（`+98` 代理，`+99` 控制接口），`ssh-back.sh` 的隧道用 `+96`。lightbox（sunfmin/lightbox，看 agent 生成的截图、给反馈）的常驻服务用 `+95`，只听本机，由 Orca 内置浏览器打开。

## 怎么执行

在机器上，用本人账号：

```sh
bash ~/.claude/skills/mac-host/scripts/homebrew.sh jq cask:visual-studio-code
```

（只给 Claude Code 装时 skill 在 `~/.claude/skills`；同时给几个 harness 装时实体在 `~/.agents/skills`，`~/.claude/skills` 是指过去的链接，上面这条两种都能用。）

从自己电脑上替某人执行（脚本从 GitHub 取、从标准输入传过去，机器上不用装 skill）：

```sh
curl -fsSL -H 'Accept: application/vnd.github.raw' \
  https://api.github.com/repos/sunfmin/mac-host/contents/skills/mac-host/scripts/homebrew.sh \
  | ssh <用户>@<机器> '/bin/bash -c "$(cat)" _ jq; echo "退出码：$?"'
```

- 换成别的脚本，改 URL 最后的文件名。从 `api.github.com` 取，不从 `raw.githubusercontent.com`：2026-11 在国内，前者 1.3 秒，后者 20 秒无响应。
- 用 `bash -c "$(cat)"`，不要用 `bash -s`：`bash -s` 边读边执行，脚本里哪条命令读了标准输入，就会把后面的脚本当成输入吃掉（2026-11 实测）。
- 参数写在 `_` 后面，用空格分隔。
- 成败看最后一行「退出码」：2026-11 实测 Tailscale SSH 回给 `ssh` 的退出码总是 0。
- 要走代理，用 `dockhand proxy run` 包住，只影响这一条：`ssh <用户>@<机器> 'dockhand proxy run -- /bin/bash -c "$(cat)" _; echo "退出码：$?"'`。

## 自己的 Homebrew（`scripts/homebrew.sh`）

机器上没有给员工用的全局 Homebrew：`/opt/homebrew` 要么没有，要么归管理员，员工往里装不了东西。每人在 `~/homebrew` 装一份自己的。

### 参数和行为

- **参数**：`<包名>` 装命令行软件；`cask:<包名>` 装图形界面应用，放进 `~/Applications`；`--upgrade` 升级全部。不带参数只装或刷新 Homebrew 本身。可以重复执行。
- **不在默认位置**：Homebrew 会提示 `prefix is not /opt/homebrew`。能挪位置的预编译包照样直接装（2026-11 实测 jq 和它依赖的 oniguruma 都是）；不能挪的要从源码编译，会慢。
- **下载源，官方优先**：软件包索引和预编译包，官方低于 100KB/s 持续 15 秒才换清华、中科大、北外的镜像，选中的写进 `~/homebrew/etc/homebrew/brew.env`，之后自己执行 brew 也照它下载。镜像改不了包的内容：索引有 Homebrew 的签名，预编译包的 sha256 在索引里。
- **Homebrew 本体**：只拉最新版本的那一个提交。先直连 GitHub 问到它的提交 sha，再从 GitHub 拉，慢就换 gh-proxy.com，拉下来核对 sha。
- **不用 `brew update`**：它要拉完整历史，2026-11 国内走代理 300 秒都没拉完。`brew.env` 里关掉了自动更新；重新执行脚本就更新到最新版本。
- **代理只在你指定时用**：第三方 tap 和应用的下载地址在 GitHub 和各个厂商那里，镜像管不到；慢的话用 `dockhand proxy run -- bash …/homebrew.sh <包名>` 只给这一条走代理。脚本不会自己去找代理。
- **用 `.pkg` 安装的 cask 装不上**：要管理员权限，员工是标准账号。

2026-11 在 Mac Mini 上不走代理装 jq，共 118 秒：官方源 25 秒判定太慢，换清华；向 GitHub 问版本和 sha 51 秒；本体直连 24 秒放弃，gh-proxy 6 秒；装 jq 10 秒。

## 代理和 Rex 服务端（dockhand）

原来的 `scripts/mihomo.sh`（代理）和 `scripts/orca-server.sh`（手机连的常驻服务端）已经去掉：代理由 `dockhand proxy` 管，人改用 Rex 后，常驻服务端就是本人的 Rex 服务端，由 `dockhand rex` 管。用法都看各自的 `--help`；机器上还是 `mihomo.sh` 装的代理，`dockhand proxy legacy` 和 `dockhand proxy takeover` 负责接手。

## 让这台机器 SSH 回自己的电脑（`scripts/ssh-back.sh`）

在**自己的电脑**上执行，前提是从这台电脑 `ssh` 得到远程机器：

```sh
bash ~/.claude/skills/mac-host/scripts/ssh-back.sh felix@mac-studio   # 接通（可以重复执行）
bash ~/.claude/skills/mac-host/scripts/ssh-back.sh --status          # 看隧道
bash ~/.claude/skills/mac-host/scripts/ssh-back.sh --remove felix@mac-studio
```

接通后在远程机器上 `ssh <电脑的 LocalHostName，小写>`。远程直连电脑常被 Tailscale ACL 挡住（tagged-devices 连不了个人设备），所以由电脑开 `ssh -R` 隧道出去；电脑上的 sshd 是本人跑的系统 sshd，只听 `127.0.0.1`、只认公钥，不用开「远程登录」，MDM 管的标准账号也能用。电脑睡眠或没登录时连不回来。隧道除了 ssh 心跳，每 60 秒还从远程连一次隧道端口，读不到电脑 sshd 的握手、这段时间隧道也几乎没收到数据，就算坏，连续 2 次坏就重起隧道（外层连接活着、转发却卡死时，光靠心跳发现不了；远程正往电脑传大文件时握手也会慢，但数据在进来，不算坏）。细节在脚本开头的注释。

2026-11-23 实测（MacBook Air 标准账号 → Mac Studio）：首次接通 5 秒；杀掉隧道进程后 30 秒内自动重连；`--remove` 后两边都清干净，再接通照常。
