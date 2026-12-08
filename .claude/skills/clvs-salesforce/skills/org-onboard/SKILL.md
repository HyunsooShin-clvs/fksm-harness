---
name: org-onboard
description: 신규 고객사 프로젝트 시작 시 대상 Org를 읽기 전용으로 조사해 docs/org/overview.md(Org 개요)를 만들고, CLAUDE.md 의 고객사·Org 섹션과 .claude/clvs.json 의 Org 분류를 채운다. 고객사가 이미 쓰는 Trigger·로그 프레임워크와 CLVS Core 이름 충돌, UI 테마(SLDS 2 Cosmos / SLDS 1)·Dark mode 도 확인한다.
argument-hint: "--target-org <alias>"
disable-model-invocation: true
---

# 신규 고객사 Org 온보딩

인자: $ARGUMENTS — `--target-org` 필수. 운영 Org도 조회는 가능하지만 **읽기 전용 명령만** 실행한다.

## 1. 수집 (읽기 전용)

```bash
sf org display --target-org <alias> --json            # --verbose 금지 (인증정보 노출)
sf data query -q "SELECT Name, OrganizationType, IsSandbox, InstanceName, LanguageLocaleKey, TimeZoneSidKey FROM Organization" --target-org <alias> --json
sf package installed list --target-org <alias> --json
sf sobject list --sobject custom --target-org <alias>
sf data query -q "SELECT Name, TableEnumOrId, Status FROM ApexTrigger" --use-tooling-api --target-org <alias> --json
sf data query -q "SELECT ApiName, Label, ProcessType, TriggerType, TriggerObjectOrEventLabel, IsActive FROM FlowDefinitionView WHERE IsActive = true" --target-org <alias> --json
sf data query -q "SELECT COUNT() FROM ApexClass WHERE NamespacePrefix = null" --use-tooling-api --target-org <alias>
sf data query -q "SELECT DeveloperName, MasterLabel, Endpoint FROM NamedCredential" --target-org <alias> --json
```

- 주요 업무 객체는 `sf sobject describe --sobject <Object> --target-org <alias> --json` 으로 필드 수, Record Type, 필수 필드만 요약한다 (전체 덤프 금지).
- 레코드 데이터(고객 개인정보)는 조회하지 않는다. 건수가 필요하면 `SELECT COUNT()` 만 쓴다.
- **공통 프레임워크·CLVS Core 충돌**: `node .claude/skills/clvs-salesforce/skills/core-setup/scripts/core.js names --target-org <alias>` 가 출력한 조회를 실행한다. 같은 이름의 클래스·객체(`TriggerHandler`, `Logger`, `SystemLog__c` 등)와 고객사가 이미 쓰는 Trigger·로그·테스트 데이터 프레임워크(이름에 TriggerHandler·Logger·TestDataFactory 가 들어간 클래스, fflib, Nebula Logger 같은 설치 패키지)를 확인한다.
- **UI 테마·SLDS 버전** (0.21.0, 사람 확인): 활성 테마가 Salesforce Cosmos(SLDS 2)인지 그 밖의 테마(Lightning Blue·고객사 커스텀 테마 = SLDS 1)인지, Dark mode 를 켰는지는 조회 명령으로 확정하지 않는다. 사용자에게 Setup 의 테마 및 브랜딩(Themes and Branding) 화면에서 확인해 달라고 요청하고 (메뉴 이름·위치는 릴리스에 따라 다를 수 있다), 답을 받지 못하면 `확인 필요` 로 둔다. 고객사 브랜드 색을 쓴 커스텀 테마가 있으면 그 이름도 적는다.

## 2. 작성

1. `docs/org/overview.md` — 템플릿 프로젝트의 양식을 채운다: Org 정보(UI 테마·Dark mode 포함), 설치 패키지, Custom Object 목록, 객체별 자동화(Trigger/Flow) 현황, 연동(Named Credential), 특이사항. 공통 프레임워크 조사 결과는 특이사항에 "기존 공통 프레임워크" 로 적는다 (클래스명, 쓰는 Trigger 수, CLVS Core 와 같은 이름 여부).
2. `.claude/clvs.json` — 조회한 Org의 `IsSandbox`/`OrganizationType` 으로 `orgs.production` / `orgs.nonProduction` 에 alias를 넣는다. 판단이 애매하면 사용자에게 확인한다.
3. CLAUDE.md — "프로젝트 개요"와 "Org 구성" 표를 채운다. 그 밖의 섹션은 건드리지 않는다.
4. `.claude/rules/client-conventions.md` "화면 디자인" 절이 있으면 `운영 Org UI 테마` 줄만 채운다. `화면 시안 artifact` 허용 여부는 PL 이 고객 보안 정책을 보고 적으므로 비워 둔다.

## 3. 보고

수집 결과 요약(객체 수, 활성 Flow/Trigger 수, 같은 객체에 Trigger와 Record-Triggered Flow가 공존하는 경우 등 위험 신호)과 사람이 확인해야 할 항목을 알려준다.

- CLVS Core 권장안을 덧붙인다: 기존 프레임워크가 없으면 `/clvs-salesforce:core-setup 설치 all`, 있으면 구성요소별로 Core 를 쓸지 고객사 것을 쓸지 PL이 정할 항목 (core-setup 의 판단 표). Core 설치는 이 skill 에서 하지 않는다.
- UI 테마가 SLDS 1 이면: CLVS 화면 기준은 SLDS 2 이고, 커스텀 LWC 는 SLDS 2 hook + SLDS 1 fallback 으로 만들어 두 테마에서 맞게 보인다고 알린다. 화면 시안(`screen-design`, SLDS 2 Cosmos)이 운영 화면과 모서리·색이 다르게 보이므로 Cosmos 전환 계획을 고객에게 확인할지 PL 이 정할 항목으로 올린다.
