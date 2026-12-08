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
*파일명: button_ChageProjectStage
*작성자: hsshin
*생성일자: 2025-10-15
*파일설명: 프로젝트 투자취소 버튼
*주요기능: 프로젝트 레코드에서 버튼을 클릭하면 아래의 자동화가 진행된다
            1. 프로젝트의 단계를 '투자취소'로  변경
            2. 프로젝트 하위의 모든 패키지의 단계를 '수주실패'로 변경
            3. 모든 패키지 하위의 모든 기회의 단계를 '수주실패' 및 마감유형을 '투자취소'로 변경


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import Toast from 'lightning/toast';

import changeProjectStage from '@salesforce/apex/Ctr_Project.changeProjectStage';

import PROJECT_OBJECT from '@salesforce/schema/Project__c';

import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonSave from '@salesforce/label/c.Button_Save';

// 2025-11-13 추가
import { RefreshEvent } from "lightning/refresh";

export default class Button_ChageProjectStage extends NavigationMixin(LightningElement) {

    /* 사용자 정의 라벨 변수 */
    label = {
        buttonCancel,
        buttonSave
    };

    @api recordId;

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

    handleClose() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                objectApiName: PROJECT_OBJECT.objectApiName,
                actionName: 'view'
            }
        }, 500);
        this.dispatchEvent(new CloseActionScreenEvent());
        this.dispatchEvent(new RefreshEvent());
    }

    handleSave() {
        console.log('handleSave Start');
        console.log('this.recordId === ', this.recordId);
        
        changeProjectStage({ recordId: this.recordId })
            .then(() => {
                Toast.show({
                    label: '성공',
                    message: '단계 변경이 완료되었습니다.',
                    mode: 'dismissible',
                    variant: 'success'
                });
                this.handleClose();
            })
            .catch(error => {
                console.error(error);
                Toast.show({
                    label: '오류',
                    message: '진행중에 오류가 발생했습니다. ' + JSON.stringify(error),
                    mode: 'dismissible',
                    variant: 'error'
                });
            })
    }
}