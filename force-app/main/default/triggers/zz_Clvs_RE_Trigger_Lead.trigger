trigger zz_Clvs_RE_Trigger_Lead on Lead (after update) {

    List<Lead> liNewItems = Trigger.new;
    //List<Lead> liOldItems = Trigger.old;

    
    Set<Id>  updateTargetContactId = new Set<Id> ();

    if(Trigger.isAfter){

        if(Trigger.isUpdate){

            for(Lead lead : liNewItems){
                //리멤버 연동된 명함정보가 변환될 때
                if(lead.IsRemeberData__c && lead.IsConverted ){
                    updateTargetContactId.add(lead.ConvertedContactId);
                }
            }
            
            if(updateTargetContactId != null){
            List<Contact> litargetContact = [SELECT Id, MobilePhone, Phone, RE_LastModifiedDate__c, RE_CardMemo__c,  LastName, Department, Department__c, Title, MailingState, MailingCity, MailingStreet, RE_CardID__c, RE_CardFront__c, RE_CardBack__c, Fax, IsRemeberData__c
                                       FROM Contact 
                                       WHERE Id =: updateTargetContactId ];


                Map<String, Contact> contactMapping = new Map<String, Contact>();  
    
                for(Contact contact : litargetContact){
                    contactMapping.put(Contact.Id, contact);
                }
    
                if(contactMapping != null){
    
                    List<Contact> updateContact = new List<Contact>();
                    for(Lead lead : liNewItems){
                        Contact currentContact = contactMapping.get(lead.ConvertedContactId);
        
                        if(currentContact != null && lead.RE_LastModifiedDate__c != currentContact.RE_LastModifiedDate__c){
                            currentContact.Department = lead.Department__c;
                            currentContact.Title = lead.Title;
                            currentContact.Email = lead.Email;
                            currentContact.LastName = lead.LastName;
                            currentContact.Phone = lead.Phone;
                            currentContact.MobilePhone = lead.MobilePhone;
                            currentContact.Fax = lead.Fax;

                            currentContact.RE_Compnay__c = lead.RE_Compnay__c;
                            currentContact.RE_CardMemo__c = lead.RE_CardMemo__c;
                            currentContact.RE_CreateAt__c = lead.RE_CreateAt__c;
                            currentContact.RE_LastModifiedDate__c = lead.RE_LastModifiedDate__c;

                            currentContact.MailingState = lead.State;
                            currentContact.MailingCity = lead.City;
                            currentContact.MailingStreet = lead.Street;

                            currentContact.RE_English_Address__c = lead.RE_English_Address__c;
        
                            currentContact.RE_User_Id__c = lead.RE_User_Id__c;
                            currentContact.RE_User_Email__c = lead.RE_User_Email__c;

                            currentContact.RE_CardFront__c = lead.RE_CardFront__c;
                            currentContact.RE_CardBack__c = lead.RE_CardBack__c;

                            currentContact.RE_StackID__c = lead.RE_StackID__c;
                            currentContact.RE_CardID__c = lead.RE_CardID__c;
                            
                             //리멤버 연동 명함 여부
                            currentContact.IsRemeberData__c = true;

                            //조직
                            currentContact.RE_Team_Id__c = lead.RE_Team_Id__c;
                            currentContact.RE_Team_Name__c = lead.RE_Team_Name__c;

                            //명함첩
                            currentContact.RE_Book_Id__c    = lead.RE_Book_Id__c;
                            currentContact.RE_Book_Name__c = lead.RE_Book_Name__c;
                            
                            //그룹
                            currentContact.RE_Group_Id__c = lead.RE_Group_Id__c;
                            currentContact.RE_Group_Name__c = lead.RE_Group_Name__c;
        
                            updateContact.add(currentContact);
                        }
        
                    }
    
                    if(updateContact != null){
                        update updateContact;
                    }
                }
            }


        }


    }
}