# TestNet 管理工具 (testnet.ps1)
# 支持: install | start | stop | restart | update | reset-password | logs | status

# 确保工作目录始终为脚本所在目录 (支持从任意路径执行)
Set-Location $PSScriptRoot

$Version = "v3.3.0" # 默认版本号，实际会从远程获取
$VersionUrl = ""
$DownloadBaseUrl = ""
$SelectedRegistryUrl = "testnet0/"

Function Test-InteractiveConsole {
    # 判断当前是否连接着真正的交互控制台 (管道/重定向/CI 下不会有输入)
    try { return -not [System.Console]::IsInputRedirected } catch { return $false }
}

Function Clear-PendingConsoleInput {
    # 丢弃控制台里已缓冲但尚未被读取的按键 (用户抢在提示符之前敲入的回车/字符),
    # 否则这些按键会被当作"用户输入"立刻采纳, 提示符形同虚设
    try {
        while ([System.Console]::KeyAvailable) { [System.Console]::ReadKey($true) | Out-Null }
    } catch {
        # KeyAvailable 在无法访问控制台时会抛异常, 此时本就没有按键可清
    }
}

Function Read-HostWithTimeout {
    param(
        [string]$Prompt,
        [string]$DefaultValue,
        [int]$TimeoutSeconds = 10
    )
    if (-not (Test-InteractiveConsole)) {
        Write-Host ""
        return @{ Value = $DefaultValue; TimedOut = $false; NonInteractive = $true }
    }

    # 先清干净缓冲区, 再打印提示符, 保证"用户看到的提示"与"真正等待的输入"是同一段
    Clear-PendingConsoleInput
    Write-Host "$Prompt " -NoNewline -ForegroundColor Yellow
    try {
        $startTime = [System.DateTime]::Now
        $inputStr = ""
        while (([System.DateTime]::Now - $startTime).TotalSeconds -lt $TimeoutSeconds) {
            if ([System.Console]::KeyAvailable) {
                $key = [System.Console]::ReadKey($true)
                if ($key.Key -eq [System.ConsoleKey]::Enter) {
                    Write-Host ""
                    if ([string]::IsNullOrEmpty($inputStr)) {
                        return @{ Value = $DefaultValue; TimedOut = $true; NonInteractive = $false }
                    }
                    return @{ Value = $inputStr.Trim(); TimedOut = $false; NonInteractive = $false }
                } elseif ($key.Key -eq [System.ConsoleKey]::Backspace) {
                    if ($inputStr.Length -gt 0) {
                        $inputStr = $inputStr.Substring(0, $inputStr.Length - 1)
                        Write-Host "`b `b" -NoNewline
                    }
                } else {
                    $char = $key.KeyChar
                    if ($char -ge ' ') {
                        $inputStr += $char
                        Write-Host $char -NoNewline
                    }
                }
            }
            Start-Sleep -Milliseconds 100
        }
        Write-Host ""
        return @{ Value = $DefaultValue; TimedOut = $true; NonInteractive = $false }
    } catch {
        # 控制台不可用 (如 KeyAvailable/ReadKey 不受支持) 时退回按超时处理, 不卡住安装流程
        Write-Host ""
        return @{ Value = $DefaultValue; TimedOut = $true; NonInteractive = $false }
    }
}

# 探测最优下载源和镜像源
Function Detect-Sources {
    $cnbBaseUrl = "https://cnb.cool/testnet0/testnet-public/-/git/raw/main/deploy"
    $githubBaseUrl = "https://raw.githubusercontent.com/testnet0/testnet/main/deploy"

    Write-Host "正在测试网络环境..." -ForegroundColor Cyan
    Write-Host "  - 探测 CNB 国内节点 (cnb.cool) ... " -NoNewline

    $cnbSuccess = $false
    try {
        $resp = Invoke-WebRequest -Uri "$cnbBaseUrl/version.yml" -TimeoutSec 3 -UseBasicParsing -ErrorAction Stop
        if ($resp.StatusCode -eq 200) {
            $cnbSuccess = $true
        }
    } catch {}

    if ($cnbSuccess) {
        Write-Host "连通正常 (HTTP 200)" -ForegroundColor Green
        $script:ProbedChoice = "2"
        $script:ProbedDesc = "阿里云 (Alibaba Cloud - 中国加速)"
        $script:DownloadBaseUrl = $cnbBaseUrl
        $script:VersionUrl = "$cnbBaseUrl/version.yml"
        $script:SelectedRegistryUrl = "registry.cn-hangzhou.aliyuncs.com/testnet0/"
    } else {
        Write-Host "连接较慢或不可达" -ForegroundColor Yellow
        $script:ProbedChoice = "1"
        $script:ProbedDesc = "DockerHub (Docker Hub 源)"
        $script:DownloadBaseUrl = $githubBaseUrl
        $script:VersionUrl = "$githubBaseUrl/version.yml"
        $script:SelectedRegistryUrl = "testnet0/"
    }
    Write-Host "[√] 网络探测完成，推荐使用: $script:ProbedChoice) $script:ProbedDesc`n" -ForegroundColor Green
}

# 获取远程最新版本号 (兼容 YAML 格式)
Function Get-RemoteVersion {
    Write-Host "正在从远程获取最新版本号..." -ForegroundColor Cyan
    if ([string]::IsNullOrEmpty($script:VersionUrl)) {
        Detect-Sources
    }

    try {
        $content = Invoke-RestMethod -Uri $script:VersionUrl -UseBasicParsing -ErrorAction Stop
        if ($content -match "(?m)^version[:=]\s*(.*)") {
            $script:Version = $matches[1].Trim().Trim('"').Trim("'")
            $env:TESTNET_VERSION = $script:Version
            Write-Host "获取成功，当前最新版本: $script:Version" -ForegroundColor Green
        } else {
            Write-Host "警告: 无法解析远程版本号，将使用默认版本: $script:Version" -ForegroundColor Yellow
            $env:TESTNET_VERSION = $script:Version
        }
    } catch {
        Write-Host "警告: 无法获取远程版本号 ($($_.Exception.Message))，将使用默认版本: $script:Version" -ForegroundColor Yellow
        $env:TESTNET_VERSION = $script:Version
    }
}

# 同步最新部署文件与管理脚本自更新 (与 testnet.sh sync_latest_files 语义对齐):
# 修复此前 Windows 侧 update 永远收不到部署层修复的漂移 (reset-password 哈希错配曾因此长期潜伏)。
# 返回值 = 同步失败项数 (0 表示全部成功/已是最新); update 主流程据此阻断"升级成功"结论。
Function Sync-LatestFiles {
    param([string[]]$InvokeArgs)
    Write-Host "正在检查配置文件与管理脚本更新..." -ForegroundColor Cyan
    $tmpVersionFile = "version.yml.tmp"
    $syncFailureDetails = @()

    # 所有失败出口 (含提前 return) 统一披露清单, 避免"计数返回了但清单没打印"。
    function Write-SyncFailureList {
        if ($syncFailureDetails.Count -gt 0) {
            Write-Host "警告: $($syncFailureDetails.Count) 个文件未能同步。" -ForegroundColor Yellow
            Write-Host "失败清单 (含期望/实际 MD5):" -ForegroundColor Yellow
            foreach ($detail in $syncFailureDetails) { Write-Host "  - $detail" -ForegroundColor Yellow }
        }
    }

    try {
        Invoke-WebRequest -Uri $script:VersionUrl -OutFile $tmpVersionFile -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
    } catch {}

    if (-not (Test-Path $tmpVersionFile)) {
        $syncFailureDetails += "version.yml (版本清单): 拉取失败 (清单 404/网络不可达)"
        Write-Host "警告: 无法获取远程版本清单，跳过配置文件同步。" -ForegroundColor Yellow
        Write-SyncFailureList
        return $syncFailureDetails.Count
    }
    $headSample = (Get-Content $tmpVersionFile -TotalCount 2) -join "`n"
    if ($headSample -match "^\{|^<html>") {
        $syncFailureDetails += "version.yml (版本清单): 响应为 JSON/HTML，不是 YAML 清单"
        Write-Host "警告: 无法获取远程版本清单，跳过配置文件同步。" -ForegroundColor Yellow
        Remove-Item $tmpVersionFile -Force -ErrorAction SilentlyContinue
        Write-SyncFailureList
        return $syncFailureDetails.Count
    }

    # 解析 files: 块条目 ("  - path:md5" / "  - version.yml")
    $entries = @()
    $inFiles = $false
    foreach ($line in (Get-Content $tmpVersionFile)) {
        if ($line -match "^files:") { $inFiles = $true; continue }
        if ($inFiles -and $line -match "^\S") { break }
        if ($inFiles -and $line -match "^\s*-\s+(.+?)\s*$") { $entries += $Matches[1] }
    }
    if ($entries.Count -eq 0) {
        $syncFailureDetails += "version.yml (版本清单): 未解析到 files 条目 (坏 YAML/空清单)"
        Write-Host "警告: 解析文件列表失败，跳过同步。" -ForegroundColor Yellow
        Remove-Item $tmpVersionFile -Force -ErrorAction SilentlyContinue
        Write-SyncFailureList
        return $syncFailureDetails.Count
    }

    # 已泄露私钥指纹: 与 testnet.sh LEAKED_KEY_MD5 一致, 本机专属证书严禁被随库公共密钥覆盖
    $leakedMd5 = "9ea015174189a661ebbf4bb3da6b91f3"
    $selfUpdated = $false

    # version.yml 自身: 远端内容与本地不同即更新, 否则旧清单会成为唯一"版本号来源"
    if ((Get-Content $tmpVersionFile -Raw) -ne (Get-Content "version.yml" -Raw -ErrorAction SilentlyContinue)) {
        Move-Item -Force $tmpVersionFile "version.yml"
        Write-Host "  version.yml: 已更新" -ForegroundColor Green
    } else {
        Write-Host "  version.yml: 已是最新" -ForegroundColor Green
        Remove-Item $tmpVersionFile -Force -ErrorAction SilentlyContinue
    }

    foreach ($entry in $entries) {
        $sep = $entry.LastIndexOf(":")
        if ($sep -le 0) { continue }   # 无哈希条目 (version.yml 自身) 跳过
        $file = $entry.Substring(0, $sep)
        $expectedMd5 = $entry.Substring($sep + 1)

        # 本机专属证书豁免: 仅当本地私钥缺失或仍为泄露密钥时才拉取随库证书兜底
        if ($file -eq "certs/server.key" -or $file -eq "certs/server.crt") {
            $localKeyMd5 = $null
            if (Test-Path "certs/server.key") {
                try { $localKeyMd5 = (Get-FileHash -Path "certs/server.key" -Algorithm MD5).Hash.ToLower() } catch {}
            }
            if ($localKeyMd5 -and $localKeyMd5 -ne $leakedMd5) {
                Write-Host "  ${file}: 已使用本机专属证书，跳过远程同步" -ForegroundColor Green
                continue
            }
        }

        # 增量同步: 本地 MD5 已一致则跳过下载
        $localMd5 = $null
        if (Test-Path $file) {
            try { $localMd5 = (Get-FileHash -Path $file -Algorithm MD5).Hash.ToLower() } catch {}
        }
        if ($localMd5 -eq $expectedMd5) {
            Write-Host "  ${file}: 已是最新" -ForegroundColor Green
            continue
        }

        $dirPart = Split-Path -Parent $file
        if ($dirPart) { New-Item -ItemType Directory -Force -Path $dirPart | Out-Null }

        Write-Host "  正在拉取 ${file} ... " -NoNewline
        $tmpFile = "${file}.tmp"
        try {
            Invoke-WebRequest -Uri "$($script:DownloadBaseUrl)/$file" -OutFile $tmpFile -TimeoutSec 15 -UseBasicParsing -ErrorAction Stop
        } catch {}
        if (-not (Test-Path $tmpFile)) {
            Write-Host "失败 (跳过)" -ForegroundColor Red
            $syncFailureDetails += "${file}: 下载失败 (无响应体，期望 MD5 $expectedMd5，实际 MD5 <无>)"
            continue
        }
        $tmpHead = (Get-Content $tmpFile -TotalCount 1 -ErrorAction SilentlyContinue)
        if ($tmpHead -match "^\{|^<html>") {
            Write-Host "失败 (跳过)" -ForegroundColor Red
            $syncFailureDetails += "${file}: 下载失败 (响应为 JSON/HTML，期望 MD5 $expectedMd5，实际 MD5 <无>)"
            Remove-Item $tmpFile -Force -ErrorAction SilentlyContinue
            continue
        }
        $downloadedMd5 = $null
        try { $downloadedMd5 = (Get-FileHash -Path $tmpFile -Algorithm MD5).Hash.ToLower() } catch {}
        if (-not $downloadedMd5 -or $downloadedMd5 -ne $expectedMd5) {
            Write-Host "失败 (MD5 不匹配)" -ForegroundColor Red
            $syncFailureDetails += "${file}: MD5 不匹配 (期望 MD5 $expectedMd5，实际 MD5 $downloadedMd5)"
            Remove-Item $tmpFile -Force -ErrorAction SilentlyContinue
            continue
        }
        Move-Item -Force $tmpFile $file
        if ($file -eq "testnet.ps1") { $selfUpdated = $true }
        Write-Host "完成" -ForegroundColor Green
    }

    Write-SyncFailureList

    # 自更新后重载执行, 保证本次修复立即生效 (与 testnet.sh exec 自重载语义一致)
    if ($selfUpdated) {
        Write-Host "管理脚本已完成自我更新，正在重新加载执行..." -ForegroundColor Green
        & $PSCommandPath @InvokeArgs
        exit $LASTEXITCODE
    }
    return $syncFailureDetails.Count
}

# 检查并自动生成 SSL 自签名证书
Function Check-Certs {
    $needRegen = $false
    $reason = ""
    if (-not (Test-Path "certs/server.crt") -or -not (Test-Path "certs/server.key")) {
        $needRegen = $true
        $reason = "检测到 SSL 证书缺失"
    } else {
        # 泄露私钥指纹: 该私钥曾随开源仓库分发 (任意持有者可对所有历史部署做 TLS 中间人),
        # 检测到同一把密钥时强制重签实现"自愈", 与 testnet.sh check_certs 保持对齐
        $leakedMd5 = "9ea015174189a661ebbf4bb3da6b91f3"
        try {
            $localMd5 = (Get-FileHash -Path "certs/server.key" -Algorithm MD5).Hash.ToLower()
            if ($localMd5 -eq $leakedMd5) {
                $needRegen = $true
                $reason = "检测到当前 SSL 私钥为安装包内置的公共密钥"
            }
        } catch {}

        # 到期前 30 天视为临期: nginx 开启 HSTS, 证书过期后浏览器硬性拒绝且无法绕过
        if (-not $needRegen -and (Get-Command openssl -ErrorAction SilentlyContinue)) {
            & openssl x509 -checkend 2592000 -noout -in "certs/server.crt" >$null 2>&1
            if ($LASTEXITCODE -ne 0) {
                $needRegen = $true
                $reason = "检测到 SSL 证书已过期或 30 天内即将过期"
            }
        }
    }
    if ($needRegen) {
        Write-Host "$reason，正在为本机自动签发专属证书..." -ForegroundColor Yellow
        New-Item -ItemType Directory -Force -Path "certs" | Out-Null

        if (Get-Command openssl -ErrorAction SilentlyContinue) {
            & openssl req -x509 -nodes -days 3650 -newkey rsa:2048 `
              -keyout "certs/server.key" `
              -out "certs/server.crt" `
              -subj "/C=CN/ST=Beijing/L=Beijing/O=TestNet/OU=Dev/CN=localhost" *>$null
        }

        if (Test-Path "certs/server.crt") {
            Write-Host "[√] SSL 证书已成功自动生成。" -ForegroundColor Green
        } else {
            # 严禁在没有 openssl 时写入假证书/假私钥文本文件: nginx 加载即崩溃,
            # 且会把真实证书挤出 certs/ 目录。缺失时保留现场并给出可执行的补救指引。
            Write-Host "警告: 未检测到 openssl，无法自动签发证书。" -ForegroundColor Yellow
            Write-Host "请恢复部署包自带的占位证书到 certs/ 目录，或安装 openssl 后重新运行。" -ForegroundColor Yellow
        }
    }
}

# 生成随机 HEX 字符串
Function Generate-RandomString {
    param([int]$Length = 64)
    $chars = 'abcdefghijklmnopqrstuvwxyz0123456789'
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $result = New-Object char[] $Length
    for ($i = 0; $i -lt $Length; $i++) {
        $bytes = New-Object byte[] 1
        $rng.GetBytes($bytes)
        $result[$i] = $chars[$bytes[0] % $chars.Length]
    }
    $rng.Dispose()
    return -join $result
}

# 生成随机管理员密码
Function Generate-AdminPassword {
    param([int]$Length = 16)
    $chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!@#$%^&*'
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $result = New-Object char[] $Length
    for ($i = 0; $i -lt $Length; $i++) {
        $bytes = New-Object byte[] 1
        $rng.GetBytes($bytes)
        $result[$i] = $chars[$bytes[0] % $chars.Length]
    }
    $rng.Dispose()
    return -join $result
}

# 获取 Docker Compose 命令
Function Test-CommandSuccess {
    # 判断外部命令是否以退出码 0 结束。
    # 不能用 `if (cmd >$null 2>&1)`: 输出被重定向掉后该表达式在 PowerShell 7 恒为假。
    param([scriptblock]$Command)
    & $Command >$null 2>&1
    return ($LASTEXITCODE -eq 0)
}

Function Get-DockerCompose {
    if (Test-CommandSuccess { docker compose version }) { return "docker compose" }
    if (Get-Command docker-compose -ErrorAction SilentlyContinue) { return "docker-compose" }
    return $null
}

# 收紧 .env 文件权限为仅当前属主可读写 ACL:
# .env 包含 DB_ROOT_PASSWORD / REDIS_PASSWORD / JWT_SECRET / TESTNET_CLIENT_SECRET /
# TESTNET_MCP_API_KEY / ADMIN_INIT_PASSWORD 等核心密钥,
# 默认继承父目录 ACL 会允许同机其他本地用户 (如 Users / Everyone) 读取。
# 对已存在且权限过宽的 .env 就地收紧并输出提示, 已收紧时静默通过。
Function Protect-EnvFile {
    param(
        [string]$Path = ".env",
        [switch]$Quiet
    )
    if (-not (Test-Path -LiteralPath $Path)) { return }

    if ($env:OS -ne "Windows_NT") {
        try {
            & chmod 600 $Path 2>$null
        } catch {}
        return
    }

    try {
        $item = Get-Item -LiteralPath $Path -ErrorAction Stop
        $acl = Get-Acl -LiteralPath $item.FullName -ErrorAction Stop
        $currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().User

        $hasBroadAccess = -not $acl.AreAccessRulesProtected
        if (-not $hasBroadAccess) {
            foreach ($rule in $acl.Access) {
                $ruleSid = $null
                try {
                    $ruleSid = $rule.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier])
                } catch {}
                if ($null -eq $ruleSid -or $ruleSid -ne $currentUser) {
                    $hasBroadAccess = $true
                    break
                }
            }
        }

        if ($hasBroadAccess) {
            $acl.SetAccessRuleProtection($true, $false)
            foreach ($rule in @($acl.Access)) {
                $acl.PurgeAccessRules($rule.IdentityReference)
            }
            $ownerRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
                $currentUser,
                [System.Security.AccessControl.FileSystemRights]::FullControl,
                [System.Security.AccessControl.InheritanceFlags]::None,
                [System.Security.AccessControl.PropagationFlags]::None,
                [System.Security.AccessControl.AccessControlType]::Allow
            )
            $acl.SetAccessRule($ownerRule)
            Set-Acl -LiteralPath $item.FullName -AclObject $acl -ErrorAction Stop
            if (-not $Quiet) {
                Write-Host "检测到 $Path 权限过宽 (存在继承或非属主访问规则)，已自动收紧为仅当前属主可读写 ACL。" -ForegroundColor Yellow
            }
        }
    } catch {
        Write-Host "警告: 无法收紧 $Path 的 Windows ACL ($($_.Exception.Message))，请手动限制为仅当前用户可访问 (icacls $Path /inheritance:r /grant:r ${env:USERNAME}:F)。" -ForegroundColor Yellow
    }
}

# 加载并修正 .env 环境变量
Function Load-EnvVars {
    param([string]$Action)
    if (Test-Path .env) {
        Protect-EnvFile -Path ".env"
        $lines = Get-Content .env
        $hasRedisPassword = $false
        $hasMcpApiKey = $false

        foreach ($line in $lines) {
            if ($line -match "^REDIS_PASSWORD=(.+)") {
                $hasRedisPassword = $true
            }
            if ($line -match "^TESTNET_MCP_API_KEY=(.+)") {
                $hasMcpApiKey = $true
            }
            if ($line -match "^DOCKER_REGISTRY=(.*)") {
                $env:DOCKER_REGISTRY = $matches[1].Trim().Trim('"').Trim("'")
            }
            if ($line -match "^DB_ROOT_PASSWORD=(.*)") {
                $env:DB_ROOT_PASSWORD = $matches[1].Trim().Trim('"').Trim("'")
            }
            if ($line -match "^POSTGRES_DB=(.*)") {
                # 目标库名与 Linux 侧同口径 (compose 默认 testnet): .env 显式值优先,
                # 空值不得覆盖缺省 (TESTNET-3894)。注意不能直接赋值空串, 否则下游回退失效。
                $envDbName = $matches[1].Trim().Trim('"').Trim("'")
                if ($envDbName) { $env:POSTGRES_DB = $envDbName }
            }
            if ($line -match "^TESTNET_VERSION=(.*)") {
                $env:TESTNET_VERSION = $matches[1].Trim().Trim('"').Trim("'")
            }
        }

        # 补全 REDIS_PASSWORD
        if (-not $hasRedisPassword) {
            Write-Host "检测到 REDIS_PASSWORD 缺失，正在自动生成..." -ForegroundColor Yellow
            $newRedisPass = Generate-RandomString 32
            Add-Content -Path .env -Value "REDIS_PASSWORD=$newRedisPass"
        }

        # 补全 TESTNET_MCP_API_KEY
        if (-not $hasMcpApiKey) {
            Write-Host "检测到 TESTNET_MCP_API_KEY 缺失或为空，正在自动生成..." -ForegroundColor Yellow
            $newMcpKey = Generate-RandomString 32
            $content = Get-Content .env
            if ($content -match "^TESTNET_MCP_API_KEY=") {
                $content = $content -replace "^TESTNET_MCP_API_KEY=.*", "TESTNET_MCP_API_KEY=$newMcpKey"
                Set-Content -Path .env -Value $content
            } else {
                Add-Content -Path .env -Value "TESTNET_MCP_API_KEY=$newMcpKey"
            }
            Write-Host "已成功生成并写入 TESTNET_MCP_API_KEY." -ForegroundColor Green
        }


        Protect-EnvFile -Path ".env"

        if ([string]::IsNullOrEmpty($env:DOCKER_REGISTRY)) {
            $env:DOCKER_REGISTRY = "testnet0/"
        }

        # 设置 OFFICIAL_REGISTRY
        if ($env:DOCKER_REGISTRY -eq "testnet0/") {
            $env:OFFICIAL_REGISTRY = ""
        } else {
            $env:OFFICIAL_REGISTRY = $env:DOCKER_REGISTRY
        }
        
        # 补全版本号
        if ([string]::IsNullOrEmpty($env:TESTNET_VERSION) -and $Action -ne "install" -and $Action -ne "update") {
            Write-Host "检测到 .env 中缺少版本号，正在尝试补全..." -ForegroundColor Yellow
            Get-RemoteVersion
        }
    } elseif ($Action -ne "install") {
        Write-Host "Error: .env file not found. Have you run 'install' yet?" -ForegroundColor Red
        exit 1
    }
}

# 自动感知局域网 IP
Function Get-HostIP {
    try {
        $ip = (Get-NetIPAddress -AddressFamily IPv4 -Type Unicast | Where-Object { 
            ($_.IPAddress -like "10.*" -or $_.IPAddress -like "192.168.*" -or ($_.IPAddress -like "172.*" -and [int]($_.IPAddress.Split('.')[1]) -ge 16 -and [int]($_.IPAddress.Split('.')[1]) -le 31))
        } | Select-Object -First 1).IPAddress
        if ($ip) { return $ip }
    } catch {}
    return "127.0.0.1"
}

# 端口占用检测
Function Check-PortConflict {
    param([int]$Port = 3100)
    $occupied = $false
    try {
        $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
        if ($conn) { $occupied = $true }
    } catch {}

    if (-not $occupied) {
        try {
            $tcp = New-Object System.Net.Sockets.TcpClient
            $async = $tcp.BeginConnect("127.0.0.1", $Port, $null, $null)
            $wait = $async.AsyncWaitHandle.WaitOne(500, $false)
            if ($wait -and $tcp.Connected) {
                $occupied = $true
                $tcp.Close()
            }
        } catch {}
    }

    if ($occupied) {
        $isTestnet = $false
        try {
            $containers = docker ps --format "{{.Names}}" 2>$null
            if ($containers -match "testnet-web") {
                $isTestnet = $true
            }
        } catch {}

        if ($isTestnet) {
            Write-Host "检测到端口 $Port 正由已运行的 TestNet 容器使用。" -ForegroundColor Cyan
        } else {
            Write-Host "错误: 端口 $Port 已被宿主机其他服务占用，无法继续安装！" -ForegroundColor Red
            Write-Host "请先停止占用该端口的服务，或修改映射端口后重试。" -ForegroundColor Yellow
            exit 1
        }
    }
}

# 资源检测
Function Check-Resources {
    try {
        $mem = Get-CimInstance Win32_PhysicalMemory | Measure-Object -Property Capacity -Sum
        if ($mem -and $mem.Sum) {
            $totalGB = [math]::Round($mem.Sum / 1GB, 2)
            if ($totalGB -lt 1.5) {
                Write-Host "警告: 当前系统物理内存较低 (${totalGB}GB)，建议至少配置 1.5GB 内存。" -ForegroundColor Yellow
            }
        }
        $drive = Get-PSDrive -Name (Get-Location).Drive.Name -ErrorAction SilentlyContinue
        if ($drive -and ($drive.Free / 1GB) -lt 2) {
            $freeGB = [math]::Round($drive.Free / 1GB, 2)
            Write-Host "警告: 当前磁盘可用空间较低 (${freeGB}GB)，建议保留至少 2GB 空间。" -ForegroundColor Yellow
        }
    } catch {}
}

# 容器服务健康等待
Function Wait-ForHealth {
    Write-Host "正在等待 TestNet 核心服务完成初始化..." -ForegroundColor Cyan
    $attempts = 0
    $maxAttempts = 20
    $healthy = $false
    
    while ($attempts -lt $maxAttempts) {
        $status = docker inspect --format='{{json .State.Health.Status}}' testnet-server 2>$null
        if ($status) { $status = $status.Trim('"') }
        if ($status -eq "healthy") {
            $healthy = $true
            break
        }
        Write-Host "." -NoNewline
        Start-Sleep -Seconds 2
        $attempts++
    }
    Write-Host ""
    if ($healthy) {
        Write-Host "[√] TestNet 核心服务已成功初始化并就绪。" -ForegroundColor Green
        return $true
    } else {
        # fail-closed (TESTNET-1693): 核心服务未就绪必须返回 $false, 由 install 分支中止安装。
        # 曾仅打黄色提示后继续打印 "TestNet installed successfully!", 错误 DB 口令导致
        # server 持续 starting 时用户误以为安装成功, 实际代理/入口全不可用。
        Write-Host "错误: 核心服务未就绪 — TestNet server 在 $maxAttempts 次探测后仍未 healthy。" -ForegroundColor Red
        Write-Host "请检查 .env 中 DB_ROOT_PASSWORD 是否正确, 或查看 'docker logs testnet-server'。" -ForegroundColor Yellow
        return $false
    }
}

# 环境安全检测
Function Check-Env {
    param([string]$Action)
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Host "Checking environment for TestNet $Version..." -ForegroundColor Cyan
        Write-Host "Error: Docker is not installed." -ForegroundColor Red
        exit 1
    }
    $cmd = Get-DockerCompose
    if ($null -eq $cmd) {
        Write-Host "Error: Docker Compose is not installed." -ForegroundColor Red
        exit 1
    }
    Check-Resources
    # 端口守卫仅在会绑定 3100 端口的命令前执行: stop/status/logs/restart/reset-password
    # 与端口无争用, 若 3100 被外部服务占用, 这些运维命令不应被误伤阻断 (否则连停服都做不到)。
    if ($Action -eq "install" -or $Action -eq "update") {
        Check-PortConflict -Port 3100
    }
    return $cmd
}

$action = $args[0]
$dockerComposeCmd = Check-Env -Action $action

switch ($action) {
    "install" {
        Detect-Sources
        Get-RemoteVersion
        $dockerComposeCmd = Check-Env -Action $action
        Check-Certs

        $defaultChoice = if ($script:ProbedChoice) { $script:ProbedChoice } else { "1" }
        $defaultDesc = if ($script:ProbedDesc) { $script:ProbedDesc } else { "DockerHub (Docker Hub 源)" }

        Write-Host "请选择镜像源 (Choose Mirror Source):" -ForegroundColor Cyan
        Write-Host "网络探测推荐: $defaultChoice) $defaultDesc" -ForegroundColor Green
        Write-Host "1) DockerHub (Docker Hub 源)"
        Write-Host "2) 阿里云 (Alibaba Cloud - 中国加速)"
        
        $answer = Read-HostWithTimeout -Prompt "请输入选项 [1-2, 默认$defaultChoice] (10秒内未输入将自动使用推荐源):" -DefaultValue $defaultChoice -TimeoutSeconds 10
        $choice = $answer.Value
        if ($answer.NonInteractive) {
            Write-Host "[√] 非交互环境，已自动采用推荐源: $choice) $defaultDesc" -ForegroundColor Green
        } elseif ($answer.TimedOut) {
            Write-Host "[√] 10秒超时未输入，已自动采用推荐源: $choice) $defaultDesc" -ForegroundColor Green
        } else {
            Write-Host "[√] 您已手动选择: $choice" -ForegroundColor Green
        }
        
        $selectedRegistry = "testnet0/"
        if ($choice -eq "2") {
            $selectedRegistry = "registry.cn-hangzhou.aliyuncs.com/testnet0/"
            $script:DownloadBaseUrl = "https://cnb.cool/testnet0/testnet-public/-/git/raw/main/deploy"
            $script:VersionUrl = "https://cnb.cool/testnet0/testnet-public/-/git/raw/main/deploy/version.yml"
            Write-Host "[√] 已选择/使用阿里云镜像源。" -ForegroundColor Green
        } else {
            $selectedRegistry = "testnet0/"
            $script:DownloadBaseUrl = "https://raw.githubusercontent.com/testnet0/testnet/main/deploy"
            $script:VersionUrl = "https://raw.githubusercontent.com/testnet0/testnet/main/deploy/version.yml"
            Write-Host "[√] 已选择/使用 DockerHub 默认源 (testnet0/)。" -ForegroundColor Green
        }

        $defaultNodeName = "Node-$env:COMPUTERNAME"
        if ([string]::IsNullOrEmpty($env:COMPUTERNAME)) { $defaultNodeName = "Node-Default" }

        if (-not (Test-Path .env)) {
            Write-Host "Creating .env with dynamic secrets..." -ForegroundColor Yellow
            $adminPassword = Generate-AdminPassword 16
            $envLines = @(
                "DB_ROOT_PASSWORD=$(Generate-RandomString 32)",
                "REDIS_PASSWORD=$(Generate-RandomString 32)",
                "JWT_SECRET=$(Generate-RandomString 64)",
                "TESTNET_CLIENT_SECRET=$(Generate-RandomString 32)",
                "TESTNET_MCP_API_KEY=$(Generate-RandomString 32)",
                "ADMIN_INIT_PASSWORD=$adminPassword",
                "DOCKER_REGISTRY=$selectedRegistry",
                "CORS_ALLOWED_ORIGINS=*",
                "TESTNET_VERSION=$script:Version",
                "TESTNET_NODE_NAME=$defaultNodeName"
            )
            New-Item -ItemType File -Path .env -Force | Out-Null
            Protect-EnvFile -Path ".env" -Quiet
            Set-Content -Path .env -Value $envLines
            Write-Host "New secrets and version generated." -ForegroundColor Green
        } else {
            Write-Host "Using existing .env configuration." -ForegroundColor Cyan
            Protect-EnvFile -Path ".env"
            $content = Get-Content .env
            
            # 更新 DOCKER_REGISTRY
            if ($content -match "DOCKER_REGISTRY") {
                $content = $content -replace "DOCKER_REGISTRY=.*", "DOCKER_REGISTRY=$selectedRegistry"
            } else {
                $content += "DOCKER_REGISTRY=$selectedRegistry"
            }
            # 更新 TESTNET_VERSION
            if ($content -match "TESTNET_VERSION") {
                $content = $content -replace "TESTNET_VERSION=.*", "TESTNET_VERSION=$script:Version"
            } else {
                $content += "TESTNET_VERSION=$script:Version"
            }
            # 补全 CORS_ALLOWED_ORIGINS
            if ($content -notmatch "CORS_ALLOWED_ORIGINS") {
                $content += "CORS_ALLOWED_ORIGINS=*"
                Write-Host "Added CORS_ALLOWED_ORIGINS to .env (default: *)." -ForegroundColor Green
            }
            # 补全 TESTNET_NODE_NAME
            if ($content -notmatch "TESTNET_NODE_NAME") {
                $content += "TESTNET_NODE_NAME=$defaultNodeName"
                Write-Host "Added TESTNET_NODE_NAME to .env ($defaultNodeName)." -ForegroundColor Green
            }
            # 补全 REDIS_PASSWORD (compose 已将 REDIS_PASSWORD 设为必填变量 ${REDIS_PASSWORD:?}, 旧 .env 为空时
            # docker compose 会在插值阶段直接失败; install 不经过 Load-EnvVars, 与 testnet.sh 的 install 分支对齐)
            if (-not ($content -match '^REDIS_PASSWORD=[\s]*[^''"\s]')) {
                $newRedisPass = Generate-RandomString 32
                if ($content -match "^REDIS_PASSWORD=") {
                    $content = $content -replace "^REDIS_PASSWORD=.*", "REDIS_PASSWORD=$newRedisPass"
                } else {
                    $content += "REDIS_PASSWORD=$newRedisPass"
                }
                Write-Host "Added/refreshed REDIS_PASSWORD to .env." -ForegroundColor Green
            }
            # 补全 TESTNET_MCP_API_KEY (标量安全判定: $content 为行数组, 直接 -notmatch 会返回不匹配行数组恒真)
            if (-not ($content -match '^TESTNET_MCP_API_KEY=\s*[''"]?\s*[^''"\s]')) {
                $newMcpKey = Generate-RandomString 32
                if ($content -match "^TESTNET_MCP_API_KEY=") {
                    $content = $content -replace "^TESTNET_MCP_API_KEY=.*", "TESTNET_MCP_API_KEY=$newMcpKey"
                } else {
                    $content += "TESTNET_MCP_API_KEY=$newMcpKey"
                }
                Write-Host "Added TESTNET_MCP_API_KEY to .env." -ForegroundColor Green
            }
            # 补全 ADMIN_INIT_PASSWORD
            if ($content -notmatch "ADMIN_INIT_PASSWORD") {
                $adminPassword = Generate-AdminPassword 16
                $content += "ADMIN_INIT_PASSWORD=$adminPassword"
                Write-Host "Generated new admin password." -ForegroundColor Green
            } else {
                $adminPassword = ($content | Select-String "ADMIN_INIT_PASSWORD=(.*)").Matches.Groups[1].Value
            }
            Set-Content .env -Value $content
        }
        Protect-EnvFile -Path ".env"
        
        $env:DOCKER_REGISTRY = $selectedRegistry
        if ($env:DOCKER_REGISTRY -eq "testnet0/") {
            $env:OFFICIAL_REGISTRY = ""
        } else {
            $env:OFFICIAL_REGISTRY = $env:DOCKER_REGISTRY
        }
        
        Write-Host "正在拉取最新 Docker 镜像..." -ForegroundColor Cyan
        Invoke-Expression "$dockerComposeCmd pull"
        if ($LASTEXITCODE -ne 0) {
            Write-Host "错误: 拉取 Docker 镜像失败！" -ForegroundColor Red
            Write-Host "请检查网络连接或重新运行脚本选择其他镜像源 (如 阿里云源) 后重试。" -ForegroundColor Yellow
            exit 1
        }

        Write-Host "Launching containers..." -ForegroundColor Cyan
        Invoke-Expression "$dockerComposeCmd up -d"
        if ($LASTEXITCODE -ne 0) {
            Write-Host "检测到重名的旧容器冲突，正在自动清理残留容器重试..." -ForegroundColor Yellow
            docker rm -f testnet-redis testnet-db testnet-server testnet-web testnet-client 2>$null
            Invoke-Expression "$dockerComposeCmd up -d"
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Error: Container launch failed." -ForegroundColor Red
                Write-Host "Collecting last 20 lines of logs for troubleshooting..." -ForegroundColor Yellow
                Invoke-Expression "$dockerComposeCmd logs --tail=20"
                exit 1
            }
        }
        
        # fail-closed (TESTNET-1693): 核心服务未就绪时 Wait-ForHealth 返回 $false,
        # 此处必须立即中止安装, 禁止继续打印 "TestNet installed successfully!"。
        if (-not (Wait-ForHealth)) {
            Write-Host "错误: 核心服务未就绪，安装中止。" -ForegroundColor Red
            exit 1
        }

        $hostIp = Get-HostIP
        Write-Host "TestNet installed successfully!" -ForegroundColor Green
        Write-Host "Access URL:" -ForegroundColor Cyan
        if ($hostIp -and $hostIp -ne "127.0.0.1" -and $hostIp -ne "localhost") {
            Write-Host "  - 局域网访问: https://${hostIp}:3100" -ForegroundColor Cyan
        }
        Write-Host "  - 本地访问:   https://localhost:3100" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Yellow
        Write-Host "  Admin Account Credentials" -ForegroundColor Yellow
        Write-Host "========================================" -ForegroundColor Yellow
        Write-Host "  Username: admin" -ForegroundColor Green
        Write-Host "  Password: $adminPassword" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Yellow
        Write-Host "  Please save this password securely!" -ForegroundColor Cyan
        Write-Host "========================================" -ForegroundColor Yellow
        Write-Host ""
    }
    "start" {
        Load-EnvVars -Action "start"
        Write-Host "Using Registry: $($env:DOCKER_REGISTRY)" -ForegroundColor Cyan
        Invoke-Expression "$dockerComposeCmd up -d"
        Write-Host "TestNet started." -ForegroundColor Green
    }
    "stop" {
        Load-EnvVars -Action "stop"
        Invoke-Expression "$dockerComposeCmd stop"
        Write-Host "TestNet stopped." -ForegroundColor Yellow
    }
    "restart" {
        Load-EnvVars -Action "restart"
        Invoke-Expression "$dockerComposeCmd restart"
        Write-Host "TestNet restarted." -ForegroundColor Green
    }
    "update" {
        Get-RemoteVersion
        Check-Certs
        Load-EnvVars -Action "update"

        # 总是检查并同步部署文件与管理脚本 (按 MD5 增量, 已是最新则跳过);
        # testnet.ps1 自更新后重载执行, 保证修复可经 update 下发到 Windows 部署
        $syncFailures = Sync-LatestFiles -InvokeArgs $args
        if ($syncFailures -gt 0) {
            Write-Host "错误: 有 $syncFailures 个配置文件同步失败 (详见上方失败清单)，中止升级。" -ForegroundColor Red
            Write-Host "拒绝在旧脚本/配置上报告升级成功；请按期望/实际 MD5 排查后重试。" -ForegroundColor Yellow
            exit 1
        }

        Load-EnvVars -Action "update" # 同步后再次加载可能被修改的环境变量

        Write-Host "Updating Registry: $($env:DOCKER_REGISTRY)" -ForegroundColor Cyan
        Write-Host "Target Version: $script:Version" -ForegroundColor Cyan
        
        $content = Get-Content .env
        if ($content -match "TESTNET_VERSION") {
            $content = $content -replace "TESTNET_VERSION=.*", "TESTNET_VERSION=$script:Version"
        } else {
            $content += "TESTNET_VERSION=$script:Version"
        }
        Set-Content .env -Value $content
        Protect-EnvFile -Path ".env"

        Write-Host "正在拉取最新 Docker 镜像..." -ForegroundColor Cyan
        Invoke-Expression "$dockerComposeCmd pull"
        if ($LASTEXITCODE -ne 0) {
            Write-Host "错误: 拉取 Docker 镜像失败！" -ForegroundColor Red
            Write-Host "请检查网络连接或重新运行脚本选择其他镜像源后重试。" -ForegroundColor Yellow
            exit 1
        }
        
        Write-Host "Updating and rebuilding..." -ForegroundColor Cyan
        Invoke-Expression "$dockerComposeCmd up -d --remove-orphans"
        if ($LASTEXITCODE -ne 0) {
            Write-Host "检测到重名的旧容器冲突，正在自动清理残留容器重试..." -ForegroundColor Yellow
            docker rm -f testnet-redis testnet-db testnet-server testnet-web testnet-client 2>$null
            Invoke-Expression "$dockerComposeCmd up -d --remove-orphans"
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Error: Update failed." -ForegroundColor Red
                exit 1
            }
        }
        
        Write-Host "TestNet updated and started." -ForegroundColor Green
    }
    "reset-password" {
        Load-EnvVars -Action "reset-password"
        Protect-EnvFile -Path ".env"
        
        $defaultPass = "Admin@123456"
        # BCrypt hash for "Admin@123456" (Spring Boot BCryptPasswordEncoder, 10 rounds).
        # MUST be kept in sync with REAL_HASH in testnet.sh; a mismatched hash here
        # bricks the admin account via the emergency recovery path (bcrypt.checkpw = False).
        # Verified with bcrypt.checkpw(b'Admin@123456', hash) == True.
        $realHash = '$2a$10$5MgSIkVmpp7IkxLe/P3i1OM8t50rmN.Q4SWjMezvViP.2PTKlmFbK'
        
        Write-Host "╔══════════════════════════════════════════════════════════╗" -ForegroundColor Red
        Write-Host "║  警告：此操作将直接重置 admin 用户密码为默认值！      ║" -ForegroundColor Red
        Write-Host "║  默认密码仅用于紧急恢复，登录后必须立即修改！          ║" -ForegroundColor Red
        Write-Host "║  未修改默认密码将面临严重安全风险！                    ║" -ForegroundColor Red
        Write-Host "╚══════════════════════════════════════════════════════════╝" -ForegroundColor Red
        Write-Host "此操作不会修改 JWT 密钥或重置配置，也不会导致已有扫描任务丢失。" -ForegroundColor Yellow
        $confirm = Read-Host "请输入完整默认密码 ($defaultPass) 以确认重置"
        
        if ($confirm -eq $defaultPass) {
            if ([string]::IsNullOrEmpty($env:DB_ROOT_PASSWORD)) {
                Write-Host "错误：无法从 .env 获取数据库密码。请检查文件是否存在。" -ForegroundColor Red
                exit 1
            }
            
            $runningContainers = docker ps --format "{{.Names}}"
            if ($runningContainers -notmatch "^testnet-db$") {
                Write-Host "错误：数据库容器 'testnet-db' 未运行。请先执行 '.\testnet.ps1 start'。" -ForegroundColor Red
                exit 1
            }

            Write-Host "正在通过数据库重置密码..." -ForegroundColor Cyan
            $sql = "UPDATE sys_user SET password = '$realHash' WHERE username = 'admin';"
            $dbUser = if ($env:DB_USERNAME) { $env:DB_USERNAME } else { "testnet" }
            # 目标库必须与 compose 同口径 (${POSTGRES_DB:-testnet}): 旧版硬编码 testnet
            # 在默认 compose 下必然报 database "testnet" does not exist, Windows 紧急恢复通道失效 (TESTNET-3894)。
            $dbName = if ($env:POSTGRES_DB) { $env:POSTGRES_DB } else { "testnet" }
            Write-Host "目标数据库: $dbName" -ForegroundColor Cyan
            & docker exec -i -e PGPASSWORD="$($env:DB_ROOT_PASSWORD)" testnet-db psql -U "$dbUser" -d "$dbName" -c "$sql"
            
            if ($LASTEXITCODE -eq 0) {
                Write-Host "密码重置成功！" -ForegroundColor Green
                Write-Host "新密码为: $defaultPass" -ForegroundColor Green
                Write-Host "⚠  安全警告：请立即登录并修改默认密码！未修改将面临严重安全风险！" -ForegroundColor Red
                Write-Host "  修改路径：登录后 → 个人中心 → 修改密码" -ForegroundColor Yellow
            } else {
                Write-Host "重置失败。请检查数据库容器是否正常运行。" -ForegroundColor Red
            }
        } else {
            Write-Host "确认失败，取消重置。" -ForegroundColor Yellow
        }
    }
    "logs" {
        Load-EnvVars -Action "logs"
        Invoke-Expression "$dockerComposeCmd logs -f"
    }
    "status" {
        Load-EnvVars -Action "status"
        Invoke-Expression "$dockerComposeCmd ps"
    }
    Default {
        Write-Host "Usage: .\testnet.ps1 {install|start|stop|restart|update|reset-password|logs|status}" -ForegroundColor White
    }
}
