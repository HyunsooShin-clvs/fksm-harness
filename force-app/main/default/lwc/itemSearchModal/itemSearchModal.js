import LightningModal from "lightning/modal";
import { api } from "lwc";

export default class ItemSearchModal extends LightningModal {
  @api recordId;

  handleClose() {
    this.close();
  }
}
