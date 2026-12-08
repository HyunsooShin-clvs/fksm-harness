# 배포 변경 이력

`/clvs-salesforce:deploy-check` → `/clvs-salesforce:release-note` → (배포 담당자 반영) → `/clvs-salesforce:deploy-check 사후` 순서로 만든다. 파일명: `<YYYY-MM-DD>_<target-org>.md`. 브랜치·PR·태그 규칙은 `docs/git-workflow.md`.

| 배포일 | 대상 Org | 이력서 | 요구사항 | 배포 담당 | 배포 후 확인 | 릴리스 태그 |
| ------ | -------- | ------ | -------- | --------- | ------------ | ----------- |
|        |          |        |          |           |              |             |

## 오픈 계획 (Cutover)

첫 운영 오픈(또는 큰 단계 오픈)은 `/clvs-salesforce:release-note 오픈 <YYYY-MM-DD>` 로 `cutover-<YYYY-MM-DD>.md` 를 만든다. 코드 동결부터 D+3 까지 일정표, Go/No-go 기준, 최종 이관·연동 전환·스케줄 등록, 롤백 판단 시점(Point of no return)이 한 문서에 있다. Go/No-go 판단자와 롤백 결정자는 사람이 적는다.

| 오픈일 | 계획서 | 범위 | Go/No-go 결과 |
| ------ | ------ | ---- | ------------- |
|        |        |      |               |

## 운영 배포 기준 (Salesforce 공식 기준 + CLVS 기준)

| 항목                   | 기준                                                                                                                                                                                                                                                                                                                                  |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 순서                   | `sf project deploy validate` (검증) → 승인 → `sf project deploy quick --job-id <ID>` → 배포 후 확인                                                                                                                                                                                                                                   |
| Quick Deploy 유효 기간 | Job ID는 validate 를 **시작한 때부터 10일**. validate 가 성공한 건만 Quick Deploy 할 수 있고, Quick Deploy 는 테스트를 다시 돌리지 않는다                                                                                                                                                                                             |
| 테스트 레벨 — 운영     | 기본 `RunLocalTests`. 테스트 레벨을 지정하지 않으면 Apex가 포함된 운영 배포는 관리 패키지 외 모든 테스트가 실행된다                                                                                                                                                                                                                   |
| 테스트 레벨 — QA·UAT   | 기본 `RunSpecifiedTests` (변경 클래스의 테스트). 릴리스 직전 UAT 반영은 운영과 같은 `RunLocalTests` 로 한 번 확인한다                                                                                                                                                                                                                 |
| `RunSpecifiedTests`    | 지정한 테스트로 **배포 대상 Apex 클래스·Trigger 각각** 75% 이상이어야 한다 (Org 전체 75%와 별개). 미달 시 배포 실패                                                                                                                                                                                                                   |
| `RunRelevantTests`     | Beta. 고객사와 합의한 경우에만 사용하고 이력서에 적는다                                                                                                                                                                                                                                                                               |
| 커버리지               | 플랫폼 최소: Org 전체 75% + 테스트 전부 통과. CLVS 기준: 변경 클래스별 85%                                                                                                                                                                                                                                                            |
| 정적 분석              | `code-analyzer.yml` 기준 High(2) 이상 0건 (`--severity-threshold 2`). PR 에서는 CI `code-analyzer` job 이 같은 기준으로 돈다                                                                                                                                                                                                          |
| 삭제                   | `--pre-destructive-changes manifest/destructiveChangesPre.xml` (배포 전 삭제) / `--post-destructive-changes manifest/destructiveChangesPost.xml` (배포 후 삭제). 이력서 롤백 계획에 함께 적는다                                                                                                                                       |
| 저장 없는 사전 검증    | 비운영 Org에서 `sf project deploy start --dry-run` 도 쓸 수 있다 (테스트 실행, 저장 안 함)                                                                                                                                                                                                                                            |
| 오래 걸리는 validate   | `--async` 로 시작해 Job ID 를 받고 `sf project deploy report --job-id <ID>` 로 결과를 본다 (Claude 세션의 명령 시간 제한을 넘지 않게. `deploy-check` 가 이렇게 한다)                                                                                                                                                                  |
| Org 직접 변경 확인     | UAT·운영에서 관리자가 직접 바꾼 설정을 덮어쓰지 않도록, 배포 전 변경 구성요소를 대상 Org 에서 임시 폴더로 retrieve 해 비교한다 (`deploy-check` 6단계)                                                                                                                                                                                 |
| 배포 후 확인           | 반영 직후(첫 오픈은 D+1 에도) `deploy-check 사후 --job-id <배포 Job ID>` 로 배포 결과, 반영 일치(retrieve 비교), Flow·Trigger 활성 상태, 수동 작업(PS·PSG 할당 건수, 스케줄, Named Credential), 배포 후 실패 비동기 작업·시스템 로그 오류 건수를 조회만으로 확인해 이력서 §7 에 적는다. 판정 확정과 §5 완료 체크는 배포 담당자가 한다 |
| 릴리스 태그            | 배포 후 확인이 끝난 뒤 `main` 에 `release-YYYY-MM-DD` 주석 태그 (`docs/git-workflow.md` §5). 다음 이력서의 시작점                                                                                                                                                                                                                     |

운영 반영(`deploy quick`/`deploy start`)은 Claude 세션에서 차단된다. 배포 담당자가 직접 실행한다. CI(`clvs-pr.yml`)는 validate 까지만 하고 배포하지 않는다.
