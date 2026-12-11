trigger Tri_SealList on Asset(
  before insert,
  before update,
  after insert,
  after update,
  after delete
) {
  new TriggerHandler_Seal().run();
}
