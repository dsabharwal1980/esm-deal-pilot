/** ESM Deal Pilot tool: Apply a prepared change */
public with sharing class EsmNxT_Apply {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id') public String quoteId;
        @InvocableVariable(description='The prepared change run Id') public String runId;
    }
    @InvocableMethod(label='ESM Deal Pilot: Apply a prepared change' description='Applies a prepared change through ESM, only when the person asked to apply it. A second apply of the same change never writes twice.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'apply', null, new Map<String, Object>{ 'quoteId' => i.quoteId, 'runId' => i.runId }));
        return outs;
    }
}
