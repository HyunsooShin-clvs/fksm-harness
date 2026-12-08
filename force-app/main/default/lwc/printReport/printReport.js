import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { CloseActionScreenEvent } from 'lightning/actions';
import { loadStyle } from "lightning/platformResourceLoader";
import FileUpload from "@salesforce/resourceUrl/FileUpload";
import { CurrentPageReference } from 'lightning/navigation';

import buttonClose from "@salesforce/label/c.Button_Close";

export default class PrintReport extends LightningElement {

    label = {
        buttonClose
    };

    styleEl;

    pdfUrl = "";

    wireRecordId;
    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            console.log('currentPageReference ', currentPageReference);
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    connectedCallback() {
        // CSS 호출
        loadStyle(this, FileUpload)
          .then(() => {
            console.log("CSS 로드 성공");
            this.styleEl = [...this.template.querySelectorAll("link")].find((l) => l.href.includes(FileUpload));
          })
          .catch((error) => {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: "관리자에게 문의하세요." + JSON.stringify(error),
                    variant: 'error'
                })
            );
          });
        console.log('----recordId = ' + this.wireRecordId);
        const pdfVf = `/apex/PrintReportPdf?id=${this.wireRecordId}`;
        this.pdfUrl = pdfVf;
    }

    disconnectedCallback() {
        // loadStyle CSS 제거
        if (this.styleEl) {
            this.styleEl.remove();
        }
    }

    cancelPDF() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}