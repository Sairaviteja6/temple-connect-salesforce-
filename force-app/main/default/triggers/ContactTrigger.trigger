/**
 * @description Delegates Devotee Contact preparation & sharing to ContactTriggerHandler.
 */
trigger ContactTrigger on Contact (before insert, before update, after insert, after update) {
    new ContactTriggerHandler().run();
}
