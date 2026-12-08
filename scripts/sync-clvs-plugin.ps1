# CLVS 하네스 플러그인(clvs-salesforce)을 이 고객사 프로젝트에 내장한다 (Windows PowerShell)
# 누가·언제: PL — 프로젝트 시작 시, 그리고 새 플러그인 버전을 반영할 때
# 사용(SFDX 프로젝트 루트에서):
#   powershell -ExecutionPolicy Bypass -File .\scripts\sync-clvs-plugin.ps1 -Source "C:\work\clvs-claude-harness" [-Force]
#   -Source: clvs-claude-harness 저장소 루트 또는 plugins\clvs-salesforce 폴더
# 결과: .claude\skills\clvs-salesforce\ 를 원본과 똑같이 맞춘다 (tests\ 제외). 끝나면 git diff 확인 후 커밋한다.
# 0.16.0: 원본 정보(버전·커밋 SHA·변경 여부·일시)를 .claude\skills\clvs-salesforce\SOURCE 에 남기고,
#         지금보다 낮은 버전으로 덮어쓰거나 원본 저장소에 커밋하지 않은 변경이 있으면 확인을 받는다 (-Force 로 생략).
# 주의: 이 파일은 UTF-8 with BOM 으로 저장한다 (Windows PowerShell 5.1이 한글을 깨뜨리지 않도록).
param(
    [Parameter(Mandatory = $true)]
    [string]$Source,
    [switch]$Force
)
$ErrorActionPreference = "Stop"
$PluginName = "clvs-salesforce"

if (-not (Test-Path "sfdx-project.json")) {
    Write-Host "[X] SFDX 프로젝트 루트(sfdx-project.json 이 있는 폴더)에서 실행하세요." -ForegroundColor Red
    exit 1
}

function Get-PluginVersion($manifestPath) {
    if (-not (Test-Path $manifestPath)) { return "(없음)" }
    try {
        $v = (Get-Content $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json).version
        if ($v) { return $v } else { return "unknown" }
    } catch {
        return "unknown"
    }
}

function Confirm-Step($message) {
    if ($Force) { return }
    $ans = Read-Host "$message 계속할까요? [y/N]"
    if ($ans -ne "y" -and $ans -ne "Y") {
        Write-Host "중단했습니다."
        exit 1
    }
}

# 저장소 루트를 주든 플러그인 폴더를 주든 받는다
$Src = $Source
if (Test-Path (Join-Path $Source "plugins\$PluginName\.claude-plugin\plugin.json")) {
    $Src = Join-Path $Source "plugins\$PluginName"
}
if (-not (Test-Path (Join-Path $Src ".claude-plugin\plugin.json"))) {
    Write-Host "[X] $Source 에서 $PluginName 플러그인을 찾지 못했습니다 (.claude-plugin\plugin.json 없음)." -ForegroundColor Red
    exit 1
}

$Dest = Join-Path ".claude\skills" $PluginName
$OldVersion = Get-PluginVersion (Join-Path $Dest ".claude-plugin\plugin.json")
$NewVersion = Get-PluginVersion (Join-Path $Src ".claude-plugin\plugin.json")
Write-Host "== $PluginName $OldVersion -> $NewVersion"

# 낮은 버전으로 덮어쓰기 확인
$oldParsed = $null; $newParsed = $null
if ([version]::TryParse($OldVersion, [ref]$oldParsed) -and [version]::TryParse($NewVersion, [ref]$newParsed) -and ($newParsed -lt $oldParsed)) {
    Confirm-Step "[!] 원본($NewVersion)이 지금 내장본($OldVersion)보다 낮은 버전입니다. 원본 저장소를 git pull 했는지 확인하세요."
}

# 원본 저장소 정보 (git 저장소가 아니면 비워 둔다)
$Sha = "unknown"; $Dirty = "no"
if (Get-Command git -ErrorAction SilentlyContinue) {
    $ErrorActionPreference = "Continue"
    $s = git -C $Src rev-parse --short HEAD 2>$null
    if ($LASTEXITCODE -eq 0 -and $s) {
        $Sha = "$s".Trim()
        $st = git -C $Src status --porcelain -- . 2>$null
        if ($st) { $Dirty = "yes" }
    }
    $ErrorActionPreference = "Stop"
    if ($Dirty -eq "yes") {
        Confirm-Step "[!] 원본 저장소에 커밋하지 않은 변경이 있습니다 (검증·리뷰 전 파일이 들어갈 수 있다)."
    }
}

# 원본과 똑같이 맞춘다: 기존 내장본을 지우고 다시 복사, 고객사 프로젝트에 필요 없는 것은 제외
# tests\ 는 LWC Jest(npm run test:unit)가 *.test.js 로 잡아 실패하므로 반드시 뺀다
$Exclude = @("tests", "node_modules", ".git")
if (Test-Path $Dest) { Remove-Item $Dest -Recurse -Force }
New-Item -ItemType Directory -Path $Dest -Force | Out-Null
Get-ChildItem -Path $Src -Force |
    Where-Object { $Exclude -notcontains $_.Name } |
    ForEach-Object { Copy-Item -Path $_.FullName -Destination $Dest -Recurse -Force }

# 원본 정보 기록
$synced = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
Set-Content -Path (Join-Path $Dest "SOURCE") -Encoding Ascii -Value @(
    "plugin=$PluginName",
    "version=$NewVersion",
    "commit=$Sha",
    "uncommitted=$Dirty",
    "synced=$synced"
)

# Prettier(npm run prettier)가 내장본을 다시 포맷하지 않도록 제외
$IgnoreFile = ".prettierignore"
$IgnoreLine = ".claude/skills/$PluginName/"
$hasLine = (Test-Path $IgnoreFile) -and ((Get-Content $IgnoreFile -Encoding UTF8) -contains $IgnoreLine)
if (-not $hasLine) {
    Add-Content -Path $IgnoreFile -Value @("", "# CLVS harness plugin (source: clvs-claude-harness)", $IgnoreLine) -Encoding Ascii
    Write-Host "== $IgnoreFile 에 $IgnoreLine 추가"
}

# 예전(파일럿) 마켓플레이스 방식 항목이 남아 있으면 알린다
if ((Test-Path ".claude\settings.json") -and (Select-String -Path ".claude\settings.json" -SimpleMatch "clvs-salesforce@clvs" -Quiet)) {
    Write-Host "[!] .claude\settings.json 의 enabledPlugins 에 `"clvs-salesforce@clvs`" 가 남아 있습니다. `"clvs-salesforce@skills-dir`" 로 바꾸세요 (템플릿 0.2.0)." -ForegroundColor Yellow
}

if (Get-Command claude -ErrorAction SilentlyContinue) {
    Write-Host "== 매니페스트 검증"
    # Windows PowerShell 5.1은 Stop 상태에서 2>&1 로 stderr를 받으면 예외를 던지므로 잠시 Continue 로 바꾼다
    $ErrorActionPreference = "Continue"
    $validateOut = claude plugin validate $Dest 2>&1
    $validateExit = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    if ($validateExit -ne 0) {
        $validateOut | ForEach-Object { Write-Host $_ }
        Write-Host "[X] claude plugin validate 실패. 원본 저장소에서 scripts/validate.sh 결과를 확인하세요." -ForegroundColor Red
        exit 1
    }
    Write-Host "   통과"
}

Write-Host ""
Write-Host "완료 (원본 커밋 $Sha). 변경 내용을 확인하고 커밋하세요:" -ForegroundColor Green
Write-Host "  git add .claude/skills/$PluginName .prettierignore"
Write-Host "  git commit -m `"[CMN] $PluginName $NewVersion 반영`""
