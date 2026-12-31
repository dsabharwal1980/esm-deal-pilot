/**
ESM Deal Pilot: the in-org Meta Harness records and helpers.
 *   Task (workflow_process) -> Turn (meta_turn) -> Delegation -> Write Intent (operation key) -> Interaction Card (question/approval) -> Write Outcome
 * The harness never prices, validates or writes by itself: ESM does, through the existing ESM harness engine (EsmHarness / EsmHarnessApi).
 * Everything runs as the signed-in person (with sharing, user mode).
 */
public with sharing class EsmNx {
    public class NxException extends Exception {}

    public static final String SURFACE = 'ESM Deal Pilot';
    public static final String APP_PATH = '/app/c__ESM_Deal_Pilot';

    /* ------------------------------------------------------------------ settings */
    public class Settings {
        public Integer lightMaxSites = 1; public List<String> lightExcluded = new List<String>{ 'SD-WAN', 'SDWAN' };
        public Decimal marginThreshold = 7; public Decimal sellerAuthority = 5; public Integer pageSize = 50; public Integer maxDocRows = 5000;
        public String slackChannel = '#deal-desk'; public List<String> tiles = new List<String>{ 'needing', 'access', 'nooffer', 'discounts', 'ready' };
        public Integer budgetCalls = 40;
        public Boolean adaptiveJourney = true; public Integer journeySmallMax = 20;
    }
    static Settings cached;
    public static Settings settings() {
        if (cached != null) return cached;
        cached = new Settings();
        List<EsmNx_Setting__mdt> rs = [SELECT Light_Max_Sites__c, Light_Excluded_Words__c, Margin_Threshold__c, Seller_Authority_Pct__c, Page_Size__c, Max_Doc_Rows__c,
                                       Slack_Channel__c, Tiles__c, Budget_Calls__c, Adaptive_Journey__c, Journey_Small_Max__c FROM EsmNx_Setting__mdt WHERE DeveloperName = 'Default' LIMIT 1];
        if (!rs.isEmpty()) {
            EsmNx_Setting__mdt r = rs[0];
            if (r.Light_Max_Sites__c != null) cached.lightMaxSites = r.Light_Max_Sites__c.intValue();
            if (String.isNotBlank(r.Light_Excluded_Words__c)) cached.lightExcluded = splitCsv(r.Light_Excluded_Words__c);
            if (r.Margin_Threshold__c != null) cached.marginThreshold = r.Margin_Threshold__c;
            if (r.Seller_Authority_Pct__c != null) cached.sellerAuthority = r.Seller_Authority_Pct__c;
            if (r.Page_Size__c != null) cached.pageSize = r.Page_Size__c.intValue();
            if (r.Max_Doc_Rows__c != null) cached.maxDocRows = r.Max_Doc_Rows__c.intValue();
            if (String.isNotBlank(r.Slack_Channel__c)) cached.slackChannel = r.Slack_Channel__c;
            if (String.isNotBlank(r.Tiles__c)) cached.tiles = splitCsv(r.Tiles__c);
            if (r.Budget_Calls__c != null) cached.budgetCalls = r.Budget_Calls__c.intValue();
            cached.adaptiveJourney = r.Adaptive_Journey__c == true;
            if (r.Journey_Small_Max__c != null) cached.journeySmallMax = r.Journey_Small_Max__c.intValue();
        }
        return cached;
    }

    /* ------------------------------------------------------------------ task / turn */
    public static EsmNx_Task__c startTask(String kind, String title, Id quoteId, String surface, Map<String, Object> brief, String idemKey) {
        if (String.isNotBlank(idemKey)) {
            List<EsmNx_Task__c> same = [SELECT Id, Name, Status__c, Kind__c, Quote__c, Title__c, Brief__c, Progress__c, Progress_Text__c, Result__c FROM EsmNx_Task__c
                                        WHERE Idempotency_Key__c = :idemKey WITH USER_MODE LIMIT 1];
            if (!same.isEmpty()) return same[0];   // an identical retry reuses the task: acceptance is recorded once
        }
        EsmNx_Task__c t = new EsmNx_Task__c(Kind__c = kind, Title__c = left(title, 255), Quote__c = quoteId, Status__c = 'Running',
            Surface__c = surfaceOf(surface), Brief__c = brief == null ? null : JSON.serialize(brief), Idempotency_Key__c = idemKey,
            Budget_Calls__c = settings().budgetCalls, Calls_Used__c = 0, Deadline__c = System.now().addHours(24), Context_Revision__c = 1, Progress__c = 0);
        insert as user t;
        return t;
    }
    public static String surfaceOf(String s) {
        Set<String> ok = new Set<String>{ 'App', 'Coworker', 'Slack', 'MCP', 'Background', 'Teams' };
        return ok.contains(s) ? s : 'App';
    }
    public static EsmNx_Turn__c turn(Id taskId, String phase, String action, String capability, String validation, String reason, Object detail) {
        EsmNx_Turn__c t = new EsmNx_Turn__c(Task__c = taskId, Phase__c = left(phase, 40), Decided_Action__c = left(action, 255), Capability__c = left(capability, 80),
            Validation_Result__c = String.isBlank(validation) ? 'n/a' : validation, Reason_Code__c = left(reason, 80),
            Detail__c = detail == null ? null : left(detail instanceof String ? (String) detail : JSON.serialize(detail), 32000));
        insert as user t;
        return t;
    }
    public static EsmNx_Delegation__c delegate(Id turnId, String specialist, Map<String, Object> contextPackage, Map<String, Object> outcomeSpec) {
        EsmNx_Delegation__c d = new EsmNx_Delegation__c(Turn__c = turnId, Specialist__c = specialist, Context_Package__c = JSON.serialize(contextPackage),
            Outcome_Spec__c = outcomeSpec == null ? null : JSON.serialize(outcomeSpec), Status__c = 'Assigned', Attempt__c = 1);
        insert as user d;
        return d;
    }
    public static void finishTask(Id taskId, String status, Object result, String error) {
        EsmNx_Task__c t = new EsmNx_Task__c(Id = taskId, Status__c = status, Error__c = left(error, 255));
        if (status == 'Done') { t.Progress__c = 100; t.Progress_Text__c = 'Done'; }
        if (result != null) t.Result__c = left(result instanceof String ? (String) result : JSON.serialize(result), 131000);
        update as user t;
    }
    public static void progress(Id taskId, Decimal pct, String text) {
        update as user new EsmNx_Task__c(Id = taskId, Progress__c = pct, Progress_Text__c = left(text, 255));
    }

    /* ------------------------------------------------------------------ write intents (operation keys) */
    public static String hash(String s) { return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(s == null ? '' : s))); }

    /** One intent per proposed business write. Retries with the same key reuse it; changed approved content needs a new intent. */
    public static EsmNx_Write_Intent__c intent(Id taskId, Id turnId, Id quoteId, String capability, String title, Map<String, Object> payload, Id runId, String prepBy, String agent) {
        String body = payload == null ? '{}' : JSON.serialize(payload);
        String key = runId != null ? 'run:' + runId : 'p:' + hash(UserInfo.getUserId() + '|' + quoteId + '|' + capability + '|' + body + '|' + taskId);
        List<EsmNx_Write_Intent__c> same = [SELECT Id, Status__c, Harness_Run__c, Operation_Key__c FROM EsmNx_Write_Intent__c WHERE Operation_Key__c = :key WITH USER_MODE LIMIT 1];
        if (!same.isEmpty()) return same[0];
        EsmNx_Write_Intent__c w = new EsmNx_Write_Intent__c(Task__c = taskId, Turn__c = turnId, Quote__c = quoteId, Operation_Key__c = key, Capability__c = left(capability, 80),
            Title__c = left(title, 255), Payload_Hash__c = hash(body), Payload__c = left(body, 131000), Harness_Run__c = runId, Status__c = 'Prepared',
            Prepared_By__c = prepBy == 'Agent' ? 'Agent' : 'Seller', Agent__c = left(agent, 80));
        insert as user w;
        return w;
    }
    public static EsmNx_Write_Intent__c intentForRun(Id runId) {
        if (runId == null) return null;
        List<EsmNx_Write_Intent__c> ws = [SELECT Id, Task__c, Quote__c, Status__c, Capability__c, Title__c, Operation_Key__c, Prepared_By__c, Agent__c FROM EsmNx_Write_Intent__c
                                          WHERE Harness_Run__c = :runId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        return ws.isEmpty() ? null : ws[0];
    }
    /** The verified result of an intent (one per intent and outcome kind). */
    public static void outcome(EsmNx_Write_Intent__c w, String status, String externalId, Object evidence) {
        if (w == null) return;
        String k = w.Id + ':' + status;
        Database.upsert(new EsmNx_Write_Outcome__c(Write_Intent__c = w.Id, Intent_Key__c = k, Status__c = status, External_Id__c = left(externalId, 80),
            Evidence__c = evidence == null ? null : left(JSON.serialize(evidence), 32000)), EsmNx_Write_Outcome__c.Intent_Key__c, false, AccessLevel.USER_MODE);
    }

    /* ------------------------------------------------------------------ interaction cards */
    public static EsmNx_Interaction_Card__c card(Id taskId, Id intentId, Id quoteId, String type, String title, Map<String, Object> body, Id approver, String channel) {
        EsmNx_Interaction_Card__c c = new EsmNx_Interaction_Card__c(Task__c = taskId, Write_Intent__c = intentId, Quote__c = quoteId, Type__c = type, Status__c = 'Pending',
            Title__c = left(title, 255), Body__c = body == null ? null : JSON.serialize(body), Requested_By__c = UserInfo.getUserId(), Requested_Identity__c = left(UserInfo.getName(), 80),
            Approver__c = approver, Decision__c = 'None', Version__c = 1, Channel__c = String.isBlank(channel) ? 'App' : channel);
        insert as user c;
        return c;
    }

    /* ------------------------------------------------------------------ change events (the validation agent listens) */
    public static void changed(Id quoteId, Id taskId, Id intentId, String kind) {
        try {
            EventBus.publish(new EsmNx_Change__e(Quote_Id__c = quoteId, Task_Id__c = taskId, Intent_Id__c = intentId, Kind__c = left(kind, 40)));
        } catch (Exception e) { System.debug(LoggingLevel.WARN, 'change event not published: ' + e.getMessage()); }
    }

    /* ------------------------------------------------------------------ small helpers */
    public static String left(String s, Integer n) { return s == null ? null : s.left(n); }
    public static String str(Object o) { return o == null || String.isBlank(String.valueOf(o)) ? null : String.valueOf(o); }
    public static Map<String, Object> mapOf(Object o) {
        if (o instanceof Map<String, Object>) return (Map<String, Object>) o;
        if (o == null) return new Map<String, Object>();
        try { Object j = JSON.deserializeUntyped(JSON.serialize(o)); if (j instanceof Map<String, Object>) return (Map<String, Object>) j; } catch (Exception e) { }
        return new Map<String, Object>();
    }
    public static List<Object> listOf(Object o) { return o instanceof List<Object> ? (List<Object>) o : new List<Object>(); }
    public static Map<String, Object> parse(String s) {
        if (String.isBlank(s)) return new Map<String, Object>();
        try { Object o = JSON.deserializeUntyped(s); return o instanceof Map<String, Object> ? (Map<String, Object>) o : new Map<String, Object>{ 'value' => o }; }
        catch (Exception e) { return new Map<String, Object>(); }
    }
    public static List<String> splitCsv(String s) {
        List<String> out = new List<String>();
        if (String.isBlank(s)) return out;
        for (String x : s.split('[,;]')) if (String.isNotBlank(x)) out.add(x.trim());
        return out;
    }
    public static Decimal dec(Object o) { try { return o == null ? null : Decimal.valueOf(String.valueOf(o).replaceAll('[^0-9.\\-]', '')); } catch (Exception e) { return null; } }
    public static String appUrl(String quoteId, String extra) {
        String base = URL.getOrgDomainUrl().toExternalForm().replace('.my.salesforce.com', '--c.my.salesforce.app');
        return base + APP_PATH + (String.isBlank(quoteId) ? '' : '?quoteId=' + quoteId) + (String.isBlank(extra) ? '' : (String.isBlank(quoteId) ? '?' : '&') + extra);
    }
    public static String money(Decimal d) {
        if (d == null) return '';
        try { return EsmHarnessSettings.money(d); } catch (Exception e) { return (d < 0 ? '−' : '') + UserInfo.getDefaultCurrency() + ' ' + d.abs().setScale(2).format(); }
    }
}
