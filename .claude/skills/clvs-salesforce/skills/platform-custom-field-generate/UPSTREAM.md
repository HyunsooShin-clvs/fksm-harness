# platform-custom-field-generate — 원본 정보

| 항목 | 값 |
| --- | --- |
| 원본 저장소 | https://github.com/forcedotcom/sf-skills |
| 경로 | `plugins/builder/salesforce-development/skills/platform-custom-field-generate` |
| 커밋 | `b757b21a206bd963b747f9088e147f2fb777986a` |
| 원본 플러그인 버전 | salesforce-development 2.9.0 |
| 라이선스 | Apache License 2.0 (`LICENSE.txt`) |
| 가져온 날짜 | 2026-11-30 |
| 가져온 플러그인 버전 | clvs-salesforce 0.22.0 |

## CLVS 가 바꾼 내용

- `SKILL.md`: 본문 맨 앞에 "Modified by CLVS" 고지와 "CLVS 하네스에서 쓸 때" 절(CLVS 표준 우선, `--target-org` 비운영 Org, MCP·Agentforce 미사용, 하네스에 없는 skill 의 대체)을 넣었다.
- `SKILL.md` frontmatter: `metadata.mcpTools` 를 지웠다.
- `SKILL.md` frontmatter: `description` 을 한국어 요약으로 바꿨다 (skill 목록 예산). 원본 description 은 CLVS 절에 있다.
- `SKILL.md` 본문: MCP·Agentforce·hook 전용 부분을 지우거나 sf CLI 절차로 바꾸고, CLVS 표준과 다른 지시를 고쳤다 (CLVS 블록 외).
- `references/advanced-picklists.md`: MCP·Headless 360 부분을 sf CLI 로 바꾸거나 지웠다.

## 다시 가져올 때

원본 변경은 GitHub Actions `sf-skills-sync` 가 매주 확인해 다시 가져오는 PR 을 연다 (`docs/official-skill-gaps.md` §3.1). 수동으로는 저장소 루트에서 `node scripts/sf-skills-sync.js --upstream ../sf-skills`.
