#!/bin/bash
# 判断给人看东西走哪条路：打印 rex、local 或 remote（后面跟原因）。给人看文件、放剪贴板之前先执行。
#   rex    -> 这个终端是 Rex 开的：用 `rex open <文件或网址>`，它在 Rex 客户端所在的电脑上打开（人可能在别的电脑上）。
#   local  -> 人坐在这台机器跟前：可以用这台机器的桌面（open、pbcopy）。
#   remote -> SSH 进来、没有 Rex：这台机器的桌面没人看，文本写在回复里，文件给出绝对路径。
# 判断顺序：
#   - Rex 开的终端（REX_BLOCK）；
#   - SSH 进来的会话（SSH_CONNECTION）；
#   - 这台机器的屏幕前登录的不是本人（/dev/console 的属主），或者没人登录（root）。
set -u
me=$(id -un)
if [[ -n "${REX_BLOCK:-}" ]] && command -v rex >/dev/null 2>&1; then echo "rex: terminal opened by Rex ($REX_BLOCK)"; exit 0; fi
if [[ -n "${SSH_CONNECTION:-}" ]]; then echo "remote: ssh session ($SSH_CONNECTION)"; exit 0; fi
console=$(stat -f %Su /dev/console 2>/dev/null || echo unknown)
if [[ "$console" != "$me" ]]; then echo "remote: console belongs to $console, not $me"; exit 0; fi
echo local
