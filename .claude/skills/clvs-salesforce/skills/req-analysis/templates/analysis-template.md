# 요구사항 분석 — {주제}

- 구분: {신규 | CR-001 | 이관}
- 분석일: {YYYY-MM-DD} · 최종 갱신: {YYYY-MM-DD}
- 원문: {docs/requirements/raw/YYYY-MM-DD_회의명.md, ...}
- 작성: {담당자} (Claude 초안) · 확정: {PL 이름, YYYY-MM-DD}

## 1. 요구사항 목록

| REQ-ID | 요구사항 | 구현 방식 | 판단 근거 | 관련 객체 | 난이도 | 출처 |
| --- | --- | --- | --- | --- | --- | --- |
| REQ-SAL-001 | | 표준 / Flow / Apex / LWC | 앞 단계로 안 되는 이유 | | 상/중/하 | raw 파일 §항목 |

## 2. 요구사항 상세

### REQ-SAL-001 {제목}

- 요구 내용:
- 출처: {raw 파일} §{절 제목 / 항목 번호 / 녹취 시각}
- 처리 조건 / 예외:
- 구현 방식: {표준 기능 | Flow(유형) | Apex(Trigger/Service/Batch) | LWC}
- 검토한 대안과 탈락 사유:
- 영향 범위: 객체/필드, 기존 자동화, 권한·공유, 연동
- 데이터 규모 가정:
- 가정: {원문에 없어 Claude가 추정한 조건 → §3 질문 #}
- 변경 (CR만): 변경 전 / 변경 후 / 영향 받는 산출물(기준 설계·설계서·메타데이터·개발 진행분) / 공수 영향 {상/중/하, 근거}
- 구성요소 후보 (CR은 변경 후 기준):

| 유형 | 객체 | 항목 (Label / API Name 후보) | 구분 | 속성·규칙 | 비고 |
| --- | --- | --- | --- | --- | --- |
| Field | Quote | 무상제공여부 / `IsFreeOfCharge__c` | 신규 | Checkbox, 기본 false | |
| Picklist | Quote | 무상제공사유 / `FreeOfChargeReason__c` | 신규 | 값: 시연, 교육 (가정 Q#1) | |
| ValidationRule | Quote | 무상제공 시 사유 필수 | 신규 | `IsFreeOfCharge__c` = true 이면 사유 필수 | |
| Approval | Quote | 무상제공 결재 | 신규 | 무상제공여부 true → 영업본부장 결재 | REQ-SAL-003 과 공유 |

> 유형: Object · Field · Picklist · RecordType · ValidationRule · UI · Automation · Approval · Async · Integration · Notification · Permission · Sharing · Report
> 구분: 신규 / 수정 / 참조 / 확인 필요(Org 확인). 추정한 속성은 `(가정 Q#n)`. 합치기와 API Name 확정은 기준 설계(`/clvs-salesforce:design-doc 기준`)에서 한다.

## 3. 고객 확인 필요 사항

| # | 관련 REQ | 질문 | 상태 | 답변 | 답변 출처 | 확인일 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | REQ-SAL-001 | | 미회신 / 회신 / 철회 | | raw 파일 | |

## 4. 변경 이력

| 일자 | 내용 | 근거 |
| --- | --- | --- |
| {YYYY-MM-DD} | 최초 분석 | {raw 파일} |

## 5. 다음 단계

- [ ] PM: 미회신 질문 고객 전달 (`/clvs-salesforce:req-analysis 질문지`)
- [ ] 회신 반영: `/clvs-salesforce:req-analysis 회신 <이 파일>`
- [ ] PL: 구현 방식 확정(G2) → README 상태 `확정`
- [ ] 기준 설계 반영: `/clvs-salesforce:design-doc 기준 {영역}`
- [ ] 설계서: `/clvs-salesforce:design-doc REQ-SAL-001`
