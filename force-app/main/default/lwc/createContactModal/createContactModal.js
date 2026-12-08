import { LightningElement, api } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import createContact from "@salesforce/apex/Ctr_ContactManagement.createContact";

/* 사용자 정의 라벨 */
import buttonCancel from "@salesforce/label/c.Button_Cancel";
import buttonSave from "@salesforce/label/c.Button_Save";

/**
 * 고객담당자 생성 모달 컴포넌트
 * 재사용 가능한 독립적인 모달 컴포넌트
 */
export default class CreateContactModal extends LightningElement {
  /* 사용자 정의 라벨 변수 */
  label = {
    buttonCancel,
    buttonSave
  };

  // 모달 표시 여부
  @api showModal = false;

  // 로딩 상태
  isLoading = false;

  // 입력 필드들
  lastName = "";
  englishName = "";
  contactAccountId = ""; // 모달 내부에서 사용하는 거래처 ID (상위 컴포넌트와 분리)
  email = "";
  phone = "";

  /**
   * 모달 열기 (부모 컴포넌트에서 호출)
   * @param {string} accountId - 기본 거래처 ID (옵션)
   */
  @api
  openModal(accountId) {
    console.log("accountId:", accountId);
    this.showModal = true;
    // 필드 초기화 전에 accountId 저장
    const defaultAccountId = accountId || "";
    this.resetFields();
    // 거래처 ID가 전달되면 기본값으로 설정 (resetFields() 이후에 설정)
    if (defaultAccountId) {
      this.contactAccountId = defaultAccountId;
    }
  }

  /**
   * 모달 닫기
   */
  handleClose() {
    this.showModal = false;
    this.resetFields();
    this.dispatchEvent(new CustomEvent("close"));
  }

  /**
   * 입력 필드 초기화
   */
  resetFields() {
    this.lastName = "";
    this.englishName = "";
    this.contactAccountId = "";
    this.email = "";
    this.phone = "";
  }

  /**
   * 이름(성) 변경 이벤트 처리
   */
  handleLastNameChange(event) {
    this.lastName = event.detail.value;
  }

  /**
   * 영문이름 변경 이벤트 처리
   */
  handleEnglishNameChange(event) {
    this.englishName = event.detail.value;
  }

  /**
   * 거래처 변경 이벤트 처리
   */
  handleAccountChange(event) {
    this.contactAccountId = event.detail.recordId;
  }

  /**
   * 이메일 변경 이벤트 처리
   */
  handleEmailChange(event) {
    this.email = event.detail.value;
  }

  /**
   * 휴대전화번호 변경 이벤트 처리
   */
  handlePhoneChange(event) {
    this.phone = event.detail.value;
  }

  /**
   * 연락처 생성
   */
  async handleSave() {
    try {
      // 필수 필드 검증
      if (!this.lastName || !this.contactAccountId) {
        this.showToast("오류", "이름과 거래처는 필수 입력 항목입니다.", "error");
        return;
      }

      this.isLoading = true;

      // 연락처 생성 데이터 구성
      const contactData = {
        lastName: this.lastName,
        englishName: this.englishName,
        accountId: this.contactAccountId,
        email: this.email,
        phone: this.phone
      };

      console.log("연락처 생성 데이터:", contactData);

      // Apex 메서드 호출하여 연락처 생성
      const contactId = await createContact({ contactData: contactData });

      this.showToast("성공", "고객담당자가 성공적으로 생성되었습니다.", "success");

      // 생성된 연락처 ID와 거래처 ID를 부모 컴포넌트에 전달
      this.dispatchEvent(
        new CustomEvent("contactcreated", {
          detail: {
            contactId: contactId,
            accountId: this.contactAccountId // 생성된 Contact의 AccountId 전달
          }
        })
      );

      // 모달 닫기
      this.handleClose();
    } catch (error) {
      console.error("연락처 생성 중 오류:", error);
      this.showToast("오류", "연락처 생성 중 오류가 발생했습니다: " + (error.body?.message || error.message), "error");
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * Toast 메시지 표시 헬퍼 메서드
   * @param {string} title - Toast 제목
   * @param {string} message - Toast 메시지 내용
   * @param {string} variant - Toast 타입 (success, warning, error, info)
   */
  showToast(title, message, variant) {
    const event = new ShowToastEvent({
      title: title,
      message: message,
      variant: variant
    });
    this.dispatchEvent(event);
  }
}