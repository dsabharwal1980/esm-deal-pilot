/** ESM Deal Pilot tool: Ask */
public with sharing class EsmNxT_Ask {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id, if a quote is meant') public String quoteId;
        @InvocableVariable(description='The request, in the person own words') public String text;
    }
    @InvocableMethod(label='ESM Deal Pilot: Ask' description='Asks about a quote, the day or the catalogue in the person own words, or asks for a change. ESM answers from the quote, or prepares the change and prices it (nothing changes until applied). Returns a question with real choices when something is missing.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'ask', null, new Map<String, Object>{ 'quoteId' => i.quoteId, 'text' => i.text }));
        return outs;
    }
}
