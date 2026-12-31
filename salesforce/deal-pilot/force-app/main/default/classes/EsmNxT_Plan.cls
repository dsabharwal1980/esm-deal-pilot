/** ESM Deal Pilot tool: Plan status or apply */
public with sharing class EsmNxT_Plan {
    public class Input {
        @InvocableVariable(description='The plan taskId') public String taskId;
        @InvocableVariable(description='True only when the person asked to apply the plan') public Boolean apply;
    }
    @InvocableMethod(label='ESM Deal Pilot: Plan status or apply' description='The plan summary (rows read, matched, new sites, need input, accepted). With apply true and the person approval, ESM creates the accepted sites, groups and offers in fixed steps.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(i.apply == true ? EsmNxT.call('POST', 'plan/apply', null, new Map<String, Object>{ 'taskId' => i.taskId }) : EsmNxT.call('GET', 'plan', new Map<String, String>{ 'taskId' => i.taskId, 'size' => '10' }, null));
        return outs;
    }
}
