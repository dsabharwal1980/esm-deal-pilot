/** ESM Deal Pilot tool: Prepare a change */
public with sharing class EsmNxT_Prepare {
    public class Input {
        @InvocableVariable(description='The Enterprise Quote Id (empty only for Start_Deal)') public String quoteId;
        @InvocableVariable(description='The capability name exactly as listed') public String capability;
        @InvocableVariable(description='The inputs as JSON') public String inputsJson;
        @InvocableVariable(description='Answers to the questions it asked, as JSON') public String answersJson;
        @InvocableVariable(description='The run being answered, if any') public String runId;
    }
    @InvocableMethod(label='ESM Deal Pilot: Prepare a change' description='Prepares a change through a registered Change, Create or Start capability, priced by ESM in the background; nothing on the quote changes. Answers to questions go in answersJson.')
    public static List<EsmNxT.Output> run(List<Input> inputs) {
        List<EsmNxT.Output> outs = new List<EsmNxT.Output>();
        for (Input i : inputs) outs.add(EsmNxT.call('POST', 'prepare', null, new Map<String, Object>{ 'quoteId' => i.quoteId, 'capability' => i.capability, 'inputs' => EsmNxT.obj(i.inputsJson), 'answers' => EsmNxT.obj(i.answersJson), 'replaces' => i.runId }));
        return outs;
    }
}
