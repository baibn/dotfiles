# VS Code & RSCode 配置同步方案

本仓库用于管理 **VS Code** 和 **RSCode** 的编辑器配置。

核心思路：

```text
Git 仓库中的 vscode/ 目录
        ├── symlink → VS Code 读取同一份配置
        └── symlink → RSCode 读取同一份配置
```

也就是说：

- Git 仓库里的 `vscode/settings.json` 是唯一配置源
- Git 仓库里的 `vscode/keybindings.json` 是唯一快捷键配置源
- VS Code 和 RSCode 都通过符号链接读取同一份文件
- 在任意一个编辑器里修改配置，本质上都是修改 Git 仓库里的文件
- 插件不直接共享目录，而是通过 `extensions.txt` 清单同步安装

---

## 目录结构

推荐仓库结构如下：

```text
dotfiles/
  vscode/
    settings.json
    keybindings.json
  extensions.txt
  setup.sh
  README.md
  .gitignore
```

说明：

| 文件 / 目录 | 作用 |
|---|---|
| `vscode/settings.json` | 编辑器核心配置，例如主题、字体、格式化、保存行为等 |
| `vscode/keybindings.json` | 自定义快捷键 |
| `extensions.txt` | 插件清单，每行一个插件 ID |
| `setup.sh` | 一键初始化脚本，用于创建符号链接和同步插件 |
| `backups/` | 脚本覆盖原配置前自动生成的备份（含旧配置，**不要提交**） |
| `README.md` | 使用说明和常见问题 |
| `.gitignore` | 防止提交备份文件、系统文件、敏感文件 |

---

## 快速开始

### 1. 克隆仓库

```bash
git clone https://github.com/baibn/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

### 2. 赋予脚本执行权限

```bash
chmod +x setup.sh
```

### 3. 运行初始化脚本

```bash
./setup.sh
```

进入脚本后，可以选择：

```text
1) 同步配置文件
2) 从 VS Code 导出插件列表
3) 将插件列表同步安装到 RSCode
4) 一键全量初始化
5) 从 RSCode 导出插件列表
0) 退出
```

新机器首次恢复环境，建议直接选择：

```text
4) 一键全量初始化
```

---

## 配置同步原理

### 唯一配置源

本方案中，Git 仓库里的这两个文件是唯一配置源：

```text
~/dotfiles/vscode/settings.json
~/dotfiles/vscode/keybindings.json
```

VS Code 和 RSCode 的用户配置目录里不保存独立副本，而是通过符号链接指向 Git 仓库中的文件。

### 符号链接关系

逻辑关系如下：

```text
                    ┌→ VS Code settings.json symlink
~/dotfiles/vscode/settings.json
                    └→ RSCode settings.json symlink
```

快捷键也是同理：

```text
                    ┌→ VS Code keybindings.json symlink
~/dotfiles/vscode/keybindings.json
                    └→ RSCode keybindings.json symlink
```

两个符号链接都直接指向仓库文件，不是 VS Code → RSCode 的链式软链。

所以只要符号链接正常，VS Code 和 RSCode 的用户级配置天然一致。

### 覆盖前的备份

`setup.sh` 在替换已有配置前会先备份：

- 原文件是普通文件 → 复制一份到 `backups/`
- 原位置已是软链 → 在 `backups/` 中记录 `路径 -> 目标`

备份目录必须加入 `.gitignore`，避免旧配置或敏感信息被提交。

---

## 各平台配置路径

### macOS

VS Code 用户配置目录：

```bash
~/Library/Application Support/Code/User
```

RSCode 用户配置目录（本机实测）：

```bash
~/.rscode/User
```

插件目录：`~/.rscode/extensions`。

`setup.sh` 优先检测 `~/.rscode`；不存在时回退到：

```bash
~/Library/Application Support/rscode/User
```

### Linux

VS Code 用户配置目录：

```bash
~/.config/Code/User
```

RSCode 用户配置目录通常为：

```bash
~/.config/rscode/User
```

### Windows

VS Code 用户配置目录：

```text
%APPDATA%\Code\User
```

RSCode 用户配置目录通常为：

```text
%APPDATA%\rscode\User
```

注意：Windows 下创建符号链接通常需要管理员权限。

---

## 日常同步流程

### 场景一：在 RSCode 里修改了配置

例如你在 RSCode 里修改了：

- 主题
- 字体
- 缩进
- 格式化规则
- 快捷键
- 编辑器行为

因为 RSCode 的配置文件是软链接到 Git 仓库里的，所以修改会直接写入仓库文件。

你只需要提交 Git：

```bash
cd ~/dotfiles

git status
git diff
git add vscode/settings.json vscode/keybindings.json
git commit -m "sync rscode config"
git push
```

VS Code 不需要手动复制配置，因为它读取的是同一份文件。

---

### 场景二：在 VS Code 里修改了配置

流程完全一样：

```bash
cd ~/dotfiles

git status
git diff
git add vscode/settings.json vscode/keybindings.json
git commit -m "sync vscode config"
git push
```

RSCode 也会自动读取最新配置。

---

### 场景三：换电脑或重装系统

在新机器上执行：

```bash
git clone https://github.com/baibn/dotfiles.git ~/dotfiles
cd ~/dotfiles

chmod +x setup.sh
./setup.sh
```

然后选择：

```text
4) 一键全量初始化
```

脚本会自动完成：

1. 创建 `vscode/settings.json` 和 `vscode/keybindings.json`
2. 将配置文件链接到 VS Code
3. 将配置文件链接到 RSCode
4. 根据 `extensions.txt` 尝试安装插件到 RSCode

---

### 场景四：拉取远端最新配置

如果另一台电脑提交了新配置，本机执行：

```bash
cd ~/dotfiles
git pull
```

因为本地编辑器读取的是仓库里的文件，所以 `git pull` 后配置会自动更新。

如果当前机器是第一次使用这个仓库，或者符号链接断了，需要重新运行：

```bash
./setup.sh
```

选择：

```text
1) 同步配置文件
```

---

## 插件同步流程

插件同步和配置同步是两回事。

配置文件可以共享同一份文件，但插件目录不建议直接共享。

原因：

- VS Code 默认使用 Microsoft Marketplace
- RSCode 通常使用 Open VSX
- 插件安装目录、版本、缓存、平台二进制文件可能不同
- 直接共享插件目录容易出现兼容问题

所以插件使用清单方式同步。

---

### 从 VS Code 导出插件列表

如果本机还有原版 VS Code，可以执行：

```bash
code --list-extensions > ~/dotfiles/extensions.txt
```

也可以运行脚本：

```bash
./setup.sh
```

选择：

```text
2) 从 VS Code 导出插件列表
```

导出后提交：

```bash
cd ~/dotfiles

git add extensions.txt
git commit -m "update extension list"
git push
```

---

### 从 RSCode 导出插件列表

RSCode 自带的 CLI **不支持** `--list-extensions`（命令返回空输出）。脚本改为扫描
`~/.rscode/extensions/*/package.json`，读取 `publisher` + `name`，输出与 VS Code
相同的 `publisher.name` 格式（统一小写）。

运行：

```bash
./setup.sh
```

选择：

```text
5) 从 RSCode 导出插件列表
```

导出后会覆盖 `extensions.txt`，原文件先备份到 `backups/`。需要 `jq` 或
`python3` 之一来解析 `package.json`。

导出后提交：

```bash
cd ~/dotfiles

git add extensions.txt
git commit -m "update extension list from rscode"
git push
```

---

### 将插件安装到 RSCode

运行：

```bash
./setup.sh
```

选择：

```text
3) 将插件列表同步安装到 RSCode
```

脚本会读取：

```text
extensions.txt
```

然后逐个尝试安装到 RSCode。

如果某些插件安装失败，脚本最后会汇总失败列表。

---

## 插件兼容问题

RSCode 和原版 VS Code 的插件市场不完全一致。

### 常见不兼容插件类型

以下插件可能无法直接安装到 RSCode：

- 微软官方 Remote 插件
- 微软 Python 插件
- 微软 C/C++ 插件
- 微软账号登录相关插件
- 部分闭源或市场受限插件

典型插件 ID 例如：

```text
ms-vscode-remote.remote-ssh
ms-vscode-remote.remote-containers
ms-python.python
ms-vscode.cpptools
```

### 解决方案

#### 方案一：寻找 Open VSX 替代插件

可以到 Open VSX 搜索社区替代插件。

例如：

| 原版插件 | 替代思路 |
|---|---|
| Remote - SSH | 寻找 Open VSX 上的 SSH 插件 |
| Python | 寻找社区 Python 插件或 LSP 插件 |
| C/C++ | 寻找 clangd 等替代方案 |

#### 方案二：下载 `.vsix` 离线安装

如果插件必须使用原版，可以手动下载 `.vsix` 文件，然后在 RSCode 中使用：

```text
Install from VSIX
```

#### 方案三：接受部分插件不可用

如果某个插件没有替代方案，也无法离线安装，就只能暂时放弃，或者继续在原版 VS Code 中使用。

---

## 如何检查符号链接是否正常

### macOS 检查命令

```bash
ls -l "$HOME/Library/Application Support/Code/User/settings.json"
ls -l "$HOME/.rscode/User/settings.json"
```

快捷键也可以检查：

```bash
ls -l "$HOME/Library/Application Support/Code/User/keybindings.json"
ls -l "$HOME/.rscode/User/keybindings.json"
```

### Linux 检查命令

```bash
ls -l "$HOME/.config/Code/User/settings.json"
ls -l "$HOME/.config/rscode/User/settings.json"
```

快捷键：

```bash
ls -l "$HOME/.config/Code/User/keybindings.json"
ls -l "$HOME/.config/rscode/User/keybindings.json"
```

正常结果应该类似：

```text
settings.json -> /Users/你的用户名/dotfiles/vscode/settings.json
```

如果看到的是普通文件，而不是 `->` 指向仓库文件，说明符号链接没有生效。

修复方式：

```bash
cd ~/dotfiles
./setup.sh
```

选择：

```text
1) 同步配置文件
```

---

## 常见问题 FAQ

### Q1：在 RSCode 里改了配置，Git 没有变化怎么办？

可能原因：

1. RSCode 的 `settings.json` 不是符号链接
2. RSCode 使用了不同的用户数据目录
3. 修改的是工作区配置，而不是用户配置
4. 修改的是 Profile 配置，而不是全局用户配置

检查方法：

```bash
ls -l "$HOME/.rscode/User/settings.json"
```

或 Linux：

```bash
ls -l "$HOME/.config/rscode/User/settings.json"
```

如果它没有指向：

```text
~/dotfiles/vscode/settings.json
```

则重新运行：

```bash
cd ~/dotfiles
./setup.sh
```

---

### Q2：VS Code 和 RSCode 配置看起来不一致怎么办？

优先检查以下几点。

#### 1. 是否真的共享同一份文件

检查两个编辑器的 `settings.json` 是否都指向同一个仓库文件。

#### 2. 是否存在工作区配置覆盖

项目根目录下的：

```text
.vscode/settings.json
```

优先级高于用户配置。

如果某个项目里有 `.vscode/settings.json`，它可能覆盖全局配置。

#### 3. 是否启用了不同 Profile

VS Code 的 Profile 会隔离配置。

如果两个编辑器使用了不同 Profile，即使共享用户配置，也可能表现不一致。

#### 4. 是否使用了不同启动参数

例如启动时带了：

```bash
--user-data-dir
```

这会导致编辑器读取其他目录，而不是默认用户目录。

---

### Q3：运行 `setup.sh` 提示 Permission denied

执行：

```bash
chmod +x setup.sh
```

然后再运行：

```bash
./setup.sh
```

---

### Q4：脚本提示找不到 `code` 或 `rscode`

说明对应命令没有加入系统 `PATH`。

#### VS Code

可以在 VS Code 命令面板中执行：

```text
Shell Command: Install 'code' command in PATH
```

#### RSCode

检查 RSCode 安装目录，把可执行文件路径加入：

```bash
~/.zshrc
```

或：

```bash
~/.bashrc
```

示例：

```bash
export PATH="/path/to/rscode/bin:$PATH"
```

然后重新加载：

```bash
source ~/.zshrc
```

`setup.sh` 的 `detect_rscode_command()` 会自动按顺序查找：

1. PATH 中的 `rscode`
2. `/Applications/RSCode.app/Contents/MacOS/rscode`
3. `~/.local/bin/rscode`

如果以上都不是（例如实际叫 `rust-code`），只需修改 `detect_rscode_command()` 中的
候选路径；安装逻辑统一使用 `$RSCODE_CMD`。

---

### Q5：Windows 下创建符号链接失败

Windows 创建符号链接通常需要管理员权限。

请尝试：

1. 右键终端
2. 选择“以管理员身份运行”
3. 再执行脚本或命令

---

### Q6：移动了 dotfiles 仓库后配置失效

如果你把仓库从：

```text
~/dotfiles
```

移动到了其他目录，原来的符号链接会失效。

修复方式：

```bash
cd 新仓库路径
./setup.sh
```

选择：

```text
1) 同步配置文件
```

---

### Q7：RSCode 插件安装失败怎么办？

先看脚本最后输出的失败列表。

常见原因：

1. 插件不在 Open VSX 中
2. 插件是微软官方受限插件
3. 网络或代理问题
4. 插件版本和 RSCode 内核不兼容
5. 插件依赖的平台二进制文件不匹配

处理方式：

- 去 Open VSX 找替代插件
- 下载 `.vsix` 离线安装
- 配置代理
- 更新插件版本
- 暂时放弃该插件

---

### Q8：插件安装报网络错误怎么办？

可以检查 RSCode 的代理配置。

在 `settings.json` 中配置：

```json
{
  "http.proxy": "http://127.0.0.1:7890"
}
```

端口号按你的实际代理软件调整。

---

## 卸载 VS Code 的影响

### 普通卸载

普通卸载只删除 VS Code 应用本体，不会删除用户配置和插件目录。

如果你已经使用 Dotfiles + 符号链接管理配置，普通卸载不会影响 RSCode 继续读取 Git 仓库里的配置。

### 普通卸载后仍然保留的数据

#### macOS

```bash
~/Library/Application Support/Code
~/.vscode
```

#### Linux

```bash
~/.config/Code
~/.vscode
```

#### Windows

```text
%APPDATA%\Code
%USERPROFILE%\.vscode
```

---

## 删除 Code 用户数据目录和 .vscode 插件目录会怎样？

删除这两个目录相当于彻底重置 VS Code。

### 删除 `Code` 用户数据目录会丢失

包括：

- `settings.json`
- `keybindings.json`
- 用户代码片段
- 工作区状态
- 最近打开记录
- 窗口布局
- 插件全局状态
- 插件工作区状态
- 登录状态
- 缓存数据

### 删除 `.vscode` 插件目录会丢失

包括：

- 所有已安装插件
- 插件本体
- 插件运行所需文件

也就是说，VS Code 会变得像从未配置过一样。

---

## 删除 VS Code 数据前必须确认

删除前建议确认：

1. Dotfiles 仓库已经提交并推送
2. `settings.json` 已链接到 Git 仓库
3. `keybindings.json` 已链接到 Git 仓库
4. `extensions.txt` 已经导出
5. RSCode 能正常读取配置
6. RSCode 常用插件已经安装并验证可用

推荐先执行：

```bash
cd ~/dotfiles

git status
git add vscode/settings.json vscode/keybindings.json extensions.txt
git commit -m "sync editor config before cleanup"
git push
```

---

## 彻底清理 VS Code 数据

如果你确定以后不再使用 VS Code，或者想彻底重置 VS Code，可以删除用户数据和插件目录。

### macOS

```bash
rm -rf "$HOME/Library/Application Support/Code"
rm -rf "$HOME/.vscode"
rm -rf "$HOME/.vscode-shared"
```

### Linux

```bash
rm -rf "$HOME/.config/Code"
rm -rf "$HOME/.vscode"
rm -rf "$HOME/.vscode-shared"
```

### Windows PowerShell

```powershell
Remove-Item -Recurse -Force "$env:APPDATA\Code"
Remove-Item -Recurse -Force "$env:USERPROFILE\.vscode"
Remove-Item -Recurse -Force "$env:USERPROFILE\.vscode-shared"
```

注意：

- 删除这些目录不会影响 Git 仓库里的源文件
- 删除这些目录不会影响 RSCode 的配置
- 删除后如果重装 VS Code，它会变成全新状态
- 需要重新运行 `setup.sh` 才能恢复符号链接

---

## 推荐工作流

### 修改配置后

```bash
cd ~/dotfiles

git status
git diff
git add vscode/settings.json vscode/keybindings.json
git commit -m "sync editor config"
git push
```

### 安装或卸载插件后

```bash
code --list-extensions > ~/dotfiles/extensions.txt

cd ~/dotfiles
git add extensions.txt
git commit -m "update extension list"
git push
```

若本机没有原版 VS Code，改用 `./setup.sh` → `5) 从 RSCode 导出插件列表`。

### 新机器恢复环境

```bash
git clone https://github.com/baibn/dotfiles.git ~/dotfiles
cd ~/dotfiles

chmod +x setup.sh
./setup.sh
```

选择：

```text
4) 一键全量初始化
```

### 拉取最新配置

```bash
cd ~/dotfiles
git pull
```

如果符号链接不存在或失效：

```bash
./setup.sh
```

选择：

```text
1) 同步配置文件
```

---

## 推荐 .gitignore

可以在仓库根目录添加 `.gitignore`：

```gitignore
# 备份文件（含 setup.sh 自动生成的备份）
backups/
*.bak
*.backup
*.bak_

# 系统文件
.DS_Store
Thumbs.db
desktop.ini

# 临时文件
*.tmp
*.swp
*.swo

# 敏感配置，按需要启用
vscode/settings-local.json
secrets/
```

---

## 安全注意事项

1. 不要把 API Key、Token、密码、公司内网地址提交到公开仓库
2. 如果有敏感配置，建议拆分成不入库的本地文件
3. 如果仓库是公开仓库，建议改成私有仓库
4. 删除 VS Code 数据前，先确认 Git 已经提交并推送
5. 不要直接共享 VS Code 和 RSCode 的插件目录

---

## 最终目标状态

最终你应该达到这个状态：

```text
~/dotfiles/vscode/settings.json
        ↓
VS Code settings.json symlink
        ↓
RSCode settings.json symlink
```

以及：

```text
~/dotfiles/vscode/keybindings.json
        ↓
VS Code keybindings.json symlink
        ↓
RSCode keybindings.json symlink
```

插件清单：

```text
~/dotfiles/extensions.txt
```

用于记录插件列表，并同步安装到 RSCode。

只要这个结构成立，你的配置同步逻辑就是稳定的：

```text
改配置 → git commit → git push
换机器 → git pull → ./setup.sh
```
