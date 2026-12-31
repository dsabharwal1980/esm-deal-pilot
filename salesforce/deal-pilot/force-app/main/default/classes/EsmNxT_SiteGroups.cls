/** ESM Deal Pilot tool: Site groups (ESM Reimagined use case 2) */
public with sharing class EsmNxT_SiteGroups {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id') public String quoteId;
    }
    @InvocableMethod(label='ESM Deal Pilot: Site groups' description='Read-only. A multi-site quote by site group: each site with its own products and price, distance band and new-build charge, installation planning and date, which sites are ready to order, quote approval status and the last changes. Changes are made by the person on the Site groups page.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('GET', 'sites', new Map<String, String>{ 'quoteId' => i.quoteId }, null));
        return outs;
    }
}
