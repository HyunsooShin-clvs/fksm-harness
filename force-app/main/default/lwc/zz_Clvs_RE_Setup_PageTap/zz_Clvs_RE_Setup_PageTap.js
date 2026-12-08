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

import { LightningElement, track, wire } from 'lwc';

import getCustomSetup    from '@salesforce/apex/zz_Clvs_RE_Setup_Controller.getCustomSetup';
import updateUserSetting from '@salesforce/apex/zz_Clvs_RE_Setup_Controller.updateUserSetting';
import getUserInfo       from '@salesforce/apex/zz_Clvs_RE_Setup_Controller.getUserInfo';
import updateUserInfo    from '@salesforce/apex/zz_Clvs_RE_Setup_Controller.updateUserInfo';

import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const mainColumns = [
    { label: '이름',   fieldName : 'LastName',    type: 'text', hideDefaultActions: "true", sortable: true},
    { label: '부서',   fieldName : 'Department',  type: 'text', hideDefaultActions: "true", sortable: true},
    { label: '직급',   fieldName : 'Title',       type: 'text', hideDefaultActions: "true", sortable: true },
    { label: '핸드폰', fieldName : 'MobilePhone', type: 'phone', hideDefaultActions: "true" },
    { label: '이메일', fieldName : 'Email',       type: 'email', hideDefaultActions: "true" },
    { label: '리멤버 User Id',  fieldName : 'Remember_User_Id__c', type: 'Decimal', hideDefaultActions: "true", editable: true, initialWidth: 150 },
    { label: '리멤버 명함첩 Id', fieldName : 'Remember_Book_Id__c', type: 'Decimal', hideDefaultActions: "true", editable: true, initialWidth: 150 }
];


export default class Zz_Clvs_RE_Setup_PageTap extends LightningElement {

    convertObjOption = [
        { label: '잠재고객', value: 'Lead' },
        { label: '연락처', value: 'Contact' }
    ];

    calloutTimeOption = [
        //{ label: '30분', value: '0' },
        { label: '1시간', value: '1' },
        { label: '2시간', value: '2' },
        { label: '3시간', value: '3' },
        { label: '6시간', value: '6' },
        { label: '12시간', value: '12' },
        { label: '24시간', value: '24' }
    ];

    calloutStandardOption = [
        { label: '오전 12시', value: '0' },
        { label: '오전 1시', value: '1' },
        { label: '오전 2시', value: '2' },
        { label: '오전 3시', value: '3' },
        { label: '오전 4시', value: '4' },
        { label: '오전 5시', value: '5' },
        { label: '오전 6시', value: '6' },
        { label: '오전 7시', value: '7' },
        { label: '오전 8시', value: '8' },
        { label: '오전 9시', value: '9' },
        { label: '오전 10시', value: '10' },
        { label: '오전 11시', value: '11' },
        { label: '오후 12시', value: '12' },
        { label: '오후 1시', value: '13' },
        { label: '오후 2시', value: '14' },
        { label: '오후 3시', value: '15' },
        { label: '오후 4시', value: '16' },
        { label: '오후 5시', value: '17' },
        { label: '오후 6시', value: '18' },
        { label: '오후 7시', value: '19' },
        { label: '오후 8시', value: '20' },
        { label: '오후 9시', value: '21' },
        { label: '오후 10시', value: '22' },
        { label: '오후 11시', value: '23' },
    ];


    /*  */
    @track uesrInfo;

    @wire(getUserInfo)
    wiredGetUserInfo({ data, error }){
        if (data) {
            this.uesrInfo = data;
        } else if (error) this.error = error;
    }

    @track sortBy;
    @track sortDirection;   

    handleSortData(event) {       
        this.sortBy = event.detail.fieldName;       
        this.sortDirection = event.detail.sortDirection;      
        this.sortData(event.detail.fieldName, event.detail.sortDirection);
    }

    sortData(fieldname, direction) {

        let parseData = '';
        parseData = JSON.parse(JSON.stringify(this.uesrInfo));
        
        let keyValue = (a) => {
            return a[fieldname];
        };

        let isReverse = direction === 'asc' ? 1: -1;

        parseData.sort((x, y) => {
            x = keyValue(x) ? keyValue(x) : ''; 
            y = keyValue(y) ? keyValue(y) : '';
        
            return isReverse * ((x > y) - (y > x));
        });
        
        this.uesrInfo = parseData;
    }

    /*  */
    @track ClientKey       = '';
    @track ClientSecret    = '';
    @track RequestURL      = '';
    @track ConvertObject   = '';
    @track CalloutTime     = '';
    @track CalloutStandard = '';
    @track isChanged       = false;
    @track isScheduleEnabled = false;

    mainColumns    = mainColumns;
    originalValues = {};

    connectedCallback(){

        getCustomSetup()
        .then(result=>{

            this.ClientKey         = result.ClientKey__c;
            this.ClientSecret      = result.SecretKey__c;
            this.RequestURL        = result.EndPointUrl__c;
            this.ConvertObject     = result.ConvertTargetObject__c;
            this.CalloutTime       = result.CalloutTime__c;
            this.CalloutStandard   = result.CalloutStandard__c
            this.isScheduleEnabled = result.CalloutActive__c;

            // 초기값 저장
            this.originalValues = {
                ClientKey         : result.ClientKey__c,
                ClientSecret      : result.SecretKey__c,
                RequestURL        : result.EndPointUrl__c,
                ConvertObject     : result.ConvertTargetObject__c,
                CalloutTime       : result.CalloutTime__c,
                CalloutStandard   : result.CalloutStandard__c,
                isScheduleEnabled : result.CalloutActive__c,
            };

        }).catch(error =>{
            console.error('connectedCallback error :', error);
            this.showToast('경고', '리멤버 연동 정보 가져오기 실패', 'Error');
        })

    }

    handleInputChange(event) {
        console.log('onchange 동작');
        const field = event.target.label;
        this[field] = event.target.value;
        this.checkIfChanged();
    }

    checkIfChanged() {
        this.isChanged = Object.keys(this.originalValues).some(
            key => this[key] !== this.originalValues[key]
        );
    }

    handleToggleChange(event) {
        this.isScheduleEnabled = event.target.checked;
        if(!this.isScheduleEnabled){
            this.ConvertObject = null;
            this.CalloutTime = null;
            this.CalloutStandard = null;
        }
        this.checkIfChanged();
    }

    handleCancel() {
        Object.assign(this, this.originalValues);
        this.isChanged = false;
    }

    handleSave() {

        if((this.isScheduleEnabled && this.ConvertObject == null) || (this.isScheduleEnabled && this.calloutTimeOption == null) ||  (this.isScheduleEnabled && this.CalloutStandard == null)){
            this.showToast('실패', '명함정보 자동조회 설정 값을 모두 선택해 주세요.', 'Error');
        }else{
            
            this.changeValue = {
                ClientKey         : this.ClientKey,
                ClientSecret      : this.ClientSecret,
                RequestURL        : this.RequestURL,
                ConvertObject     : this.ConvertObject,
                CalloutTime       : this.CalloutTime,
                CalloutStandard   : this.CalloutStandard,
                isScheduleEnabled : this.isScheduleEnabled,
            };
    
            updateUserSetting({ changeValue: JSON.stringify(this.changeValue) }) 
            .then(result => {
                if(result.status == 'success') {
                    this.showToast('성공', '설정 값 변경 성공', 'Success');
                    this.isChanged = false;
                }else{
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
                this.showToast('실패', message, 'Error');
            });
            
        }
        
    }

    /*  */
    handleUserSave(event) {
        const updateUserInfos = event.detail.draftValues;
        console.log('Updated Records:', updateUserInfos);
    
        // 서버 호출 로직
        updateUserInfo({ updateUserInfos: updateUserInfos })
            .then(() => {
                this.showToast('성공', '유저 정보 업데이트 성공', 'success');
                window.location.reload();
            })
            .catch(error => {
                let message = "";
                if (Array.isArray(error.body)) {
                    message = error.body.map(e => e.message).join(", ");
                } else if (typeof error.body.message === "string") {
                    message = error.body.message;
                }
                this.showToast('실패', message, 'error');
            });
    }
    
    /*  */
    showToast(title, message, variant) {
        const toastEvent = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            });
            this.dispatchEvent(toastEvent);
        }


}