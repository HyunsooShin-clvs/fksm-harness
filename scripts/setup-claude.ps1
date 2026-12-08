# CLVS Claude Code 개발자 PC 설정 (Windows PowerShell, 1인 1회)
# 사용(SFDX 프로젝트 루트에서):
#   powershell -ExecutionPolicy Bypass -File .\scripts\setup-claude.ps1
# clvs-salesforce 플러그인은 이 프로젝트의 .claude\skills\clvs-salesforce\ 에 들어 있으므로 따로 설치하지 않는다.
# Salesforce 공식 Claude 플러그인(forcedotcom/sf-skills)은 템플릿 0.4.0부터 쓰지 않는다. .claude\settings.json 이 꺼 둔다.
# 주의: 이 파일은 UTF-8 with BOM 으로 저장한다 (Windows PowerShell 5.1이 한글을 깨뜨리지 않도록).
$ErrorActionPreference = "Stop"
$PluginName = "clvs-salesforce"

function Require($cmd, $hint) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Host "[X] $cmd 가 없습니다. $hint" -ForegroundColor Red
        exit 1
    }
}
Require "claude" "Claude Code를 설치하세요: https://code.claude.com"
Require "node"   "Node.js LTS를 설치하세요."
Require "sf"     "Salesforce CLI를 설치하세요: npm install -g @salesforce/cli"

if (-not (Test-Path "sfdx-project.json")) {
    Write-Host "[X] SFDX 프로젝트 루트(sfdx-project.json 이 있는 폴더)에서 실행하세요." -ForegroundColor Red
    exit 1
}

# 네이티브 명령의 버전 출력(일부는 stderr)을 읽는다. Windows PowerShell 5.1은 Stop 모드에서 stderr 를 오류로 처리하므로 잠시 Continue 로 둔다.
function Get-NativeOutput([string]$exe, [string[]]$argList) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try { return ((& $exe @argList 2>&1) | Out-String).Trim() } catch { return "" } finally { $ErrorActionPreference = $prev }
}

# Salesforce CLI를 npm 으로 설치·업데이트하려면 Node.js 20 이상 (Salesforce 공식 요구 사항)
$nodeMajor = [int](Get-NativeOutput "node" @("-p", "process.versions.node.split('.')[0]"))
if ($nodeMajor -lt 20) {
    Write-Host "[!] Node.js $(Get-NativeOutput 'node' @('-v')) — Salesforce CLI(npm 설치)는 Node.js 20 이상이 필요합니다. LTS로 올리세요." -ForegroundColor Yellow
}

Write-Host "== 1. CLVS 하네스 플러그인 (프로젝트 내장) 확인"
$Manifest = ".claude\skills\$PluginName\.claude-plugin\plugin.json"
if (Test-Path $Manifest) {
    $v = (Get-Content $Manifest -Raw -Encoding UTF8 | ConvertFrom-Json).version
    Write-Host "   $PluginName $v (.claude\skills\$PluginName)"
} else {
    Write-Host "[!] $Manifest 이 없습니다. git pull 후에도 없으면 PL에게 scripts\sync-clvs-plugin.ps1 실행·커밋을 요청하세요." -ForegroundColor Yellow
}

Write-Host "== 2. 예전 설치본 정리 (내장본을 가리거나 하네스에서 쓰지 않는 것)"
$marketNames = @()
$marketsRead = $true
try {
    $markets = ((claude plugin marketplace list --json) -join "`n") | ConvertFrom-Json
    $marketNames = @(@($markets) | ForEach-Object { $_.name })
} catch {
    $marketsRead = $false
    Write-Host "[!] 마켓플레이스 목록을 읽지 못했습니다. 'claude plugin marketplace list' 로 직접 확인하세요. clvs 가 있으면 'claude plugin marketplace remove clvs' 를 실행합니다." -ForegroundColor Yellow
}
# 2-1. 파일럿 때 등록한 clvs 마켓플레이스: 지우면 clvs-salesforce@clvs 설치본도 함께 제거된다
if ($marketNames -contains "clvs") {
    claude plugin marketplace remove clvs
} elseif ($marketsRead) {
    Write-Host "   clvs 마켓플레이스 없음"
}
# 2-2. 개인 폴더 복사본: 프로젝트 내장본보다 먼저 로드되므로 있으면 알린다 (자동 삭제하지 않음)
$UserCopy = Join-Path $HOME ".claude\skills\$PluginName"
if (Test-Path $UserCopy) {
    Write-Host "[!] $UserCopy 가 있습니다. 프로젝트 내장본보다 먼저 로드되므로 삭제하거나 다른 곳으로 옮기세요." -ForegroundColor Yellow
}
# 2-3. Salesforce 공식 마켓플레이스(템플릿 0.3.0 이하에서 등록): 이 프로젝트는 settings.json 이 공식 플러그인을 꺼 두므로
#      자동으로 지우지 않는다. 0.3.0 이하 템플릿을 쓰는 다른 프로젝트가 남아 있을 수 있기 때문이다.
if ($marketNames -contains "salesforce") {
    Write-Host "[!] Salesforce 공식 마켓플레이스(salesforce)가 등록되어 있습니다. 이 프로젝트에서는 꺼져 있으니 그대로 둬도 됩니다." -ForegroundColor Yellow
    Write-Host "    템플릿 0.3.0 이하를 쓰는 다른 프로젝트가 없으면 정리하세요: claude plugin marketplace remove salesforce"
} elseif ($marketsRead) {
    Write-Host "   salesforce 마켓플레이스 없음"
}

Write-Host "== 3. Code Analyzer (엔진 요구 사항: PMD·CPD → JDK 11+, Flow Scanner → Python 3.10+)"
sf plugins install @salesforce/plugin-code-analyzer
if (Get-Command java -ErrorAction SilentlyContinue) {
    $javaOut = Get-NativeOutput "java" @("-version")
    if ($javaOut -match 'version "(\d+)(?:\.(\d+))?') {
        $javaMajor = [int]$Matches[1]
        if ($javaMajor -eq 1 -and $Matches[2]) { $javaMajor = [int]$Matches[2] }
        if ($javaMajor -ge 11) { Write-Host "   Java $javaMajor" }
        else { Write-Host "[!] Java $javaMajor — JDK 11 이상이 필요합니다 (Code Analyzer PMD·CPD 엔진)." -ForegroundColor Yellow }
    }
} else {
    Write-Host "[!] java 가 없습니다. JDK 11 이상을 설치하세요 (Code Analyzer PMD·CPD 엔진)." -ForegroundColor Yellow
}
$pyOk = $false
$pyVer = ""
foreach ($cand in @("python", "py")) {
    if (Get-Command $cand -ErrorAction SilentlyContinue) {
        $pyVer = Get-NativeOutput $cand @("--version")
        if ($pyVer -match 'Python (\d+)\.(\d+)') {
            $pyOk = ([int]$Matches[1] -gt 3) -or ([int]$Matches[1] -eq 3 -and [int]$Matches[2] -ge 10)
            if ($pyOk) { break }
        }
    }
}
if ($pyOk) { Write-Host "   $pyVer" }
else { Write-Host "[!] Python 3.10 이상이 없습니다. Flow 정적 분석(Code Analyzer Flow Scanner 엔진)을 쓰려면 설치하세요." -ForegroundColor Yellow }

Write-Host "== 4. npm 패키지 (Prettier, ESLint, LWC Jest)"
if (Test-Path package.json) { npm install }

Write-Host ""
Write-Host "완료. VS Code에서 File > Open Folder 로 이 프로젝트 루트를 열고 Claude Code를 시작한 뒤 폴더 신뢰를 승인하세요." -ForegroundColor Green
Write-Host "세션 시작 시 '[CLVS Salesforce Harness] $PluginName <버전> (프로젝트 내장)' 메시지가 보이면 정상입니다."
Write-Host "(폴더 신뢰 전에는 아래 목록에 'skipped because this workspace was not trusted' 가 나오는 것이 정상입니다.)"
claude plugin list
