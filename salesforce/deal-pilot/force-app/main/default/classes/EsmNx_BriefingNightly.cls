/** The overnight Briefing Agent: prepares the seller's likely next changes on their quotes and resumes stalled processes. */
public with sharing class EsmNx_BriefingNightly implements Schedulable {
    public void execute(SchedulableContext sc) { System.enqueueJob(new Job()); }
    public class Job implements Queueable, Database.AllowsCallouts { public void execute(QueueableContext qc) { EsmNx_Briefing.prepareMyWork(); } }
    public static String schedule() { return System.schedule('ESM Deal Pilot – overnight briefing' + (Test.isRunningTest() ? ' test' : ''), '0 30 5 * * ?', new EsmNx_BriefingNightly()); }
}
