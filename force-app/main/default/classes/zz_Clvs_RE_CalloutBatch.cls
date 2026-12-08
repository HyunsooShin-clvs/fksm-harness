public with sharing class zz_Clvs_RE_CalloutBatch implements Database.Batchable<Object>, Database.Stateful, Database.AllowsCallouts{
    
    private String startDt;
    private String endDt;

    private List<Integer> liLoop;
    private Integer scope = 0;

    private String startDateTime;
    private String endDateTime;
    private String start_at;
    private String end_at;  
    private String CLVS_BATCH_ID;

    private List<Contact> contactList;
    private Map<String,User> mUserEmailMap;

    private Integer totalStackCnt = 0;
    private Integer pStackCnt = 0; // 처리
    private Integer eStackCnt = 0; // 제외(삭제되거하 한 경우)
    private Integer contactCnt = 0; // 처리한 contact 

    public zz_Clvs_RE_CalloutBatch(List<Integer> liLoop, String startDateTime, String endDateTime) {
        this.liLoop = liLoop;
        this.startDateTime = startDateTime;
        this.endDateTime = endDateTime;
        this.start_at = 'start_at=' + startDateTime;
        this.end_at   = 'end_at=' + endDateTime;
        this.contactList = new List<Contact>();
        this.CLVS_BATCH_ID = Datetime.now().format('yyyyMMddHHmmssSSS');
        
        List<User> liUsers = [SELECT ID , Username, Name, Email, isRememberUser__c, Remember_User_Id__c, Remember_Book_Id__c FROM USER WHERE IsActive = true AND Email != null];
        this.mUserEmailMap = new Map<String,User>();
        for(User user : liUsers){
            this.mUserEmailMap.put(user.Email, user);
        }
        
    }

    public List<Object> start(Database.BatchableContext jobId){
        System.debug('============== zz_Clvs_RE_CalloutBatch start =============');
        System.debug('============== liLoop.size() = '+this.liLoop.size()+' =============');
        this.startDt = Datetime.now().format('yyyy-MM-dd HH:mm:ss.SSS');
        return this.liLoop;
    }

    public void execute(Database.BatchableContext jobId, List<Object> li){
        Set<String> liStackId = new Set<String>();
        System.debug('List<Object> li  ======');
        System.debug(JSON.serializePretty(li));

        for(Integer i = 0 ; i < li.size(); i++){
            
            try{
                // DateTime으로 변환하여 문자열 생성
                Integer page    = (Integer)li[i];
                Integer per     = 500;

                HttpRequest req = zz_Clvs_RememberCallout.setup();
                
                // ENDPOINT 변경하여 추가
                String endPoint = req.getEndpoint();
                req.setEndpoint(endPoint + '?page=' + page + '&per=' + per + '&' + start_at + '&' + end_at); 
                
                HttpResponse response = zz_Clvs_RememberCallout.send(req);
                String responseBody   = response.getBody();
                
                Map<String, Object> responseMap = (Map<String, Object>)JSON.deserializeUntyped(responseBody);

                if(response.getStatusCode() == 200){
                    System.debug('response Code ===' + response.getStatusCode() + 'response ==== ' + response.getBody());
                    // 주소 값 세팅
                    List<Object> stacks = (List<Object>)responseMap.get('stacks');
                    // System.debug(JSON.serializePretty(stacks));
                    for (Object stackObj : stacks) {
                        Map<String, Object> stackMap    = (Map<String, Object>)stackObj;
                        Map<String, Object> mainCardMap = stackMap != null && stackMap.containsKey('main_card') ? (Map<String, Object>)stackMap.get('main_card') : new Map<String,Object>();
                        Map<String, Object> addressMap  = mainCardMap != null && mainCardMap.containsKey('address') ? (Map<String, Object>)mainCardMap.get('address') : new Map<String,Object>();

                        if (addressMap.containsKey('default')) {
                            addressMap.put('cityAndState', addressMap.get('default'));
                            addressMap.remove('default');
                        }
                    }
                    String updatedJson = JSON.serialize(responseMap);
                            
                    //응답 값 변환 ( 모델링 )
                    zz_Clvs_RE_Model_CardStack apiResponse = (zz_Clvs_RE_Model_CardStack) JSON.deserialize(updatedJson, zz_Clvs_RE_Model_CardStack.class);
                    System.debug('stacks.size() : ' + apiResponse.stacks.size());
                    System.debug('metainfo_Total_Count : ' + apiResponse.metainfo.total_count + 'metainfo_Total_pages: ' + apiResponse.metainfo.total_pages);
                    System.debug('metainfo_Page : ' + apiResponse.metainfo.page);
                   
                    ///////////////////////////////////////////////////////////////////// 응답 값 받아서 모델링 완료  ///////////////////////////////////////////////////////////////////////////
                    //조회해 온 명함 데이터로 작업 시작
                    this.totalStackCnt += apiResponse.stacks.size();
                    for(Integer j=0; j<apiResponse.stacks.size(); j++){
                        zz_Clvs_RE_Model_CardStack.Stack currentStack = apiResponse.stacks[j];
                        
                        // trashed_at : 휴지통에 들어간 시간
                        // deleted_at : 삭제된 시간
                        if(currentStack.trashed_at == null && currentStack.deleted_at == null){
                            // zz_Clvs_RE_Model_CardStack.MainCard currentMainCard = currentStack.main_card;
                            String stackId = String.valueOf(currentStack.id);
                            liStackId.add(stackId);
                            this.pStackCnt++;
                        } else {
                            this.eStackCnt++;
                        }
                    }
                    System.debug('liStackId.size() : ' + liStackId.size());
                    
                    //변환 대상 개체에 따라 분기 처리 ( Lead 또는 Contact ) -- 제외
                    //String convertTargetObject  = CustomSetupOBJ.ConvertTargetObject__c;
                    upsertConvertContact(liStackId, apiResponse);
                    
                }

            } catch (Exception e){
                System.debug('e.getMessage() 확인 -- ' + e.getMessage());

                // logObj.className = 'zz_Clvs_RE_CalloutQueable';
                // logObj.status = 'Error';
                // logObj.errorMessage = e.getMessage();
                // logObj.startTime = Datetime.now();
                // logObj.endpoint = null;
                
            } 
        }
    }


    public void finish(Database.BatchableContext jobId){
        System.debug('========== zz_Clvs_RE_CalloutBatch finish =============');
        
        this.endDt = Datetime.now().format('yyyy-MM-dd HH:mm:ss.SSS');
        System.debug('Start Date Time => ' + this.startDt );
        System.debug('End Date Time => ' + this.endDt);

        System.debug('totalStackCnt : ' + this.totalStackCnt);
        System.debug('pStackCnt : ' + this.pStackCnt);
        System.debug('eStackCnt : ' + this.eStackCnt);
        System.debug('contactCnt : ' + this.contactCnt);
        System.debug('CLVS_BATCH_ID ========> ' + this.CLVS_BATCH_ID);
        
       String batchId = Database.executeBatch(new zz_Clvs_RE_Card_ImageBatch(this.CLVS_BATCH_ID),1);
       System.debug('zz_Clvs_RE_Card_ImageBatch JOB ID : ' + batchId);

    }
    public void upsertConvertContact(Set<String> liStackId, zz_Clvs_RE_Model_CardStack apiResponse){
    System.debug('upsertConvertContact upsertConvertContact upsertConvertContact');
        List<Contact> contactList = [ SELECT Id, RE_CreateAt__c, RE_LastModifiedDate__c, Title, LastName, Department, MobilePhone, AccountId, Account.Name, Account.Cust_Name_Official__c,
                                      RE_CardMemo__c,  Fax,  Email, MailingState, MailingCity, MailingStreet, RE_StackID__c, RE_CardID__c, RE_CardFront__c, RE_CardBack__c 
                                      FROM Contact 
                                      WHERE RE_StackID__c = :liStackId ];

        
        Set<String> sCompNameSet = new Set<String>();

         for(Integer i=0; i<apiResponse.stacks.size(); i++){
            // System.debug('=========');
            // System.debug(JSON.serializePretty(apiResponse.stacks[i]));
            if(apiResponse.stacks[i].main_card != null && apiResponse.stacks[i].main_card.company !=null){
                String cName = apiResponse.stacks[i].main_card.company;
                sCompNameSet.add(cName);
            }
            
        }
        

        List<Account> liAcctList = [ SELECT Id, Name, Cust_Name_Official__c FROM Account WHERE Name IN :sCompNameSet OR Cust_Name_Official__c IN :sCompNameSet ];
        Map<String, String> mFindAccountMap = new Map<String, String>();
        Map<String, String> mFindAccountOfficialMap = new Map<String, String>();

        for(Account acct : liAcctList){
            if(!mFindAccountMap.containskey(acct.Name)){
                mFindAccountMap.put(acct.Name, acct.Id);
            }
            if(!mFindAccountOfficialMap.containskey(acct.Cust_Name_Official__c)){
                mFindAccountOfficialMap.put(acct.Cust_Name_Official__c, acct.Id);
            }
        }


        Map<String, Contact> cardContactMap = new Map<String, Contact>();
        // Map<String, Id> contactAcctMap = new Map<String, String>();
        for(Contact contact : contactList){
            cardContactMap.put(contact.RE_StackID__c, contact);
            // if(!contactAcctMap.containskey(contact.Account.Name)){
            //     contactAcctMap.put(contact.Account.Name, contact.AccountId);
            // }
             if(!mFindAccountMap.containskey(contact.Account.Name)){
                mFindAccountMap.put(contact.Account.Name, contact.AccountId);
            }
            if(!mFindAccountOfficialMap.containskey(contact.Account.Cust_Name_Official__c)){
                mFindAccountOfficialMap.put(contact.Account.Cust_Name_Official__c, contact.AccountId);
            }
        }

        System.debug('UpsertConvertContact contactList.size === ' + contactList.size());
        // System.debug(JSON.serializePretty(contactList));
        System.debug('UpsertConvertContact cardContactMap.size === ' + cardContactMap.size());
        // System.debug(JSON.serializePretty(cardContactMap));

        List<Contact> updateContactList = new List<Contact>();

        for(Integer i=0; i<apiResponse.stacks.size(); i++){
            zz_Clvs_RE_Model_CardStack.Stack currentStack = apiResponse.stacks[i];
            System.debug('currentStack.trashed_at : ' + currentStack.trashed_at );
            System.debug('currentStack.deleted_at : ' + currentStack.deleted_at );

            if(currentStack.trashed_at == null && currentStack.deleted_at == null && currentStack.main_card != null){
                zz_Clvs_RE_Model_CardStack.MainCard currentMainCard = currentStack.main_card;
                String stackId = String.valueOf(currentStack.id);

                // Id contactAcctId = contactAcctMap.get(currentMainCard.company);
                // Id contactAcctId = mFindAccountMap.containsKey(currentMainCard.company) ? mFindAccountMap.get(currentMainCard.company).Id : contactAcctMap.get(currentMainCard.company);
                Id contactAcctId = null;
                
                if(currentMainCard.company != null){
                    if(mFindAccountMap.containsKey(currentMainCard.company)){
                        contactAcctId = mFindAccountMap.get(currentMainCard.company);
                    } else if (mFindAccountOfficialMap.containsKey(currentMainCard.company)){
                        contactAcctId = mFindAccountOfficialMap.get(currentMainCard.company);
                    }
                }
                
                
                //연락처 Update 또는 Isnert 작업
                if (cardContactMap != null && cardContactMap.containsKey(stackId)) {
                    Contact existingContact = cardContactMap.get(stackId);
                    
                    if(existingContact.RE_LastModifiedDate__c < zz_Clvs_RememberCallout.parseISO8601(currentMainCard.updated_at)){
                        Contact updateTargetContact = cardConvertContact(existingContact.Id, contactAcctId, currentMainCard, currentStack); //기존 연락처 Update
                    
                        String reEmail = updateTargetContact.RE_User_Id__c;
                        if(this.mUserEmailMap.containsKey(reEmail)){
                            updateTargetContact.OwnerId = this.mUserEmailMap.get(reEmail).Id;
                        }
                        updateContactList.add(updateTargetContact);
                    }
                    System.debug('최종 update일이 동일하여 제외된 명함 정보 확인 ---' + currentMainCard.name + '  MainCardId===' + currentMainCard.id);
                    
                }else{
                    Contact updateTargetContact = cardConvertContact(null, contactAcctId, currentMainCard, currentStack); //새로운 연락처 Insert
                    
                    String reEmail = updateTargetContact.RE_User_Id__c;

                    if(this.mUserEmailMap.containsKey(reEmail)){
                        updateTargetContact.OwnerId = this.mUserEmailMap.get(reEmail).Id;
                    }

                    System.debug('새로운 연락처 Insert 데이터===');
                    //System.debug(JSON.serializePretty(updateTargetContact));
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
                    System.debug('UPSERT SUCCESS CONTACT ID === ' + upsertResult.getId());       
                    this.contactCnt++;             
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


    

    public Contact cardConvertContact(Id updateTargetId, Id contactAcctId, zz_Clvs_RE_Model_CardStack.MainCard currentMainCard, zz_Clvs_RE_Model_CardStack.Stack currentStack){

        Contact cardConvertContact = new Contact();

        cardConvertContact.Id         = updateTargetId != null             ? updateTargetId             : null;  //연락처 ID
        
        //cardConvertContact.Department = currentMainCard.department != null ? currentMainCard.department : null;  //부서

        if(currentMainCard != null){
            cardConvertContact.Department__c = currentMainCard.department != null ? currentMainCard.department : null;  //부서
            cardConvertContact.Title      = currentMainCard.position   != null ? currentMainCard.position   : null;  //직급
            cardConvertContact.Email      = currentMainCard.email      != null && Clvs_Util.isValidEmailPattern(currentMainCard.email)? currentMainCard.email      : null;  //이메일
            cardConvertContact.LastName   = currentMainCard.name       != null ? currentMainCard.name       : null;  //이름
            cardConvertContact.Phone           = currentMainCard.tel.national_number    != null ? Clvs_Util.formatPhoneNumber(currentMainCard.tel.national_number)    : null; //유선전환
            cardConvertContact.MobilePhone     = currentMainCard.mobile.national_number != null ? Clvs_Util.formatPhoneNumber(currentMainCard.mobile.national_number) : null; //휴대폰
            cardConvertContact.Fax             = currentMainCard.fax.national_number    != null ? Clvs_Util.formatPhoneNumber(currentMainCard.fax.national_number)    : null; //팩스

            cardConvertContact.RE_Compnay__c          = currentMainCard.company    != null ? currentMainCard.company     : null;              //명함 회사
            cardConvertContact.RE_CreateAt__c         = currentMainCard.created_at != null ? zz_Clvs_RememberCallout.parseISO8601(currentMainCard.created_at) : null; //명함 생성일
            cardConvertContact.RE_LastModifiedDate__c = currentMainCard.updated_at != null ? zz_Clvs_RememberCallout.parseISO8601(currentMainCard.updated_at) : null; //명함 최종수정일
            cardConvertContact.RE_CardID__c = currentMainCard.id              != null ? String.valueOf(currentMainCard.id) : null;          //명함 Id
            //명함 User
            cardConvertContact.RE_User_Id__c     = currentMainCard.user.id         != null ? String.valueOf(currentMainCard.user.id) : null;     //리멤버 Id
            cardConvertContact.RE_User_Email__c = currentMainCard.user.email                  != null ? currentMainCard.user.email : null;       //리멤버 user 이메일

            //명함 이미지
            cardConvertContact.RE_CardFront__c       = currentMainCard.image_url.front != null ? currentMainCard.image_url.front : null;             //명함 앞
            cardConvertContact.RE_CardBack__c        = currentMainCard.image_url.back  != null ? currentMainCard.image_url.back : null;              //명함 뒤
            cardConvertContact.RE_CardFront_Url__c       = currentMainCard.image_url.front != null ? currentMainCard.image_url.front : null;             //명함 앞
            cardConvertContact.RE_CardBack_Url__c        = currentMainCard.image_url.back  != null ? currentMainCard.image_url.back : null;              //명함 뒤



            // 주소
            if(zz_Clvs_RememberCallout.containsHangul(currentMainCard.address.cityAndState)){

                String[] adressSplit = currentMainCard.address.cityAndState != null ? currentMainCard.address.cityAndState.split(' ', 3) : null;
                String detailAddress = currentMainCard.address.detail != null ? currentMainCard.address.detail : null;
        
                cardConvertContact.MailingState = adressSplit != null && adressSplit.size() > 0 ? adressSplit[0] : null; // 주소(시/도)
                cardConvertContact.MailingCity = adressSplit != null && adressSplit.size() > 1 ? adressSplit[1] : null;  // 주소(시/군/구)
                cardConvertContact.MailingStreet = adressSplit != null && adressSplit.size() > 2 ? adressSplit[2] + detailAddress : detailAddress;//상세주소
                
            }else{
                cardConvertContact.RE_English_Address__c = currentMainCard.address.cityAndState + ' ' + currentMainCard.address.detail;
            }
        }

        cardConvertContact.RE_CardMemo__c         = currentStack.memos.size()  != 0    ? currentStack.memos[0].value : null;              //명함 메모
              

        //명함 Id
        cardConvertContact.RE_StackID__c = currentStack.id                != null ? String.valueOf(currentStack.id) : null;             //스택 Id
        
        
        
        //조직
        if(currentStack.team != null){
            cardConvertContact.RE_Team_Id__c = currentStack.team.id != null ? String.valueOf(currentStack.team.id) : null;
            cardConvertContact.RE_Team_Name__c = currentStack.team.name != null ? currentStack.team.name : null;
        }
        
        //명함첩
        
        if(currentStack.book != null){
            cardConvertContact.RE_Book_Id__c    = currentStack.book.id != null ? String.valueOf(currentStack.book.id) : null;
            cardConvertContact.RE_Book_Name__c = currentStack.book.name != null ? currentStack.book.name : null;
        }
        
        
        //그룹
        // cardConvertContact.RE_Group_Id__c = currentStack.groups[0].id != null ? String.valueOf(currentStack.groups[0].id) : null;
        // cardConvertContact.RE_Group_Name__c = currentStack.groups[0].name != null ? currentStack.groups[0].name : null;
        
        if(currentStack.groups != null && currentStack.groups.size() > 0){
            if(currentStack.groups[0].id != null){
                cardConvertContact.RE_Group_Id__c = String.valueOf(currentStack.groups[0].id);
            }
            if(currentStack.groups[0].name != null){
                cardConvertContact.RE_Group_Name__c = currentStack.groups[0].name;
            }
        }
        
        //리멤버 연동 명함 여부
        cardConvertContact.IsRemeberData__c = true;

        //계정 Id
        if(contactAcctId != null){
            cardConvertContact.AccountId = contactAcctId;
        }
        
        //responsebody 원본
        cardConvertContact.RE_ResponseBody__c =  JSON.serializePretty(currentStack);

        cardConvertContact.RE_CLVS_Batch_Id__c = this.CLVS_BATCH_ID;

        if(String.isBlank(cardConvertContact.LastName)){
            cardConvertContact.LastName = '[리멤버 이름없음]';
        }

        return cardConvertContact;
    }


}