# AS-IS 산출물 — FKSM 기존 구축분

하네스 도입 전에 구축한 FKSM Salesforce 의 최종 산출물이다. 요구사항 정의서는 만들지 않았다. 운영 Org 소스를 근거로, 하네스 기준 설계·인터페이스 정의서 양식에 맞춰 거꾸로 작성했다.

| 항목      | 내용                                                                                                                      |
| --------- | ------------------------------------------------------------------------------------------------------------------------- |
| 기준      | 운영 Org(fksm-harness-prod) 소스 retrieve 2026-12-08, 커밋 `28db868` (`force-app/main/default/`)                          |
| 범위      | 고객사 메타데이터 전체. 연동은 FKSM ERP 만 (리멤버·CLVS Remember 연동 제외)                                               |
| 버전·상태 | v0.1 (2026-12-09), 객체·필드 정의서만 v0.2 (2026-12-10, 표준 객체·필드 Label·유형·길이 보강) · Claude 초안 — PL 검토 필요 |
| 브랜치    | `cmn/asis-deliverables`                                                                                                   |

## 1. 산출물

| #   | 산출물           | 원본 (md)                                | 양식 (하네스)                          | 작성 방법                        | 제출본 (xlsx)                                      |
| --- | ---------------- | ---------------------------------------- | -------------------------------------- | -------------------------------- | -------------------------------------------------- |
| 1   | 객체 정의서      | `01_객체정의서.md`                       | 기준 설계 `README.md` §1 객체 목록·ERD | 스크립트 생성                    | `deliverables/FKSM_객체정의서_AS-IS_v0.2.xlsx`     |
| 2   | 필드 정의서      | `02_필드정의서.md`                       | 기준 설계 `data-model.md`              | 스크립트 생성                    | `deliverables/FKSM_필드정의서_AS-IS_v0.2.xlsx`     |
| 3   | 자동화 정의서    | `03_자동화정의서.md`                     | 기준 설계 `automation.md`              | 코드를 읽고 작성 (Claude)        | `deliverables/FKSM_자동화정의서_AS-IS_v0.1.xlsx`   |
| 4   | 권한·공유 정의서 | `04_권한공유정의서.md`                   | 기준 설계 `security.md`                | 스크립트 생성                    | `deliverables/FKSM_권한공유정의서_AS-IS_v0.1.xlsx` |
| 5   | 프로그램 목록    | `05_프로그램목록.md`                     | (하네스 양식 없음 — 기준 설계 표 형식) | 스크립트 생성 + 클래스 설명 보정 | `deliverables/FKSM_프로그램목록_AS-IS_v0.1.xlsx`   |
| 6   | 연동개발명세서   | `../design/interfaces/IF-ERP-001~018.md` | design-doc 인터페이스 정의서           | 코드를 읽고 작성 (Claude)        | `deliverables/FKSM_연동개발명세서_AS-IS_v0.1.xlsx` |

- 표의 `출처 REQ` 는 `AS-IS`, `상태` 는 `운영` 이다 (꺼진 Validation Rule·Record Type·Flow 는 `비활성` 등 실제 상태).
- 인터페이스 목록의 원장은 `03_자동화정의서.md` §5 다. IF-ID 중 `IF-ERP-001`~`005` 는 기준 설계·ADR 에서 이미 쓰던 번호를 그대로 썼고, 나머지는 006 부터 매겼다.
- 연동 정의서는 이 폴더가 아니라 하네스 위치(`docs/design/interfaces/`)에 둔다. 앞으로 개선 REQ 가 연동을 바꾸면 `/clvs-salesforce:design-doc 인터페이스 <IF-ID>` 로 같은 파일을 고쳐 버전을 올린다.

## 2. 다시 만들기

```bash
python scripts/asis/fetch_std_fields.py --target-org fksm-harness-uat  # 표준 객체·필드 Label·유형 (비운영 describe → std_fields.json)
python scripts/asis/build_asis_docs.py      # 01·02·04·05 md 생성 (소스 → md)
python scripts/asis/build_asis_xlsx.py v0.2 # md → xlsx (03·연동 정의서 포함). 바뀌지 않은 산출물의 새 버전 파일은 지운다
```

- 01·02·04·05 md 는 생성물이다. 직접 고치지 말고 소스를 다시 retrieve 하거나 스크립트(`CLASS_DESC_OVERRIDES` 등)를 고친 뒤 다시 실행한다.
- 03 과 연동 정의서는 사람이 관리하는 문서다. 고친 뒤 xlsx 만 다시 만든다.
- xlsx 는 제출본이다. xlsx 를 직접 고치면 다음 생성 때 사라진다.

## 3. 한계 — 소스로 알 수 없는 것

| 항목                                 | 이유                                                                                                                                                                                                 | 채우는 방법                                                                                  |
| ------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| 표준 필드 `Event.Attendees` 1개      | 소스에는 있지만 describe·Tooling FieldDefinition 어디에도 정의가 없음 (레이아웃 전용 항목으로 보임). 나머지 365개는 v0.2 에서 채움 — 시스템 관리자 Profile 에 FLS 가 꺼진 55개는 Tooling API 로 받음 | Setup > 객체 관리자 > 이벤트 에서 사람이 확인. 필드정의서에서 "(표준 · 확인 필요)" 로 찾는다 |
| Profile·Role·Permission Set Group    | retrieve 범위 밖                                                                                                                                                                                     | `manifest/package.xml` 에 추가해 비운영 Org 에서 retrieve, 또는 `docs/security/` 점검 결과   |
| Record Type 별 Page Layout 할당      | Profile 에 있음                                                                                                                                                                                      | Profile retrieve 후 스크립트 보강                                                            |
| Apex 클래스 접근 (Inbound REST 포함) | Permission Set 에 클래스 접근이 없음 → Profile 로 준 것으로 보임                                                                                                                                     | Profile retrieve                                                                             |
| 레코드 건수                          | 레코드를 조회하지 않음                                                                                                                                                                               | 비운영 Org `SELECT COUNT()`                                                                  |
| 스케줄 등록 상태 (CronTrigger)       | Org 런타임 정보                                                                                                                                                                                      | Setup > 예약된 작업                                                                          |
| ERP 쪽 필드 유형·길이, 호출 건수     | 상대 시스템 정보                                                                                                                                                                                     | ERP 담당과 확인 (각 정의서 §10)                                                              |

## 4. 검토 순서 (제안)

1. PL 이 03 자동화 정의서와 연동 정의서의 `확인 필요`·현행 위험 항목을 검토한다.
2. ERP 담당과 연동 정의서 §4 상대 필드 유형·길이, §6 건수를 맞춘다.
3. 검토가 끝나면 버전을 v1.0 으로 올려 xlsx 를 다시 만든다 (`build_asis_xlsx.py v1.0`).
