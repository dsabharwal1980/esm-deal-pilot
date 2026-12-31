/** ESM Deal Pilot tool: Plan from a document */
public with sharing class EsmNxT_PlanFromDocument {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id, or empty for a new quote') public String quoteId;
        @InvocableVariable(description='The customer, when it is a new quote') public String customer;
        @InvocableVariable(description='The document name') public String fileName;
        @InvocableVariable(description='The text of the RFP or email') public String text;
    }
    @InvocableMethod(label='ESM Deal Pilot: Plan from a document' description='The Quote Planning Agent reads a customer RFP or email text into a plan of sites, groups and offers to review; nothing is created. Returns the taskId to follow with plan_status.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'plan/start', null, new Map<String, Object>{ 'quoteId' => i.quoteId, 'customer' => i.customer, 'fileName' => i.fileName, 'text' => i.text }));
        return outs;
    }
}
