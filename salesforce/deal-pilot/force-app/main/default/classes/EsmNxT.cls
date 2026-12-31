/** ESM Deal Pilot tools (MCP / Agentforce Coworker): every tool goes through the same admission API as the app, as the signed-in person. */
public with sharing class EsmNxT {
    public class Output {
        @InvocableVariable(description='What happened, in plain words, to relay to the person (with Ids to use next).') public String text;
        @InvocableVariable(description='The full result as JSON.') public String json;
        @InvocableVariable(description='Set when it could not be done, with the reason.') public String error;
    }
    public static Output call(String method, String route, Map<String, String> params, Map<String, Object> body) {
        Output o = new Output();
        try {
            if (body != null) body.put('surface', 'Coworker');
            Map<String, Object> r = EsmNxApi.handle(method, route, params == null ? new Map<String, String>{ 'surface' => 'Coworker' } : params, body);
            if (r.containsKey('error') && r.size() == 1) { o.error = String.valueOf(r.get('error')); return o; }
            o.json = JSON.serialize(r).left(100000);
            o.text = describe(r);
        } catch (Exception e) { o.error = e.getMessage(); }
        return o;
    }
    /** One readable summary for any answer: card title and figures, a question with its choices, a task's progress, or the main list. */
    public static String describe(Map<String, Object> r) {
        List<String> out = new List<String>();
        Map<String, Object> card = EsmNx.mapOf(r.get('card')), res = EsmNx.mapOf(r.get('result'));
        if (r.get('greeting') != null) {
            out.add(r.get('greeting') + ' ' + r.get('lead'));
            for (Object t : EsmNx.listOf(r.get('tiles'))) { Map<String, Object> m = (Map<String, Object>) t; out.add('- ' + m.get('title') + ': ' + m.get('count')); }
            for (Object q : EsmNx.listOf(r.get('quotes'))) { Map<String, Object> m = (Map<String, Object>) q; out.add('* ' + m.get('name') + ' (quoteId ' + m.get('id') + '): ' + m.get('reason')); }
            for (Object p : EsmNx.listOf(r.get('prepared'))) { Map<String, Object> m = (Map<String, Object>) p; out.add('Prepared: ' + m.get('title') + (m.get('quoteName') == null ? '' : ' on ' + m.get('quoteName')) + (m.get('runId') == null ? '' : ' (runId ' + m.get('runId') + ')')); }
            for (Object a : EsmNx.listOf(r.get('approvals'))) { Map<String, Object> m = (Map<String, Object>) a; out.add('Your decision: ' + m.get('name') + ' (discountId ' + m.get('discountId') + ')'); }
        }
        if (r.get('kind') == 'navigate') out.add('Open ' + r.get('quoteName') + ' (quoteId ' + r.get('quoteId') + ').');
        if (card.get('title') != null) out.add(String.valueOf(card.get('title')) + (card.get('subtitle') == null ? '' : ' · ' + card.get('subtitle')));
        if (card.get('hasComparison') == true) out.add('Now ' + card.get('nowRecurring') + ' → after ' + card.get('afterRecurring') + (card.get('deltaLabel') == null ? '' : ' (' + card.get('deltaLabel') + ')'));
        for (Object s : EsmNx.listOf(card.get('stats'))) { Map<String, Object> m = (Map<String, Object>) s; out.add(m.get('label') + ': ' + m.get('value')); }
        for (Object s : EsmNx.listOf(card.get('items'))) { Map<String, Object> m = (Map<String, Object>) s; if (out.size() < 25) out.add('- ' + m.get('title') + (m.get('value') == null || String.valueOf(m.get('value')).trim() == '' ? '' : ': ' + m.get('value'))); }
        if (res.get('status') != null) out.add('Status: ' + res.get('status') + (res.get('runId') == null ? '' : ' (runId ' + res.get('runId') + ')') + (res.get('message') == null ? '' : ' · ' + res.get('message')));
        for (Object q : EsmNx.listOf(res.get('questions'))) {
            Map<String, Object> m = (Map<String, Object>) q; List<String> opts = new List<String>();
            for (Object op : EsmNx.listOf(m.get('options'))) opts.add(String.valueOf(((Map<String, Object>) op).get('label')));
            out.add('Question (' + m.get('input') + '): ' + m.get('prompt') + (opts.isEmpty() ? '' : ' Choices: ' + String.join(opts, ' | ')));
        }
        if (r.get('taskId') != null && r.get('status') != null) out.add('Task ' + r.get('name') + ' (taskId ' + r.get('taskId') + '): ' + r.get('status') + (r.get('progressText') == null ? '' : ' · ' + r.get('progressText')));
        if (r.get('headline') != null) out.add(String.valueOf(r.get('headline')));
        for (Object b : EsmNx.listOf(r.get('blocking'))) out.add('Blocks ordering: ' + ((Map<String, Object>) b).get('label'));
        for (Object b : EsmNx.listOf(r.get('open'))) out.add('Worth a look: ' + ((Map<String, Object>) b).get('label'));
        if (r.get('summary') instanceof Map<String, Object>) { Map<String, Object> s = (Map<String, Object>) r.get('summary'); out.add(s.get('extracted') + ' rows read · ' + s.get('matched') + ' on the quote · ' + s.get('newSites') + ' new sites · ' + s.get('needsInput') + ' need input · ' + s.get('accepted') + ' accepted'); }
        if (r.get('summary') instanceof String) out.add('Risk summary: ' + r.get('summary'));
        if (r.get('margin') != null) { Map<String, Object> m = EsmNx.mapOf(r.get('margin')); out.add('Margin ' + m.get('marginBefore') + '% → ' + m.get('marginAfter') + '% (threshold ' + r.get('threshold') + '%)'); }
        for (Object a : EsmNx.listOf(r.get('approvals'))) if (r.get('greeting') == null) { Map<String, Object> m = (Map<String, Object>) a; out.add('Waiting for your decision: ' + m.get('name') + ' on ' + m.get('quoteName') + ' (discountId ' + m.get('discountId') + ')'); }
        for (Object c : EsmNx.listOf(r.get('capabilities'))) { Map<String, Object> m = (Map<String, Object>) c; out.add(m.get('name') + ' [' + m.get('kind') + ' v' + m.get('version') + ']: ' + EsmNx.left(String.valueOf(m.get('description')), 140)); }
        if (r.get('situation') != null) out.add(r.get('title') + '. ' + (r.get('why') == null ? '' : r.get('why')));
        if (r.get('reply') != null) out.add(String.valueOf(r.get('reply')));
        out.add('Nothing on the quote changes until the person applies it. Review in ESM Deal Pilot: ' + EsmNx.appUrl(EsmNx.str(r.get('quoteId')) != null ? EsmNx.str(r.get('quoteId')) : EsmNx.str(res.get('quoteId')), null));
        return String.join(out, '\n');
    }
    public static Map<String, Object> obj(String json) { return String.isBlank(json) ? new Map<String, Object>() : EsmNx.parse(json); }
}
