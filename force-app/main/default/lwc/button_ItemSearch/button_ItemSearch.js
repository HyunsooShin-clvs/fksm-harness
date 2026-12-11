import { LightningElement, api } from "lwc";
import ItemSearchModal from "c/itemSearchModal";

export default class Button_ItemSearch extends LightningElement {
  @api recordId;

  @api async invoke() {
    await ItemSearchModal.open({
      size: "medium",
      label: "품목 조회",
      recordId: this.recordId
    });
  }
}
