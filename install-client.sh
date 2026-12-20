#!/bin/bash
# TestNet 扫描探针 · 二进制安装与管理脚本 (install-client.sh)
#
# 功能: 一键安装、配置、自启动管理 (systemd 系统/用户级)、启停控制、更新与卸载
# 支持: Linux (amd64 / arm64), 支持 root 及普通免 root 用户
#
# 用法:
#   安装:   bash install-client.sh -s <SERVER_URL> -k <SECRET> [选项]
#   卸载:   bash install-client.sh uninstall [--purge]
#   管理:   bash install-client.sh {start|stop|restart|status|logs}
#   更新:   bash install-client.sh update [-v <VERSION>]

set -euo pipefail

# ─── 颜色 ───────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

# ─── 基础默认参数 ────────────────────────────────────────────────────────────
ACTION="install"
SERVER_URL=""
CLIENT_SECRET=""
NODE_NAME=""
MAX_CONCURRENT=5
VERSION="latest"
INSTALL_SYSTEMD=true
SYSTEMD_MODE="auto"   # auto, system, user, none
TLS_INSECURE=false
PURGE_DATA=false

BIN_NAME="testnet-client"
SERVICE_NAME="testnet-client"
CURRENT_USER=$(id -un)

# 安装目录选择
if [[ $EUID -eq 0 ]]; then
    DEFAULT_INSTALL_DIR="/opt/testnet/client"
else
    DEFAULT_INSTALL_DIR="${HOME}/testnet-client"
fi
INSTALL_DIR="$DEFAULT_INSTALL_DIR"

# ─── 安装目录安全边界 (TESTNET-4616) ─────────────────────────────────────────
# --dir 一旦被误传为 / 、$HOME 或系统目录，uninstall 的 rm -rf 会删除任意目录。
# 因此：① 校验拒绝空值/相对路径/根目录/系统目录/含 .. 的路径；
#       ② 安装成功写入标记文件，uninstall 只删除带标记且落在允许根内的目录。
INSTALL_MARKER=".testnet-client-install"
SAFE_INSTALL_ROOTS=("/opt/testnet" "${HOME}" "/var/lib/testnet" "/usr/local/lib/testnet" "/srv/testnet")
FORBIDDEN_INSTALL_DIRS=("/" "/bin" "/boot" "/dev" "/etc" "/home" "/lib" "/lib32" "/lib64" \
    "/opt" "/proc" "/root" "/run" "/sbin" "/sys" "/srv" "/tmp" "/usr" "/var")

# 双分发源: 均可通过环境变量覆盖, 便于内网镜像 / 离线验证。
CNB_RELEASE_BASE="${CNB_RELEASE_BASE:-https://cnb.cool/testnet0/testnet-public/-/releases/download}"
GITHUB_RELEASE_BASE="${GITHUB_RELEASE_BASE:-https://github.com/testnet0/testnet/releases/download}"
CNB_RAW_BASE="${CNB_RAW_BASE:-https://cnb.cool/testnet0/testnet-public/-/git/raw/main}"
GITHUB_RAW_BASE="${GITHUB_RAW_BASE:-https://raw.githubusercontent.com/testnet0/testnet/main}"
# 由 resolve_version_and_source 探测填充: raw 与 release 各自一对主源/回退源。
RAW_PRIMARY=""
RAW_FALLBACK=""
REL_PRIMARY=""
REL_FALLBACK=""
DOWNLOAD_URL=""
DOWNLOAD_FALLBACK_URL=""
SELECTED_PRIMARY=""
SELECTED_FALLBACK=""

# ─── 帮助 ────────────────────────────────────────────────────────────────────
usage() {
    echo -e "${BOLD}TestNet Client 二进制安装与管理工具${NC}"
    echo ""
    echo -e "${BOLD}安装用法:${NC}"
    echo "  bash install-client.sh -s <SERVER_URL> -k <SECRET> [选项]"
    echo ""
    echo -e "${BOLD}必填参数 (仅安装时):${NC}"
    echo "  -s, --server-url  <URL>    服务端地址 (如 https://1.2.3.4:3100 或 https://domain.com)"
    echo "  -k, --secret      <SECRET> 节点连接密码 (从服务端 .env 中的 TESTNET_CLIENT_SECRET 获取)"
    echo ""
    echo -e "${BOLD}可选配置:${NC}"
    echo "  -n, --node-name   <NAME>   节点标识名称 (默认: 当前主机名)"
    echo "  -d, --dir         <PATH>   安装目录 (root 默认: /opt/testnet/client, 普通用户默认: ~/testnet-client)"
    echo "                             仅接受允许根内的绝对路径: /opt/testnet、~/、/var/lib/testnet、/usr/local/lib/testnet、/srv/testnet"
    echo "  -c, --concurrent  <NUM>    最大并发任务数 (默认: 5)"
    echo "  -v, --version     <VER>    指定版本 (默认: latest, 例如 v3.0.5)"
    echo "  --user                     强制使用普通用户级 systemd 自启服务 (免 root)"
    echo "  --system                   强制使用系统级 systemd 自启服务 (需要 sudo/root)"
    echo "  --no-systemd               仅安装文件，不注册 systemd 开机自启服务"
    echo "  --no-tls-verify            跳过服务端 TLS 证书校验 (自签名证书必选)"
    echo ""
    echo -e "${BOLD}运维管理命令:${NC}"
    echo "  bash install-client.sh status              # 查看服务运行状态与连接信息"
    echo "  bash install-client.sh start               # 启动探针客户端"
    echo "  bash install-client.sh stop                # 停止探针客户端"
    echo "  bash install-client.sh restart             # 重启探针客户端"
    echo "  bash install-client.sh logs                # 实时追踪日志输出"
    echo "  bash install-client.sh update [-v <VER>]   # 在线升级二进制并平滑重启"
    echo "  bash install-client.sh uninstall [--purge] # 卸载服务与二进制 (--purge 同时清理历史数据与缓存)"
    echo "  -h, --help                                 显示此帮助信息"
    echo ""
    echo -e "${BOLD}快速安装示例:${NC}"
    echo "  # 普通用户一键安装 (自动适配系统/用户自启):"
    echo "  bash install-client.sh -s https://your-server.example.com -k <SECRET> -n node-myhost --no-tls-verify"
    echo ""
    echo "  # 卸载清理:"
    echo "  bash install-client.sh uninstall --purge"
}

# ─── 辅助: 打印 Header ────────────────────────────────────────────────────────
print_header() {
    echo -e "${CYAN}"
    echo "================================================================"
    echo "       TestNet Client · 扫描探针管理工具                        "
    echo "================================================================"
    echo -e "${NC}"
}

# ─── 辅助: HTTP 下载与探测 ────────────────────────────────────────────────────
fetch_url() {
    local url="$1" output="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -sSL --connect-timeout 10 -m 120 --retry 2 "$url" -o "$output"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$output" --timeout=30 -t 2 "$url"
    else
        echo -e "${RED}错误: 系统未安装 curl 或 wget，请先安装后重试${NC}" >&2
        exit 1
    fi
}

# 限时探测: 输出 "<状态码> <耗时毫秒>", 供 CNB / GitHub 双源测速择优。
probe_url_timed() {
    local url="$1" status elapsed_ms
    if command -v curl >/dev/null 2>&1; then
        local result
        result=$(curl -o /dev/null -s -w "%{http_code} %{time_total}" --connect-timeout 2 -m 5 "$url" 2>/dev/null) || result="000 5.000"
        status="${result%% *}"
        elapsed_ms=$(awk -v t="${result##* }" 'BEGIN{printf "%d", t*1000}')
    elif command -v wget >/dev/null 2>&1; then
        local start end
        start=$(date +%s%N 2>/dev/null); [ -n "$start" ] || start=0
        wget --spider --timeout=2 --tries=1 "$url" >/dev/null 2>&1 && status="200" || status="000"
        end=$(date +%s%N 2>/dev/null); [ -n "$end" ] || end=0
        if [ "$start" != "0" ] && [ "$end" -ge "$start" ]; then
            elapsed_ms=$(( (end - start) / 1000000 ))
        else
            elapsed_ms=5000
        fi
    else
        status="000"; elapsed_ms=5000
    fi
    echo "$status $elapsed_ms"
}

# 对两个候选 URL 限时测速, 结果写入 SELECTED_PRIMARY / SELECTED_FALLBACK。
# 双侧可达时取耗时更短者为主; 仅一侧可达时取该侧; 均不可达时仍取较快者并保留另一侧回退。
select_fastest() {
    local url_a="$1" url_b="$2"
    local res_a res_b code_a code_b ms_a ms_b ok_a=false ok_b=false
    res_a=$(probe_url_timed "$url_a")
    res_b=$(probe_url_timed "$url_b")
    code_a="${res_a%% *}"; ms_a="${res_a##* }"
    code_b="${res_b%% *}"; ms_b="${res_b##* }"
    case "$code_a" in 200|301|302) ok_a=true ;; esac
    case "$code_b" in 200|301|302) ok_b=true ;; esac
    if $ok_a && $ok_b; then
        if [ "$ms_b" -lt "$ms_a" ]; then
            SELECTED_PRIMARY="$url_b"; SELECTED_FALLBACK="$url_a"
        else
            SELECTED_PRIMARY="$url_a"; SELECTED_FALLBACK="$url_b"
        fi
    elif $ok_a; then
        SELECTED_PRIMARY="$url_a"; SELECTED_FALLBACK="$url_b"
    elif $ok_b; then
        SELECTED_PRIMARY="$url_b"; SELECTED_FALLBACK="$url_a"
    else
        if [ "$ms_b" -lt "$ms_a" ]; then
            SELECTED_PRIMARY="$url_b"; SELECTED_FALLBACK="$url_a"
        else
            SELECTED_PRIMARY="$url_a"; SELECTED_FALLBACK="$url_b"
        fi
    fi
}

# 依次从主源 / 回退源下载同一个 URL 内容, 任一成功即返回 0。
fetch_url_fallback() {
    local primary="$1" fallback="$2" out="$3"
    local url
    for url in "$primary" "$fallback"; do
        [ -n "$url" ] || continue
        rm -f "$out"
        # grep -I: 二进制(压缩包)按"无匹配"处理, 只拦截文本错误页; 否则 tar.gz 会被误判为异常内容。
        if fetch_url "$url" "$out" 2>/dev/null && [ -s "$out" ] && ! grep -IqE '^\{|^<html|^<!DOCTYPE|^404:' "$out"; then
            return 0
        fi
    done
    return 1
}

can_sudo() {
    if [[ $EUID -eq 0 ]]; then
        return 0
    fi
    if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        return 0
    fi
    return 1
}

# ─── 安装目录解析与校验 (TESTNET-4616) ──────────────────────────────────────
# 词法上只接受绝对路径，并拒绝 . / .. / 连续斜杠；再解析已有前缀的物理路径，
# 防止通过符号链接把安装/删除动作逃逸到允许根之外。
resolve_install_dir() {
    local p="$1"
    local probe="$p"
    local suffix=""
    local phys

    [[ "$p" == /* ]] || return 1

    while [[ ! -e "$probe" ]]; do
        [[ "$probe" == "/" ]] && break
        suffix="/$(basename "$probe")${suffix}"
        probe="$(dirname "$probe")"
    done

    phys=$(cd -P -- "$probe" 2>/dev/null && pwd -P) || return 1
    printf '%s%s\n' "${phys%/}" "$suffix"
}

validate_install_dir() {
    local raw="${1:-}"
    local normalized
    local resolved
    local root
    local root_resolved
    local forbidden
    local allowed=""

    if [[ -z "$raw" ]]; then
        echo -e "${RED}错误: --dir 不能为空，请指定安装目录${NC}" >&2
        return 1
    fi
    if [[ "$raw" != /* ]]; then
        echo -e "${RED}错误: --dir 必须是绝对路径: ${raw}${NC}" >&2
        return 1
    fi
    case "$raw" in
        *"//"*)
            echo -e "${RED}错误: --dir 含连续斜杠，拒绝: ${raw}${NC}" >&2
            return 1
            ;;
    esac

    # 去掉尾部斜杠后按组件检查 . 与 ..
    normalized="${raw}"
    while [[ "$normalized" == */ ]]; do
        normalized="${normalized%/}"
    done
    case "/${normalized}/" in
        *"/../"*|*"/./"*)
            echo -e "${RED}错误: --dir 不允许包含 . 或 .. 路径段: ${raw}${NC}" >&2
            return 1
            ;;
    esac

    for forbidden in "${FORBIDDEN_INSTALL_DIRS[@]}"; do
        if [[ -z "$normalized" || "$normalized" == "$forbidden" ]]; then
            echo -e "${RED}错误: --dir 禁止指向根目录或系统目录 (${raw})${NC}" >&2
            return 1
        fi
    done

    if ! resolved=$(resolve_install_dir "$normalized"); then
        echo -e "${RED}错误: 无法解析 --dir 路径: ${raw}${NC}" >&2
        return 1
    fi

    # 解析后必须严格位于允许的安装根之下（根目录本身也不允许）
    for root in "${SAFE_INSTALL_ROOTS[@]}"; do
        [[ -z "$root" || "$root" == "/" ]] && continue
        root="${root%/}"
        if [[ "$resolved" == "$root"/* ]]; then
            allowed="yes"
            break
        fi
        if root_resolved=$(resolve_install_dir "$root"); then
            if [[ "$resolved" == "$root_resolved"/* ]]; then
                allowed="yes"
                break
            fi
        fi
    done

    if [[ "$allowed" != "yes" ]]; then
        echo -e "${RED}错误: --dir 必须位于允许的安装根内 (${SAFE_INSTALL_ROOTS[*]})，拒绝: ${raw}${NC}" >&2
        return 1
    fi
    return 0
}

# 写入安装标记：uninstall 只删除带此标记的目录
write_install_marker() {
    mkdir -p "$INSTALL_DIR"
    {
        echo "installed_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "installed_by=${CURRENT_USER}"
        echo "version=${VERSION}"
    } > "${INSTALL_DIR}/${INSTALL_MARKER}"
    chmod 0644 "${INSTALL_DIR}/${INSTALL_MARKER}" 2>/dev/null || true
}

# ─── 参数解析 ────────────────────────────────────────────────────────────────
parse_args() {
    # 优先检测子命令
    if [[ $# -gt 0 ]]; then
        case "$1" in
            install|uninstall|status|start|stop|restart|logs|update)
                ACTION="$1"
                shift
                ;;
            --uninstall)
                ACTION="uninstall"
                shift
                ;;
            --status)
                ACTION="status"
                shift
                ;;
            --update)
                ACTION="update"
                shift
                ;;
        esac
    fi

    while [[ $# -gt 0 ]]; do
        case "$1" in
            # OPS-02: 带值参数先校验值存在, set -u 下缺参直接崩溃且报错晦涩
            -s|--server-url)  [[ $# -ge 2 ]] || { echo "错误: $1 需要一个参数值" >&2; exit 1; }; SERVER_URL="$2"; shift 2 ;;
            -k|--secret)      [[ $# -ge 2 ]] || { echo "错误: $1 需要一个参数值" >&2; exit 1; }; CLIENT_SECRET="$2"; shift 2 ;;
            -n|--node-name)   [[ $# -ge 2 ]] || { echo "错误: $1 需要一个参数值" >&2; exit 1; }; NODE_NAME="$2"; shift 2 ;;
            -d|--dir)         [[ $# -ge 2 ]] || { echo "错误: $1 需要一个参数值" >&2; exit 1; }; INSTALL_DIR="$2"; shift 2 ;;
            -c|--concurrent)  [[ $# -ge 2 ]] || { echo "错误: $1 需要一个参数值" >&2; exit 1; }; MAX_CONCURRENT="$2"; shift 2 ;;
            -v|--version)     [[ $# -ge 2 ]] || { echo "错误: $1 需要一个参数值" >&2; exit 1; }; VERSION="$2"; shift 2 ;;
            --user)           SYSTEMD_MODE="user"; INSTALL_SYSTEMD=true; shift ;;
            --system)         SYSTEMD_MODE="system"; INSTALL_SYSTEMD=true; shift ;;
            --no-systemd)     INSTALL_SYSTEMD=false; SYSTEMD_MODE="none"; shift ;;
            --no-tls-verify)  TLS_INSECURE=true; shift ;;
            --purge)          PURGE_DATA=true; shift ;;
            -h|--help)        usage; exit 0 ;;
            *) echo -e "${RED}未知参数: $1${NC}"; usage; exit 1 ;;
        esac
    done

    # TESTNET-4616: 任何使用安装目录的动作都先校验，非法 --dir 在触碰系统前退出
    validate_install_dir "$INSTALL_DIR" || exit 1

    if [[ "$ACTION" == "install" ]]; then
        if [[ -z "$SERVER_URL" ]]; then
            echo -e "${RED}错误: 必须通过 -s/--server-url 指定服务端地址${NC}"
            usage
            exit 1
        fi
        if [[ -z "$CLIENT_SECRET" ]]; then
            echo -e "${RED}错误: 必须通过 -k/--secret 指定连接密码${NC}"
            usage
            exit 1
        fi
        if [[ -z "$NODE_NAME" ]]; then
            NODE_NAME=$(hostname -s 2>/dev/null || echo "node-$(date +%s)")
        fi
    fi
}

# ─── 确定当前安装状态与 systemd 模式 ─────────────────────────────────────────
detect_active_service() {
    # 检测是否存在系统级或用户级 service
    SYSTEM_SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"
    USER_SERVICE_FILE="${HOME}/.config/systemd/user/${SERVICE_NAME}.service"

    ACTIVE_SERVICE_TYPE="none"
    if [[ -f "$SYSTEM_SERVICE_FILE" ]]; then
        ACTIVE_SERVICE_TYPE="system"
    elif [[ -f "$USER_SERVICE_FILE" ]]; then
        ACTIVE_SERVICE_TYPE="user"
    fi
}

# ─── 1. 系统检查 ─────────────────────────────────────────────────────────────
check_system() {
    echo -e "${CYAN}[1/5] 检查系统环境与权限...${NC}"

    if [[ "$(uname -s)" != "Linux" ]]; then
        echo -e "${RED}错误: 本工具仅支持 Linux 操作系统${NC}"
        exit 1
    fi

    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64|amd64)  ARCH_NAME="amd64" ;;
        aarch64|arm64) ARCH_NAME="arm64" ;;
        *)
            echo -e "${RED}错误: 暂不支持架构 ${ARCH}，目前支持 amd64 / arm64${NC}"
            exit 1
            ;;
    esac
    echo -e "  ${GREEN}✓${NC} 架构: ${BOLD}${ARCH_NAME}${NC} / 当前运行用户: ${BOLD}${CURRENT_USER}${NC}"

    # 判定自启动策略
    if [[ "$INSTALL_SYSTEMD" == "true" ]]; then
        if [[ "$SYSTEMD_MODE" == "auto" ]]; then
            if [[ $EUID -eq 0 ]]; then
                SYSTEMD_MODE="system"
            elif can_sudo; then
                # 用户具备免密 sudo，可选用系统级
                SYSTEMD_MODE="system"
            elif command -v systemctl >/dev/null 2>&1 && systemctl --user list-units >/dev/null 2>&1; then
                # 普通用户降级至 systemd user service，完全免 root！
                SYSTEMD_MODE="user"
            else
                SYSTEMD_MODE="none"
                INSTALL_SYSTEMD=false
            fi
        fi

        case "$SYSTEMD_MODE" in
            system)
                echo -e "  ${GREEN}✓${NC} 自启动模式: ${BOLD}systemd 系统服务${NC} (/etc/systemd/system)"
                ;;
            user)
                echo -e "  ${GREEN}✓${NC} 自启动模式: ${BOLD}systemd 用户服务 (免 root)${NC} (~/.config/systemd/user)"
                ;;
            none)
                echo -e "  ${YELLOW}⚠${NC} 自启动模式: 跳过 systemd 注册 (将提示前后台手动启动方式)"
                ;;
        esac
    else
        echo -e "  ${YELLOW}⚠${NC} 自启动模式: 已禁用 (--no-systemd)"
    fi

    # Docker 环境与权限检测: 仅作提示，严禁据此改写配置 (docker.enabled 始终保持默认启用)
    if [[ -S /var/run/docker.sock ]]; then
        if [[ -w /var/run/docker.sock ]] || [[ $EUID -eq 0 ]] || groups "$CURRENT_USER" 2>/dev/null | grep -qw "docker"; then
            echo -e "  ${GREEN}✓${NC} Docker Socket 可访问，已就绪支持容器化扫描工具"
        else
            echo -e "  ${YELLOW}⚠${NC} 检测到 Docker Socket，但当前用户 (${CURRENT_USER}) 暂无读写权限，容器化扫描工具将执行失败。"
            echo -e "     建议执行: sudo usermod -aG docker ${CURRENT_USER} 后重新登录，再重启本服务即可。"
        fi
    else
        echo -e "  ${YELLOW}⚠${NC} 未检测到 /var/run/docker.sock: 容器化扫描工具将无法执行 (不影响原生 Shell/HTTP/DNS/TCP 工具)。"
        echo -e "     宿主机安装 Docker 后重启本服务即可自动启用，无需重新安装。"
    fi
}

# ─── 2. 解析版本与下载节点 ───────────────────────────────────────────────────
resolve_version_and_source() {
    echo -e "${CYAN}[2/5] 解析客户端版本与下载镜像源...${NC}"

    # raw 源对供版本查询与脚本自固化共用, 双侧测速择优; 记录的是基址(不带 /deploy/version.yml)。
    select_fastest "${CNB_RAW_BASE}/deploy/version.yml" "${GITHUB_RAW_BASE}/deploy/version.yml"
    if [[ "$SELECTED_PRIMARY" == "${CNB_RAW_BASE}"* ]]; then
        RAW_PRIMARY="$CNB_RAW_BASE"; RAW_FALLBACK="$GITHUB_RAW_BASE"
    else
        RAW_PRIMARY="$GITHUB_RAW_BASE"; RAW_FALLBACK="$CNB_RAW_BASE"
    fi

    if [[ "$VERSION" == "latest" ]]; then
        echo -n "  - 查询最新 Release 版本 ... "
        local tmp_ver
        tmp_ver=$(mktemp)
        if fetch_url_fallback "${RAW_PRIMARY}/deploy/version.yml" "${RAW_FALLBACK}/deploy/version.yml" "$tmp_ver"; then
            local parsed
            parsed=$(grep -E "^version[:=]" "$tmp_ver" | sed -E 's/^version[:=][[:space:]]*//' | tr -d '\r' || true)
            if [[ -n "$parsed" ]]; then VERSION="$parsed"; fi
        fi
        rm -f "$tmp_ver"
        if [[ "$VERSION" == "latest" ]]; then VERSION="v3.3.0"; fi
        echo -e "${GREEN}${VERSION}${NC}"
    fi

    if [[ "$VERSION" != v* ]]; then VERSION="v${VERSION}"; fi

    TARBALL_NAME="testnet-client-linux-${ARCH_NAME}.tar.gz"

    # release 源对独立测速: 更快且可达的 Release 包地址为主, 另一侧回退。
    echo -n "  - 探测最快下载镜像 ... "
    select_fastest "${CNB_RELEASE_BASE}/${VERSION}/${TARBALL_NAME}" "${GITHUB_RELEASE_BASE}/${VERSION}/${TARBALL_NAME}"
    REL_PRIMARY="$SELECTED_PRIMARY"
    REL_FALLBACK="$SELECTED_FALLBACK"
    DOWNLOAD_URL="$REL_PRIMARY"
    DOWNLOAD_FALLBACK_URL="$REL_FALLBACK"
    if [[ "$DOWNLOAD_URL" == "$CNB_RELEASE_BASE"* ]]; then
        echo -e "${GREEN}可用 (CNB 加速源优先)${NC}"
    else
        echo -e "${GREEN}可用 (GitHub Releases 优先)${NC}"
    fi

    echo -e "  ${GREEN}✓${NC} 目标版本: ${BOLD}${VERSION}${NC} (${ARCH_NAME})"
    echo -e "  ${GREEN}✓${NC} 下载地址: ${DOWNLOAD_URL}"
    if [[ -n "$DOWNLOAD_FALLBACK_URL" && "$DOWNLOAD_FALLBACK_URL" != "$DOWNLOAD_URL" ]]; then
        echo -e "  ${YELLOW}↳${NC} 回退地址: ${DOWNLOAD_FALLBACK_URL}"
    fi
}

# ─── 3. 下载并解压 ───────────────────────────────────────────────────────────
download_and_extract() {
    echo -e "${CYAN}[3/5] 下载并解压二进制文件...${NC}"

    local tmp_dir
    tmp_dir=$(mktemp -d)
    trap "rm -rf '$tmp_dir'" EXIT

    local tarball="${tmp_dir}/${TARBALL_NAME}"
    echo -n "  - 正在下载 ${TARBALL_NAME} ... "
    if ! fetch_url_fallback "$DOWNLOAD_URL" "$DOWNLOAD_FALLBACK_URL" "$tarball"; then
        echo -e "${RED}失败${NC}"
        echo -e "${RED}错误: 无法下载客户端包 (主源与回退源均失败)，请检查网络或手动下载: ${DOWNLOAD_URL}${NC}"
        exit 1
    fi
    echo -e "${GREEN}成功${NC}"

    if ! tar -tzf "$tarball" >/dev/null 2>&1; then
        echo -e "${RED}错误: 压缩包损坏，请重新执行安装${NC}"
        exit 1
    fi

    mkdir -p "$INSTALL_DIR"

    echo -n "  - 解压至 ${INSTALL_DIR} ... "
    tar -xzf "$tarball" -C "$INSTALL_DIR" --strip-components=0
    echo -e "${GREEN}完成${NC}"

    # 兼容架构后缀文件名，生成统一 testnet-client 软链接
    local actual_bin
    actual_bin=$(find "$INSTALL_DIR" -maxdepth 1 -type f -name "testnet-client*" ! -name "*.yaml" ! -name "*.yml" ! -name "*.bak*" | head -1)
    if [[ -z "$actual_bin" ]]; then
        echo -e "${RED}错误: 解压目录中未找到可执行文件${NC}"
        exit 1
    fi
    chmod +x "$actual_bin"
    if [[ "$(basename "$actual_bin")" != "$BIN_NAME" ]]; then
        ln -sf "$actual_bin" "${INSTALL_DIR}/${BIN_NAME}"
    fi

    echo -e "  ${GREEN}✓${NC} 可执行文件: ${INSTALL_DIR}/${BIN_NAME}"

    # 将安装脚本自身固化保存到安装目录，支持后续以本地脚本执行管理
    persist_script_and_symlinks
}

# ─── 固化脚本自身并创建全局快捷命令 ──────────────────────────────────────────
persist_script_and_symlinks() {
    local target_script="${INSTALL_DIR}/install-client.sh"
    # 与版本查询共用已测速的 raw 源对: 主源失败时自动回退到 GitHub/CNB 另一侧。
    local raw_script_url="${RAW_PRIMARY:-${CNB_RAW_BASE}}/install-client.sh"
    local raw_script_fallback="${RAW_FALLBACK:-${GITHUB_RAW_BASE}}/install-client.sh"

    # 如果当前脚本是一个实际存在的普通磁盘文件，直接拷贝
    if [[ -f "$0" && ! "$0" =~ ^/dev/fd && ! "$0" =~ ^/proc/ ]]; then
        cp -f "$0" "$target_script" 2>/dev/null || true
    else
        # 否则从主源/回退源下载自身落盘保存
        fetch_url_fallback "$raw_script_url" "$raw_script_fallback" "$target_script" || true
    fi

    if [[ -f "$target_script" ]]; then
        chmod +x "$target_script"
        echo -e "  ${GREEN}✓${NC} 管理脚本已归档保存: ${target_script}"
    fi

    # 尝试在 PATH 目录注册全局快捷命令 testnet-client-ctl 与 testnet-client.sh
    GLOBAL_CMD_REGISTERED=false
    if [[ $EUID -eq 0 ]]; then
        if mkdir -p /usr/local/bin 2>/dev/null; then
            ln -sf "$target_script" /usr/local/bin/testnet-client-ctl 2>/dev/null && GLOBAL_CMD_REGISTERED=true
            ln -sf "$target_script" /usr/local/bin/testnet-client.sh 2>/dev/null || true
        fi
    elif can_sudo; then
        sudo mkdir -p /usr/local/bin 2>/dev/null || true
        if sudo ln -sf "$target_script" /usr/local/bin/testnet-client-ctl 2>/dev/null; then
            sudo ln -sf "$target_script" /usr/local/bin/testnet-client.sh 2>/dev/null || true
            GLOBAL_CMD_REGISTERED=true
        fi
    else
        # 普通用户尝试 ~/.local/bin
        local user_bin="${HOME}/.local/bin"
        if mkdir -p "$user_bin" 2>/dev/null; then
            ln -sf "$target_script" "${user_bin}/testnet-client-ctl" 2>/dev/null || true
            if [[ ":$PATH:" == *":$user_bin:"* ]]; then
                GLOBAL_CMD_REGISTERED=true
            fi
        fi
    fi

    if [[ "$GLOBAL_CMD_REGISTERED" == "true" ]]; then
        echo -e "  ${GREEN}✓${NC} 全局管理命令已注册: ${BOLD}testnet-client-ctl${NC} (可在任意目录直接运行)"
    fi
}


# ─── 4. 生成或保留配置 ───────────────────────────────────────────────────────
write_config() {
    echo -e "${CYAN}[4/5] 写入节点配置...${NC}"

    local config_dir="${INSTALL_DIR}/configs"
    local config_path="${config_dir}/config.yaml"
    mkdir -p "$config_dir"

    local tls_enabled="false"
    local tls_insecure_str="false"
    if [[ "$SERVER_URL" == https://* ]]; then tls_enabled="true"; fi
    if [[ "$TLS_INSECURE" == "true" ]]; then tls_insecure_str="true"; fi

    if [[ -f "$config_path" ]]; then
        local backup="${config_path}.bak.$(date +%Y%m%d%H%M%S)"
        echo -e "  ${YELLOW}⚠${NC} 已存在旧配置，已自动归档备份: ${backup}"
        cp "$config_path" "$backup"
    fi

    tee "$config_path" >/dev/null <<EOF
# TestNet 扫描探针配置文件
# 由 install-client.sh 自动生成于 $(date)
# 除连接参数外均与客户端内置默认值一致，未列出的配置项同样走内置默认值。

server:
  url: "${SERVER_URL}"
  secret: "${CLIENT_SECRET}"
  # 常规请求超时；长轮询使用独立 Client (task.poll_timeout + 10s 余量)，不受此值约束
  timeout: 60s
  tls:
    enabled: ${tls_enabled}
    insecure_skip_verify: ${tls_insecure_str}

node:
  name: "${NODE_NAME}"
  heartbeat_interval: 30s
  offline_timeout: 10s

task:
  max_concurrent: ${MAX_CONCURRENT}
  poll_timeout: 30s
  poll_interval: 5s
  retry:
    max_attempts: 3
    initial_delay: 1s
    max_delay: 30s
    multiplier: 2.0

logging:
  level: "info"
  format: "json"
  output: "stdout"

# Docker 执行引擎: 始终保持启用，本脚本不会依据安装时环境擅自关闭。
# 宿主机需安装 Docker 且当前用户可访问 /var/run/docker.sock；
# 确实不需要容器化工具时再手动将 enabled 改为 false。
# pull_timeout / run_timeout / remove_on_exit 未列出，使用客户端内置默认值。
docker:
  enabled: true
  socket: "/var/run/docker.sock"

http:
  timeout: 180s
  max_redirects: 5

dns:
  timeout: 10s
  servers:
    - "8.8.8.8:53"
    - "1.1.1.1:53"

tcp:
  timeout: 10s
  banner_timeout: 5s

# 客户端自更新总开关 (关闭后仍上报版本并收到升级提示，但不自动下载/替换/重启)
upgrade:
  enabled: true
EOF

    echo -e "  ${GREEN}✓${NC} 配置文件已就绪: ${config_path}"
}

# ─── 5. 注册 systemd 开机自启服务 ───────────────────────────────────────────
setup_systemd() {
    echo -e "${CYAN}[5/5] 配置开机自启动服务 (${SYSTEMD_MODE})...${NC}"

    if [[ "$SYSTEMD_MODE" == "system" ]]; then
        local unit_file="/etc/systemd/system/${SERVICE_NAME}.service"
        local exec_bin="${INSTALL_DIR}/${BIN_NAME}"
        local config_file="${INSTALL_DIR}/configs/config.yaml"

        local service_content="[Unit]
Description=TestNet Scanning Client Node
Documentation=https://testnet.shengkai.wang/
After=network-online.target docker.service
Wants=network-online.target

[Service]
Type=simple
User=${CURRENT_USER}
ExecStart=${exec_bin} --config ${config_file}
WorkingDirectory=${INSTALL_DIR}
Restart=on-failure
RestartSec=10
StandardOutput=journal
StandardError=journal
SyslogIdentifier=testnet-client
LimitNOFILE=65536
LimitNPROC=4096

[Install]
WantedBy=multi-user.target"

        if [[ $EUID -eq 0 ]]; then
            echo "$service_content" > "$unit_file"
            systemctl daemon-reload
            systemctl enable "${SERVICE_NAME}"
            systemctl restart "${SERVICE_NAME}"
        else
            echo "$service_content" | sudo tee "$unit_file" >/dev/null
            sudo systemctl daemon-reload
            sudo systemctl enable "${SERVICE_NAME}"
            sudo systemctl restart "${SERVICE_NAME}"
        fi

        sleep 2
        local is_active=false
        if [[ $EUID -eq 0 ]]; then
            systemctl is-active --quiet "${SERVICE_NAME}" && is_active=true
        else
            sudo systemctl is-active --quiet "${SERVICE_NAME}" && is_active=true
        fi

        if [[ "$is_active" == "true" ]]; then
            echo -e "  ${GREEN}✓${NC} 系统服务已启动并设置开机自启: ${BOLD}${SERVICE_NAME}${NC}"
        else
            echo -e "  ${YELLOW}⚠${NC} 服务已注册，请使用 journalctl -u ${SERVICE_NAME} -f 检查启动状态"
        fi

    elif [[ "$SYSTEMD_MODE" == "user" ]]; then
        local user_systemd_dir="${HOME}/.config/systemd/user"
        mkdir -p "$user_systemd_dir"
        local unit_file="${user_systemd_dir}/${SERVICE_NAME}.service"
        local exec_bin="${INSTALL_DIR}/${BIN_NAME}"
        local config_file="${INSTALL_DIR}/configs/config.yaml"

        cat > "$unit_file" <<EOF
[Unit]
Description=TestNet Scanning Client Node (User Service)
Documentation=https://testnet.shengkai.wang/
After=network.target

[Service]
Type=simple
ExecStart=${exec_bin} --config ${config_file}
WorkingDirectory=${INSTALL_DIR}
Restart=on-failure
RestartSec=10
LimitNOFILE=65536

[Install]
WantedBy=default.target
EOF

        systemctl --user daemon-reload
        systemctl --user enable "${SERVICE_NAME}"
        systemctl --user restart "${SERVICE_NAME}"

        # 尝试启用无须登录的 linger 驻留自启
        if command -v loginctl >/dev/null 2>&1; then
            loginctl enable-linger "$CURRENT_USER" 2>/dev/null || true
        fi

        sleep 2
        if systemctl --user is-active --quiet "${SERVICE_NAME}"; then
            echo -e "  ${GREEN}✓${NC} 普通用户 systemd 服务已启动并设置自启 (免 root)"
        else
            echo -e "  ${YELLOW}⚠${NC} 用户服务已注册，可使用 systemctl --user status ${SERVICE_NAME} 检查状态"
        fi

    else
        echo -e "  ${YELLOW}ℹ${NC} 跳过自启服务配置。"
        echo -e "    手动前台运行: ${INSTALL_DIR}/${BIN_NAME} --config ${INSTALL_DIR}/configs/config.yaml"
        echo -e "    后台 nohup 运行: nohup ${INSTALL_DIR}/${BIN_NAME} --config ${INSTALL_DIR}/configs/config.yaml > ${INSTALL_DIR}/client.log 2>&1 &"
    fi
}

# ─── 启停管理命令 ─────────────────────────────────────────────────────────────
cmd_manage() {
    local cmd="$1"
    detect_active_service

    if [[ "$ACTIVE_SERVICE_TYPE" == "system" ]]; then
        case "$cmd" in
            status)
                if [[ $EUID -eq 0 ]]; then systemctl status "${SERVICE_NAME}"; else sudo systemctl status "${SERVICE_NAME}"; fi
                ;;
            start|stop|restart)
                echo -e "${CYAN}正在对系统服务执行 ${cmd}...${NC}"
                if [[ $EUID -eq 0 ]]; then systemctl "$cmd" "${SERVICE_NAME}"; else sudo systemctl "$cmd" "${SERVICE_NAME}"; fi
                echo -e "${GREEN}操作完成${NC}"
                ;;
            logs)
                if [[ $EUID -eq 0 ]]; then journalctl -u "${SERVICE_NAME}" -f; else sudo journalctl -u "${SERVICE_NAME}" -f; fi
                ;;
        esac
    elif [[ "$ACTIVE_SERVICE_TYPE" == "user" ]]; then
        case "$cmd" in
            status)
                systemctl --user status "${SERVICE_NAME}"
                ;;
            start|stop|restart)
                echo -e "${CYAN}正在对用户服务执行 ${cmd}...${NC}"
                systemctl --user "$cmd" "${SERVICE_NAME}"
                echo -e "${GREEN}操作完成${NC}"
                ;;
            logs)
                journalctl --user -u "${SERVICE_NAME}" -f
                ;;
        esac
    else
        # 无 systemd 服务，检测正在运行的进程
        local pid
        pid=$(pgrep -f "testnet-client.*--config" || true)
        case "$cmd" in
            status)
                if [[ -n "$pid" ]]; then
                    echo -e "${GREEN}客户端正在以无服务模式运行中 (PID: ${pid})${NC}"
                else
                    echo -e "${YELLOW}未发现运行中的客户端进程或服务${NC}"
                fi
                ;;
            stop)
                if [[ -n "$pid" ]]; then
                    kill $pid 2>/dev/null && echo -e "${GREEN}已停止客户端进程 (PID: ${pid})${NC}"
                else
                    echo -e "${YELLOW}无运行中的进程${NC}"
                fi
                ;;
            start)
                if [[ -f "${INSTALL_DIR}/${BIN_NAME}" ]]; then
                    nohup "${INSTALL_DIR}/${BIN_NAME}" --config "${INSTALL_DIR}/configs/config.yaml" > "${INSTALL_DIR}/client.log" 2>&1 &
                    echo -e "${GREEN}客户端已在后台启动 (PID: $!)${NC}"
                else
                    echo -e "${RED}未找到可执行文件: ${INSTALL_DIR}/${BIN_NAME}${NC}"
                    exit 1
                fi
                ;;
            restart)
                cmd_manage "stop"
                sleep 1
                cmd_manage "start"
                ;;
            logs)
                if [[ -f "${INSTALL_DIR}/client.log" ]]; then
                    tail -f "${INSTALL_DIR}/client.log"
                else
                    echo -e "${YELLOW}未发现日志文件: ${INSTALL_DIR}/client.log${NC}"
                fi
                ;;
        esac
    fi
}

# ─── 在线更新升级 ─────────────────────────────────────────────────────────────
cmd_update() {
    print_header
    echo -e "${CYAN}>>> 检查并升级 TestNet 客户端...${NC}"
    check_system
    resolve_version_and_source

    echo -e "${CYAN}正在下载新版本二进制...${NC}"
    local tmp_dir
    tmp_dir=$(mktemp -d)
    trap "rm -rf '$tmp_dir'" EXIT

    local tarball="${tmp_dir}/${TARBALL_NAME}"
    if ! fetch_url_fallback "$DOWNLOAD_URL" "$DOWNLOAD_FALLBACK_URL" "$tarball"; then
        echo -e "${RED}下载新版本失败 (主源与回退源均不可用)${NC}"; exit 1
    fi

    # 完整性预检: 与全新安装路径同等严格。损坏包绝不进入换装流程,
    # 否则旧二进制已改名、新包解压失败, 节点将停在"服务已停、无二进制"的瘫痪状态。
    if ! tar -tzf "$tarball" >/dev/null 2>&1; then
        echo -e "${RED}错误: 新版本压缩包损坏，已中止升级 (现有安装未受影响)${NC}"
        exit 1
    fi

    # 解压到暂存目录先行校验, 确认可执行文件存在后再触碰现有安装。
    # 严禁直接解压覆盖安装目录: 发布包内附带 configs/config.yaml 模板,
    # 直接解压会把节点已配置的 server.url/secret 覆盖回模板默认值,
    # 而客户端拒绝以默认 secret 启动, 等于升级一次瘫痪一个节点。
    mkdir -p "${tmp_dir}/staging"
    if ! tar -xzf "$tarball" -C "${tmp_dir}/staging" --strip-components=0; then
        echo -e "${RED}错误: 新版本解压失败，已中止升级 (现有安装未受影响)${NC}"
        exit 1
    fi
    local staged_bin
    staged_bin=$(find "${tmp_dir}/staging" -maxdepth 1 -type f -name "testnet-client*" ! -name "*.yaml" ! -name "*.yml" ! -name "*.bak*" | head -1)
    if [[ -z "$staged_bin" ]]; then
        echo -e "${RED}错误: 新版本包中未找到可执行文件，已中止升级 (现有安装未受影响)${NC}"
        exit 1
    fi
    chmod +x "$staged_bin"

    # 停止旧服务
    detect_active_service
    if [[ "$ACTIVE_SERVICE_TYPE" != "none" ]]; then
        cmd_manage "stop"
    else
        pkill -f "testnet-client.*--config" 2>/dev/null || true
    fi

    # 备份旧二进制 (符号链接一并整体改名, 目标文件留待新版本覆盖)
    local backup_bin=""
    if [[ -f "${INSTALL_DIR}/${BIN_NAME}" || -L "${INSTALL_DIR}/${BIN_NAME}" ]]; then
        backup_bin="${INSTALL_DIR}/${BIN_NAME}.bak.$(date +%Y%m%d%H%M%S)"
        mv "${INSTALL_DIR}/${BIN_NAME}" "$backup_bin"
    fi

    # 仅换装二进制, 严禁触碰 configs/ (节点配置保持用户现状)
    local staged_basename
    staged_basename=$(basename "$staged_bin")
    if ! cp -f "$staged_bin" "${INSTALL_DIR}/${staged_basename}"; then
        echo -e "${RED}错误: 新版本二进制写入失败${NC}"
        if [[ -n "$backup_bin" ]]; then
            mv "$backup_bin" "${INSTALL_DIR}/${BIN_NAME}"
            echo -e "${YELLOW}已回滚至旧版本二进制${NC}"
        fi
        exit 1
    fi
    chmod +x "${INSTALL_DIR}/${staged_basename}"
    if [[ "$staged_basename" != "$BIN_NAME" ]]; then
        ln -sf "${INSTALL_DIR}/${staged_basename}" "${INSTALL_DIR}/${BIN_NAME}" \
            || { echo -e "${RED}错误: 创建统一入口软链接失败${NC}";
                 if [[ -n "$backup_bin" ]]; then mv "$backup_bin" "${INSTALL_DIR}/${BIN_NAME}"; echo -e "${YELLOW}已回滚至旧版本二进制${NC}"; fi
                 exit 1; }
    fi

    echo -e "${GREEN}✓ 二进制更新成功: ${VERSION} (节点配置保持不变)${NC}"

    # TESTNET-4616: 兼容早期无标记的安装，升级成功后补写安装标记
    write_install_marker

    # 重新启动服务
    cmd_manage "start"
    echo -e "${GREEN}✅ 客户端已平滑升级并重启完成！${NC}"
}

# ─── 卸载客户端 ───────────────────────────────────────────────────────────────
cmd_uninstall() {
    print_header
    echo -e "${YELLOW}>>> 准备卸载 TestNet 扫描探针客户端...${NC}"

    # TESTNET-4616: 卸载前先确认目标是本脚本创建的安装目录（带安装标记且位于允许根内），
    # 校验失败必须在停服务/杀进程/rm -rf 之前退出，避免 --dir 误传删掉任意目录。
    validate_install_dir "$INSTALL_DIR" || exit 1
    if [[ -e "$INSTALL_DIR" ]]; then
        local resolved_dir
        if ! resolved_dir=$(resolve_install_dir "$INSTALL_DIR"); then
            echo -e "${RED}错误: 无法解析安装目录，已中止卸载: ${INSTALL_DIR}${NC}"
            exit 1
        fi
        if [[ ! -f "${resolved_dir}/${INSTALL_MARKER}" ]]; then
            echo -e "${RED}错误: ${INSTALL_DIR} 缺少安装标记 ${INSTALL_MARKER}，不是本脚本创建的安装目录${NC}"
            echo -e "${RED}已拒绝执行卸载，未删除任何文件${NC}"
            echo -e "${YELLOW}如确认无误，请人工执行: rm -rf '${INSTALL_DIR}'${NC}"
            exit 1
        fi
    fi

    detect_active_service

    # 1. 停止并移除 systemd 服务
    if [[ "$ACTIVE_SERVICE_TYPE" == "system" ]]; then
        echo -e "  - 停止系统服务 ${SERVICE_NAME} ..."
        if [[ $EUID -eq 0 ]]; then
            systemctl stop "${SERVICE_NAME}" 2>/dev/null || true
            systemctl disable "${SERVICE_NAME}" 2>/dev/null || true
            rm -f "/etc/systemd/system/${SERVICE_NAME}.service"
            systemctl daemon-reload
        else
            sudo systemctl stop "${SERVICE_NAME}" 2>/dev/null || true
            sudo systemctl disable "${SERVICE_NAME}" 2>/dev/null || true
            sudo rm -f "/etc/systemd/system/${SERVICE_NAME}.service"
            sudo systemctl daemon-reload
        fi
        echo -e "  ${GREEN}✓${NC} 系统服务已清理"

    elif [[ "$ACTIVE_SERVICE_TYPE" == "user" ]]; then
        echo -e "  - 停止用户级服务 ${SERVICE_NAME} ..."
        systemctl --user stop "${SERVICE_NAME}" 2>/dev/null || true
        systemctl --user disable "${SERVICE_NAME}" 2>/dev/null || true
        rm -f "${HOME}/.config/systemd/user/${SERVICE_NAME}.service"
        systemctl --user daemon-reload
        echo -e "  ${GREEN}✓${NC} 用户级自启服务已清理"
    fi

    # 2. 终止残留进程
    # OPS-01: pgrep -f "testnet-client" 会匹配到执行链自身 (testnet-client-ctl
    # 或脚本路径本身含关键字), kill 前必须排除本脚本与父进程, 否则卸载自杀中断
    local pids
    pids=$(pgrep -f "testnet-client" | grep -vwE "^($$|$PPID)$" || true)
    if [[ -n "$pids" ]]; then
        echo -e "  - 终止残留客户端进程: ${pids}"
        kill $pids 2>/dev/null || true
        sleep 1
    fi

    # 3. 移除安装目录与全局软链接
    if [[ -d "$INSTALL_DIR" ]]; then
        echo -e "  - 移除安装目录: ${INSTALL_DIR}"
        rm -rf "$INSTALL_DIR"
        echo -e "  ${GREEN}✓${NC} 安装目录已删除"
    fi

    # 清理快捷命令软链接
    if [[ $EUID -eq 0 ]]; then
        rm -f /usr/local/bin/testnet-client-ctl /usr/local/bin/testnet-client.sh 2>/dev/null || true
    elif can_sudo; then
        sudo rm -f /usr/local/bin/testnet-client-ctl /usr/local/bin/testnet-client.sh 2>/dev/null || true
    fi
    rm -f "${HOME}/.local/bin/testnet-client-ctl" 2>/dev/null || true

    # 4. 可选彻底清理持久化节点 ID 与缓存
    if [[ "$PURGE_DATA" == "true" ]]; then
        if [[ -z "${HOME:-}" || "$HOME" == "/" ]]; then
            echo -e "${RED}错误: HOME 环境变量异常 (${HOME:-<empty>})，已跳过缓存清理${NC}"
        else
            echo -e "  - 彻底清理本地缓存与节点指纹 (~/.testnet) ..."
            rm -rf "${HOME}/.testnet"
            if [[ $EUID -eq 0 && -d /root/.testnet ]]; then
                rm -rf /root/.testnet
            fi
            echo -e "  ${GREEN}✓${NC} 历史缓存已清理完毕"
        fi
    else
        echo -e "  ${YELLOW}ℹ${NC} 提示: 节点的持久化 ID 与缓存仍保留在 ~/.testnet/。若需彻底删除请运行: rm -rf ~/.testnet"
    fi

    echo ""
    echo -e "${GREEN}================================================================${NC}"
    echo -e "${GREEN}  ✅ TestNet 客户端已成功卸载！${NC}"
    echo -e "${GREEN}================================================================${NC}"
}

# ─── 主入口 ──────────────────────────────────────────────────────────────────
main() {
    parse_args "$@"

    case "$ACTION" in
        install)
            print_header
            check_system
            resolve_version_and_source
            download_and_extract
            write_config
            setup_systemd
            write_install_marker
            echo ""
            echo -e "${GREEN}================================================================${NC}"
            echo -e "${GREEN}  ✅ TestNet 扫描探针部署成功！${NC}"
            echo -e "${GREEN}================================================================${NC}"
            echo -e "  服务端地址: ${SERVER_URL}"
            echo -e "  节点名称  : ${NODE_NAME}"
            echo -e "  安装目录  : ${INSTALL_DIR}"
            echo -e "  版本架构  : ${VERSION} / ${ARCH_NAME}"
            echo ""
            echo ""
            echo -e "  ${BOLD}常用管理命令:${NC}"
            if [[ "${GLOBAL_CMD_REGISTERED:-false}" == "true" ]]; then
                echo -e "    ${CYAN}testnet-client-ctl status${NC}    # 查看探针运行状态 (已支持全局执行)"
                echo -e "    ${CYAN}testnet-client-ctl restart${NC}   # 重启探针"
                echo -e "    ${CYAN}testnet-client-ctl stop${NC}      # 停止探针"
                echo -e "    ${CYAN}testnet-client-ctl logs${NC}      # 查看实时日志"
                echo -e "    ${CYAN}testnet-client-ctl uninstall${NC} # 卸载客户端"
                echo ""
                echo -e "  或者使用完整脚本路径执行:"
                echo "    bash ${INSTALL_DIR}/install-client.sh status"
            else
                echo "    bash ${INSTALL_DIR}/install-client.sh status    # 查看运行状态"
                echo "    bash ${INSTALL_DIR}/install-client.sh restart   # 重启探针"
                echo "    bash ${INSTALL_DIR}/install-client.sh stop      # 停止探针"
                echo "    bash ${INSTALL_DIR}/install-client.sh logs      # 查看实时日志"
                echo "    bash ${INSTALL_DIR}/install-client.sh uninstall # 卸载客户端"
            fi
            echo ""
            ;;
        uninstall)
            cmd_uninstall
            ;;
        update)
            cmd_update
            ;;
        status|start|stop|restart|logs)
            cmd_manage "$ACTION"
            ;;
    esac
}

main "$@"
