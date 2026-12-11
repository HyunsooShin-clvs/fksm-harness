trigger Tri_CaseRemark on Case_Remark__c(
  before insert,
  after insert,
  before update,
  after update,
  before delete,
  after delete
) {
  new TriggerHandler_CaseRemark().run();

}
