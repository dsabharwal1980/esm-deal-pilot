/** ESM Deal Pilot tool: Desk sale (ESM Reimagined use case 1) */
public with sharing class EsmNxT_DeskSale {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id') public String quoteId;
    }
    @InvocableMethod(label='ESM Deal Pilot: Desk sale' description='Read-only. The desk sale on a one-site quote: address check, basket with prices and the meal deal, contract status, details still missing, checkout (appointments, billing, credit) and what still holds the order. Changes are made by the person on the Desk sale page.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('GET', 'desk', new Map<String, String>{ 'quoteId' => i.quoteId }, null));
        return outs;
    }
}
