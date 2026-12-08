trigger Tri_SealList on Asset (before Insert, before Update, after Insert, after Update, after Delete) {

    new TriggerHandler_Seal().run();
}