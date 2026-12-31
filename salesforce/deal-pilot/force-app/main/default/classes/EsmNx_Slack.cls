/**
 * Approvals where people work (ES-7.2, 7.5): the deal-desk approval card in Slack (Block Kit, through the org's ESM Slack connection),
 * with margin, risk summary and Approve / Review / Counter-propose. Buttons open the exact approval card in ESM Deal Pilot, where the
 * decision is recorded against that discount. Teams gets the same card contract as an Adaptive Card (stub until a Teams connector exists).
 */
public with sharing class EsmNx_Slack {
    public static final String WEBHOOK = 'ESM_Slack_Webhook';
    @TestVisible static List<String> sent = new List<String>();

    public static void approvalCard(Id cardId) { if (canQueue()) postCard(cardId, 'approval'); }
    public static void decision(Id cardId) { if (canQueue()) postCard(cardId, 'decision'); }
    static Boolean canQueue() { return !System.isFuture() && !System.isBatch() && Limits.getFutureCalls() < Limits.getLimitFutureCalls(); }

    @future(callout=true)
    static void postCard(Id cardId, String kind) {
        try {
            Map<String, Object> payload = kind == 'approval' ? approvalBlocks(cardId) : decisionBlocks(cardId);
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:' + WEBHOOK); req.setMethod('POST'); req.setHeader('Content-Type', 'application/json'); req.setTimeout(10000);
            req.setBody(JSON.serialize(payload));
            if (Test.isRunningTest()) { sent.add(req.getBody()); return; }
            HttpResponse res = new Http().send(req);
            if (res.getStatusCode() == 200) update new EsmNx_Interaction_Card__c(Id = cardId, Slack_Ts__c = 'posted ' + System.now().format());
        } catch (Exception e) { System.debug(LoggingLevel.WARN, 'Slack card not sent: ' + e.getMessage()); }
    }

    public static Map<String, Object> approvalBlocks(Id cardId) {
        EsmNx_Interaction_Card__c c = [SELECT Id, Discount_Ref__c, Quote__c, Quote__r.Name, Requested_Identity__c FROM EsmNx_Interaction_Card__c WHERE Id = :cardId];
        Map<String, Object> r = EsmNx_DealDesk.review(c.Discount_Ref__c);
        Map<String, Object> m = EsmNx.mapOf(r.get('margin'));
        String url = EsmNx.appUrl(c.Quote__c, 'approval=' + c.Discount_Ref__c);
        List<Object> blocks = new List<Object>{
            new Map<String, Object>{ 'type' => 'header', 'text' => txt('plain_text', 'Discount for approval: ' + r.get('customer')) },
            new Map<String, Object>{ 'type' => 'section', 'fields' => new List<Object>{
                txt('mrkdwn', '*Quote*\n' + r.get('quoteName')), txt('mrkdwn', '*Discount*\n' + EsmNx.mapOf(r.get('discount')).get('label')),
                txt('mrkdwn', '*Margin*\n' + fmt(m.get('marginBefore')) + ' → ' + fmt(m.get('marginAfter')) + ' (threshold ' + fmt(r.get('threshold')) + ')'),
                txt('mrkdwn', '*Requested by*\n' + r.get('requestedBy')) } },
            new Map<String, Object>{ 'type' => 'section', 'text' => txt('mrkdwn', '*Why:* ' + (r.get('reason') == null ? '—' : r.get('reason')) + '\n*Risk summary:* ' + r.get('summary')) },
            new Map<String, Object>{ 'type' => 'context', 'elements' => new List<Object>{ txt('mrkdwn', ':robot_face: ' + r.get('recommendation') + ' · Nothing is repriced until it is approved') } },
            new Map<String, Object>{ 'type' => 'actions', 'elements' => new List<Object>{
                button('Approve', url + '&decide=Approve', 'primary'), button('Counter-propose', url + '&decide=Counter', null), button('Review', url, null) } } };
        return new Map<String, Object>{ 'text' => 'Discount for approval: ' + r.get('customer') + ' · ' + r.get('quoteName'), 'blocks' => blocks };
    }
    static Map<String, Object> decisionBlocks(Id cardId) {
        EsmNx_Interaction_Card__c c = [SELECT Title__c, Decision__c, Decision_Comment__c, Quote__c, Quote__r.Name, Counter_Value__c FROM EsmNx_Interaction_Card__c WHERE Id = :cardId];
        String url = EsmNx.appUrl(c.Quote__c, 'card=' + cardId);
        String line = c.Decision__c == 'Countered' ? 'Counter-proposal: ' + c.Counter_Value__c + '%. Accept or decline it in ESM Deal Pilot.' : c.Decision__c + (c.Decision_Comment__c == null ? '' : ': ' + c.Decision_Comment__c);
        return new Map<String, Object>{ 'text' => c.Title__c, 'blocks' => new List<Object>{
            new Map<String, Object>{ 'type' => 'section', 'text' => txt('mrkdwn', '*' + c.Title__c + '* (' + c.Quote__r.Name + ')\n' + line) },
            new Map<String, Object>{ 'type' => 'actions', 'elements' => new List<Object>{ button(c.Decision__c == 'Countered' ? 'Answer the counter-proposal' : 'Open the quote', url, 'primary') } } } };
    }
    /** Teams: the same card contract as an Adaptive Card (sent once a Teams connector is configured). */
    public static Map<String, Object> teamsCard(Id cardId) {
        Map<String, Object> s = approvalBlocks(cardId);
        List<Object> body = new List<Object>{ new Map<String, Object>{ 'type' => 'TextBlock', 'size' => 'Medium', 'weight' => 'Bolder', 'text' => s.get('text') } };
        return new Map<String, Object>{ 'type' => 'AdaptiveCard', 'version' => '1.5', 'body' => body,
            'actions' => new List<Object>{ new Map<String, Object>{ 'type' => 'Action.OpenUrl', 'title' => 'Review in ESM Deal Pilot', 'url' => EsmNx.appUrl(null, 'card=' + cardId) } } };
    }
    static Map<String, Object> txt(String type, String t) { return new Map<String, Object>{ 'type' => type, 'text' => t == null ? '' : t.left(2900) }; }
    static Map<String, Object> button(String label, String url, String style) {
        Map<String, Object> b = new Map<String, Object>{ 'type' => 'button', 'text' => txt('plain_text', label), 'url' => url };
        if (style != null) b.put('style', style);
        return b;
    }
    static String fmt(Object o) { return o == null ? '—' : String.valueOf(o) + '%'; }
}
