import { LightningElement, api, wire } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { getObjectInfo, getPicklistValues } from "lightning/uiObjectInfoApi";

import getItemSearch from "@salesforce/apex/Ctr_ItemVerify.getItemSearch";
import refreshAccessToken from "@salesforce/apex/Ctr_GetAccessToken.refreshAccessTokenViaLwc";
import updateCaseItemFields from "@salesforce/apex/Lwc_Case.updateCaseItemFields";

import CASE_OBJECT from "@salesforce/schema/Case";
import SALE_ITEM_GROUP_FIELD from "@salesforce/schema/Case.Sale_Item_Group__c";

export default class QuickActionItemSearch extends LightningElement {
  @api recordId;

  isLoading = false;
  itemSearchCode = "";
  itemSearchResult = [];
  selectedRow = null;
  selectedItemRowIds = [];
  isItemResultValid = false;
  itemSearchAttempted = false;
  itemGroupOptions = [];

  @wire(getObjectInfo, { objectApiName: CASE_OBJECT })
  caseObjectInfo;

  get _defaultRecordTypeId() {
    return this.caseObjectInfo?.data?.defaultRecordTypeId;
  }

  @wire(getPicklistValues, {
    recordTypeId: "$_defaultRecordTypeId",
    fieldApiName: SALE_ITEM_GROUP_FIELD
  })
  wiredItemGroupOptions({ data }) {
    if (data) this.itemGroupOptions = data.values;
  }

  handleItemSearchCodeChange(event) {
    this.itemSearchCode = event.target.value;
  }

  async handleSearch() {
    if (!this.itemSearchCode || this.itemSearchCode.trim() === "") {
      this.showToast("경고", "품목코드를 입력해주세요.", "warning");
      return;
    }

    this.selectedRow = null;
    this.selectedItemRowIds = [];

    try {
      this.isLoading = true;

      const result = await getItemSearch({
        coCd: "1000",
        searchType: "I",
        itemCd: this.itemSearchCode.trim()
      });

      if (result && result.status === "401") {
        await refreshAccessToken();
        this.showToast(
          "오류",
          "인증오류입니다. 다시 한번 시도해주세요.",
          "warning"
        );
        this.itemSearchResult = [];
        this.isItemResultValid = false;
        this.itemSearchAttempted = true;
        return;
      }

      if (result && result.success === true && result.data) {
        this.itemSearchResult = result.data.map((item, index) => ({
          id: String(index + 1),
          itemCd: item.ItemCd || "",
          itemNm: item.ItemNm || "",
          saleItemGroup: item.SaleItemGroup || ""
        }));
        this.isItemResultValid = this.itemSearchResult.length > 0;
      } else {
        this.itemSearchResult = [];
        this.isItemResultValid = false;
        if (result && result.message) {
          this.showToast("오류", result.message, "error");
        }
      }
      this.itemSearchAttempted = true;
    } catch (error) {
      this.itemSearchResult = [];
      this.isItemResultValid = false;
      this.itemSearchAttempted = true;
      const msg =
        error?.body?.message ||
        error?.message ||
        "품목코드 조회 중 오류가 발생했습니다.";
      this.showToast("오류", msg, "error");
    } finally {
      this.isLoading = false;
    }
  }

  handleItemRowSelection(event) {
    const rows = event.detail.selectedRows;
    if (rows?.length > 0) {
      this.selectedRow = rows[0];
      this.selectedItemRowIds = rows.map((r) => r.id);
    } else {
      this.selectedRow = null;
      this.selectedItemRowIds = [];
    }
  }

  async handleItemApply() {
    if (!this.selectedRow) {
      this.showToast("경고", "품목을 선택해주세요.", "warning");
      return;
    }

    const saleItemGroupRaw = this.selectedRow.saleItemGroup || "";
    const saleItemGroupOpt = this.itemGroupOptions.find(
      (o) => o.value === saleItemGroupRaw || o.label === saleItemGroupRaw
    );
    const saleItemGroup = saleItemGroupOpt?.value ?? saleItemGroupRaw;

    this.isLoading = true;
    try {
      await updateCaseItemFields({
        caseId: this.recordId,
        itemCd: this.selectedRow.itemCd,
        itemNm: this.selectedRow.itemNm,
        saleItemGroup: saleItemGroup || null
      });
      this.showToast("성공", "품목 정보가 저장되었습니다.", "success");
      this.dispatchEvent(
        new CustomEvent("closemodal", { bubbles: true, composed: true })
      );
    } catch (error) {
      console.error("updateRecord error:", JSON.stringify(error));
      const fieldErrors = error?.body?.output?.fieldErrors;
      let msg;
      if (fieldErrors) {
        msg = Object.values(fieldErrors)
          .flat()
          .map((e) => e.message)
          .join(", ");
      } else {
        msg =
          error?.body?.message ||
          error?.message ||
          "저장 중 오류가 발생했습니다.";
      }
      this.showToast("오류", msg, "error");
    } finally {
      this.isLoading = false;
    }
  }

  handleCancel() {
    this.dispatchEvent(
      new CustomEvent("closemodal", { bubbles: true, composed: true })
    );
  }

  showToast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }

  get itemTableColumns() {
    return [
      { label: "품목코드", fieldName: "itemCd", type: "text" },
      { label: "품목명", fieldName: "itemNm", type: "text" },
      { label: "영업품목", fieldName: "saleItemGroup", type: "text" }
    ];
  }

  get itemSearchResultCount() {
    return this.itemSearchResult.length;
  }

  get isItemApplyDisabled() {
    return !this.selectedRow;
  }
}
