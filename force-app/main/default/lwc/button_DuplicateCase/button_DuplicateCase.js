import { LightningElement, api } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import CreateCaseModal from "c/createCaseModal";

export default class Button_DuplicateCase extends NavigationMixin(
  LightningElement
) {
  @api recordId;

  @api async invoke() {
    const newRecordId = await CreateCaseModal.open({
      size: "large",
      label: "Repair/AS 복제",
      sourceRecordId: this.recordId
    });
    if (newRecordId) {
      this[NavigationMixin.Navigate]({
        type: "standard__recordPage",
        attributes: { recordId: newRecordId, actionName: "view" }
      });
    }
  }
}
