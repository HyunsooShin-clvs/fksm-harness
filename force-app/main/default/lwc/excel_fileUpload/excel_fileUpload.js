/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
*파일명: execel_fileUpload
*작성자: hsshin
*생성일자: 2025-08-29
*파일설명: excel 파일 업로드 - 파일 업로드 화면
*주요기능: excel 파일을 첨부하는 기능


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/

import { LightningElement, api, wire, track } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { loadScript } from 'lightning/platformResourceLoader';
import { loadStyle } from 'lightning/platformResourceLoader';
import Toast from 'lightning/toast';

import createPumpModel from '@salesforce/apex/Ctr_ExcelUpload.createPumpModel';
import createCommonModel from '@salesforce/apex/Ctr_ExcelUpload.createCommonModel';
import saveData from '@salesforce/apex/Ctr_ExcelUpload.saveData';
import uploadChunk from '@salesforce/apex/Ctr_ExcelUpload.uploadChunk';


import excelFileReader from '@salesforce/resourceUrl/ExcelReaderPlugin';
import FileUpload from '@salesforce/resourceUrl/FileUpload';

/* 사용자 정의 라벨 */
import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonClose from '@salesforce/label/c.Button_Close';
import buttonSave from '@salesforce/label/c.Button_Save';
import buttonNext from '@salesforce/label/c.Button_Next';
import buttonPrevious from '@salesforce/label/c.Button_Previous';
import buttonUpload from '@salesforce/label/c.Button_Upload';

let XLS = {};

const SHEET_INDEX = 0;
const SHEETNAME_PUMP = 'SFDC_UPLOAD_PUMP';
const SHEETNAME_COMMON = 'SFDC_UPLOAD_COMMON';
const CHUNK_SIZE = 750000;

export default class Excel_fileUpload extends NavigationMixin(LightningElement) {

    /* 사용자 정의 라벨 변수 */
    label = {
        buttonCancel,
        buttonClose,
        buttonSave,
        buttonNext,
        buttonPrevious,
        buttonUpload
    };

    @api recordId;

    picklistOptions = [];
    strAcceptedFormats = '.xlsx, .xlsm';        // 파일 업로드 지원 확장자
    strUploadFileName;                          // 업로드한 파일의 이름
    objExcelToJSON;                             // 엑셀 데이터를 JSON형식으로 변환
    base64Data;
    styleEl;
    @track type;

    @track isLoading = true;
    @track isUploadPage = true;
    @track isSavePage = false;
    
    @track columns = [];
    @track modelData = [];
    
    @wire(CurrentPageReference)
    setCurrentPageReference(currentPageReference) {
        if (currentPageReference) {
            const state = currentPageReference.state;
            const newRecordId = state.c__recordId;
            if (newRecordId !== this.recordId) {
                this.recordId = newRecordId;
            }
        }
    }

    connectedCallback() {
        
        // 라이브러리 호출
        Promise.all([loadScript(this, excelFileReader)])
            .then(() => {
                XLS = XLSX;
                this.isLoading = false;
            })
            .catch((error) => {
                Toast.show({
                    label: '오류',
                    message: '관리자에게 문의하세요. / ' + JSON.stringify(error),
                    mode: 'dismissible',
                    variant: 'error'
                });
                this.clear();
            });
        
        // CSS 호출
        loadStyle(this, FileUpload)
            .then(() => {
                this.styleEl = [...document.querySelectorAll('link')]
                    .find(l => l.href.includes(FileUpload));
            })
            .catch((error) => {
                Toast.show({
                    label: '오류',
                    message: '관리자에게 문의하세요. ' + JSON.stringify(error),
                    mode: 'dismissible',
                    variant: 'error'
                });
            });       
    }

    disconnectedCallback() {
        
        // loadStyle CSS 제거
        if (this.styleEl) {
            this.styleEl.remove();
        }
    }

    // 파일 업로드
    handleFileUpload(event) {
        this.isLoading = true;
        const uploadedFile = event.detail.files;
        if (uploadedFile.length && uploadedFile != '') {
            this.strUploadFileName = uploadedFile[0].name;
            this.handleProcessExcelFile(uploadedFile[0]);
        } else {
            Toast.show({
                label: '오류',
                message: '파일이 업로드되지 않았습니다. 다시 한번 시도하세요.',
                mode: 'dismissible',
                variant: 'error'
            });
        }
    }


    // 업로드된 파일의 데이터 가공
    handleProcessExcelFile(file) {
        
        // 엑셀파일 분석
        let objFileReader = new FileReader();
        objFileReader.onload = (event) => {
            
            try {
                let objFileData = event.target.result;
                let objFileWorkbook = XLS.read(objFileData, {
                    type: 'binary'
                });

                if (objFileWorkbook) {
                    // 1. 업로드 시트의 이름이 다를 경우
                    const sheetName = objFileWorkbook.SheetNames[SHEET_INDEX];
                    this.type = objFileWorkbook.SheetNames[SHEET_INDEX];
                    if (sheetName !== SHEETNAME_PUMP && sheetName !== SHEETNAME_COMMON) {
                        this.strUploadFileName = '';
                        this.isLoading = false;
                        Toast.show({
                            label: '오류',
                            message: '업로드 Sheet의 이름이 일치하지 않습니다(현재 시트명: ' + sheetName + '). 시트명은 ' + SHEETNAME_PUMP + ' 또는 ' + SHEETNAME_COMMON + ' 입니다.',
                            mode: 'dismissible',
                            variant: 'error'
                        });
                        return;
                    }

                    // 업로드된 파일을 Object형식의 JSON으로 변환
                    this.objExcelToJSON = XLS.utils.sheet_to_row_object_array(
                        objFileWorkbook.Sheets[sheetName]
                    );

                    this.objExcelToJSON.forEach(map => {
                        Object.keys(map).forEach(oldKey => {
                            // 공백 제거된 새로운 key
                            let newKey = oldKey.replace(/[\s\n\r]+/g, '');
                            if (newKey !== oldKey) {
                                map[newKey] = map[oldKey];  // 새 key에 value 할당
                                delete map[oldKey];         // 기존 key 삭제
                            }
                        });
                    });

                    // 2. 업로드된 파일의 첫 시트에 데이터가 없는 경우
                    if (this.objExcelToJSON.length === 0) {
                        this.strUploadFileName = '';
                        this.isLoading = false;
                        Toast.show({
                            label: '오류',
                            message: '업로드한 파일에 데이터가 없습니다.',
                            mode: 'dismissible',
                            variant: 'error'
                        });
                        return;
                    } 
                    
                    // 4. 제품 목록 생성
                    if (sheetName === SHEETNAME_PUMP) {
                        createPumpModel({ data : this.objExcelToJSON })
                            .then((data) => {
                                if (data.length > 0) {
                                    this.modelData = data;
                                
                                    // 데이터테이블 Column 구성
                                    this.columns = [
                                        { label: '품목', fieldName: 'ProductCategory', type: 'text', initialWidth: 120 },
                                        { label: '참조 BOM', fieldName: 'Ref_BOM__c', type: 'text', initialWidth: 200 },
                                        { label: 'DE/NDE', fieldName: 'DE/NDE', type: 'text', initialWidth: 80 },
                                        { label: 'Item No', fieldName: 'Equipment_Item_No_Text__c', type: 'text', initialWidth: 200 },
                                        { label: '장비타입', fieldName: 'Equipment_Type__c', type: 'text', initialWidth: 80 },
                                        { label: '장비수량', fieldName: 'Equipment_Quantity__c', type: 'number', initialWidth: 60 },
                                        { label: '장비명', fieldName: 'Service__c', type: 'text', initialWidth: 200 },
                                        { label: '유체명', fieldName: 'Product__c', type: 'text', wrapText: true, initialWidth: 500},
                                        { label: 'API Plan', fieldName: 'API_Plan__c', type: 'text', initialWidth: 200 },
                                        { label: '품목상세', fieldName: 'Product_Name__c', type: 'text', initialWidth: 400 },
                                        { label: 'Quantity', fieldName: 'Quantity', type: 'number', initialWidth: 200 },
                                        { label: '화폐', fieldName: 'Currency_Price__c', type: 'text', initialWidth: 200 },
                                        { label: '단가', fieldName: 'UnitPrice', type: 'number', initialWidth: 200 },
                                        { label: '금액', fieldName: 'TotalPrice', type: 'number', initialWidth: 200 },
                                        { label: '단가(외화)', fieldName: 'Unit_Price_Foreign__c', type: 'number', initialWidth: 200 },
                                        { label: '금액(외화)', fieldName: 'Total_Price_Foreign__c', type: 'number', initialWidth: 200 },
                                        { label: '직접비단가', fieldName: 'Direct_Cost__c', type: 'number', initialWidth: 200 },
                                        { label: '직접비합계', fieldName: 'Direct_Cost_Total__c', type: 'number', initialWidth: 200 },
                                        { label: 'List Price 화폐', fieldName: 'Currency_List_Price__c', type: 'text', initialWidth: 200 },
                                        { label: 'List Price 단가', fieldName: 'List_Price__c', type: 'number', initialWidth: 200 },
                                        { label: 'List Price 합계', fieldName: 'List_Price_Total__c', type: 'number', initialWidth: 200 },
                                        { label: 'List Price 단가(외화)', fieldName: 'List_Price_Foreign__c', type: 'number', initialWidth: 200 },
                                        { label: 'List Price 합계(외화)', fieldName: 'List_Price_Total_Foreign__c', type: 'number', initialWidth: 200 },
                                        { label: '원가단가', fieldName: 'Cost__c', type: 'number', initialWidth: 200 },
                                        { label: '원가합계', fieldName: 'Total_Cost__c', type: 'number', initialWidth: 200 },
                                        { label: '', fieldName: 'Blank', type: 'number', initialWidth: 10 },
                                    ];
                                    
                                    Toast.show({
                                        label: '성공',
                                        message: '파일 첨부를 성공하였습니다. 파일명 : ' + this.strUploadFileName,
                                        mode: 'dismissible',
                                        variant: 'success'
                                    });
                                    this.isLoading = false;
                                } else {
                                    this.strUploadFileName = '';
                                    Toast.show({
                                        label: '오류',
                                        message: '업로드를 실패하였습니다. 데이터를 확인해주세요.',
                                        mode: 'dismissible',
                                        variant: 'error'
                                    });
                                    this.isLoading = false;
                                    return;
                                }
                            })
                            .catch((error) => {
                                this.strUploadFileName = '';
                                Toast.show({
                                    label: '오류',
                                    message: '업로드를 실패하였습니다. 데이터를 확인해주세요. / ' + error.body.message,
                                    mode: 'dismissible',
                                    variant: 'error'
                                });
                                this.isLoading = false;
                                return;
                            });

                    } else if (sheetName === SHEETNAME_COMMON) {

                        createCommonModel({ data : this.objExcelToJSON })
                            .then((data) => {
                                if (data.length > 0) {
                                    this.modelData = data;
                                    
                                    // 데이터테이블 Column 구성
                                    this.columns = [
                                        { label: '품목분류', fieldName: 'ProductCategory', type: 'text', initialWidth: 120 },
                                        { label: '품목코드', fieldName: 'Product_Code__c', type: 'text', initialWidth: 120 },
                                        { label: '참조 BOM', fieldName: 'Ref_BOM__c', type: 'text', initialWidth: 120 },
                                        { label: '도면번호', fieldName: 'DWG_No__c', type: 'text', initialWidth: 120 },
                                        { label: '품목명', fieldName: 'Product_Name__c', type: 'text', initialWidth: 400 },
                                        { label: 'EQUIP ITEM NO', fieldName: 'Equipment_Item_No__c', type: 'text', initialWidth: 200 },
                                        { label: '고객자재번호', fieldName: 'Cust_Item_No__c', type: 'text', initialWidth: 200 },
                                        { label: 'Repair No', fieldName: 'Repair_No__c', type: 'text', initialWidth: 200 },
                                        { label: '단위', fieldName: 'Est_Unit__c', type: 'text', initialWidth: 200 },
                                        { label: '수량', fieldName: 'Quantity', type: 'number', initialWidth: 200 },
                                        { label: '단가', fieldName: 'UnitPrice', type: 'number', initialWidth: 200 },
                                        { label: '금액', fieldName: 'TotalPrice', type: 'number', initialWidth: 200 },
                                        { label: '비고', fieldName: 'Remark__c', type: 'text', initialWidth: 200 },
                                        { label: '도면 rev', fieldName: 'DWG_Rev__c', type: 'text', initialWidth: 200 },
                                        { label: '도면 Sheet no', fieldName: 'DWG_Sheet_No__c', type: 'text', initialWidth: 200 },
                                        { label: 'List price 단가', fieldName: 'List_Price__c', type: 'number', initialWidth: 200 },
                                        { label: 'List price 합계', fieldName: 'List_Price_Total__c', type: 'number', initialWidth: 200 },
                                        { label: '직접비 단가', fieldName: 'Direct_Cost__c', type: 'number', initialWidth: 200 },
                                        { label: '직접비 합계', fieldName: 'Direct_Cost_Total__c', type: 'number', initialWidth: 200 },
                                        { label: 'DE/NDE', fieldName: 'DE_NDE__c', type: 'text', initialWidth: 200 },
                                        { label: '장비타입', fieldName: 'Equipment_Type__c', type: 'text', initialWidth: 200 },
                                        { label: '장비수량', fieldName: 'Equipment_Quantity__c', type: 'number', initialWidth: 200 },
                                        { label: '장비명', fieldName: 'Service__c', type: 'text', initialWidth: 200 },
                                        { label: '유체명', fieldName: 'Product__c', type: 'text', wrapText: true, initialWidth: 500 },
                                        { label: 'Plan', fieldName: 'API_Plan__c', type: 'text', initialWidth: 200 },
                                        { label: '원가단가', fieldName: 'Cost__c', type: 'number', initialWidth: 200 },
                                        { label: '원가합계', fieldName: 'Total_Cost__c', type: 'number', initialWidth: 200 },
                                    ];
    
                                    Toast.show({
                                        label: '성공',
                                        message: '파일 첨부를 성공하였습니다. 파일명 : ' + this.strUploadFileName,
                                        mode: 'dismissible',
                                        variant: 'success'
                                    });
                                    this.isLoading = false;
                                } else {
                                    this.strUploadFileName = '';
                                    Toast.show({
                                        label: '오류',
                                        message: '업로드를 실패하였습니다. 데이터를 확인해주세요.',
                                        mode: 'dismissible',
                                        variant: 'error'
                                    });
                                    this.isLoading = false;
                                    return;
                                }
                            })
                            .catch((error) => {
                                this.strUploadFileName = '';
                                Toast.show({
                                    label: '오류',
                                    message: '업로드를 실패하였습니다. / ' + error.body.message,
                                    mode: 'dismissible',
                                    variant: 'error'
                                });
                                this.isLoading = false;
                                return;
                            });

                    } else {
                        this.isLoading = false;
                        Toast.show({
                            label: '오류',
                            message: '업로드 Sheet의 이름이 일치하지 않습니다(현재 시트명: ' + sheetName + '). 시트명은 ' + SHEETNAME_PUMP + ' 또는 ' + SHEETNAME_COMMON + ' 입니다.',
                            mode: 'dismissible',
                            variant: 'error'
                        });
                        return;
                    }                    
                } else {
                    this.isLoading = false;
                    Toast.show({
                        label: '오류',
                        message: '파일 첨부를 실패하였습니다. 파일을 확인해주세요.',
                        mode: 'dismissible',
                        variant: 'error'
                    });
                    return;
                }
            } catch (error) {
                Toast.show({
                    label: '오류',
                    message: '[시스템 에러] 업로드를 실패하였습니다. 다시 시도해주세요. / ' + error.body.message,
                    mode: 'dismissible',
                    variant: 'error'
                });
                this.isLoading = false;
            }
        }

        // 파일업로드시 에러 발생
        objFileReader.onerror = function (error) {
            Toast.show({
                label: '오류',
                message: '[시스템 에러] 업로드를 실패하였습니다. 다시 시도해주세요. / ' + error.message,
                mode: 'dismissible',
                variant: 'error'
            });
        }
        objFileReader.readAsBinaryString(file);

        // 파일 생성을위한 base64 생성
        let uploadFileReader = new FileReader();
        uploadFileReader.onload = (event) => {
            this.base64Data = event.target.result.split(',')[1];
        }
        uploadFileReader.readAsDataURL(file);  
    }

    
    // 업로드 버튼 클릭
    handleUpload() {

        // 파일이 업로드되지 않았을 경우
        if (this.objExcelToJSON === undefined || this.objExcelToHeader === null) {
            Toast.show({
                label: '오류',
                message: '엑셀 파일을 업로드하세요.',
                mode: 'dismissible',
                variant: 'error'
            });
            return;
        }

        // 업로드한 파일에 특정 Sheet에 데이터가 없을 경우 오류 메시지 반환
        if (this.objExcelToJSON.length === 0) {
            this.strUploadFileName = '';
            Toast.show({
                label: '오류',
                message: '업로드한 파일에 데이터가 없습니다. 파일을 다시 확인하세요.',
                mode: 'dismissible',
                variant: 'error'
            });
            return;
        }

        this.isUploadPage = false;
        this.isSavePage = true;
    }
  
    // 저장
    handleSave() {
        this.isLoading = true;

        // 레코드 및 파일 저장
        saveData({ quoteId: this.recordId, type: this.type, data: this.modelData })
            .then((data) => {
                
                // 저장 성공
                if (data.statusCode === 200) {
                    this.uploadInChunks(this.base64Data);
                } 
                
                // 저장 실패 - 데이터 오류
                else if (data.statusCode === 400) {
                    this.isLoading = false;
                    Toast.show({
                        label: '오류',
                        message: '저장에 실패하였습니다. 업로드 데이터를 다시 확인하세요. / ' + data.message,
                        mode: 'dismissible',
                        variant: 'error'
                    });
                } 
            })

            // 저장 실패 - 시스템 오류
            .catch((error) => {
                this.isLoading = false;
                Toast.show({
                    label: '오류',
                    message: error.body.message,
                    mode: 'dismissible',
                    variant: 'error'
                });
            });   
    }

    async uploadInChunks(base64Data) {
        try {
            let startPos = 0;
            let isFirst = true;
            let contentVersionId;

            while (startPos < base64Data.length) {
                const chunk = base64Data.substring(startPos, startPos + CHUNK_SIZE);

                // Apex 호출
                const result = await uploadChunk({
                    chunkData: chunk,
                    isFirstChunk: isFirst,
                    contentVersionId: contentVersionId,
                    fileName: this.strUploadFileName,
                    quoteId: this.recordId
                });

                if (isFirst) {
                    contentVersionId = result;
                    isFirst = false;
                }

                startPos += CHUNK_SIZE;
            }

            this.isLoading = false;
            Toast.show({
                label: '성공',
                message: '업로드를 성공하였습니다.',
                mode: 'dismissible',
                variant: 'success'
            });
            this.handleClose();

        } catch (e) {
            this.isLoading = false;
            Toast.show({
                label: '성공',
                message: '업로드를 성공하였습니다.',
                mode: 'dismissible',
                variant: 'success'
            });
            this.handleClose();
        }
    }
    
    // 이전 버튼
    handlePrevious() {
        this.clear();
        this.isUploadPage = true;   
    }

    // 닫기 버튼
    handleClose() {
        this.clear();
        this.isLoading = true;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                objectApiName: 'Quote',
                actionName: 'view'
            }
        }, 500);
    }

    // 데이터 초기화
    clear() {
        this.isUploadPage = false;
        this.isSavePage = false;  
        this.strUploadFileName = null;
        this.objExcelToJSON = undefined;
        this.modelData = null;
    }
}