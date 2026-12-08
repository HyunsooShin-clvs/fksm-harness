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

public with sharing class zz_Clvs_RE_Card_Controller {
    public zz_Clvs_RE_Card_Controller() { }

    /*  */
    @future(callout=true)
    @AuraEnabled
    public static void performCallout(String startDateTime, String endDateTime, String convertTargetObjApiName, Integer pageNumber) {
        try {
            zz_Clvs_RE_Model_ResultMsg result = zz_Clvs_RE_Card_Controller.rememberCalloutConvert(startDateTime, endDateTime, convertTargetObjApiName, pageNumber);
        } catch (Exception ex) {
            System.debug('Error during future callout: ' + ex.getMessage());
        }
    }

    /*  */
    //명함정보 조회 API 호출 
    @AuraEnabled
    public static zz_Clvs_RE_Model_ResultMsg rememberCalloutConvert(String startDateTime, String endDateTime, String objApiName, Integer pageNumber){
        
        zz_Clvs_RE_Model_ResultMsg calloutResultMsg = new zz_Clvs_RE_Model_ResultMsg();

        List<User> liUsers = [SELECT ID , Username, Name, Email, isRememberUser__c, Remember_User_Id__c, Remember_Book_Id__c FROM USER WHERE IsActive = true AND Email != null];
        Map<String,User> mUserEmailMap = new Map<String,User>();
        for(User user : liUsers){
            mUserEmailMap.put(user.Email, user);
        }

        try {   
            //요청 값 세팅
            RememberAccessInfo__c CustomSetupOBJ = RememberAccessInfo__c.getInstance();
            String client_id     = CustomSetupOBJ.ClientKey__c;
            String client_secret = CustomSetupOBJ.SecretKey__c;
            String EndPointUrl   = CustomSetupOBJ.EndPointUrl__c;
            
            String start_at = 'start_at=' + startDateTime;
            String end_at   = 'end_at=' + endDateTime;
            Integer page    = pageNumber;
            Integer per     = 500;
            
            Http http = new Http();
            HttpRequest request = new HttpRequest();
            request.setMethod('GET');
            request.setEndpoint(EndPointUrl + '?page=' + page + '&per=' + per + '&' + start_at + '&' + end_at); //page와 per 파라미터에 대한 부분과 조회 기간 입력 여부에 따른 처리 추가 필요
            request.setHeader('API-CLIENT-ID', client_id);
            request.setHeader('API-CLIENT-SECRET', client_secret);
            request.setHeader('Content-Length', '0');

            //응답 값 확인
            HttpResponse response = Http.send(request);
            String responseBody   = response.getBody();
            Map<String, Object> responseMap = (Map<String, Object>)JSON.deserializeUntyped(responseBody);

            if(response.getStatusCode() == 200){
                //System.debug('response Code ===' + response.getStatusCode() + 'response ==== ' + response.getBody());

                // 주소 값 세팅
                List<Object> stacks = (List<Object>)responseMap.get('stacks');

                for (Object stackObj : stacks) {
                    Map<String, Object> stackMap    = (Map<String, Object>)stackObj;
                    Map<String, Object> mainCardMap = (Map<String, Object>)stackMap.get('main_card');
                    Map<String, Object> addressMap  = (Map<String, Object>)mainCardMap.get('address');

                    if (addressMap.containsKey('default')) {
                        addressMap.put('cityAndState', addressMap.get('default'));
                        addressMap.remove('default');
                    }
                }

                // 주소 값 변환 후 다시 직렬화
                String updatedJson = JSON.serialize(responseMap);
                        
                //응답 값 변환 ( 모델링 )
                zz_Clvs_RE_Model_CardStack apiResponse = (zz_Clvs_RE_Model_CardStack) JSON.deserialize(updatedJson, zz_Clvs_RE_Model_CardStack.class);
                System.debug('stacks.size() : ' + apiResponse.stacks.size());
                System.debug('metainfo_Total_Count : ' + apiResponse.metainfo.total_count + 'metainfo_Total_pages: ' + apiResponse.metainfo.total_pages);
                System.debug('metainfo_Page : ' + apiResponse.metainfo.page);


            ///////////////////////////////////////////////////////////////////// 응답 값 받아서 모델링 완료  ///////////////////////////////////////////////////////////////////////////


                //조회해 온 명함 데이터로 작업 시작
                Set<String> liStackId = new Set<String>();

                for(Integer i=0; i<apiResponse.stacks.size(); i++){
                    zz_Clvs_RE_Model_CardStack.Stack currentStack = apiResponse.stacks[i];
                    
                    //삭제된 명함정보도 조회해서 가져와지는데 삭제된 명함정보는 고려하지 않도록 처리
                    if(currentStack.trashed_at == null){
                        zz_Clvs_RE_Model_CardStack.MainCard currentMainCard = currentStack.main_card;
                        String stackId = String.valueOf(currentStack.id);
                        liStackId.add(stackId);
                    }
                }

                System.debug('liStackId.size() : ' + liStackId.size());
                System.debug('objApiName ==== ' + objApiName);

                //변환 대상 개체에 따라 분기 처리 ( Lead 또는 Contact ) -- 제외
                //String convertTargetObject  = CustomSetupOBJ.ConvertTargetObject__c;

                if(objApiName == 'Lead'){
                    upsertConvertLead(liStackId, apiResponse);
                }else if( objApiName == 'Contact'){
                    upsertConvertContact(liStackId, apiResponse, mUserEmailMap);
                }else{

                }

                //////////////////////////////////////////////////////// 명함 조회 실행 개체 또는 사용자 설정 값에 따라 리멤버 정보 쌓아주기 완료  ///////////////////////////////////////////////////////////////////////////


                calloutResultMsg.totalPages = apiResponse.metainfo.total_pages;
                calloutResultMsg.page = apiResponse.metainfo.page;
                calloutResultMsg.per = apiResponse.metainfo.per;
                calloutResultMsg.statusCode = response.getStatusCode();

                ///////////////////////////////////////////////////////////////////// 500개 넘을 시 다음페이지 조회 위해 return 값 설정  ///////////////////////////////////////////////////////////////////////////

                    
            }else{
                calloutResultMsg.statusCode = response.getStatusCode();
                calloutResultMsg.status = 'fail';
                calloutResultMsg.type = '관리자에게 문의하세요.';
                calloutResultMsg.resultMsg = (String)responseMap.get('message');
                //System.debug('responseMap 확인 -- ' + responseMap);
            }
            
        } catch (Exception e) {
            calloutResultMsg.status = 'fail';
            calloutResultMsg.type = '관리자에게 문의하세요.';
            calloutResultMsg.resultMsg = e.getMessage();
            //System.debug('e.getMessage() 확인 -- ' + e.getMessage());
        }

        //System.debug('Callout 결과확인 calloutResultMsg---- ' + JSON.serializePretty(calloutResultMsg));
        return calloutResultMsg;

    }

    
    public static void upsertConvertLead(Set<String> liStackId, zz_Clvs_RE_Model_CardStack apiResponse){
        List<Lead> leadList       = [ SELECT Id, RE_CreateAt__c, RE_LastModifiedDate__c, Status, RE_CardMemo__c, Email, LastName, Company, Department__c, Title, State, City, Street, RE_StackID__c, RE_CardID__c, Phone, MobilePhone,RE_CardFront__c, RE_CardBack__c, Fax  
                                      FROM Lead 
                                      WHERE  IsConverted = False AND RE_StackID__c = :liStackId ];     

        Map<String, Lead>    cardLeadMap    = new Map<String, Lead>();

        for(Lead lead : leadList){
            cardLeadMap.put(lead.RE_StackID__c, lead);
        }

        List<Lead>    upsertLeadList    = new List<Lead>();

        for(Integer i=0; i<apiResponse.stacks.size(); i++){
            zz_Clvs_RE_Model_CardStack.Stack currentStack = apiResponse.stacks[i];
            
            if(currentStack.trashed_at == null ){

                zz_Clvs_RE_Model_CardStack.MainCard currentMainCard = currentStack.main_card;
                String stackId = String.valueOf(currentStack.id);

                if(cardLeadMap != null && cardLeadMap.containsKey(stackId)){
                    
                    Lead existingLead = cardLeadMap.get(stackId);

                    if(existingLead.RE_LastModifiedDate__c < parseISO8601(currentMainCard.updated_at)){
                        Lead upsertTargetLead = cardConvertLead(existingLead.Id, currentMainCard, currentStack);  //잠재고객 update 
                        upsertLeadList.add(upsertTargetLead);
                        //System.debug('최신 명함 데이터로 업데이트 될 Lead 정보 ' + upsertTargetLead.LastName + ' ' + upsertTargetLead.Company);
                    }
                    //System.debug('최종 update일이 동일하여 제외된 명함 정보 확인 ---' + currentMainCard.name);

                }else{
                    
                    Lead upsertTargetLead = cardConvertLead(null, currentMainCard, currentStack); //잠재고객 생성
                    upsertLeadList.add(upsertTargetLead);
                    //System.debug(upsertTargetLead.LastName + upsertTargetLead.Company);
                }

            }
        }

        //System.debug('upsertLeadList.size === ' + upsertLeadList.size());

        if(upsertLeadList != null){
            
            // Upsert 작업
            List<Database.UpsertResult> liUpsertResult = Database.upsert(upsertLeadList);
    
            for (Integer i = 0; i < liUpsertResult.size(); i++) {
                
                Database.UpsertResult upsertResult = liUpsertResult[i];
    
                if (upsertResult.isSuccess()) {
    
                    // Upsert 성공 시, 생성된 Card_Remember__c ID를 사용하여 이미지 파일 저장
                    Lead createdCard = upsertLeadList[i];
                    String createdCardId = upsertResult.getId();
                    String frontImgUrl = createdCard.RE_CardFront__c != null ? createdCard.RE_CardFront__c : null;
                    String backImgUrl  = createdCard.RE_CardBack__c  != null ? createdCard.RE_CardBack__c  : null;
    
                    //upsert 작업 중 다른 dml작업 위해 future메서드 사용해야함 -> future 메서드로 이미지 변환 및 저장 작업은 순서보장안되기 때문에 명함사진 필드 update시 에러 생김 -> Queueable로 순서 보장하며 이미지 변환 및 저장 메서드 실행하여 명함사진 필드 update
                    System.enqueueJob(new zz_Clvs_RE_Card_ImageQueueable(frontImgUrl, backImgUrl, 'Front', createdCard.LastName, createdCardId, 'Lead'));
                    
                } else {

                    for (Database.Error err : upsertResult.getErrors()) {
                        System.debug('##### [오류] ' + err.getStatusCode() + ': ' + err.getMessage());
                        System.debug('##### [오류] 필드: ' + err.getFields());
                        System.debug('##### [오류] 개체: ' + err.getFields());
                    }
                }
            }

        }
    }

    public static void upsertConvertContact(Set<String> liStackId, zz_Clvs_RE_Model_CardStack apiResponse, Map<String,User> mUserEmailMap){

        List<Contact> contactList = [ SELECT Id, RE_CreateAt__c, RE_LastModifiedDate__c, Title, LastName, Department, MobilePhone, AccountId, Account.Name, RE_CardMemo__c,  Fax,  Email, MailingState, MailingCity, MailingStreet, RE_StackID__c, RE_CardID__c, RE_CardFront__c, RE_CardBack__c 
                                      FROM Contact 
                                      WHERE RE_StackID__c = :liStackId ];

        Map<String, Contact> cardContactMap = new Map<String, Contact>();
        Map<String, Id> contactAcctMap = new Map<String, String>();
        for(Contact contact : contactList){
            cardContactMap.put(contact.RE_StackID__c, contact);
            contactAcctMap.put(contact.Account.Name, contact.AccountId);
        }

        System.debug('UpsertConvertContact contactList.size === ' + contactList.size());
        System.debug(JSON.serializePretty(contactList));
        System.debug('UpsertConvertContact cardContactMap.size === ' + cardContactMap.size());
        System.debug(JSON.serializePretty(cardContactMap));

        List<Contact> updateContactList = new List<Contact>();

        for(Integer i=0; i<apiResponse.stacks.size(); i++){
            zz_Clvs_RE_Model_CardStack.Stack currentStack = apiResponse.stacks[i];
            System.debug('currentStack.trashed_at : ' + currentStack.trashed_at );
            if(currentStack.trashed_at == null ){

                zz_Clvs_RE_Model_CardStack.MainCard currentMainCard = currentStack.main_card;
                String stackId = String.valueOf(currentStack.id);

                Id contactAcctId = contactAcctMap.get(currentMainCard.company);

                //연락처 Update 또는 Isnert 작업
                if (cardContactMap != null && cardContactMap.containsKey(stackId)) {
                    Contact existingContact = cardContactMap.get(stackId);

                    if(existingContact.RE_LastModifiedDate__c < parseISO8601(currentMainCard.updated_at)){
                        Contact updateTargetContact = cardConvertContact(existingContact.Id, contactAcctId, currentMainCard, currentStack); //기존 연락처 Update
                        updateContactList.add(updateTargetContact);
                    }

                    //System.debug('최종 update일이 동일하여 제외된 명함 정보 확인 ---' + currentMainCard.name + '  MainCardId===' + currentMainCard.id);
                    
                }else{
                    Contact updateTargetContact = cardConvertContact(null, contactAcctId, currentMainCard, currentStack); //새로운 연락처 Insert
                    String reEmail = updateTargetContact.RE_User_Id__c;
                    if(mUserEmailMap.containsKey(reEmail)){
                        updateTargetContact.OwnerId = mUserEmailMap.get(reEmail).Id;
                    }

                    System.debug('새로운 연락처 Insert 데이터===');
                    System.debug(JSON.serializePretty(updateTargetContact));
                    updateContactList.add(updateTargetContact);
                }
            }
        }

        //System.debug('upsertLeadList.size === ' + updateContactList.size());


        if(updateContactList != null){
            // Update 작업
            List<Database.UpsertResult> liUpdateResult = Database.upsert(updateContactList);
    
            for (Integer i = 0; i < liUpdateResult.size(); i++) {
                
                Database.UpsertResult upsertResult = liUpdateResult[i];
    
                if (upsertResult.isSuccess()) {
    
                    // Upsert 성공 시, 생성된 Card_Remember__c ID를 사용하여 이미지 파일 저장
                    Contact createdCard = updateContactList[i];
                    String createdCardId = upsertResult.getId();
                    String frontImgUrl = createdCard.RE_CardFront__c != null ? createdCard.RE_CardFront__c : null;
                    String backImgUrl  = createdCard.RE_CardBack__c  != null ? createdCard.RE_CardBack__c  : null;
                    //upsert 작업 중 다른 dml작업 위해 future메서드 사용해야함 -> future 메서드로 이미지 변환 및 저장 작업은 순서보장안되기 때문에 명함사진 필드 update시 에러 생김 -> Queueable로 순서 보장하며 이미지 변환 및 저장 메서드 실행하여 명함사진 필드 update
                    System.enqueueJob(new zz_Clvs_RE_Card_ImageQueueable(frontImgUrl, backImgUrl, 'Front', createdCard.LastName, createdCardId, 'Contact'));
                    
                } else {
                    // 오류 처리
                    for (Database.Error err : upsertResult.getErrors()) {
                        System.debug('##### [오류] ' + err.getStatusCode() + ': ' + err.getMessage());
                        System.debug('##### [오류] 필드: ' + err.getFields());
                    }
                }
            }
        }
    }
    


    public static Contact cardConvertContact(Id updateTargetId, Id contactAcctId, zz_Clvs_RE_Model_CardStack.MainCard currentMainCard, zz_Clvs_RE_Model_CardStack.Stack currentStack){

        Contact cardConvertContact = new Contact();

        cardConvertContact.Id         = updateTargetId != null             ? updateTargetId             : null;  //연락처 ID
        cardConvertContact.Department = currentMainCard.department != null ? currentMainCard.department : null;  //부서
        cardConvertContact.Title      = currentMainCard.position   != null ? currentMainCard.position   : null;  //직급
        cardConvertContact.Email      = currentMainCard.email      != null ? currentMainCard.email      : null;  //이메일
        cardConvertContact.LastName   = currentMainCard.name       != null ? currentMainCard.name       : null;  //이름
        cardConvertContact.Phone           = currentMainCard.tel.national_number    != null ? currentMainCard.tel.national_number    : null; //유선전환
        cardConvertContact.MobilePhone     = currentMainCard.mobile.national_number != null ? currentMainCard.mobile.national_number : null; //휴대폰
        cardConvertContact.Fax             = currentMainCard.fax.national_number    != null ? currentMainCard.fax.national_number    : null; //팩스

        cardConvertContact.RE_Compnay__c          = currentMainCard.company    != null ? currentMainCard.company     : null;              //명함 회사
        cardConvertContact.RE_CardMemo__c         = currentStack.memos.size()  != 0    ? currentStack.memos[0].value : null;              //명함 메모
        cardConvertContact.RE_CreateAt__c         = currentMainCard.created_at != null ? parseISO8601(currentMainCard.created_at) : null; //명함 생성일
        cardConvertContact.RE_LastModifiedDate__c = currentMainCard.updated_at != null ? parseISO8601(currentMainCard.updated_at) : null; //명함 최종수정일
        
        // 주소
        if(containsHangul(currentMainCard.address.cityAndState)){

            String[] adressSplit = currentMainCard.address.cityAndState != null ? currentMainCard.address.cityAndState.split(' ', 3) : null;
            String detailAddress = currentMainCard.address.detail != null ? currentMainCard.address.detail : null;
    
            cardConvertContact.MailingState = adressSplit != null && adressSplit.size() > 0 ? adressSplit[0] : null; // 주소(시/도)
            cardConvertContact.MailingCity = adressSplit != null && adressSplit.size() > 1 ? adressSplit[1] : null;  // 주소(시/군/구)
            cardConvertContact.MailingStreet = adressSplit != null && adressSplit.size() > 2 ? adressSplit[2] + detailAddress : detailAddress;//상세주소

        }else{
            cardConvertContact.RE_English_Address__c = currentMainCard.address.cityAndState + ' ' + currentMainCard.address.detail;
        }

        //명함 Id
        cardConvertContact.RE_StackID__c = currentStack.id                != null ? String.valueOf(currentStack.id) : null;             //스택 Id
        cardConvertContact.RE_CardID__c = currentMainCard.id              != null ? String.valueOf(currentMainCard.id) : null;          //명함 Id
        
        //명함 User
        cardConvertContact.RE_User_Id__c     = currentMainCard.user.id         != null ? String.valueOf(currentMainCard.user.id) : null;     //리멤버 Id
        cardConvertContact.RE_User_Email__c = currentMainCard.user.email                  != null ? currentMainCard.user.email : null;       //리멤버 user 이메일

        //명함 이미지
        cardConvertContact.RE_CardFront__c       = currentMainCard.image_url.front != null ? currentMainCard.image_url.front : null;             //명함 앞
        cardConvertContact.RE_CardBack__c        = currentMainCard.image_url.back  != null ? currentMainCard.image_url.back : null;              //명함 뒤

        //조직
        cardConvertContact.RE_Team_Id__c = currentStack.team.id != null ? String.valueOf(currentStack.team.id) : null;
        cardConvertContact.RE_Team_Name__c = currentStack.team.name != null ? currentStack.team.name : null;

        //명함첩
        cardConvertContact.RE_Book_Id__c    = currentStack.book.id != null ? String.valueOf(currentStack.book.id) : null;
        cardConvertContact.RE_Book_Name__c = currentStack.book.name != null ? currentStack.book.name : null;
         
        //그룹
        cardConvertContact.RE_Group_Id__c = currentStack.groups[0].id != null ? String.valueOf(currentStack.groups[0].id) : null;
        cardConvertContact.RE_Group_Name__c = currentStack.groups[0].name != null ? currentStack.groups[0].name : null;

        //리멤버 연동 명함 여부
        cardConvertContact.IsRemeberData__c = true;

        //계정 Id
        if(contactAcctId != null){
            cardConvertContact.AccountId = contactAcctId;
        }
        
        //responsebody 원본
        cardConvertContact.RE_ResponseBody__c =  JSON.serializePretty(currentStack);

        //명함 등록한 사람이 SFDC의 소유자로 매칭 -- 대기 11/21
        // User OwnerUser = [SELECT Id FROM User WHERE IsActive = true AND Remember_User_Id__c =: currentMainCard.user.id LIMIT 1];
        // if(OwnerUser != null){
        //     cardConvertContact.OwnerId = OwnerUser.Id;
        // }

        return cardConvertContact;
    }


    public static Lead cardConvertLead(Id upsertTargetId, zz_Clvs_RE_Model_CardStack.MainCard currentMainCard, zz_Clvs_RE_Model_CardStack.Stack currentStack){
       
        Lead cardConvertLead = new Lead();

        cardConvertLead.Id            = upsertTargetId                         != null ? upsertTargetId                         : null;
        cardConvertLead.Email         = currentMainCard.email                  != null ? currentMainCard.email                  : null; //이메일
        cardConvertLead.LastName      = currentMainCard.name                   != null ? currentMainCard.name                   : null; //이름
        cardConvertLead.Company       = currentMainCard.company                != null ? currentMainCard.company                : null; //회사
        cardConvertLead.Department__c = currentMainCard.department             != null ? currentMainCard.department             : null; //부서
        cardConvertLead.Title         = currentMainCard.position               != null ? currentMainCard.position               : null; //직책
        cardConvertLead.Phone         = currentMainCard.tel.national_number    != null ? currentMainCard.tel.national_number    : null; //유선전환
        cardConvertLead.MobilePhone   = currentMainCard.mobile.national_number != null ? currentMainCard.mobile.national_number : null; //휴대폰
        cardConvertLead.Fax           = currentMainCard.fax.national_number    != null ? currentMainCard.fax.national_number    : null; //팩스

        cardConvertLead.RE_CreateAt__c         = currentMainCard.created_at != null ? parseISO8601(currentMainCard.created_at) : null; //명함 생성일시
        cardConvertLead.RE_LastModifiedDate__c = currentMainCard.updated_at != null ? parseISO8601(currentMainCard.updated_at) : null; //명함 최종수정일시
        cardConvertLead.RE_CardMemo__c         = currentStack.memos.size()  != 0    ? currentStack.memos[0].value              : null; //명함 메모
        

        // 주소
        if(containsHangul(currentMainCard.address.cityAndState)){

            String[] adressSplit = currentMainCard.address.cityAndState != null ? currentMainCard.address.cityAndState.split(' ', 3) : null;
            String detailAddress = currentMainCard.address.detail != null ? currentMainCard.address.detail : null;
            
            cardConvertLead.State = adressSplit != null && adressSplit.size() > 0 ? adressSplit[0] : null; // 주소(시/도)
            cardConvertLead.City = adressSplit != null && adressSplit.size() > 1 ? adressSplit[1] : null;  // 주소(시/군/구)
            cardConvertLead.Street = adressSplit != null && adressSplit.size() > 2 ? adressSplit[2] + detailAddress : detailAddress;
            
        }else{
            cardConvertLead.RE_English_Address__c = currentMainCard.address.cityAndState + ' ' + currentMainCard.address.detail;
        }

        //명함 Id
        cardConvertLead.RE_StackID__c = currentStack.id                != null ? String.valueOf(currentStack.id) : null;             
        cardConvertLead.RE_CardID__c = currentMainCard.id              != null ? String.valueOf(currentMainCard.id) : null;          
        
        //명함 이미지
        cardConvertLead.RE_CardFront__c   = currentMainCard.image_url.front != null ? currentMainCard.image_url.front : null;        
        cardConvertLead.RE_CardBack__c    = currentMainCard.image_url.back  != null ? currentMainCard.image_url.back : null;         

        //User
        cardConvertLead.RE_User_Id__c     = currentMainCard.user.id         != null ? String.valueOf(currentMainCard.user.id) : null;
        cardConvertLead.RE_User_Email__c = currentMainCard.user.email                  != null ? currentMainCard.user.email : null;  
        
        //조직
        cardConvertLead.RE_Team_Id__c = currentStack.team.id != null ? String.valueOf(currentStack.team.id) : null;
        cardConvertLead.RE_Team_Name__c = currentStack.team.name != null ? currentStack.team.name : null;
 
        //명함첩
        cardConvertLead.RE_Book_Id__c    = currentStack.book.id != null ? String.valueOf(currentStack.book.id) : null;
        cardConvertLead.RE_Book_Name__c = currentStack.book.name != null ? currentStack.book.name : null;
          
        //그룹
        cardConvertLead.RE_Group_Id__c = currentStack.groups[0].id != null ? String.valueOf(currentStack.groups[0].id) : null;
        cardConvertLead.RE_Group_Name__c = currentStack.groups[0].name != null ? currentStack.groups[0].name : null;
        
        //responsebody 원본
        cardConvertLead.RE_ResponseBody__c =  JSON.serializePretty(currentStack);
        
        //리멤버 연동 여부
        cardConvertLead.IsRemeberData__c = true;

        //명함 등록한 사람이 SFDC의 소유자로 매칭 -- 대기 11/21
        // User OwnerUser = [SELECT Id FROM User WHERE IsActive = true AND Remember_User_Id__c =: currentMainCard.user.id LIMIT 1];
        // if(OwnerUser != null){
        //     cardConvertLead.OwnerId = OwnerUser.Id;
        // }

        return cardConvertLead;
    }


    //API 요청 Date Time 형식으로 변환하는 메소드
    public static Datetime parseISO8601(String dateStr) {

        String[] dateTimeOffsetSplit = dateStr.split('T');
        String datePart = dateTimeOffsetSplit[0];                  // '2017-10-03'
        String timePart = dateTimeOffsetSplit[1].substring(0, 12); // '10:42:50.000'

        Datetime actualDatetime = Datetime.valueOf(datePart + ' ' + timePart);
        System.debug('Converted KST Datetime: ' + actualDatetime);

        return actualDatetime;

    }
    
    // 한글이 포함되어 있는지 확인하는 메소드
    private static Boolean containsHangul(String input) {

        String regexHangul = '[\\uac00-\\ud7af]';
        Pattern pattern = Pattern.compile(regexHangul);
        Matcher matcher = pattern.matcher(input);
        
        return matcher.find();  // 한글이 포함되면 true
    }
    
    

}