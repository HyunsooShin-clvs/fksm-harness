---
name: core-setup
description: CLVS Core(회사 공통 Apex·Flow·LWC 구성요소 — TriggerHandler, Logger·SystemLog__c, BusinessException·ControllerErrorHandler, FlowLogAction·Common_AL_LogError, TestDataFactory, c/ldsUtils)를 고객사 프로젝트에 점검·설치·갱신한다. 프로젝트 시작 시, 그리고 플러그인에 새 Core 버전이 들어왔을 때 PL이 실행한다.
argument-hint: "[점검 | 설치 [구성요소 ... | all] | 갱신 [구성요소 ...]] [--target-org <비운영 alias>]"
disable-model-invocation: true
---

# CLVS Core 점검·설치·갱신

입력: $ARGUMENTS

CLVS Core 는 거의 모든 프로젝트가 같은 방식으로 써야 하는 공통 구성요소다. 표준 skill(`clvs-apex-standards`·`clvs-lwc-standards`·`clvs-flow-standards`)이 이 이름들을 전제로 쓰여 있으므로, 프로젝트마다 Claude가 즉석에서 다시 만들지 않고 검증된 원본을 복사해 쓴다.

## 구성요소

| id | 포함 | 필요 | 비고 |
| --- | --- | --- | --- |
| `trigger-handler` | `TriggerHandler`(+Test), Custom Permission `Bypass_Triggers`, `PS_TriggerBypass` | — | Handler별 우회, 전체 우회(Custom Permission), 재귀 깊이 한도, `isChanged()` |
| `logger` | `Logger`(+Test), `SystemLogEvent__e`(Publish Immediately), `SystemLogEventTrigger`·Handler, `SystemLog__c`(필드 9·List View 2), `SystemLogPurgeBatch`(+Test), `PS_LogViewer` | — | 롤백돼도 로그가 남는다. 다른 Trigger 프레임워크와 무관하게 설치된다 |
| `error-handling` | `BusinessException`, `ControllerErrorHandler`(+Test), Label `Core_UnexpectedError`·`Core_NoAccess` | logger | LWC·Aura Controller 예외 → 사용자 메시지 |
| `flow-logging` | `FlowLogAction`(+Test), Subflow `Common_AL_LogError` | logger | Flow Fault Path 공통 처리 |
| `test-data` | `TestDataFactory`(+Test) | — | **설치 후 프로젝트 소유.** 갱신 때 덮어쓰지 않는다 |
| `lwc-utils` | `c/ldsUtils`(`reduceErrors`, `showErrorToast`, `showSuccessToast`) + Jest, Label `Core_ErrorTitle`·`Core_SuccessTitle`·`Core_UnexpectedError` | — | |

원본: 이 skill 폴더의 `assets/force-app/main/default/` (목록과 버전은 `assets/manifest.json`). 사용법은 각 파일 머리 주석과 표준 skill의 "CLVS Core" 절에 있다.

## 스크립트

모든 복사·비교는 스크립트로 한다. **Core 파일을 Read 해서 Write 로 다시 쓰지 않는다** (옮겨 적다 바뀌면 검증된 원본이 아니게 된다).

```bash
CORE=.claude/skills/clvs-salesforce/skills/core-setup/scripts/core.js
node $CORE status [--json]                          # 구성요소별 상태: 미설치 / 일부 / 설치됨 / 다름, 다른 파일의 diff 명령
node $CORE names [구성요소...] --target-org <alias>  # Org 이름 충돌·기존 프레임워크 확인용 sf 조회 명령 (읽기 전용)
node $CORE install <구성요소...|all> [--dry-run] [--force]
node $CORE deploy [구성요소...] --target-org <alias> # 비운영 배포·Core 테스트 명령
```

- 비교는 공백·줄바꿈을 무시한다 (Prettier 포맷, Windows CRLF 는 "같음").
- `install` 은 프로젝트 파일이 Core 와 다른 구성요소를 **통째로 건너뛰고**(일부만 복사하면 기존 클래스와 Core 테스트가 섞여 배포가 깨진다) 그 구성요소를 필요로 하는 것도 건너뛴다. `--force` 는 PL이 Core 로 바꾸기로 정했을 때만 쓴다. `projectOwned`(TestDataFactory)는 `--force` 여도 덮어쓰지 않는다.
- Custom Label 은 프로젝트 `labels/CustomLabels.labels-meta.xml` 에 없는 것만 추가한다.
- 결과는 `.claude/clvs.json` 의 `core: { version, components }` 에 기록된다.
- 소스 폴더가 `force-app/main/default` 가 아니면 `--target <폴더>` 를 붙인다.

## 모드

| 첫 단어 | 하는 일 | 쓰기 |
| --- | --- | --- |
| `점검` (기본) | 프로젝트 파일 상태 + Org 충돌·기존 프레임워크 조사 → 설치 권장안 | 없음 |
| `설치` [구성요소 / all] | 점검 → PL 확인 → 복사 → 고객사 규칙 기록 → 비운영 배포·테스트 안내 | `force-app/`, `.claude/clvs.json`, `.claude/rules/client-conventions.md` |
| `갱신` [구성요소] | 플러그인의 Core 버전이 프로젝트 기록보다 높을 때 차이를 보여주고 바꿀 파일을 PL과 정한다 | 위와 같음 |

### 점검

1. `node $CORE status` — 프로젝트 파일 상태.
2. `--target-org` 가 있으면 `node $CORE names --target-org <alias>` 가 출력한 `sf data query` 를 실행한다 (읽기 전용, 운영 Org도 가능). 레코드는 조회하지 않는다.
3. 아래 판단 표로 구성요소마다 권장안을 정리해 보여준다.

| 상황 | 권장 |
| --- | --- |
| 프로젝트·Org 에 같은 이름이 없고 비슷한 프레임워크도 없음 | 설치 |
| Org 에 같은 이름이 있고 내용이 CLVS Core (이전에 배포함) | 설치 (프로젝트 소스만 맞춘다) |
| 고객사가 같은 역할의 프레임워크를 이미 씀 (예: Kevin O'Hara `TriggerHandler`, fflib, Nebula Logger, 자체 로그 객체) | 그 구성요소는 설치하지 않고 고객사 것을 쓴다. 매핑을 `client-conventions.md` 에 적는다. 다른 구성요소가 그것을 `필요` 로 하면 함께 제외하거나 ADR 로 정한다 |
| 같은 이름인데 다른 구현 (예: 고객사 `Logger` 클래스) | 설치하지 않는다. 배포하면 고객사 클래스를 덮어쓴다 |
| 신규 Org, 레거시 없음 | `all` |

### 설치

1. 점검을 먼저 하고, 설치할 구성요소와 제외 이유를 PL에게 확인받는다. 확인 없이 `all` 을 넣지 않는다.
2. `node $CORE install <구성요소...> --dry-run` 으로 계획을 보여준 뒤 `install` 을 실행한다.
3. `.claude/rules/client-conventions.md` 의 "CLVS Core" 줄을 채운다: 설치한 구성요소와 Core 버전, 제외한 구성요소와 대신 쓰는 고객사 클래스, `SystemLog__c` 보관 기간.
4. 비운영 Org에 배포하고 테스트한다 — `node $CORE deploy --target-org <비운영 alias>` 가 출력한 명령. 운영 Org에는 직접 배포하지 않는다 (릴리스 절차).
5. 배포 후 수동 작업을 사용자에게 알린다 (운영에서는 릴리스 이력서의 "배포 후 수동 작업"):
   - `PS_LogViewer` 할당 — 로그를 볼 운영 담당자·관리자 (System Administrator 도 새 필드 권한이 없어 필요하다)
   - 로그 정리 예약 — `System.schedule('CLVS SystemLog 정리', '0 0 3 * * ?', new SystemLogPurgeBatch(<보관 일수>));` (`scripts/apex/` 에 스크립트로 두고 비운영은 사람 확인 후 실행)
   - `PS_TriggerBypass` 는 데이터 이관 사용자에게 이관 기간에만 할당한다
6. `test-data` 를 넣었으면 `TestDataFactoryTest` 결과를 본다. 실패하면 이 Org 의 필수 필드·Validation Rule 에 맞게 `TestDataFactory.DEFAULTS` 를 고친다 (프로젝트 소유 파일이라 고쳐도 된다).
7. 커밋: `[CMN] CLVS Core <버전> 설치 (<구성요소>)` — 플러그인 sync 커밋과 섞지 않는다.

### 갱신

1. `node $CORE status` — `.claude/clvs.json core.version` 과 플러그인 Core 버전, "다름" 파일 목록.
2. "다름" 파일마다 출력된 `git diff --no-index --ignore-all-space` 로 차이를 본다. `git log -- <파일>` 로 프로젝트에서 고친 이력이 있는지 확인한다.
3. 구분해서 보고한다: Core 가 바뀐 것(플러그인 CHANGELOG 의 Core 항목), 프로젝트에서 고친 것, 둘 다. 프로젝트에서 고친 내용이 회사 공통으로 필요하면 하네스 오너에게 올릴 후보로 적는다.
4. PL이 정한 구성요소만 `node $CORE install <구성요소> --force`. 프로젝트 수정분을 살려야 하면 덮어쓴 뒤 그 부분만 다시 반영하고 사용자에게 알린다.
5. 비운영 배포·Core 테스트 → 커밋 `[CMN] CLVS Core <버전> 갱신 (<구성요소>)`.

## 하지 말 것

- Core 파일을 Claude가 새로 쓰거나 옮겨 적기 (스크립트로 복사한다). 표준 skill이 참조하는 Core 구성요소가 프로젝트에 없으면 비슷한 것을 즉석에서 만들지 말고 이 skill 실행을 PL에게 요청한다.
- 고객사 Org 에 이미 있는 같은 이름의 클래스·객체를 Core 로 덮어쓰기
- 운영 Org 에 직접 배포, 권한 할당·예약 작업 직접 실행
- 플러그인 내장본의 `assets/` 수정 (회사 공통 변경은 clvs-claude-harness 원본 저장소에서)

## 마지막 요약

- 구성요소별 결과(설치 / 이미 같음 / 제외와 이유 / 충돌)
- `.claude/clvs.json` core 기록, `client-conventions.md` 반영 여부
- 다음 할 일: 비운영 배포·테스트 명령, 배포 후 수동 작업, 커밋 메시지

## 파일럿 확인 항목 (Core 1.0.0)

- 최소 권한 사용자(`LoggerTest.standardUserCanPublishLogs`)로 로그가 저장되는지 — API 67.0 user mode 에서 Platform Event 발행에 권한이 더 필요한지 확인한다. 실패하면 하네스 오너에게 알린다.
- Screen Flow(사용자 컨텍스트)에서 `Common_AL_LogError` 를 호출할 때 `FlowLogAction` 클래스 접근 권한이 필요한지 확인한다.
- 라이선스가 남지 않은 Org 에서는 사용자를 만드는 테스트(`TriggerHandlerTest`, `LoggerTest`, `TestDataFactoryTest`)가 `LICENSE_LIMIT_EXCEEDED` 로 실패할 수 있다.
