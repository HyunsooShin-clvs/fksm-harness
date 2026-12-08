#!/usr/bin/env bash
# CLVS Claude Code 개발자 PC 설정 (macOS / Linux / Git Bash, 1인 1회)
# 사용(SFDX 프로젝트 루트에서): ./scripts/setup-claude.sh
# clvs-salesforce 플러그인은 이 프로젝트의 .claude/skills/clvs-salesforce/ 에 들어 있으므로 따로 설치하지 않는다.
# Salesforce 공식 Claude 플러그인(forcedotcom/sf-skills)은 템플릿 0.4.0부터 쓰지 않는다. .claude/settings.json 이 꺼 둔다.
set -euo pipefail
PLUGIN=clvs-salesforce

for cmd in claude node sf; do
  command -v "$cmd" >/dev/null || { echo "[X] $cmd 가 없습니다."; exit 1; }
done
[ -f sfdx-project.json ] || { echo "[X] SFDX 프로젝트 루트(sfdx-project.json 이 있는 폴더)에서 실행하세요."; exit 1; }
# Salesforce CLI를 npm 으로 설치·업데이트하려면 Node.js 20 이상 (Salesforce 공식 요구 사항)
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]')
if [ "$NODE_MAJOR" -lt 20 ]; then
  echo "[!] Node.js $(node -v) — Salesforce CLI(npm 설치)는 Node.js 20 이상이 필요합니다. LTS로 올리세요."
fi

echo "== 1. CLVS 하네스 플러그인 (프로젝트 내장) 확인"
MANIFEST=".claude/skills/$PLUGIN/.claude-plugin/plugin.json"
if [ -f "$MANIFEST" ]; then
  echo "   $PLUGIN $(node -p 'require(process.argv[1]).version' "$PWD/$MANIFEST") (.claude/skills/$PLUGIN)"
else
  echo "[!] $MANIFEST 이 없습니다. git pull 후에도 없으면 PL에게 scripts/sync-clvs-plugin.sh 실행·커밋을 요청하세요."
fi

echo "== 2. 예전 설치본 정리 (내장본을 가리거나 하네스에서 쓰지 않는 것)"
MARKETS=$(claude plugin marketplace list --json 2>/dev/null || echo '[]')
has_market() {
  printf '%s' "$MARKETS" | node -e '
    let a = [];
    try { a = JSON.parse(require("fs").readFileSync(0, "utf8")); } catch (e) {}
    process.exit(Array.isArray(a) && a.some((m) => m && m.name === process.argv[1]) ? 0 : 1);
  ' "$1"
}
# 2-1. 파일럿 때 등록한 clvs 마켓플레이스: 지우면 clvs-salesforce@clvs 설치본도 함께 제거된다
if has_market clvs; then
  claude plugin marketplace remove clvs
else
  echo "   clvs 마켓플레이스 없음"
fi
# 2-2. 개인 폴더 복사본: 프로젝트 내장본보다 먼저 로드되므로 있으면 알린다 (자동 삭제하지 않음)
if [ -d "$HOME/.claude/skills/$PLUGIN" ]; then
  echo "[!] $HOME/.claude/skills/$PLUGIN 가 있습니다. 프로젝트 내장본보다 먼저 로드되므로 삭제하거나 다른 곳으로 옮기세요."
fi
# 2-3. Salesforce 공식 마켓플레이스(템플릿 0.3.0 이하에서 등록): 이 프로젝트는 settings.json 이 공식 플러그인을 꺼 두므로
#      자동으로 지우지 않는다. 0.3.0 이하 템플릿을 쓰는 다른 프로젝트가 남아 있을 수 있기 때문이다.
if has_market salesforce; then
  echo "[!] Salesforce 공식 마켓플레이스(salesforce)가 등록되어 있습니다. 이 프로젝트에서는 꺼져 있으니 그대로 둬도 됩니다."
  echo "    템플릿 0.3.0 이하를 쓰는 다른 프로젝트가 없으면 정리하세요: claude plugin marketplace remove salesforce"
else
  echo "   salesforce 마켓플레이스 없음"
fi

echo "== 3. Code Analyzer (엔진 요구 사항: PMD·CPD → JDK 11+, Flow Scanner → Python 3.10+)"
sf plugins install @salesforce/plugin-code-analyzer
if command -v java >/dev/null; then
  JAVA_VER=$(java -version 2>&1 | awk -F'"' '/version/ {print $2; exit}')
  JAVA_MAJOR=${JAVA_VER%%.*}
  [ "$JAVA_MAJOR" = "1" ] && JAVA_MAJOR=$(echo "$JAVA_VER" | cut -d. -f2)
  if [ "${JAVA_MAJOR:-0}" -ge 11 ] 2>/dev/null; then
    echo "   Java $JAVA_VER"
  else
    echo "[!] Java ${JAVA_VER:-?} — JDK 11 이상이 필요합니다 (Code Analyzer PMD·CPD 엔진)."
  fi
else
  echo "[!] java 가 없습니다. JDK 11 이상을 설치하세요 (Code Analyzer PMD·CPD 엔진)."
fi
PY=$(command -v python3 || command -v python || true)
if [ -n "$PY" ] && "$PY" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null; then
  echo "   Python $("$PY" -c 'import platform; print(platform.python_version())')"
else
  echo "[!] Python 3.10 이상이 없습니다. Flow 정적 분석(Code Analyzer Flow Scanner 엔진)을 쓰려면 설치하세요."
fi

echo "== 4. npm 패키지 (Prettier, ESLint, LWC Jest)"
if [ -f package.json ]; then npm install; fi

echo ""
echo "완료. VS Code에서 이 프로젝트 루트 폴더를 열고 Claude Code를 시작한 뒤 폴더 신뢰를 승인하세요."
echo "세션 시작 시 '[CLVS Salesforce Harness] $PLUGIN <버전> (프로젝트 내장)' 메시지가 보이면 정상입니다."
echo "(폴더 신뢰 전에는 아래 목록에 'skipped because this workspace was not trusted' 가 나오는 것이 정상입니다.)"
claude plugin list
