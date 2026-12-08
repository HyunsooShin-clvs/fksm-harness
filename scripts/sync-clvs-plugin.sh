#!/usr/bin/env bash
# CLVS 하네스 플러그인(clvs-salesforce)을 이 고객사 프로젝트에 내장한다 (macOS / Linux / Git Bash)
# 누가·언제: PL — 프로젝트 시작 시, 그리고 새 플러그인 버전을 반영할 때
# 사용(SFDX 프로젝트 루트에서): ./scripts/sync-clvs-plugin.sh <clvs-claude-harness 경로 | plugins/clvs-salesforce 경로> [--force]
# 결과: .claude/skills/clvs-salesforce/ 를 원본과 똑같이 맞춘다 (tests/ 제외). 끝나면 git diff 확인 후 커밋한다.
# 0.16.0: 원본 정보(버전·커밋 SHA·변경 여부·일시)를 .claude/skills/clvs-salesforce/SOURCE 에 남기고,
#         지금보다 낮은 버전으로 덮어쓰거나 원본 저장소에 커밋하지 않은 변경이 있으면 확인을 받는다 (--force 로 생략).
set -euo pipefail
PLUGIN=clvs-salesforce
SOURCE="${1:?사용법: ./scripts/sync-clvs-plugin.sh <clvs-claude-harness 경로> [--force]}"
FORCE="${2:-}"

[ -f sfdx-project.json ] || { echo "[X] SFDX 프로젝트 루트(sfdx-project.json 이 있는 폴더)에서 실행하세요."; exit 1; }
command -v node >/dev/null || { echo "[X] node 가 없습니다. Node.js LTS(20 이상)를 설치하세요."; exit 1; }

# 저장소 루트를 주든 플러그인 폴더를 주든 받는다
SRC="$SOURCE"
[ -f "$SOURCE/plugins/$PLUGIN/.claude-plugin/plugin.json" ] && SRC="$SOURCE/plugins/$PLUGIN"
[ -f "$SRC/.claude-plugin/plugin.json" ] || { echo "[X] $SOURCE 에서 $PLUGIN 플러그인을 찾지 못했습니다 (.claude-plugin/plugin.json 없음)."; exit 1; }

version_of() {
  node -e 'try{console.log(JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")).version||"unknown")}catch(e){console.log("(없음)")}' "$1"
}
# a < b 이면 0 (true)
version_lt() {
  node -e 'const p=s=>String(s).split(".").map(n=>parseInt(n,10)||0);const a=p(process.argv[1]),b=p(process.argv[2]);for(let i=0;i<3;i++){if((a[i]||0)!==(b[i]||0))process.exit((a[i]||0)<(b[i]||0)?0:1)}process.exit(1)' "$1" "$2"
}
confirm() {
  [ "$FORCE" = "--force" ] && return 0
  read -r -p "$1 계속할까요? [y/N] " ans
  [ "$ans" = "y" ] || [ "$ans" = "Y" ] || { echo "중단했습니다."; exit 1; }
}

DEST=".claude/skills/$PLUGIN"
OLD=$(version_of "$DEST/.claude-plugin/plugin.json")
NEW=$(version_of "$SRC/.claude-plugin/plugin.json")
echo "== $PLUGIN $OLD -> $NEW"

if [ "$OLD" != "(없음)" ] && [ "$OLD" != "unknown" ] && version_lt "$NEW" "$OLD"; then
  confirm "[!] 원본($NEW)이 지금 내장본($OLD)보다 낮은 버전입니다. 원본 저장소를 git pull 했는지 확인하세요."
fi

# 원본 저장소 정보 (git 저장소가 아니면 비워 둔다)
SHA=""; DIRTY=""
if command -v git >/dev/null && git -C "$SRC" rev-parse --git-dir >/dev/null 2>&1; then
  SHA=$(git -C "$SRC" rev-parse --short HEAD 2>/dev/null || true)
  if [ -n "$(git -C "$SRC" status --porcelain -- . 2>/dev/null)" ]; then
    DIRTY="yes"
    confirm "[!] 원본 저장소에 커밋하지 않은 변경이 있습니다 (검증·리뷰 전 파일이 들어갈 수 있다)."
  fi
fi

# 원본과 똑같이 맞춘다: 기존 내장본을 지우고 다시 복사, 고객사 프로젝트에 필요 없는 것은 제외
# tests/ 는 LWC Jest(npm run test:unit)가 *.test.js 로 잡아 실패하므로 반드시 뺀다
rm -rf "$DEST"
mkdir -p "$DEST"
cp -R "$SRC/." "$DEST/"
rm -rf "$DEST/tests" "$DEST/node_modules" "$DEST/.git"

# 원본 정보 기록 (git log -- .claude/skills/clvs-salesforce 와 함께 어느 원본을 반영했는지 본다)
{
  echo "plugin=$PLUGIN"
  echo "version=$NEW"
  echo "commit=${SHA:-unknown}"
  echo "uncommitted=${DIRTY:-no}"
  echo "synced=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$DEST/SOURCE"

# Prettier(npm run prettier)가 내장본을 다시 포맷하지 않도록 제외
IGNORE_LINE=".claude/skills/$PLUGIN/"
if ! grep -qxF "$IGNORE_LINE" .prettierignore 2>/dev/null; then
  printf '\n# CLVS harness plugin (source: clvs-claude-harness)\n%s\n' "$IGNORE_LINE" >> .prettierignore
  echo "== .prettierignore 에 $IGNORE_LINE 추가"
fi

# 예전(파일럿) 마켓플레이스 방식 항목이 남아 있으면 알린다
if grep -q 'clvs-salesforce@clvs' .claude/settings.json 2>/dev/null; then
  echo "[!] .claude/settings.json 의 enabledPlugins 에 \"clvs-salesforce@clvs\" 가 남아 있습니다. \"clvs-salesforce@skills-dir\" 로 바꾸세요 (템플릿 0.2.0)."
fi

if command -v claude >/dev/null; then
  echo "== 매니페스트 검증"
  # 통과하면 한 줄만 보여준다 (icon·LICENSE 같은 공개 디렉터리 제출용 안내는 사내 배포와 무관)
  if VALIDATE_OUT=$(claude plugin validate "$DEST" 2>&1); then
    echo "   통과"
  else
    echo "$VALIDATE_OUT"
    echo "[X] claude plugin validate 실패. 원본 저장소에서 scripts/validate.sh 결과를 확인하세요."
    exit 1
  fi
fi

echo ""
echo "완료 (원본 커밋 ${SHA:-unknown}). 변경 내용을 확인하고 커밋하세요:"
echo "  git add $DEST .prettierignore"
echo "  git commit -m \"[CMN] $PLUGIN $NEW 반영\""
