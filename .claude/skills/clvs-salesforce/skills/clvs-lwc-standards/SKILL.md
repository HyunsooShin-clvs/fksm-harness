---
name: clvs-lwc-standards
description: CLVS Lightning Web Component 표준. LWC 컴포넌트(html/js/css/meta.xml)와 LWC용 Apex Controller, Jest 테스트를 작성하거나 수정·리뷰할 때 적용한다. 오류 처리는 CLVS Core c/ldsUtils 와 ControllerErrorHandler 를 쓴다. 화면 모양은 Salesforce 표준(SLDS 2, Base Component·styling hook)을 따르고, 화면 시안 기록(docs/design/screens/)이 있으면 그 컴포넌트 분해대로 만든다.
user-invocable: false
paths:
  - "**/lwc/**"
  - "**/classes/**/*Controller.cls"
---

# CLVS LWC 표준

고객사 프로젝트 규칙이 있으면 그것이 우선한다. 화면 요소는 Lightning Base Components와 SLDS 유틸리티 클래스를 먼저 쓰고, 접근성(입력 요소의 `label`, 아이콘의 `alternative-text`, 키보드로 조작 가능)을 지킨다. 화면 모양의 기준은 §6(SLDS 2)이다.

## 1. 먼저 검토할 것

1. 표준 컴포넌트/Dynamic Forms/Record Page 구성으로 되는가?
2. 데이터 접근은 **LDS 우선**: `lightning-record-form`, `getRecord`, `updateRecord` → Apex는 LDS로 안 될 때만.
3. 화면 시안 기록 `docs/design/screens/<REQ-ID>/README.md` 가 있는가? 상태가 `결정` 이면 §5 컴포넌트 분해와 기능 설계서 §4.1 대로 만든다 (§6.1).

## 2. 구조와 명명

- 폴더/컴포넌트명: camelCase (`quoteApprovalPanel`), 화면에서는 kebab-case (`<c-quote-approval-panel>`).
- 컴포넌트 하나는 책임 하나. 300줄을 넘으면 하위 컴포넌트로 분리한다.
- 부모→자식은 `@api` 속성, 자식→부모는 `CustomEvent`(이름은 소문자, 예: `approvalsubmit`). 형제 간 통신은 Lightning Message Service.
- 화면 문구(한국어)는 Custom Label로 import 한다. JS/HTML에 한글 문구를 하드코딩하지 않는다.

## 3. Apex 호출

- 조회는 `@AuraEnabled(cacheable=true)` + `@wire`, 변경은 imperative 호출 후 `refreshApex`/`notifyRecordUpdateAvailable`.
- Controller는 `with sharing`, 사용자 조회는 `WITH USER_MODE`, 파라미터 검증 필수.
- Controller에는 입출력 변환만 두고 로직은 Service 클래스로 위임한다.
- `@AuraEnabled` 메서드는 예외를 CLVS Core `ControllerErrorHandler` 로 바꿔 던진다. 업무 오류(`BusinessException`)와 Validation Rule 메시지는 그대로 보이고, 그 밖의 예외는 `Logger.error` 로 남긴 뒤 공통 문구(`Core_UnexpectedError`)만 보인다.

```apex
@AuraEnabled
public static void submit(Id quoteId) {
    try {
        QuoteService.submit(new Set<Id>{ quoteId });
    } catch (Exception e) {
        throw ControllerErrorHandler.toAuraException('QuoteApprovalController.submit', e);
    }
}
```

## 4. 오류 처리와 UX

- 모든 Apex 호출은 `try/catch` 또는 `.catch()` 로 처리한다. 메시지 추출과 토스트는 CLVS Core `c/ldsUtils` 를 쓴다.
  - `reduceErrors(error)` — LDS(UI API)·Apex·JS 오류에서 메시지 배열을 꺼낸다 (`lightning-messages` 대신 화면에 직접 보여줄 때)
  - `showErrorToast(this, error[, title])` — 오류 토스트(sticky). 메시지를 못 꺼내면 공통 문구
  - `showSuccessToast(this, message[, title])` — 완료 토스트. `message` 는 Custom Label
- 로딩 중에는 `lightning-spinner`, 버튼 중복 클릭 방지(disabled).

```js
import { showErrorToast, showSuccessToast } from 'c/ldsUtils';
import submit from '@salesforce/apex/QuoteApprovalController.submit';
import LABEL_SUBMITTED from '@salesforce/label/c.Quote_Submitted';

async handleSubmit() {
    this.isSaving = true;
    try {
        await submit({ quoteId: this.recordId });
        showSuccessToast(this, LABEL_SUBMITTED);
    } catch (error) {
        showErrorToast(this, error);
    } finally {
        this.isSaving = false;
    }
}
```

- 프로젝트에 `c/ldsUtils` 나 `ControllerErrorHandler` 가 없으면 비슷한 유틸을 새로 만들지 않는다. PL에게 `/clvs-salesforce:core-setup 설치 lwc-utils error-handling` 실행을 요청한다. Core 파일은 프로젝트에서 고치지 않는다.

## 5. 테스트와 품질

- 업무 로직이 있는 컴포넌트는 Jest 테스트 필수: `npm run test:unit -- <componentName>`. Apex·`c/ldsUtils` 는 `jest.mock` 으로 대체하고, 토스트는 `dispatchEvent` 로 나간 이벤트의 `type`(`lightning__showtoast`)과 `detail` 을 확인한다.
- 린트: `npm run lint`, 포맷: `npm run prettier`
- SLDS: `npx @salesforce-ux/slds-linter lint <컴포넌트 폴더>` (§6.3). `deploy-check` 가 변경된 LWC 에 대해 실행한다.
- `console.log` 는 커밋 전에 제거한다.

## 6. 화면 디자인 (SLDS 2)

목표는 커스텀 화면이 같은 Org 의 표준 화면과 구별되지 않는 것이다. 기준은 SLDS 2(기본 테마 Salesforce Cosmos)이고, 상세 규칙은 플러그인 `skills/screen-design/references/slds2-design-system.md` 다. Org 가 아직 SLDS 1 테마여도 같은 코드로 쓴다 — SLDS 2 hook 에 SLDS 1 값을 fallback 으로 두면 두 테마에서 모두 맞게 보인다.

### 6.1 시안에서 코드로

- 시안 기록이 `결정` 이면 §5 컴포넌트 분해의 구현·데이터·이벤트 열대로 만든다. 다르게 해야 하면 이유를 사용자에게 알리고 시안 기록 "확인 필요" 에 남기도록 안내한다.
- Design artifact(시안)의 HTML·CSS 를 복사하지 않는다. 시안은 모양과 흐름을 정하는 입력이고, 코드는 Base Component 로 새로 쓴다.
- 시안 기록 §2 "표준과 다른 점" 에 없는 커스텀 CSS 를 새로 만들지 않는다.
- 시안의 문구는 Custom Label 후보 표대로 Label 로 만든다.
- 시안 기록이 없는 커스텀 화면이 복잡하면(입력 단계가 여럿, 표와 폼이 함께, 모달 흐름) 개발 전에 `/clvs-salesforce:screen-design <REQ-ID>` 를 권한다. 강제하지 않는다.

### 6.2 마크업

- Base Component 를 먼저 쓴다. SLDS blueprint 마크업(`class="slds-card"`, `slds-button`, `slds-table`, `slds-modal` 등)을 직접 짜지 않는다 — Base Component 는 Org 테마·SLDS 2·접근성을 따라간다.
- 레이아웃은 `lightning-layout`/`lightning-layout-item` 또는 SLDS 유틸리티 클래스(`slds-grid`, `slds-col`, `slds-m-*`, `slds-p-*`, `slds-text-heading_*`, `slds-text-color_weak` 등)로 한다.
- 버튼: 화면마다 brand 는 하나, 순서는 오른쪽 끝이 주 동작. 삭제는 `destructive`.
- 아이콘은 SLDS 아이콘(`lightning-icon icon-name="standard:quotes"`)만 쓰고 이미지·외부 아이콘 세트를 넣지 않는다.
- 인라인 `style` 로 색·크기를 주지 않는다.

### 6.3 CSS

CSS 파일은 레이아웃과, Base Component 로 그릴 수 없는 요소(시안 기록 §2)에만 쓴다.

- 색·간격·글꼴·모서리·그림자는 SLDS 2 global styling hook(`--slds-g-*`)으로만 정한다. 고정 값(`#0176d3`, `rgb()`, `14px`, `8px` 모서리)을 쓰지 않는다. 바탕·글자는 짝으로 쓴다 (`--slds-g-color-surface-container-1` 위에 `--slds-g-color-on-surface-1`) — Dark mode 대비가 유지된다.
- SLDS 1 design token(`--lwc-*`)은 단독으로 쓰지 않는다. 기존 코드를 고칠 때는 SLDS 2 hook 을 앞에 두고 token 을 fallback 으로 둔다.

```css
.summary {
    background: var(--slds-g-color-surface-container-1, var(--lwc-colorBackgroundAlt));
    color: var(--slds-g-color-on-surface-1);
    padding: var(--slds-g-spacing-4);
    border-radius: var(--slds-g-radius-border-2);
}
```

- `.slds-*` 클래스를 덮어쓰지 않는다 (`.slds-card__header { … }`). Base Component 모양을 바꿔야 하면 공식 component styling hook(`--slds-c-*`)만, 시안 기록 §2 근거가 있을 때 쓴다.
- `!important` 를 쓰지 않는다.
- 레이아웃 값(폭 %, `auto`, 0, `max-height` 같은 영역 크기)은 hook 이 필요 없다.
- `check-lwc-edit` hook 이 저장 직후 위 항목을 "확인 권장" 으로 알리고, 정식 검사는 SLDS Linter 다 (`npx @salesforce-ux/slds-linter lint <폴더>`, 자동 수정은 `--fix` — 수정 결과를 사람이 확인한다).
