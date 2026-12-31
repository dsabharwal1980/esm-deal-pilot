/** ESM Deal Pilot tool: What can I do */
public with sharing class EsmNxT_Capabilities {
    public class Input {
        @InvocableVariable(description='Optional: Read, Change, Create or Start') public String kind;
    }
    @InvocableMethod(label='ESM Deal Pilot: What can I do' description='Read-only. The registered ESM capabilities (Read, Change, Create, Start), each with its versioned contract and inputs. Choose from these; never invent a capability.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('GET', 'registry', new Map<String, String>{ 'kind' => i.kind, 'surface' => 'Coworker' }, null));
        return outs;
    }
}
