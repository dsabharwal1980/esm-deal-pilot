/** ESM Deal Pilot tool: Start a deal */
public with sharing class EsmNxT_StartDeal {
    public class Input {
        @InvocableVariable(description='The customer name') public String customer;
    }
    @InvocableMethod(label='ESM Deal Pilot: Start a deal' description='Read-only. Works out whether a customer is a prospect, an existing customer with installed services, or a renewal, and says which start fits and why.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'startdeal', null, new Map<String, Object>{ 'customer' => i.customer }));
        return outs;
    }
}
