import { createElement } from "lwc";
import CreateQuoteLineItemV2 from "c/createQuoteLineItemV2";
import { CurrentPageReference } from "lightning/navigation";
import getQuoteAccountOpportunityInfo from "@salesforce/apex/Ctr_CreateQuote.getQuoteAccountOpportunityInfo";
import getExistingQuoteLineItems from "@salesforce/apex/Ctr_CreateQuote.getExistingQuoteLineItems";
import getActivePricebookEntries from "@salesforce/apex/Ctr_CreateQuote.getActivePricebookEntries";
import getQuoteLineDetails from "@salesforce/apex/Ctr_QuoteLineDetail.getQuoteLineDetails";
import getListPrice from "@salesforce/apex/Ctr_GetListPrice.getListPrice";

jest.mock(
  "@salesforce/apex/Ctr_CreateQuote.saveQuoteLineItems",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_CreateQuote.getExistingQuoteLineItems",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_CreateQuote.getActivePricebookEntries",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_CreateQuote.getQuoteAccountOpportunityInfo",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_CreateQuote.searchAssetByItemNo",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_QuoteLineDetail.getQuoteLineDetails",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_QuoteLineDetail.saveQuoteLineDetails",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_GetListPrice.getListPrice",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_ItemVerify.getItemSearch",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_RepairSearch.getRepairSearch",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_RepairSearch.searchCaseByRepairReqNo",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/Ctr_GetAccessToken.refreshAccessTokenViaLwc",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const ROW_ID = "row-1";
// lightning/platformShowToastEvent 의 ShowToastEvent 이벤트 이름 (Jest stub 은 이름 상수를 내보내지 않는다)
const SHOW_TOAST = "lightning__showtoast";

/** 표준원가가 저장된 기존 견적제품 1행 (First_Fit 기회 — 단가정보 영역이 보인다) */
function mockExistingLine(priceInfo) {
  getQuoteAccountOpportunityInfo.mockResolvedValue({
    optyRecordTypeName: "First_Fit",
    currency: "KRW",
    coCd: "1000",
    useCustCustCd: "C001"
  });
  getActivePricebookEntries.mockResolvedValue([]);
  getQuoteLineDetails.mockResolvedValue([]);
  getExistingQuoteLineItems.mockResolvedValue([
    {
      Id: ROW_ID,
      salesforceId: "0QL000000000001AAA",
      order: 1,
      productCode: "P-001",
      quantity: "1",
      priceInfo
    }
  ]);
}

// 대기 중인 Promise 체인(모의 Apex 응답 포함)을 모두 처리한 뒤 진행한다
// eslint-disable-next-line @lwc/lwc/no-async-operation
const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

async function render() {
  const element = createElement("c-create-quote-line-item-v2", {
    is: CreateQuoteLineItemV2
  });
  document.body.appendChild(element);
  // 견적 사용자 버튼으로 연 경우 — URL 의 c__recordId 로 기존 견적제품을 불러온다
  CurrentPageReference.emit({ state: { c__recordId: "0Q0000000000001AAA" } });
  // loadExistingData 의 await 체인(Account → PricebookEntry → 견적제품 → 상세)
  await flushPromises();
  return element;
}

/** label 다음 span 값 — 표준원가 3개 항목 */
function stdCostTexts(element) {
  const result = {};
  element.shadowRoot.querySelectorAll(".price-info-item").forEach((item) => {
    const label = item.querySelector("label");
    const span = item.querySelector("span");
    if (label && span) {
      result[label.textContent.replace(/:$/, "")] = span.textContent;
    }
  });
  return {
    dir: result["c.QuoteLineItem_StdDirCost"],
    product: result["c.QuoteLineItem_StdProductCost"],
    date: result["c.QuoteLineItem_StdCostDate"]
  };
}

/** 단가정보 "조회" 버튼 (같은 행에 "필터 초기화" 버튼도 custom-btn 이다) */
function clickSearch(element) {
  const button = Array.from(
    element.shadowRoot.querySelectorAll(
      `button.custom-btn[data-row-id="${ROW_ID}"]`
    )
  ).find((btn) => btn.textContent.trim() === "조회");
  expect(button).toBeDefined();
  button.click();
}

describe("c-create-quote-line-item-v2 — REQ-SAL-002 표준원가", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("저장된 표준원가를 단가정보 영역에 표시한다", async () => {
    mockExistingLine({
      Std_Dir_Cost__c: "1234567.89",
      Std_Product_Cost__c: "2000",
      Std_Cost_Date__c: "2026-01-15"
    });

    const element = await render();

    expect(stdCostTexts(element)).toEqual({
      dir: "1,234,567",
      product: "2,000",
      date: "2026-01-15"
    });
  });

  it("표준원가 3항목은 'List Price (조회용)' 바로 다음에 이 순서로 있다", async () => {
    mockExistingLine({});

    const element = await render();

    const labels = Array.from(
      element.shadowRoot.querySelectorAll(".price-info-item label")
    ).map((label) => label.textContent);
    const start = labels.indexOf("List Price (조회용):");
    expect(start).toBeGreaterThanOrEqual(0);
    expect(labels.slice(start + 1, start + 4)).toEqual([
      "c.QuoteLineItem_StdDirCost:",
      "c.QuoteLineItem_StdProductCost:",
      "c.QuoteLineItem_StdCostDate:"
    ]);
  });

  it("단가조회 응답의 표준원가를 표시하고 경고를 띄우지 않는다", async () => {
    mockExistingLine({});
    getListPrice.mockResolvedValue({
      status: "200",
      ListPrice: "",
      RefLevel: "",
      StdDirCost: "1,500.25",
      StdProductCost: "3000",
      StdCostDate: "2026-02-01"
    });
    const element = await render();
    const toastHandler = jest.fn();
    element.addEventListener(SHOW_TOAST, toastHandler);

    clickSearch(element);
    await flushPromises();
    await flushPromises();

    expect(getListPrice).toHaveBeenCalledTimes(1);
    expect(stdCostTexts(element)).toEqual({
      dir: "1,500",
      product: "3,000",
      date: "2026-02-01"
    });
    const warnings = toastHandler.mock.calls.filter(
      ([event]) => event.detail.message === "c.QuoteLineItem_StdCostInvalid"
    );
    expect(warnings).toHaveLength(0);
  });

  it("형식이 틀린 항목만 비우고 경고 토스트를 한 번 띄운다", async () => {
    mockExistingLine({});
    getListPrice.mockResolvedValue({
      status: "200",
      ListPrice: "",
      RefLevel: "",
      StdDirCost: "abc",
      StdProductCost: "1,500",
      StdCostDate: "2026-02-30"
    });
    const element = await render();
    const toastHandler = jest.fn();
    element.addEventListener(SHOW_TOAST, toastHandler);

    clickSearch(element);
    await flushPromises();
    await flushPromises();

    expect(stdCostTexts(element)).toEqual({
      dir: "",
      product: "1,500",
      date: ""
    });
    const warnings = toastHandler.mock.calls.filter(
      ([event]) => event.detail.message === "c.QuoteLineItem_StdCostInvalid"
    );
    expect(warnings).toHaveLength(1);
    expect(warnings[0][0].detail.variant).toBe("warning");
    expect(warnings[0][0].detail.title).toBe(
      "c.QuoteLineItem_StdCostInvalidTitle"
    );
  });
});
