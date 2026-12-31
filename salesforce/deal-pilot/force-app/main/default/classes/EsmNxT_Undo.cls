/** ESM Deal Pilot tool: Undo an applied change */
public with sharing class EsmNxT_Undo {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id') public String quoteId;
        @InvocableVariable(description='The applied change run Id') public String runId;
    }
    @InvocableMethod(label='ESM Deal Pilot: Undo an applied change' description='Reverses an applied change through ESM, only when the person asked.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'undo', null, new Map<String, Object>{ 'quoteId' => i.quoteId, 'runId' => i.runId }));
        return outs;
    }
}
