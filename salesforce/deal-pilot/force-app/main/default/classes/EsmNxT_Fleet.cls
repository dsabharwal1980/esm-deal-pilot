/** ESM Deal Pilot tool: Add mobile lines */
public with sharing class EsmNxT_Fleet {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id') public String quoteId;
        @InvocableVariable(description='How many lines on which plan') public String plans;
        @InvocableVariable(description='Optional subscriber names') public String names;
    }
    @InvocableMethod(label='ESM Deal Pilot: Add mobile lines' description='The Fleet Agent prepares mobile lines from an intent such as 7 PRO+, 20 Enhanced, 8 PRO: lines per plan grouped by plan, then each plan priced by ESM on its group. Nothing changes until applied.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'fleet', null, new Map<String, Object>{ 'quoteId' => i.quoteId, 'plans' => i.plans, 'names' => i.names }));
        return outs;
    }
}
