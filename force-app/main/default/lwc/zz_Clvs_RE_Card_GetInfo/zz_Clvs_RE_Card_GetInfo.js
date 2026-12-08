/* 
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀    
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀

 Copyright 2024. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
======================================================================= 
*/

import { LightningElement, track, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import rememberCalloutConvert from "@salesforce/apex/zz_Clvs_RE_Card_Controller.rememberCalloutConvert";

import { CurrentPageReference } from 'lightning/navigation';    

export default class Zz_Clvs_RE_Card_GetInfo extends NavigationMixin(LightningElement) {

    /*  */
    @api objApiName;
   
    @wire(CurrentPageReference)
    setCurrentPageReference(currentPageReference) {
        if (currentPageReference) {
            const state = currentPageReference.state;
            this.objApiName = state.c__objApiName;
            console.log('objApiName:', this.objApiName);
        }
    }


    /*  */
    startDate = '';
    endDate = '';

    startTime = '00:00';  // 시작 시간을 오전 12시로 자동 설정
    endTime = '00:00';    // 종료 시간을 오전 12시로 자동 설정

    pageNumber = 1;

    /*  */
    handleStartDateChange(event) {
        this.startDate = event.target.value;
    }

    /*  */
    handleEndDateChange(event) {
        this.endDate = event.target.value;
    }

   

    handleLookup() {
        const startDateTime = this.getISO8601Format(this.startDate, this.startTime);
        const endDateTime  = this.getISO8601Format(this.endDate, this.endTime);
        
        //console.log(`조회 기간 - 시작: ${startDateTime}, 종료: ${endDateTime}`);
        //console.log('converObjApiName === ' + this.objApiName);

        // 추가 조회 로직
        rememberCalloutConvert({startDateTime:startDateTime,endDateTime:endDateTime,objApiName:this.objApiName,pageNumber: this.pageNumber })
        .then(result => {

            if(result.status == 'success') {
                
                if(this.pageNumber < result.totalPages){
                    this.pageNumber = this.pageNumber + 1;
                    this.handleLookup();
                }else{
                    this.pageNumber = 1;
                    this.initialDate();
                    this.fnCloseModal();
                    this.showToast('성공', '명함정보 가져오기 완료', 'success');
                }

            } else {
                this.initialDate();
                this.fnCloseModal();
                this.showToast('실패', result.resultMsg, 'Error');
            }

            
        })
        .catch(error => {
            let message = "";
            if (Array.isArray(error.body)) {
                message = error.body.map((e) => e.message).join(", ");
            } else if (typeof error.body.message === "string") {
                message = error.body.message;
            }

            this.initialDate();
            this.fnCloseModal();
            this.showToast('실패', message, 'Error');

        })


    }

    getISO8601Format(date, time) {
        if (!date || !time ) return null;

        const dateTimeString = `${date}T${time}`;
        const dateTime = new Date(dateTimeString + 'Z');
        const isoString = dateTime.toISOString();       
        const utcOffset = dateTime.getTimezoneOffset(); 
        const offsetHours = Math.floor(Math.abs(utcOffset) / 60);
        const offsetMinutes = Math.abs(utcOffset) % 60;
        const offsetSign = utcOffset > 0 ? '-' : '+'; 
        const formattedOffset = `${offsetSign}${String(offsetHours).padStart(2, '0')}:${String(offsetMinutes).padStart(2, '0')}`;
        return `${isoString.replace('Z', '')}${formattedOffset}`;
    }
    
    fnCloseModal(){
        this.initialDate();

        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: this.objApiName,
                actionName: 'list'
            }
        })
    }

    initialDate(){
        this.startDate = '';
        this.endDate = '';
    }


    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }

}