/** Distance pricing, one site per transaction (an ESM edit of the site's product uses most of a transaction's queries). A batch is not limited by the depth of the queueable chain it starts from. */
public with sharing class EsmNx_DistanceBatch implements Database.Batchable<Integer>, Database.AllowsCallouts {
    Id q; Integer n;
    public EsmNx_DistanceBatch(Id q, Integer n) { this.q = q; this.n = n; }
    public Iterable<Integer> start(Database.BatchableContext bc) { List<Integer> out = new List<Integer>(); for (Integer i = 0; i < n; i++) out.add(i); return out; }
    public void execute(Database.BatchableContext bc, List<Integer> scope) { for (Integer i : scope) EsmNx_Sites.distanceStep(q); }
    public void finish(Database.BatchableContext bc) {
        Integer waiting = 0; try { waiting = EsmNx_Sites.sweepOld(q); } catch (Exception e) { waiting = 1; }
        if (waiting > 0 && !Test.isRunningTest()) System.enqueueJob(new EsmNx_Sites.SweepJob(q, 0), 1);   // ESM's copies not all there yet: look again shortly
        // sites added while this ran: carry on with them (still the only runner); otherwise the runner is free
        Integer left = EsmNxA_SiteGroups.remaining(q);
        if (left > 0 && !Test.isRunningTest()) Database.executeBatch(new EsmNx_DistanceBatch(q, left), 1); else EsmNx_Sites.releaseRunner(q);
        EsmNx.changed(q, null, null, 'distance');
    }
}
