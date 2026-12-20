#!/bin/bash

# TestNet 引导安装脚本 (install.sh - 在线引导器)
# 职责：基础依赖检查、下载部署资源，并把安装与控制交付给 testnet.sh

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# 双分发源: 均可由环境变量覆盖, 便于内网镜像 / 离线验证; 未覆盖时使用公开默认值。
CNB_BASE_URL="${CNB_BASE_URL:-https://cnb.cool/testnet0/testnet-public/-/git/raw/main/deploy}"
GITHUB_BASE_URL="${GITHUB_BASE_URL:-https://raw.githubusercontent.com/testnet0/testnet/main/deploy}"
# 由 detect_download_source 填充: 更快且可达的一侧为主源, 另一侧为回退源。
PRIMARY_SOURCE=""
FALLBACK_SOURCE=""

# 统一 HTTP 探测辅助: 输出 "<状态码> <耗时毫秒>" (探测失败输出 "000 5000")
# 同时判定可达性与响应耗时, 供双源择优比较; 兼容 curl / wget 双环境。
probe_url_timed() {
    local url="$1" status elapsed_ms
    if command -v curl >/dev/null 2>&1; then
        local result
        result=$(curl -o /dev/null -s -w "%{http_code} %{time_total}" --connect-timeout 2 -m 5 "$url") || result="000 5.000"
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
        echo -e "${RED}Error: 系统缺少 curl 与 wget，请先安装其中之一 (如: apt-get install -y curl 或 yum install -y curl) 后重试。${NC}" >&2
        exit 1
    fi
    echo "$status $elapsed_ms"
}

# 状态码是否可正常下载 (200 / 301 / 302 均视为可用, 后者为 CDN 跳转)
status_usable() {
    case "$1" in
        200|301|302) return 0 ;;
        *) return 1 ;;
    esac
}

# 统一下载辅助: 将 URL 内容保存到指定文件
# 兼容 curl / wget 双环境, 两者都不存在时明确报错退出
fetch_url() {
    local url="$1" output="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -sSL --connect-timeout 5 -m 30 "$url" -o "$output"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$output" --timeout=10 -t 2 "$url"
    else
        echo -e "${RED}Error: 系统缺少 curl 与 wget，请先安装其中之一 (如: apt-get install -y curl 或 yum install -y curl) 后重试。${NC}" >&2
        exit 1
    fi
}

# 从主源下载相对路径, 失败(非 200/超时/内容异常/MD5 不符)时自动切换回退源重试。
# 用法: fetch_with_fallback <相对路径> <输出文件> [期望MD5]
# 一旦回退源成功即将其提升为主源, 后续文件不再重复碰失败的一侧。
fetch_with_fallback() {
    local rel="$1" output="$2" expected_md5="${3:-}"
    local primary="$PRIMARY_SOURCE" fallback="$FALLBACK_SOURCE" src actual_md5
    for src in "$primary" "$fallback"; do
        [ -n "$src" ] || continue
        rm -f "$output"
        fetch_url "$src/$rel" "$output" || true
        [ -s "$output" ] || continue
        grep -qE '^\{|^<html|^<!DOCTYPE|^404:' "$output" && continue
        if [ -n "$expected_md5" ]; then
            actual_md5=$(md5sum "$output" 2>/dev/null | cut -d' ' -f1)
            [ "$actual_md5" = "$expected_md5" ] || continue
        fi
        if [ "$src" = "$fallback" ] && [ "$src" != "$primary" ]; then
            PRIMARY_SOURCE="$fallback"
            FALLBACK_SOURCE="$primary"
            echo -e "  ${YELLOW}[回退] 主源不可用，后续文件改从备用源下载${NC}"
        fi
        return 0
    done
    return 1
}

# 打印 Header
print_header() {
    echo -e "${CYAN}"
    echo "================================================================"
    echo "       ___________              __  _______          __         "
    echo "      |           |____   _____/  | \      \   _____/  |_       "
    echo "      '---  |  ---| __ \ /  ___/  | /   |   \_/ __ \   __\      "
    echo "          |  |  |  ___/ \___ \ |  |/    |    \  ___/|  |        "
    echo "          |__|   \___  >____  >|__|\____|__  /\___  >__|        "
    echo "                     \/     \/             \/     \/          "
    echo "================================================================"
    echo -e "                 TestNet 一键安装工具${NC}\n"
}

# 限时探测双侧 version.yml: 以 HTTP 200 响应耗时择优, 另一侧留作回退。
# 仅一侧可达时直接选它; 两侧均不可达时选耗时较短的一侧并照常尝试(由下载阶段回退)。
detect_download_source() {
    echo -e "${CYAN}[1/3] 正在检测最快下载节点...${NC}"
    local cnb_res github_res cnb_status github_status cnb_ms github_ms cnb_ok github_ok
    cnb_res=$(probe_url_timed "$CNB_BASE_URL/version.yml")
    github_res=$(probe_url_timed "$GITHUB_BASE_URL/version.yml")
    cnb_status="${cnb_res%% *}"; cnb_ms="${cnb_res##* }"
    github_status="${github_res%% *}"; github_ms="${github_res##* }"
    status_usable "$cnb_status" && cnb_ok=true || cnb_ok=false
    status_usable "$github_status" && github_ok=true || github_ok=false

    if $cnb_ok && $github_ok; then
        if [ "$github_ms" -lt "$cnb_ms" ]; then
            PRIMARY_SOURCE="$GITHUB_BASE_URL"; FALLBACK_SOURCE="$CNB_BASE_URL"
        else
            PRIMARY_SOURCE="$CNB_BASE_URL"; FALLBACK_SOURCE="$GITHUB_BASE_URL"
        fi
    elif $cnb_ok; then
        PRIMARY_SOURCE="$CNB_BASE_URL"; FALLBACK_SOURCE="$GITHUB_BASE_URL"
    elif $github_ok; then
        PRIMARY_SOURCE="$GITHUB_BASE_URL"; FALLBACK_SOURCE="$CNB_BASE_URL"
    else
        if [ "$github_ms" -lt "$cnb_ms" ]; then
            PRIMARY_SOURCE="$GITHUB_BASE_URL"; FALLBACK_SOURCE="$CNB_BASE_URL"
        else
            PRIMARY_SOURCE="$CNB_BASE_URL"; FALLBACK_SOURCE="$GITHUB_BASE_URL"
        fi
    fi

    SELECTED_SOURCE="$PRIMARY_SOURCE"
    if [ "$PRIMARY_SOURCE" = "$CNB_BASE_URL" ]; then
        echo -e "${GREEN}[√] 已选择国内下载节点 (CNB)，备用: GitHub${NC}"
    else
        echo -e "${GREEN}[√] 已选择国际下载节点 (GitHub)，备用: CNB${NC}"
    fi
}

# 检查并自动安装基础 Docker 环境
check_docker() {
    echo -e "\n${CYAN}[2/3] 正在检查 Docker 环境...${NC}"
    if ! command -v docker >/dev/null 2>&1; then
        echo -e "${YELLOW}未检测到 Docker，准备自动安装...${NC}"
        if command -v curl >/dev/null 2>&1; then
            # 网络调用强制带超时: 下载源挂起会令安装脚本永久阻塞 (超时类缺陷扩散)
            curl -fsSL --connect-timeout 5 -m 60 https://get.docker.com | bash -s docker
        elif command -v wget >/dev/null 2>&1; then
            wget -qO- --timeout=60 -t 2 https://get.docker.com | bash -s docker
        else
            echo -e "${RED}Error: 系统缺少 curl 与 wget，无法自动安装 Docker，请先安装其中之一后重试。${NC}"
            exit 1
        fi
        if [ $? -ne 0 ]; then
            echo -e "${RED}Error: Docker 安装失败，请手动安装后重试。${NC}"
            exit 1
        fi
        systemctl enable --now docker 2>/dev/null || true
    fi
    echo -e "${GREEN}[√] Docker 已就绪: $(docker --version)${NC}"
}

# 下载所需部署清单与文件
download_resources() {
    echo -e "\n${CYAN}[3/3] 正在同步部署文件与清单...${NC}"
    
    mkdir -p testnet-deploy && cd testnet-deploy

    echo -n -e "  - 拉取版本清单 (version.yml) ... "
    if ! fetch_with_fallback "version.yml" "version.yml"; then
        echo -e "${RED}失败 (CNB 与 GitHub 均不可达)${NC}"
        exit 1
    fi
    echo -e "${GREEN}成功${NC}"

    local files=($(grep -A 100 "^files:" version.yml | grep "^  -" | sed 's/^  - //'))
    if [ ${#files[@]} -eq 0 ]; then
        echo -e "${RED}Error: 无法从 version.yml 中解析到文件清单。${NC}"
        exit 1
    fi

    for entry in "${files[@]}"; do
        local file="${entry%%:*}"
        local expected_md5="${entry##*:}"
        if [ "$file" = "version.yml" ] || [ "$file" = "install.sh" ]; then
            continue
        fi

        local dir_part=$(dirname "$file")
        if [ "$dir_part" != "." ]; then
            mkdir -p "$dir_part"
        fi

        echo -n -e "  - 拉取 $file ... "
        # 主源失败或 MD5 不符时由 fetch_with_fallback 自动切到备用源重试。
        # 清单自带的 MD5 在脚本执行前生效, 只能防传输损坏/截断, 不能对抗同源劫持。
        if ! fetch_with_fallback "$file" "$file" "$expected_md5"; then
            echo -e "${RED}失败 (双源均不可用或 MD5 校验不一致)${NC}"
            exit 1
        fi
        # shell 脚本必须以 #! 开头, 拒绝将 404 文案等非脚本内容当命令执行
        case "$file" in
            *.sh)
                if ! head -1 "$file" | grep -q '^#!'; then
                    echo -e "${RED}失败 (非可执行脚本内容)${NC}"
                    exit 1
                fi
                ;;
        esac
        echo -e "${GREEN}成功 (MD5 校验通过)${NC}"
    done
    
    chmod +x testnet.sh gen-certs.sh 2>/dev/null || true
}

# 交付控制权给 testnet.sh 完成交互安装
start_installation() {
    echo -e "\n${GREEN}[√] 文件同步完成，正在启动 TestNet 管理引擎...${NC}\n"
    bash testnet.sh install
}

main() {
    print_header
    detect_download_source
    check_docker
    download_resources
    start_installation
}

main
