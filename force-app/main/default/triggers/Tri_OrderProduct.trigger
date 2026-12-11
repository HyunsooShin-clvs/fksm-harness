trigger Tri_OrderProduct on OrderProduct__c(
  after insert,
  after update,
  after delete
) {
  new TriggerHandler_OrderProduct().run();
}
