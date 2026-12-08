---
name: platform-validation-rule-generate
description: 'Validation Rule 작성·수정·검증 — 오류 조건 수식, 한글 오류 메시지, 데이터 품질 규칙, 검증 오류 해결.'
metadata:
  version: "1.0"
  domains: ["Platform"]
  minApiVersion: "60.0"
---

> Modified by CLVS — 원본: forcedotcom/sf-skills b757b21 `plugins/builder/salesforce-development/skills/platform-validation-rule-generate` (salesforce-development 2.9.0, Apache License 2.0 — `LICENSE.txt`). 바꾼 내용은 `UPSTREAM.md`.

## CLVS 하네스에서 쓸 때 (아래 원본 지시보다 우선)

- CLVS 표준이 우선한다: `clvs-metadata-naming` — 한글 Label, 영문 PascalCase API Name, Description 필수. 기준 설계(`docs/design/baseline/`)의 `확정` 행만 만들고, 기준 설계와 다르면 기준 설계를 먼저 고친다(`/clvs-salesforce:design-doc`).
- Org 명령(`sf project deploy`·`retrieve`, `sf data`, `sf apex run`)에는 항상 `--target-org <비운영 alias>` 를 붙인다. 운영 Org 쓰기는 guard-sf-org hook 이 막는다. UAT·운영 반영 전 점검은 `/clvs-salesforce:deploy-check`, 삭제 배포(destructive)는 PL 확인 후 사람이 실행한다.
- Salesforce MCP 서버(salesforce-metadata-experts·metadata-grounding·headless-360·`/headless/*` API)와 Agentforce 기능은 쓰지 않는다. Org 메타데이터 확인은 `sf sobject describe`, `sf project retrieve start`, `sf data query --use-tooling-api` 로 한다.
- 원본이 가리키는 다음 skill 은 하네스에 없다: `platform-metadata-deploy`·`platform-destructive-deploy` → `/clvs-salesforce:deploy-check`·PL 확인 / `platform-data-manage` → 데이터 변경은 사람이 확인한다 / `platform-metadata-retrieve`·`platform-metadata-api-context-get` → `sf project retrieve start`·Metadata API 문서 / `automation-flow-generate` → `clvs-flow-standards` / `experience-lwc-generate` → `clvs-lwc-standards` / `dx-code-analyzer-run`·`sf-apex` → `sf code-analyzer run` / `agentforce-*` → 사용하지 않음. 중복이라 가져오지 않은 공식 skill: `platform-apex-generate` → `clvs-apex-standards` / `platform-apex-test-generate`·`platform-apex-test-run` → `/clvs-salesforce:apex-test` / `platform-permission-set-generate` → `clvs-security-standards` / `platform-manifest-generate` → `sf project generate manifest` (배포 범위·삭제 목록은 `/clvs-salesforce:deploy-check`).
- 원본 description (skill 목록에는 frontmatter 의 한국어 요약을 쓴다): Use this skill when users need to create, modify, or validate Salesforce Validation Rules. Trigger when users mention validation rules, field validation, data quality rules, formula validation, error messages, or validation logic. Also use when users encounter validation errors, need to update formulas, or want to enforce business rules at the data layer. Always use this skill for any validation rule work.

## When to Use This Skill

Use this skill when you need to:
- Create validation rules to enforce data quality
- Prevent invalid records from being saved
- Generate validation rule metadata with formulas
- Add business logic validation to objects
- Troubleshoot deployment errors related to validation rules

## Specification

# ValidationRule Metadata Specification

### Overview
Validation Rules are declarative metadata components used to enforce data quality and business logic in Salesforce. They evaluate a formula expression when a record is saved and prevent the save operation if the expression returns TRUE.

### Purpose
-Enforce business rules at the data layer
-Prevent invalid or incomplete records from being saved
-Display meaningful error messages to guide users

### Required Properties

#### Core Validation Rule Properties

- **fullName**
    - The unique API name of the validation rule
    - Must start with a letter
        - Can contain letters, numbers, and underscores
    - Cannot end with an underscore
    - Cannot contain consecutive underscores
    - Cannot exceed 40 character.

- **active**
  -Indicates whether the validation rule is enabled
  true → Rule is enforced
  false → Rule is inactive

- **errorConditionFormula**
- The logical formula that evaluates record data
- Must return TRUE or FALSE
- If TRUE, the validation rule triggers an error

- **errorMessage**
    - The message displayed to the user when validation fails
- Maximum length: 255 characters

### Specific Function Guidelines
- TEXT - TEXT() function MUST NOT be used with Text fields, to fix this you can just remove the TEXT() function.
- CASE - In salesforce CASE() function, last parameter is the default value. Admins often miss to provide this and number of parameters to CASE() function are always even.
- VALUE - VALUE() function should only be used with Text fields. If a number is being used as a parameter to the VALUE() function, remove the VALUE() function.
- DAY - DAY() function should only be used with Date fields. If a Datetime field is being used as a parameter to the DAY() function, convert it into a Date first.
- MONTH - MONTH() function should only be used with Date fields. If a Datetime field is being used as a parameter to the MONTH() function, convert it into a Date first.
- DATEVALUE - DATEVALUE() function should only be used with DateTime fields. If a Date is being used as a parameter to the DATEVALUE() function, remove the DATEVALUE() function.
- ISPICKVAL - If checking equality of a picklist type field, the function ISPICKVAL() MUST be used.
- ISCHANGE - Use ISCHANGE() function to check the value of a record has changed.

### Critical Rules
1. Formula XML Handling(MOST COMMON ERROR)
    - ANY errorConditionFormula containing XML tags MUST be inside a CDATA section in the metadata XML.

2. Interpretation of "Update" Instructions. When receiving instructions to modify a formula, distinguish between a replacement and an addition:
    - "Update the formula to [Action]": Completely replace the existing formula logic with the new requirement.
    - "Update the formula to also [Action]": Keep the existing logic and append the new requirement (usually by wrapping the logic in an AND() or OR() function).

3. File Format Requirement
    - Validation rule files MUST always use the `.validationRule-meta.xml` extension.
