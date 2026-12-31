/**
 * ESM Deal Pilot admission API (Apex REST /esmnx/v1/*): one contract for the app, Agentforce Coworker (through MCP tools) and Slack links.
 * Runs as the signed-in person. Reads and prepares freely; writes only through the ESM harness engine after the person's Apply or approval.
 * Everything the ESM harness already offers is reachable unchanged through /h/<action>.
 */
@RestResource(urlMapping='/esmnx/v1/*')
global with sharing class EsmNxApi {
    @HttpGet global static void doGet() { respond(handle('GET', path(), RestContext.request.params, null)); }
    @HttpPost global static void doPost() {
        Blob b = RestContext.request.requestBody;
        Map<String, Object> body = b == null || String.isBlank(b.toString()) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(b.toString());
        respond(handle('POST', path(), RestContext.request.params, body));
    }

    public static Map<String, Object> handle(String method, String p, Map<String, String> params, Map<String, Object> body) {
        String a = p.substringBefore('/'), sub = p.contains('/') ? p.substringAfter('/') : null;
        String surface = body != null && body.get('surface') != null ? String.valueOf(body.get('surface')) : (params.get('surface') == null ? 'App' : params.get('surface'));
        try {
            if (a == 'h') {   // the ESM harness as it is: same answers and cards on every surface
                Map<String, Object> hb = new Map<String, Object>();
                if (method == 'GET') { for (String k : params.keySet()) hb.put(k, params.get(k)); }
                else if (body != null) hb = body;
                return EsmNx_Coordinator.harness(method, sub, hb);
            }
            if (method == 'GET') {
                if (a == 'today') return EsmNx_Briefing.today();
                if (a == 'quotes') return new Map<String, Object>{ 'quotes' => EsmNx_Briefing.quotes(null, params.get('tile'), 200) };
                if (a == 'task') return EsmNx_Coordinator.resume((Id) params.get('id'));
                if (a == 'plan') return EsmNx_Planning.rows(params);
                if (a == 'approvals') return new Map<String, Object>{ 'approvals' => EsmNx_DealDesk.myApprovals(), 'quoteApprovals' => EsmNx_DealDesk.quoteApprovals() };
                if (a == 'review') return EsmNx_DealDesk.review(params.get('discountId'));
                if (a == 'readiness') return EsmNx_Validation.check(params.get('quoteId'));
                if (a == 'pricing') return EsmNxA_Price.pricing((Id) params.get('quoteId'));
                if (a == 'journey') return EsmNx_Journey.path((Id) params.get('quoteId'), params.get('as'));
                if (a == 'references') return new Map<String, Object>{ 'rows' => EsmNx_References.find(params.get('q')) };
                if (a == 'proposals') return EsmNx_Proposals.options((Id) params.get('quoteId'), params.get('view'));
                if (a == 'enrichment') return EsmNx_Orders.enrichment(params.get('quoteId'));
                if (a == 'orderdetails') return EsmNxA_Enrich.details((Id) params.get('quoteId'));
                // the app build deployed now, so a tab left open on an older build can offer a reload
                if (a == 'version') { List<StaticResource> v = [SELECT Body FROM StaticResource WHERE Name = 'EsmDealPilotBuild' LIMIT 1]; return new Map<String, Object>{ 'build' => v.isEmpty() ? null : v[0].Body.toString().trim() }; }
                if (a == 'subscribers') return EsmNx_Subscribers.subscribers((Id) params.get('quoteId'), params.get('search'), params.get('group'));
                if (a == 'desk') return EsmNx_Desk.handle('GET', sub, params, null);
                if (a == 'sites') return EsmNx_Sites.handle('GET', sub, params, null);
                if (a == 'membercounts') { Map<String, Object> mc = EsmNx_Subscribers.counts((Id) params.get('quoteId')); mc.put('features', EsmNx_Journal.features()); return mc; }
                if (a == 'registry') return new Map<String, Object>{ 'capabilities' => EsmNx_Registry.contracts(surface, params.get('kind')) };
                if (a == 'activity') return activity(params.get('quoteId'));
                if (a == 'cards') return cards(params.get('quoteId'));
                if (a == 'card') return card((Id) params.get('id'));
                if (a == 'me') return me();
            } else {
                if (a == 'ask') return EsmNx_Coordinator.ask(body, surface);
                if (a == 'prepare') return EsmNx_Coordinator.prepare(body, surface, null);
                if (a == 'apply') return EsmNx_Coordinator.apply(body);
                if (a == 'undo') return EsmNx_Coordinator.undo(body);
                if (a == 'discard') return EsmNx_Coordinator.discard(body);
                if (a == 'desk' || a == 'sites') return EsmNx_Journal.run(a, sub, params, body);   // recorded, applied once, undoable where ESM allows
                if (a == 'startdeal') return EsmNx_DealStarter.detect(body);
                if (a == 'fleet') return EsmNx_Coordinator.startFleet(str(body.get('quoteId')), str(body.get('plans')), str(body.get('names')), surface);
                if (a == 'prep') return EsmNx_Briefing.prepareMyWork();
                if (a == 'version') return EsmNx_Coordinator.newVersion(str(body.get('quoteId')), str(body.get('name')), surface);
                if (a == 'proposals' && sub == 'present') return EsmNx_Proposals.present(body);
                if (a == 'price' && sub == 'removeadjustments') return EsmNx_Coordinator.removeAdjustments(body, surface);
                if (a == 'price' && sub == 'removediscounts') return EsmNx_Coordinator.removeDiscounts(body, surface);
                if (a == 'process' && sub == 'retry') return EsmNx_Coordinator.retryStep((Id) str(body.get('taskId')), body.get('answers') == null ? null : (Map<String, Object>) body.get('answers'));
                if (a == 'process' && sub == 'undo') return EsmNx_Coordinator.undoProcess((Id) str(body.get('taskId')));
                if (a == 'plan') {
                    if (sub == 'start') return EsmNx_Planning.start(body, surface);
                    if (sub == 'update') return EsmNx_Planning.updateRows(body);
                    if (sub == 'add') return EsmNx_Planning.addRow(body);
                    if (sub == 'decideall') return EsmNx_Planning.decideAll(body);
                    if (sub == 'fix') return EsmNx_PlanIssues.applyFix(body);
                    if (sub == 'confirm') return EsmNx_PlanIssues.confirmSiteRequest(body);
                    if (sub == 'rematch') return EsmNx_Planning.rematch(body);
                    if (sub == 'apply') return EsmNx_Planning.apply(body);
                    if (sub == 'undo') return EsmNx_Coordinator.undoProcess((Id) str(body.get('taskId')));
                }
                if (a == 'discount') {
                    if (sub == 'decide') return EsmNx_DealDesk.decide(body);
                    if (sub == 'counter') return EsmNx_DealDesk.answerCounter(body);
                    if (sub == 'applyapproved') return EsmNx_DealDesk.applyApproved(body);
                }
                if (a == 'enrichment') {
                    if (sub == 'capture') return EsmNx_Orders.capture(body);
                    if (sub == 'save') return EsmNx_Orders.save(body);
                }
                if (a == 'card' && sub == 'dismiss') { update as user new EsmNx_Interaction_Card__c(Id = (Id) str(body.get('id')), Status__c = 'Withdrawn'); return new Map<String, Object>{ 'ok' => true }; }
            }
            return new Map<String, Object>{ 'error' => 'Unknown request ' + method + ' ' + p };
        } catch (Exception e) {
            return new Map<String, Object>{ 'error' => friendly(e) };
        }
    }

    /** Activity: what was asked, prepared, applied, undone and decided on the quote, by whom (people and agents), with its trace. */
    public static Map<String, Object> activity(String quoteId) {
        List<Object> out = new List<Object>();
        for (EsmNx_Write_Intent__c w : [SELECT Id, Title__c, Capability__c, Status__c, Prepared_By__c, Agent__c, CreatedBy.Name, CreatedDate, LastModifiedDate, Harness_Run__c, Operation_Key__c, Task__r.Name, Task__r.Surface__c
                                        FROM EsmNx_Write_Intent__c WHERE Quote__c = :quoteId WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 50])
            out.add(new Map<String, Object>{ 'kind' => 'change', 'title' => w.Title__c == null ? w.Capability__c : w.Title__c, 'status' => w.Status__c, 'by' => w.Prepared_By__c == 'Agent' ? (w.Agent__c == null ? 'Agent' : w.Agent__c) + ' for ' + w.CreatedBy.Name : w.CreatedBy.Name,
                'via' => w.Task__r?.Surface__c, 'when' => w.LastModifiedDate, 'runId' => w.Harness_Run__c, 'trace' => w.Task__r?.Name, 'key' => w.Operation_Key__c });
        for (EsmNx_Interaction_Card__c c : [SELECT Title__c, Type__c, Decision__c, Status__c, Approver__r.Name, Requested_Identity__c, Decided_At__c, CreatedDate, Channel__c FROM EsmNx_Interaction_Card__c
                                            WHERE Quote__c = :quoteId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 30])
            out.add(new Map<String, Object>{ 'kind' => 'decision', 'title' => c.Title__c, 'status' => c.Decision__c == 'None' ? c.Status__c : c.Decision__c, 'by' => c.Decision__c == 'None' ? c.Requested_Identity__c : c.Approver__r?.Name,
                'via' => c.Channel__c, 'when' => c.Decided_At__c == null ? c.CreatedDate : c.Decided_At__c });
        for (EsmNx_Task__c t : [SELECT Id, Name, Kind__c, Title__c, Status__c, Surface__c, CreatedBy.Name, LastModifiedDate, Progress_Text__c FROM EsmNx_Task__c WHERE Quote__c = :quoteId AND Kind__c IN ('DocumentPlan', 'Fleet', 'Decision', 'Version') WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 20])
            out.add(new Map<String, Object>{ 'kind' => 'process', 'taskId' => t.Id, 'taskKind' => t.Kind__c, 'title' => t.Title__c, 'status' => t.Status__c, 'detail' => t.Progress_Text__c, 'by' => t.CreatedBy.Name, 'via' => t.Surface__c, 'when' => t.LastModifiedDate, 'trace' => t.Name });
        return new Map<String, Object>{ 'items' => out };
    }
    public static Map<String, Object> cards(String quoteId) {
        Id me = UserInfo.getUserId();
        List<Object> out = new List<Object>();
        String q = 'SELECT Id, Type__c, Title__c, Status__c, Body__c, Counter_Value__c, Quote__c, Quote__r.Name, Decision__c, Decision_Comment__c, Discount_Ref__c, CreatedDate FROM EsmNx_Interaction_Card__c WHERE Status__c = \'Pending\' AND (Approver__c = :me OR Requested_By__c = :me)'
            + (String.isBlank(quoteId) ? '' : ' AND Quote__c = :quoteId') + ' ORDER BY CreatedDate DESC LIMIT 30';
        for (EsmNx_Interaction_Card__c c : (List<EsmNx_Interaction_Card__c>) Database.queryWithBinds(q, new Map<String, Object>{ 'me' => me, 'quoteId' => quoteId }, AccessLevel.USER_MODE))
            out.add(new Map<String, Object>{ 'id' => c.Id, 'type' => c.Type__c, 'title' => c.Title__c, 'quoteId' => c.Quote__c, 'quoteName' => c.Quote__r?.Name, 'counter' => c.Counter_Value__c,
                'comment' => c.Decision_Comment__c, 'discountId' => c.Discount_Ref__c, 'when' => c.CreatedDate });
        return new Map<String, Object>{ 'cards' => out };
    }
    public static Map<String, Object> card(Id id) {
        EsmNx_Interaction_Card__c c = [SELECT Id, Type__c, Title__c, Status__c, Body__c, Counter_Value__c, Quote__c, Quote__r.Name, Decision__c, Decision_Comment__c, Discount_Ref__c, Approver__r.Name, CreatedDate FROM EsmNx_Interaction_Card__c WHERE Id = :id WITH USER_MODE];
        return new Map<String, Object>{ 'id' => c.Id, 'type' => c.Type__c, 'title' => c.Title__c, 'status' => c.Status__c, 'quoteId' => c.Quote__c, 'quoteName' => c.Quote__r?.Name, 'counter' => c.Counter_Value__c,
            'decision' => c.Decision__c, 'comment' => c.Decision_Comment__c, 'discountId' => c.Discount_Ref__c, 'approver' => c.Approver__r?.Name, 'body' => EsmNx.parse(c.Body__c) };
    }
    public static Map<String, Object> me() {
        Map<String, Object> m = EsmNx_Coordinator.harness('GET', 'me', new Map<String, Object>());
        m.put('approvals', EsmNx_DealDesk.myApprovals().size() + EsmNx_DealDesk.quoteApprovals().size());
        m.put('settings', JSON.deserializeUntyped(JSON.serialize(EsmNx.settings())));
        m.put('appName', 'ESM Deal Pilot');
        m.put('currency', UserInfo.getDefaultCurrency());
        return m;
    }

    static String path() { return RestContext.request.requestURI.substringAfter('/esmnx/v1/').substringBefore('?').toLowerCase(); }
    static void respond(Map<String, Object> out) {
        RestContext.response.addHeader('Content-Type', 'application/json');
        RestContext.response.statusCode = out != null && out.containsKey('error') && out.size() == 1 ? 400 : 200;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(out, true));
    }
    static String str(Object o) { return o == null ? null : String.valueOf(o); }
    static String friendly(Exception e) {
        String m = e.getMessage();
        if (e instanceof DmlException) m = ((DmlException) e).getDmlMessage(0);
        return m == null ? 'Something went wrong.' : m.replaceAll('(?i)^(System\\.|EsmNx\\.)?\\w+Exception: ', '');
    }
}
