# CLVS SLDS 2

Salesforce Cosmos 기준 화면 시안 디자인 시스템 — 커스텀 화면이 표준 Lightning 화면과 구별되지 않게 하는 규칙.

| 항목 | 값 |
| --- | --- |
| 기준 버전 | clvs-salesforce 0.21.0 |
| 디자인 시스템 | Salesforce Lightning Design System 2 (SLDS 2), 기본 테마 Salesforce Cosmos |
| 공식 자료 | lightningdesignsystem.com (Styling Hook Index·컴포넌트), Lightning Component Library (Base Component) |
| 토큰 값 출처 | SLDS Linter 메타데이터 `@salesforce-ux/metadata-slds` 0.1.6 의 SLDS 2(`sldsplus`) 값, 2026-11-20 확인 |
| 쓰는 곳 | Claude Code `/design`·`/clvs-salesforce:screen-design` 시안, `clvs-lwc-standards` §6 |

이 문서는 Salesforce 표준 디자인을 그대로 따르기 위한 규칙이다. 회사·고객사 고유의 브랜드 디자인을 정의하지 않는다. 고객사 브랜딩(로고·브랜드 색)은 Org 테마가 입히고, 커스텀 화면은 styling hook 으로 그 테마를 따라간다. 로고·아이콘 자산은 두지 않는다 (§5).

## 1. 목표

- 커스텀 화면이 같은 Org 의 표준 화면(Record Page, List View, 표준 모달)과 구별되지 않는다.
- 시안의 모든 요소가 Lightning Base Component 하나 또는 SLDS 유틸리티 클래스로 옮겨진다. 옮길 수 없는 요소는 시안에서 "커스텀" 으로 표시한다.
- Org 테마(Cosmos, 고객사 커스텀 테마), Dark mode, 밀도(Comfy/Compact)가 바뀌어도 화면이 같이 바뀐다.

## 2. 화면 틀 (Lightning Experience)

시안은 커스텀 컴포넌트만 그리지 않고, 놓일 자리의 표준 틀을 함께 그린다. 표준 영역은 회색 톤으로 단순하게 두고 커스텀 영역만 자세히 그린다.

| 위치 | 그릴 틀 | 커스텀 영역 폭 |
| --- | --- | --- |
| Record Page | 전역 헤더(검색), 앱 이름·탭 내비게이션 바, Highlights Panel(객체 아이콘·레코드 이름·주요 필드·버튼), Path(있으면), 본문 탭(세부 사항·관련 항목·활동) | 주 영역(약 2/3) 또는 오른쪽 영역(약 1/3) — brief 에 적힌 곳 |
| App Page / Home | 전역 헤더, 앱 내비게이션, 페이지 템플릿 영역(1·2·3 열) | 템플릿 영역 |
| Quick Action·LightningModal | 뒤의 Record Page 를 어둡게 덮은 모달 — 헤더(제목), 본문, 푸터(오른쪽 정렬: `취소`(neutral) · 주 동작(brand)) | 모달 크기 small / medium / large |
| Screen Flow | Flow 화면 틀 — 본문, 하단 내비게이션(`이전` · `다음`/`완료`), 진행 표시(있으면) | 화면 전체 |
| Utility Bar | 하단 유틸리티 바와 열린 패널 | 패널 |

- 커스텀 영역은 `lightning-card` 하나로 감싼다 (표준 Related List·섹션과 같은 카드 모양: 머리글 아이콘·제목·오른쪽 동작 버튼, 본문, 바닥글 "모두 보기").
- 데스크톱 1440px 폭을 기본으로 그린다. Salesforce 모바일 앱이 대상이면 모바일 artboard 를 따로 그린다.

## 3. 스타일 — SLDS 2 styling hook

색·간격·크기·모서리·그림자는 모두 SLDS 2 global styling hook(`--slds-g-*`) 값으로만 정한다. 이 시스템의 토큰 이름은 실제 hook 이름과 같다 (토큰 `slds-g-color-surface-container-1` = CSS `var(--slds-g-color-surface-container-1)`). 시안이 쓴 이름을 코드에서 그대로 쓴다. 공식 목록에 없는 이름은 만들지 않는다.

| 분류 | hook | 쓰는 곳 |
| --- | --- | --- |
| 색 — 바탕 | `surface-1·2·3` (페이지·영역), `surface-container-1·2·3` (카드·패널, 숫자가 클수록 진하게 구분), `surface-inverse-*`·`surface-container-inverse-*` (어두운 영역) | 페이지 바탕은 surface, 카드·컴포넌트 바탕은 surface-container-1 |
| 색 — 글자 | `on-surface-1` (가장 옅음: 보조 문구), `on-surface-2` (본문), `on-surface-3` (가장 진함: 제목·강조), `on-surface-inverse-*` | surface·surface-container 바탕 위 |
| 색 — 강조 | `accent-1·2·3` (링크·강조 글자), `accent-container-1·2·3` (주 동작 버튼·선택 상태 바탕: 기본·hover·진한), `on-accent-1` (그 위 글자), `border-accent-*` | 보통 Base Component 의 `variant="brand"` 가 처리 |
| 색 — 테두리 | `border-1` (구분선·입력), `border-2` (강한 테두리) | |
| 색 — 상태 | `error-*`·`warning-*`·`success-*`·`info-*` (글자), `*-container-*` (알림 바탕), `on-*` (그 위 글자), `border-error-*`·`border-success-*`, `disabled-*` | 오류·경고·완료·안내·비활성 |
| 간격 | `spacing-1`~`12` (4px 단위: 1=4px, 2=8px, 3=12px, 4=16px, 6=24px, 8=32px …), 밀도 반영 `spacing-var-*` | 여백·간격. 또는 유틸리티 클래스 `slds-m-*`·`slds-p-*` |
| 크기 | `sizing-1`~`16`, `sizing-border-1`~`4`, `sizing-content-*`·`sizing-heading-*` (글 폭) | 아이콘·테두리 두께·단락 폭 |
| 글꼴 | `font-size-base` (13px), `font-scale-neg-2`~`8` (10~48px), `font-weight-1`~`7` (100~700), `font-lineheight-*`, `font-family-base` (OS 시스템 글꼴) | 또는 `slds-text-heading_*`·`slds-text-body_*` |
| 모서리 | `radius-border-1`~`4` (4·8·12·20px), `radius-border-circle`, `radius-border-pill` | Cosmos 는 SLDS 1 보다 둥글다 (radius-border-2: 4px → 8px) |
| 그림자 | `shadow-1`~`4` | 떠 있는 요소(드롭다운·팝오버·모달). 카드에는 쓰지 않는다 |

규칙

- 색은 역할로 고른다 ("파란색" 이 아니라 "주 동작", "보조 글자"). 바탕과 글자는 같은 계열(surface 바탕 위 on-surface, accent-container 위 on-accent, error-container 위 on-error)로 짝지어 쓴다 — Dark mode 에서도 대비가 유지된다.
- global styling hook 에 새 값을 대입하지 않는다 (`:host { --slds-g-color-accent-1: … }` 금지). 읽어서 쓰기만 한다.
- 시안의 값은 이 시스템의 Cosmos 라이트 값을 쓴다. 시안에서 새 색(브랜드 색, 그라데이션)을 만들지 않는다.
- 레이아웃 값(폭 %, `auto`, 0)은 hook 이 필요 없다.
- 기존 SLDS 1 코드를 고칠 때는 `var(--slds-g-color-surface-container-1, var(--lwc-colorBackgroundAlt))` 처럼 SLDS 1 token 을 fallback 으로 둔다.

## 4. 컴포넌트 어휘

시안의 요소는 아래 Base Component 로 옮길 수 있는 모양으로 그린다. 같은 역할에 다른 모양을 새로 만들지 않는다.

| 화면 요소 | Base Component |
| --- | --- |
| 카드·섹션 | `lightning-card` |
| 레코드 입력·조회 폼 | `lightning-record-edit-form` + `lightning-input-field`, `lightning-record-view-form` + `lightning-output-field`, `lightning-record-form` |
| 입력 | `lightning-input`(text·number·date·checkbox·toggle·search), `lightning-combobox`, `lightning-textarea`, `lightning-radio-group`, `lightning-checkbox-group`, `lightning-dual-listbox`, `lightning-input-address`, `lightning-file-upload` |
| 표 | `lightning-datatable`(정렬·행 선택·인라인 편집·행 동작), 계층은 `lightning-tree-grid` |
| 버튼 | `lightning-button`(variant: brand=주 동작 1개, neutral=보조, destructive=삭제, base=링크형), `lightning-button-group`, `lightning-button-icon`, `lightning-button-menu` |
| 단계·진행 | `lightning-progress-indicator`(type: base=위저드 단계, path=Path 모양), `lightning-progress-bar` |
| 탭·접기 | `lightning-tabset`(default·scoped·vertical), `lightning-accordion` |
| 모달 | `LightningModal` (`lightning/modal`: header·body·footer) |
| 알림 | 토스트(성공·오류·경고 — `c/ldsUtils`), 필드 오류(입력 아래 오류 글자, 컴포넌트 기본 동작), 페이지 수준 오류 `lightning-messages` |
| 상태 표시 | `lightning-badge`, `lightning-pill`, `lightning-helptext`, `lightning-avatar` |
| 값 표시 | `lightning-formatted-number`(통화·%), `lightning-formatted-date-time`, `lightning-formatted-email`·`-phone`·`-url`, `lightning-formatted-rich-text` |
| 로딩 | `lightning-spinner` (카드 안 또는 버튼 비활성) |
| 내비게이션 | `lightning-vertical-navigation`, `lightning-breadcrumbs` |
| 레이아웃 | `lightning-layout` + `lightning-layout-item`, 유틸리티 `slds-grid`·`slds-col` |

- 한 화면의 brand 버튼은 하나다. 버튼 순서는 표준과 같이 오른쪽 끝이 주 동작이다.
- 데이터 없음은 카드 본문에 짧은 안내 문구와(필요하면) 새로 만들기 버튼만 둔다.

## 5. 문구·아이콘·데이터

- 문구는 한국어. 필드 Label 은 기준 설계 Label 그대로, 버튼은 Salesforce 한국어 표준 문구(`저장`, `취소`, `편집`, `새로 만들기`, `삭제`, `다음`, `이전`, `완료`)를 쓴다.
- 글꼴은 OS 시스템 글꼴이다 (`font-family-base`: macOS·iOS SF Pro, Windows Segoe UI, Chrome OS·Android Roboto). 시안의 한글은 같은 OS 의 한글 시스템 글꼴로 보인다. 웹폰트를 넣지 않는다.
- 날짜·숫자·통화 형식은 사용자 Locale 이 정한다 (시안은 한국 Locale 예: `2026. 11. 20.`, `₩1,200,000`).
- 아이콘은 SLDS 아이콘 이름으로 지정한다 (`standard:quotes`, `utility:approval`, `action:new` 등). 시안에서 아이콘 모양을 새로 그리거나 다른 아이콘 세트(Material, Font Awesome, 이모지)를 쓰지 않는다 — 단순한 자리표시 도형에 아이콘 이름을 붙인다. 이 시스템에는 아이콘·로고 파일이 없다.
- 데이터는 가상 값만 쓴다 (예: `(주)가나상사`, `홍길동`, `010-0000-0000`).

## 6. 하지 않는 것

- 새 색·그라데이션·브랜드 색, 임의 그림자·큰 모서리 반경, 웹폰트
- 마케팅 페이지 모양(히어로 이미지, 큰 일러스트, 카드 그리드 랜딩), Bootstrap·Material 모양
- 표준 컴포넌트와 같은 역할의 다른 모양(직접 그린 표·버튼·탭·토글)
- 고정 px 폭으로 오른쪽 1/3 영역을 넘치는 레이아웃
- 기준 설계에 없는 필드·Picklist 값, 실데이터, 운영 화면 캡쳐

## 7. 시안 확인 체크리스트

| # | 확인 |
| --- | --- |
| 1 | 놓일 자리의 표준 틀(§2)과 함께 그렸다 |
| 2 | 모든 요소가 §4 의 Base Component 로 옮겨진다. 아니면 "커스텀" 으로 표시했다 |
| 3 | 새 색·그라데이션·임의 그림자가 없다. 색은 이 시스템의 토큰(§3)이다 |
| 4 | 주 동작(brand) 버튼은 화면마다 하나, 오른쪽 끝 |
| 5 | 필드 Label·Picklist 값이 brief 의 기준 설계 값과 같다 |
| 6 | 상태 화면(로딩·데이터 없음·오류·읽기 전용) 중 brief 에 있는 것을 모두 그렸다 |
| 7 | 아이콘은 SLDS 아이콘 이름이 붙어 있다 |
| 8 | 가상 데이터만 있다 |

## 8. 이 디자인 시스템의 구성

| 파일 | 내용 |
| --- | --- |
| `project/README.md` | 이 문서. 플러그인 `skills/screen-design/references/slds2-design-system.md` 와 같은 내용 |
| `project/tokens.json` | SLDS 2 global styling hook 의 Cosmos 라이트 값 — 색 57, 간격 12, 모서리 6, 그림자 4, 크기 26, 글꼴 단계 11. 출처는 `meta.source`. 값이 비어 있는 hook 과 Dark mode 값은 넣지 않았다 (Dark mode 는 Org 가 정한다) |

- 회사 공통 하나만 둔다. 하네스 오너가 claude.ai 에서 기본(default)으로 표시하고 회사 조직에 공유한다. 각 프로젝트는 링크를 `docs/design/screens/README.md` "디자인 시스템" 행에 적는다.
- 이 문서가 바뀌면(플러그인 CHANGELOG) 하네스 오너가 이 README 를 같은 내용으로 고친다. 토큰 값은 SLDS 가 바뀌었을 때 같은 출처로 다시 확인한다.
