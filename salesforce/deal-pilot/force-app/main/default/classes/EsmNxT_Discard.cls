/** ESM Deal Pilot tool: Discard a prepared change */
public with sharing class EsmNxT_Discard {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id') public String quoteId;
        @InvocableVariable(description='The prepared change run Id') public String runId;
    }
    @InvocableMethod(label='ESM Deal Pilot: Discard a prepared change' description='Throws away a prepared change; the quote was never changed.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'discard', null, new Map<String, Object>{ 'quoteId' => i.quoteId, 'runId' => i.runId }));
        return outs;
    }
}
