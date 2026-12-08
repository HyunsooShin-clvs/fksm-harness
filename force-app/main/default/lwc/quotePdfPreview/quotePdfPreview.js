import { LightningElement, api, track } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { NavigationMixin } from "lightning/navigation";
import { loadStyle } from "lightning/platformResourceLoader";
import FileUpload from "@salesforce/resourceUrl/FileUpload";
import renderAndSavePdf from "@salesforce/apex/Ctr_QuotePdfAttachment.renderAndSavePdf";
import getQuoteLineItemsCount from "@salesforce/apex/Ctr_QuotePdfAttachment.getQuoteLineItemsCount";

/* 사용자 정의 라벨 */
import buttonClose from "@salesforce/label/c.Button_Close";
import buttonNext from "@salesforce/label/c.Button_Next";
import buttonPrevious from "@salesforce/label/c.Button_Previous";

/**
 * 견적서 PDF 미리보기 및 다운로드 컴포넌트
 * - 견적서 PDF를 미리보기로 표시
 * - PDF 다운로드 기능 제공
 * - PDF를 Salesforce에 첨부파일로 저장
 */
export default class QuotePdfPreview extends NavigationMixin(LightningElement) {
  /* 사용자 정의 라벨 변수 */
  label = {
    buttonClose,
    buttonNext,
    buttonPrevious
  };

  /** 견적서 레코드 ID */
  _recordId;

  /** PDF URL (미리보기용) */
  @track pdfUrl = "";

  /** 로딩 상태 */
  @track isLoading = false;

  /** PDF 표시 여부 */
  @track showPdf = false;

  /** 옵션 선택 화면 표시 여부 */
  @track showOptionSelection = true;

  /** 선택된 PDF 옵션 (제품상세 출력 옵션) */
  @track selectedOption = "option1";

  /** 선택된 품목명 출력 옵션 */
  @track selectedProductNameOption = "productNameOnly";

  /** 제품상세 출력 옵션 */
  @track productDetailOptions = [
    { label: "제품상세 출력 O", value: "option1" },
    { label: "제품상세 출력 O & 제품상세 단가/금액 출력 X", value: "option2" },
    { label: "제품상세 출력 X", value: "option3" }
  ];

  /** 품목명 출력 옵션 */
  @track productNameOptions = [
    { label: "품목명만 출력", value: "productNameOnly" },
    { label: "품목명 + 기타 정보 출력", value: "productNameWithDetails" }
  ];

  /** CSS 스타일 엘리먼트 참조 */
  styleEl;

  /** FileUpload 리소스 참조 */
  FileUpload;

  /**
   * 견적서 레코드 ID getter
   * @returns {string} 견적서 레코드 ID
   */
  @api
  get recordId() {
    return this._recordId;
  }

  /**
   * 견적서 레코드 ID setter
   * 레코드 ID가 설정되면 견적제품 개수 확인 후 옵션 선택 화면 표시
   * @param {string} value - 견적서 레코드 ID
   */
  set recordId(value) {
    this._recordId = value;
    if (value) {
      this.checkQuoteLineItems();
    }
  }

  /**
   * 컴포넌트 연결 시 실행되는 라이프사이클 메서드
   * - CSS 스타일 로드
   * - 디버그 로그 출력
   * - recordId가 있으면 견적제품 개수 확인
   */
  connectedCallback() {
    // CSS 호출
    loadStyle(this, FileUpload)
      .then(() => {
        console.log("CSS 로드 성공");
        this.styleEl = [...this.template.querySelectorAll("link")].find((l) => l.href.includes(FileUpload));
      })
      .catch((error) => {
        this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
      });
    console.log("connectedCallback === ");
    console.log("recordId === " + this.recordId);
    console.log("this.recordId === " + this.recordId);

    // recordId가 설정되어 있으면 견적제품 개수 확인
    if (this._recordId) {
      this.checkQuoteLineItems();
    }
  }

  /**
   * 견적제품 개수 확인 메서드
   * - 0개인 경우 토스트 표시 후 화면 닫기
   */
  async checkQuoteLineItems() {
    try {
      if (!this._recordId) {
        return;
      }

      this.isLoading = true;

      // 견적제품 개수 확인
      const itemCount = await getQuoteLineItemsCount({ quoteId: this._recordId });

      if (itemCount === 0) {
        this.showToast("알림", "견적제품이 없습니다. 견적제품을 먼저 생성해주세요.", "warning");
        // 토스트 표시 후 화면 닫기
        setTimeout(() => {
          this.handleClose();
        });
        return;
      }

      // 견적제품이 있으면 옵션 선택 화면 표시
      this.showOptionSelection = true;
      this.showPdf = false;
    } catch (error) {
      console.error("견적제품 개수 확인 중 오류:", error);
      this.showToast("오류", "견적제품 개수 확인 중 오류가 발생했습니다.", "error");
      // 오류 발생 시에도 화면 닫기
      setTimeout(() => {
        this.handleClose();
      }, 2000);
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 컴포넌트 연결 해제 시 실행되는 라이프사이클 메서드
   * - 로드된 CSS 스타일 정리
   */
  disconnectedCallback() {
    // loadStyle CSS 제거
    if (this.styleEl) {
      this.styleEl.remove();
    }
  }

  /**
   * 제품상세 옵션 변경 핸들러
   * @param {Event} event - 옵션 변경 이벤트
   */
  handleOptionChange(event) {
    this.selectedOption = event.detail.value;
    console.log("선택된 제품상세 옵션:", this.selectedOption);
  }

  /**
   * 품목명 옵션 변경 핸들러
   * @param {Event} event - 옵션 변경 이벤트
   */
  handleProductNameOptionChange(event) {
    this.selectedProductNameOption = event.detail.value;
    console.log("선택된 품목명 옵션:", this.selectedProductNameOption);
  }

  /**
   * 다음 버튼 클릭 핸들러
   * - 견적제품 개수 확인
   * - 선택된 옵션으로 PDF 미리보기 생성
   */
  async handleNext() {
    try {
      this.isLoading = true;

      // 견적제품 개수 확인
      const itemCount = await getQuoteLineItemsCount({ quoteId: this._recordId });

      if (itemCount === 0) {
        this.showToast("알림", "견적제품이 없습니다. 견적제품을 먼저 생성해주세요.", "warning");
        this.isLoading = false;
        return;
      }

      this.showOptionSelection = false;
      await this.generatePdfPreview();
    } catch (error) {
      console.error("다음 단계 진행 중 오류:", error);
      this.showToast("오류", "PDF 생성 중 오류가 발생했습니다.", "error");
      this.showOptionSelection = true;
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * PDF 미리보기 생성 메서드
   * - 로딩 상태 설정
   * - MakeQuotePdf 페이지 URL 생성 (옵션 파라미터 포함)
   * - PDF 표시 활성화
   */
  async generatePdfPreview() {
    console.log("generatePdfPreview === ");

    try {
      this.isLoading = true;
      this.showPdf = false;

      console.log("recordId === " + this._recordId);
      console.log("selectedOption === " + this.selectedOption);
      console.log("selectedProductNameOption === " + this.selectedProductNameOption);

      // PDF URL 생성 (옵션 파라미터 포함)
      const pdfUrl = `/apex/MakeQuotePdf?id=${this._recordId}&option=${this.selectedOption}&productNameOption=${this.selectedProductNameOption}`;
      this.pdfUrl = pdfUrl;
      this.showPdf = true;
    } catch (error) {
      console.error("PDF 생성 중 오류:", error);
      this.showToast("오류", "PDF 미리보기 생성 중 오류가 발생했습니다.", "error");
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 닫기 버튼 클릭 핸들러
   * - 견적서 상세 페이지로 네비게이션
   * - 500ms 딜레이 후 이동
   */
  handleClose() {
    this.isLoading = true;
    this[NavigationMixin.Navigate](
      {
        type: "standard__recordPage",
        attributes: {
          recordId: this.recordId,
          objectApiName: "Quote",
          actionName: "view"
        }
      },
      500
    );
  }

  /**
   * 이전 버튼 클릭 핸들러
   * - 옵션 선택 화면으로 이동
   */
  handlePrevious() {
    this.showOptionSelection = true;
    this.showPdf = false;
  }

  /**
   * 저장 버튼 클릭 핸들러
   * - PDF를 새 탭에서 열어서 브라우저에서 저장할 수 있도록 함
   * - 성공 토스트 메시지 표시
   */
  handleSave() {
    // PDF를 새 탭에서 열어서 저장할 수 있도록 함
    window.open(this.pdfUrl, "_blank");
    this.showToast("성공", "PDF가 새 탭에서 열렸습니다. 브라우저에서 저장하세요.", "success");
  }

  /**
   * 다운로드 버튼 클릭 핸들러
   * - Apex를 통해 PDF를 Base64로 변환
   * - 로컬 다운로드 실행
   * - Salesforce에 첨부파일로 저장
   * - 완료 후 닫기 처리
   */
  async handleDownload() {
    try {
      this.isLoading = true;

      // 1) 서버 측에서 직접 렌더링하여 파일 저장 (대용량 전송 방지)
      await renderAndSavePdf({
        quoteId: this._recordId,
        option: this.selectedOption,
        itemNameOption: this.selectedProductNameOption
      });

      this.showToast("성공", "견적서 PDF파일을 견적 > 파일에 저장했습니다. .", "success");
    } catch (error) {
      console.error("PDF 저장 중 오류:", error);
      this.showToast("오류", "PDF 저장 중 오류가 발생했습니다: " + error.message, "error");
    } finally {
      this.isLoading = false;
      this.handleClose();
    }
  }

  showToast(title, message, variant) {
    const evt = new ShowToastEvent({
      title: title,
      message: message,
      variant: variant
    });
    this.dispatchEvent(evt);
  }
}