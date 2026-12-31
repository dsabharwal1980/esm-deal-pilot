/** ESM Deal Pilot tool: Today */
public with sharing class EsmNxT_Today {
    public class Input {
        @InvocableVariable(description='Optional: needing, access, nooffer, discounts, ready or all, to list only those quotes') public String tile;
    }
    @InvocableMethod(label='ESM Deal Pilot: Today' description='Read-only. What needs the person today across their ESM quotes: tiles (quotes needing them, access still to check, locations with no offer, discounts waiting, ready to order), each quote with a plain-word reason, work the agents prepared, and approvals waiting. Use it first when no quote is named.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(String.isBlank(i.tile) ? EsmNxT.call('GET', 'today', null, null) : EsmNxT.call('GET', 'quotes', new Map<String, String>{ 'tile' => i.tile }, null));
        return outs;
    }
}
