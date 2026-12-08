<!-- CLVS PR 양식 — 고객사 저장소에 남는다. 개인정보·운영 데이터·인증정보를 넣지 않는다 -->

## 요약

<!-- 무엇을 왜 바꿨는지 2~3줄 -->

| 항목                 | 내용                                                            |
| -------------------- | --------------------------------------------------------------- |
| 대상 브랜치 / 게이트 | develop (G4) / release (G5 UAT 반영) / main (G6 운영 배포)      |
| 요구사항             | REQ-SAL-001 (설계서 `docs/design/REQ-SAL-001_QuoteApproval.md`) |
| 결함                 | DEF-012 (높음, SIT-2 발견)                                      |
| CR · 인터페이스      | CR-003 / IF-ERP-001                                             |
| 요구사항 미매핑 커밋 | 없음                                                            |

## 변경 메타데이터

| 유형        | API Name                  | 신규/수정/삭제 | 비고           |
| ----------- | ------------------------- | -------------- | -------------- |
| CustomField | `Quote.IsFreeOfCharge__c` | 신규           |                |
| Flow        | `Quote_BS_Main`           | 수정           | 활성 버전 변경 |

- 권한·공유 변경: 없음 / 있음 (`PS_QuoteApprover` 객체 권한 추가 — deploy-check 3단계 결과)
- 삭제 배포: 없음 / 있음 (`manifest/destructiveChangesPost.xml`)
- 배포 후 수동 작업: 없음 / 있음 (Permission Set 할당, 스케줄 등록 등 — 이력서에 기록)

## 다른 REQ 영향

<!-- develop 대상 PR. `/clvs-salesforce:pr` 이 추적표·진행 중 브랜치로 채운다. 없으면 "없음" 과 확인 근거 -->

| 구분           | 대상                                | 다른 REQ · 브랜치                    | 담당 · 작성자 | 내용                                                 |
| -------------- | ----------------------------------- | ------------------------------------ | ------------- | ---------------------------------------------------- |
| 공유 구성요소  | `Quote.FreeOfChargeReason__c`       | REQ-SAL-007 (개발중, 참조)           | {이름}        | Picklist 값 `파일럿` 추가 — 그 REQ 의 Flow 분기 확인 |
| 같은 파일 변경 | `flows/Quote_BS_Main.flow-meta.xml` | `feature/REQ-SAL-007-quote-discount` | {이름}        | 먼저 머지되는 쪽 기준으로 다른 쪽이 develop 을 merge |

- 기준 설계: 직접 수정 없음 / 변경 요청 `docs/design/baseline/requests/REQ-SAL-001.md` n행 — PL 반영 (v1.3, `[CMN]` PR #) / 반영 전 n행
- 요구사항 목록: 이 PR 의 REQ 행만 수정 / 다른 행 수정 있음 (사유: )
- 알릴 사람: {이름 — 리뷰어 지정 또는 PR 코멘트 멘션}

## 체크리스트

공통 (G4)

- [ ] 커밋 메시지 형식 (`check-commits.js` 위반 0건)
- [ ] develop 최신 반영 (`git merge origin/develop` 후 테스트), 충돌 해결 시 다른 REQ 변경을 지우지 않음
- [ ] 설계서 §9 배포 대상과 변경 메타데이터 일치
- [ ] 기준 설계 직접 수정 없음 (있으면 PL 확인), 변경 요청은 기준 설계에 반영됨
- [ ] 다른 REQ 영향이 있으면 해당 담당 확인 (리뷰어 또는 코멘트)
- [ ] 변경 클래스별 커버리지 85% 이상, 의미 있는 Assert
- [ ] sf-code-reviewer 필수 지적 0건 (결과 요약을 아래 "리뷰 결과"에)
- [ ] Code Analyzer High(2) 이상 0건 (CI `code-analyzer` 통과)
- [ ] 화면 문구 Custom Label, 하드코딩 Id·URL 없음

UAT 반영 (base = release, G5)

- [ ] SIT 종료 기준 충족 (`docs/test/status/<날짜>_SIT.md`)
- [ ] 미종료 치명·높음 결함 0건 또는 PM·고객 합의 근거
- [ ] UAT Org validate 성공 (Job ID: )

운영 반영 (base = main, G6)

- [ ] UAT 종료·고객 검수 승인 (근거: )
- [ ] 변경 이력서 `docs/release/<YYYY-MM-DD>_<org>.md`
- [ ] 운영 validate 성공, Quick Deploy 유효 기간(10일) 안 (Job ID: )
- [ ] 첫 오픈이면 Cutover 계획 `docs/release/cutover-<YYYY-MM-DD>.md` Go 판단
- [ ] security-audit 최근 결과 고위험 0건

## 테스트

<!-- 실행한 테스트와 결과. 수치는 실행 결과 그대로 -->

| 구분               | 결과                                      | 근거                      |
| ------------------ | ----------------------------------------- | ------------------------- |
| Apex 테스트        | 통과 n / 실패 0, 최저 클래스 커버리지 nn% | `sf apex run test` Run Id |
| LWC Jest           |                                           | `npm run test:unit`       |
| 시나리오 (SIT·UAT) |                                           | `docs/test/runs/…`        |

## 리뷰 결과

<!-- sf-code-reviewer 필수·권장 건수와 조치. 1인 개발이면 운영 배포 전 사내 다른 PL 확인 기록 -->
