trigger Tri_ActionItem on Action_Item__c (after insert, after update) {
    new TriggerHandler_ActionItem().run();
}