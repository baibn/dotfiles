#!/usr/bin/env bash

# =========================================================
#  VS Code & RSCode Dotfiles 同步脚本
#
#  功能：
#  1. 将 Git 仓库中的 VS Code 配置链接到 VS Code 和 RSCode
#  2. 从 VS Code 导出插件列表到 extensions.txt
#  3. 将 extensions.txt 中的插件安装到 RSCode
#  4. 一键全量初始化
#  5. 从 RSCode 已安装插件导出插件列表
#
#  说明：
#  - 配置文件使用符号链接同步
#  - 插件不共享目录，只通过 extensions.txt 清单安装
#  - 覆盖前会自动备份原文件
# =========================================================

set -euo pipefail

# =========================
# 基础路径
# =========================

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VSCODE_DIR="$DOTFILES_DIR/vscode"
SETTINGS_SOURCE="$VSCODE_DIR/settings.json"
KEYBINDINGS_SOURCE="$VSCODE_DIR/keybindings.json"
EXTENSIONS_FILE="$DOTFILES_DIR/extensions.txt"

BACKUP_ROOT="$DOTFILES_DIR/backups"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"

RSCODE_CMD=""

# =========================
# 工具函数
# =========================

log_info() {
  printf "\033[1;34m[INFO]\033[0m %s\n" "$*"
}

log_success() {
  printf "\033[1;32m[OK]\033[0m %s\n" "$*"
}

log_warn() {
  printf "\033[1;33m[WARN]\033[0m %s\n" "$*"
}

log_error() {
  printf "\033[1;31m[ERROR]\033[0m %s\n" "$*" >&2
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

detect_os() {
  case "$(uname -s)" in
    Darwin*)
      echo "macos"
      ;;
    Linux*)
      echo "linux"
      ;;
    MINGW*|MSYS*|CYGWIN*)
      echo "windows"
      ;;
    *)
      echo "unknown"
      ;;
  esac
}

OS_TYPE="$(detect_os)"

# =========================
# 根据系统设置配置目录
# =========================

setup_paths() {
  case "$OS_TYPE" in
    macos)
      CODE_USER_DIR="$HOME/Library/Application Support/Code/User"
      # RSCode 实际使用 ~/.rscode；旧版本可能用 Application Support
      if [[ -d "$HOME/.rscode" ]]; then
        RSCODE_USER_DIR="$HOME/.rscode/User"
        RSCODE_EXTENSIONS_DIR="$HOME/.rscode/extensions"
      else
        RSCODE_USER_DIR="$HOME/Library/Application Support/rscode/User"
        RSCODE_EXTENSIONS_DIR="$HOME/Library/Application Support/rscode/extensions"
      fi
      ;;
    linux)
      CODE_USER_DIR="$HOME/.config/Code/User"
      if [[ -d "$HOME/.rscode" ]]; then
        RSCODE_USER_DIR="$HOME/.rscode/User"
        RSCODE_EXTENSIONS_DIR="$HOME/.rscode/extensions"
      else
        RSCODE_USER_DIR="$HOME/.config/rscode/User"
        RSCODE_EXTENSIONS_DIR="$HOME/.config/rscode/extensions"
      fi
      ;;
    windows)
      if [[ -n "${APPDATA:-}" ]]; then
        CODE_USER_DIR="$APPDATA/Code/User"
        RSCODE_USER_DIR="$APPDATA/rscode/User"
        RSCODE_EXTENSIONS_DIR="$APPDATA/rscode/extensions"
      else
        CODE_USER_DIR="$HOME/AppData/Roaming/Code/User"
        RSCODE_USER_DIR="$HOME/AppData/Roaming/rscode/User"
        RSCODE_EXTENSIONS_DIR="$HOME/AppData/Roaming/rscode/extensions"
      fi
      if [[ -d "$HOME/.rscode" ]]; then
        RSCODE_USER_DIR="$HOME/.rscode/User"
        RSCODE_EXTENSIONS_DIR="$HOME/.rscode/extensions"
      fi
      ;;
    *)
      log_error "暂不支持当前系统：$(uname -s)"
      exit 1
      ;;
  esac
}

detect_rscode_command() {
  if command_exists rscode; then
    RSCODE_CMD="rscode"
  elif [[ -x "/Applications/RSCode.app/Contents/MacOS/rscode" ]]; then
    RSCODE_CMD="/Applications/RSCode.app/Contents/MacOS/rscode"
  elif [[ -x "$HOME/.local/bin/rscode" ]]; then
    RSCODE_CMD="$HOME/.local/bin/rscode"
  else
    RSCODE_CMD=""
    return 1
  fi
}

# =========================
# 初始化仓库文件
# =========================

ensure_repo_files() {
  mkdir -p "$VSCODE_DIR"

  if [[ ! -f "$SETTINGS_SOURCE" ]]; then
    log_warn "未发现 settings.json，正在创建默认文件..."
    cat > "$SETTINGS_SOURCE" <<'JSON'
{
  "editor.formatOnSave": true,
  "editor.tabSize": 2,
  "files.trimTrailingWhitespace": true,
  "files.insertFinalNewline": true
}
JSON
    log_success "已创建：$SETTINGS_SOURCE"
  fi

  if [[ ! -f "$KEYBINDINGS_SOURCE" ]]; then
    log_warn "未发现 keybindings.json，正在创建默认文件..."
    cat > "$KEYBINDINGS_SOURCE" <<'JSON'
[]
JSON
    log_success "已创建：$KEYBINDINGS_SOURCE"
  fi

  if [[ ! -f "$EXTENSIONS_FILE" ]]; then
    log_warn "未发现 extensions.txt，正在创建空文件..."
    touch "$EXTENSIONS_FILE"
    log_success "已创建：$EXTENSIONS_FILE"
  fi
}

# =========================
# 备份文件
# =========================

backup_file() {
  local target_file="$1"

  if [[ ! -e "$target_file" && ! -L "$target_file" ]]; then
    return
  fi

  mkdir -p "$BACKUP_ROOT"

  local backup_name
  backup_name="$(echo "$target_file" | sed 's|/|_|g')"
  local backup_path="$BACKUP_ROOT/${backup_name}.bak_${TIMESTAMP}"

  if [[ -L "$target_file" ]]; then
    local link_target
    link_target="$(readlink "$target_file")"
    printf "%s -> %s\n" "$target_file" "$link_target" > "$backup_path"
  else
    cp "$target_file" "$backup_path"
  fi

  log_warn "已备份：$target_file -> $backup_path"
}

# =========================
# 创建符号链接
# =========================

link_config() {
  local source_file="$1"
  local target_file="$2"
  local target_dir
  target_dir="$(dirname "$target_file")"

  mkdir -p "$target_dir"

  if [[ -L "$target_file" ]]; then
    local current_target
    current_target="$(readlink "$target_file")"

    if [[ "$current_target" == "$source_file" ]]; then
      log_success "链接已存在且正确：$target_file"
      return
    fi

    log_warn "链接存在但指向错误，准备修复..."
    backup_file "$target_file"
    rm "$target_file"
  elif [[ -e "$target_file" ]]; then
    log_warn "发现普通文件，准备备份并替换为软链接..."
    backup_file "$target_file"
    rm "$target_file"
  fi

  ln -s "$source_file" "$target_file"
  log_success "已创建链接：$target_file -> $source_file"
}

# =========================
# 同步配置文件
# =========================

sync_configs() {
  ensure_repo_files

  log_info "开始同步配置文件..."

  link_config "$SETTINGS_SOURCE" "$CODE_USER_DIR/settings.json"
  link_config "$KEYBINDINGS_SOURCE" "$CODE_USER_DIR/keybindings.json"

  link_config "$SETTINGS_SOURCE" "$RSCODE_USER_DIR/settings.json"
  link_config "$KEYBINDINGS_SOURCE" "$RSCODE_USER_DIR/keybindings.json"

  log_success "配置文件同步完成"
}

# =========================
# 导出 VS Code 插件列表
# =========================

export_extensions() {
  if ! command_exists code; then
    log_error "未找到 code 命令，无法导出插件列表"
    log_warn "请先安装 VS Code，并确保 code 已加入 PATH"
    return 1
  fi

  log_info "正在从 VS Code 导出插件列表..."

  mkdir -p "$DOTFILES_DIR"

  backup_file "$EXTENSIONS_FILE"
  code --list-extensions > "$EXTENSIONS_FILE"

  local count
  count="$(wc -l < "$EXTENSIONS_FILE" | tr -d ' ')"

  log_success "已导出 $count 个插件到：$EXTENSIONS_FILE"
}

# =========================
# 从 RSCode 导出插件列表
# =========================

extension_id_from_package() {
  local package_json="$1"

  if command_exists jq; then
    jq -r 'select(.publisher and .name) | "\(.publisher).\(.name)"' "$package_json" 2>/dev/null | tr '[:upper:]' '[:lower:]' || true
    return
  fi

  if command_exists python3; then
    python3 - "$package_json" <<'PY' 2>/dev/null || true
import json
import sys

try:
    with open(sys.argv[1], encoding="utf-8") as f:
        data = json.load(f)
    publisher = data.get("publisher")
    name = data.get("name")
    if isinstance(publisher, str) and isinstance(name, str) and publisher and name:
        print(f"{publisher}.{name}".lower())
except Exception:
    pass
PY
  fi
}

export_extensions_from_rscode() {
  if [[ ! -d "$RSCODE_EXTENSIONS_DIR" ]]; then
    log_error "未找到 RSCode 插件目录：$RSCODE_EXTENSIONS_DIR"
    return 1
  fi

  if ! command_exists jq && ! command_exists python3; then
    log_error "需要 jq 或 python3 才能解析插件 package.json"
    return 1
  fi

  log_info "正在从 RSCode 导出插件列表..."

  mkdir -p "$DOTFILES_DIR"
  backup_file "$EXTENSIONS_FILE"

  local tmp_file
  tmp_file="$(mktemp)"
  local package_json
  local ext_id
  local count=0

  for package_json in "$RSCODE_EXTENSIONS_DIR"/*/package.json; do
    [[ -f "$package_json" ]] || continue
    ext_id="$(extension_id_from_package "$package_json")"
    [[ -n "$ext_id" ]] || continue
    printf '%s\n' "$ext_id" >> "$tmp_file"
    count=$((count + 1))
  done

  sort -u "$tmp_file" > "$EXTENSIONS_FILE"
  rm -f "$tmp_file"

  local exported
  exported="$(wc -l < "$EXTENSIONS_FILE" | tr -d ' ')"
  log_success "已导出 $exported 个插件（扫描 $count 个目录）到：$EXTENSIONS_FILE"
}

# =========================
# 安装插件到 RSCode
# =========================

install_extensions_to_rscode() {
  if ! detect_rscode_command; then
    log_error "未找到 RSCode 可执行命令，无法安装插件"
    log_warn "请把 rscode 加入 PATH，或修改脚本中的 detect_rscode_command()"
    return 1
  fi

  if [[ ! -f "$EXTENSIONS_FILE" ]]; then
    log_error "未找到插件列表：$EXTENSIONS_FILE"
    return 1
  fi

  log_info "开始将插件安装到 RSCode..."

  local total=0
  local success=0
  local failed=0
  local failed_list=()

  while IFS= read -r ext || [[ -n "$ext" ]]; do
    # 去掉首尾空白，避免依赖 xargs（插件 ID 中可能含反斜杠等字符）
    ext="${ext#"${ext%%[![:space:]]*}"}"
    ext="${ext%"${ext##*[![:space:]]}"}"

    if [[ -z "$ext" ]]; then
      continue
    fi

    if [[ "$ext" == \#* ]]; then
      continue
    fi

    total=$((total + 1))

    log_info "安装插件：$ext"

    if "$RSCODE_CMD" --install-extension "$ext"; then
      success=$((success + 1))
    else
      failed=$((failed + 1))
      failed_list+=("$ext")
      log_warn "安装失败：$ext"
    fi
  done < "$EXTENSIONS_FILE"

  echo
  log_info "插件安装结果："
  log_info "总数：$total"
  log_info "成功：$success"
  log_info "失败：$failed"

  if [[ "$failed" -gt 0 ]]; then
    echo
    log_warn "以下插件安装失败："
    printf '%s\n' "${failed_list[@]}"

    echo
    log_warn "失败原因可能包括："
    log_warn "1. 插件不在 Open VSX 中"
    log_warn "2. 插件是微软官方受限插件"
    log_warn "3. 网络或代理问题"
    log_warn "4. 插件版本与 RSCode 内核不兼容"
    log_warn "5. 插件依赖的平台二进制文件不匹配"
  fi
}

# =========================
# 一键全量初始化
# =========================

full_init() {
  sync_configs

  echo

  if command_exists code; then
    export_extensions || true
  else
    log_warn "未找到 code 命令，跳过插件导出"
    log_warn "如果本机没有原版 VS Code，可以手动维护 extensions.txt"
  fi

  echo

  install_extensions_to_rscode || true
}

# =========================
# 菜单
# =========================

show_menu() {
  clear || true

  echo "========================================="
  echo "  VS Code & RSCode Dotfiles 管理脚本"
  echo "========================================="
  echo
  echo "当前仓库目录："
  echo "  $DOTFILES_DIR"
  echo
  echo "当前系统类型："
  echo "  $OS_TYPE"
  echo
  echo "VS Code 用户配置目录："
  echo "  $CODE_USER_DIR"
  echo
  echo "RSCode 用户配置目录："
  echo "  $RSCODE_USER_DIR"
  echo
  echo "RSCode 插件目录："
  echo "  $RSCODE_EXTENSIONS_DIR"
  echo
  echo "-----------------------------------------"
  echo "1) 同步配置文件"
  echo "2) 从 VS Code 导出插件列表"
  echo "3) 将插件列表同步安装到 RSCode"
  echo "4) 一键全量初始化"
  echo "5) 从 RSCode 导出插件列表"
  echo "0) 退出"

  echo "-----------------------------------------"
  echo
}

main() {
  setup_paths
  ensure_repo_files

  while true; do
    show_menu

    read -r -p "请选择操作 [0-5]：" choice

    case "$choice" in
      1)
        sync_configs
        ;;
      2)
        export_extensions || true
        ;;
      3)
        install_extensions_to_rscode || true
        ;;
      4)
        full_init
        ;;
      5)
        export_extensions_from_rscode || true
        ;;
      0)
        log_info "已退出"
        exit 0
        ;;
      *)
        log_error "无效选择，请输入 0-5"
        ;;
    esac

    echo
    read -r -p "按回车键返回菜单..." _
  done
}

main "$@"
