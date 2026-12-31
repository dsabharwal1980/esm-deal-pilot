/** ESM Deal Pilot tool: Deal desk */
public with sharing class EsmNxT_DealDesk {
    public class Input {
        @InvocableVariable(description='The discount Id') public String discountId;
        @InvocableVariable(description='Approve, Reject or Counter, only as the person decided') public String decision;
        @InvocableVariable(description='Why (needed to reject or counter)') public String comments;
        @InvocableVariable(description='The discount percent the approver would accept (Counter)') public Decimal counterValue;
    }
    @InvocableMethod(label='ESM Deal Pilot: Deal desk' description='Without a discountId: the discounts waiting for the person decision. With a discountId: the review (margin before and after against the threshold, risk summary, precedent). With a decision (Approve, Reject or Counter) it records the person decision on that exact discount.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(String.isBlank(i.discountId) ? EsmNxT.call('GET', 'approvals', null, null) : String.isBlank(i.decision) ? EsmNxT.call('GET', 'review', new Map<String, String>{ 'discountId' => i.discountId }, null) : EsmNxT.call('POST', 'discount/decide', null, new Map<String, Object>{ 'discountId' => i.discountId, 'decision' => i.decision, 'comments' => i.comments, 'counterValue' => i.counterValue, 'channel' => 'Coworker' }));
        return outs;
    }
}
