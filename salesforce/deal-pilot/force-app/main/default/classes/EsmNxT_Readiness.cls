/** ESM Deal Pilot tool: Ready to order */
public with sharing class EsmNxT_Readiness {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id') public String quoteId;
    }
    @InvocableMethod(label='ESM Deal Pilot: Ready to order' description='Read-only. Whether the quote is ready to order: what blocks it and what is worth a look, each with a fix, and what ESM will create (master order and suborders).')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('GET', 'readiness', new Map<String, String>{ 'quoteId' => i.quoteId }, null));
        return outs;
    }
}
