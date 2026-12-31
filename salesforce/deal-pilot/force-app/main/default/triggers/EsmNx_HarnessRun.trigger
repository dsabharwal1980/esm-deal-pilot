/** ESM Deal Pilot: a harness run changed status -> its write intent follows, and the process it belongs to moves on. Never blocks the run. */
trigger EsmNx_HarnessRun on ESM_Harness_Run__c (before update, after insert, after update) {
    if (Trigger.isBefore) EsmNx_Coordinator.lineFree(Trigger.new);
    else EsmNx_Coordinator.onRuns(Trigger.new, Trigger.oldMap);
}
