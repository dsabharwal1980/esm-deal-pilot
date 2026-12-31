/**
 * Briefing Agent (ES-1.1, ES-1.2): the day opens on what needs the seller, computed from ESM data on their open quotes.
 *   tiles     Quotes needing you · Access still to check · Locations with no offer · Discounts waiting · Ready to order
 *   quotes    each with a one-line reason in plain words, derived from ESM data (never free text)
 *   prepared  what agents prepared before the seller asked (overnight work, draft plans, fleet offers), approvals and questions waiting
 * The same rules as the quote's "To check": an access check counts only when the address is Valid and the connection type is known.
 */
public with sharing class EsmNx_Briefing {

    public class QuoteFacts {
        public Id id; public String name; public String account; public String status; public Date expires; public Datetime modified; public Decimal monthly;
        public Integer sites = 0; public Integer access = 0; public Integer noOffer = 0; public Integer lines = 0; public Integer pending = 0; public Integer approvedNotApplied = 0;
        public Integer prepared = 0; public Boolean ordered = false; public Integer approvalsForMe = 0;
        public Boolean ready() { return lines > 0 && noOffer == 0 && pending == 0 && approvedNotApplied == 0 && !ordered && prepared == 0; }
        public Boolean needsMe() { return !ordered && (access > 0 || noOffer > 0 || approvedNotApplied > 0 || prepared > 0 || ready() || (expires != null && expires <= Date.today().addDays(7)) || (lines == 0 && sites > 0)); }
        public String reason() {
            List<String> r = new List<String>();
            if (prepared > 0) r.add(prepared + ' change' + (prepared == 1 ? '' : 's') + ' prepared for you to review');
            if (approvedNotApplied > 0) r.add(approvedNotApplied + ' approved discount' + (approvedNotApplied == 1 ? '' : 's') + ' to apply');
            if (noOffer > 0) r.add(noOffer + ' site' + (noOffer == 1 ? '' : 's') + ' with no offer');
            if (access > 0) r.add(access + ' site' + (access == 1 ? '' : 's') + ' without an access check');
            if (pending > 0) r.add(pending + ' discount' + (pending == 1 ? '' : 's') + ' waiting for the deal desk');
            if (ready()) r.add('Ready to order');
            if (expires != null && expires <= Date.today().addDays(7) && !ordered) r.add(expires < Date.today() ? 'Expired ' + expires.format() : 'Expires ' + expires.format());
            if (lines == 0 && sites == 0 && r.isEmpty()) r.add('No sites or offers yet');
            return r.isEmpty() ? 'Nothing waiting' : String.join(r, ' · ');
        }
    }

    public static List<QuoteFacts> facts(Integer max) {
        Id me = UserInfo.getUserId();
        Map<Id, QuoteFacts> qs = new Map<Id, QuoteFacts>();
        for (Quote q : [SELECT Id, Name, Status, ExpirationDate, LastModifiedDate, Opportunity.Account.Name, vlocity_cmt__EffectiveRecurringTotal__c FROM Quote
                        WHERE (CreatedById = :me OR Opportunity.OwnerId = :me OR OwnerId = :me) AND Status NOT IN ('Accepted', 'Denied', 'Ordered') AND RecordType.DeveloperName != 'WorkingCart'
                        WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT :max]) {
            QuoteFacts f = new QuoteFacts(); f.id = q.Id; f.name = q.Name; f.account = q.Opportunity?.Account?.Name; f.status = q.Status; f.expires = q.ExpirationDate;
            f.modified = q.LastModifiedDate; f.monthly = q.vlocity_cmt__EffectiveRecurringTotal__c; qs.put(q.Id, f);
        }
        return fill(qs);
    }
    /** The same facts for one quote (the adaptive deal path reads them). */
    public static QuoteFacts factsFor(Id quoteId) {
        Map<Id, QuoteFacts> qs = new Map<Id, QuoteFacts>();
        for (Quote q : [SELECT Id, Name, Status, ExpirationDate, LastModifiedDate, Opportunity.Account.Name, vlocity_cmt__EffectiveRecurringTotal__c FROM Quote WHERE Id = :quoteId WITH USER_MODE]) {
            QuoteFacts f = new QuoteFacts(); f.id = q.Id; f.name = q.Name; f.account = q.Opportunity?.Account?.Name; f.status = q.Status; f.expires = q.ExpirationDate;
            f.modified = q.LastModifiedDate; f.monthly = q.vlocity_cmt__EffectiveRecurringTotal__c; qs.put(q.Id, f);
        }
        List<QuoteFacts> out = fill(qs);
        return out.isEmpty() ? null : out[0];
    }
    static List<QuoteFacts> fill(Map<Id, QuoteFacts> qs) {
        Id me = UserInfo.getUserId();
        if (qs.isEmpty()) return new List<QuoteFacts>();
        Set<Id> ids = qs.keySet();
        for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q, COUNT(Id) c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c IN :ids WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c])
            qs.get((Id) ar.get('q')).sites = (Integer) ar.get('c');
        for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q, COUNT(Id) c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c IN :ids
                                   AND (vlocity_cmt__MemberType__c = 'Location' OR vlocity_cmt__MemberType__c = 'Premises' OR vlocity_cmt__MemberType__c = null)
                                   AND (vlocity_cmt__AddressValidationResult__c != 'Valid' OR vlocity_cmt__BroadbandConnectionType__c = null) WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c])
            qs.get((Id) ar.get('q')).access = (Integer) ar.get('c');
        Map<Id, Integer> ownLine = new Map<Id, Integer>();
        for (AggregateResult ar : [SELECT QuoteId q, COUNT(Id) c, COUNT_DISTINCT(vlocity_cmt__QuoteMemberId__c) m FROM QuoteLineItem WHERE QuoteId IN :ids AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE GROUP BY QuoteId]) {
            qs.get((Id) ar.get('q')).lines = (Integer) ar.get('c'); ownLine.put((Id) ar.get('q'), (Integer) ar.get('m'));
        }
        Set<Id> groupsWithLine = new Set<Id>();
        for (AggregateResult ar : [SELECT vlocity_cmt__QuoteGroupId__c g FROM QuoteLineItem WHERE QuoteId IN :ids AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c = null
                                   AND vlocity_cmt__QuoteGroupId__c != null WITH USER_MODE GROUP BY vlocity_cmt__QuoteGroupId__c LIMIT 2000]) groupsWithLine.add((Id) ar.get('g'));
        Map<Id, Integer> inGroups = new Map<Id, Integer>();
        if (!groupsWithLine.isEmpty())
            for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q, COUNT(Id) c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c IN :groupsWithLine WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c])
                inGroups.put((Id) ar.get('q'), (Integer) ar.get('c'));
        for (QuoteFacts f : qs.values()) {
            Integer covered = (ownLine.containsKey(f.id) ? ownLine.get(f.id) : 0) + (inGroups.containsKey(f.id) ? inGroups.get(f.id) : 0);
            f.noOffer = Math.max(0, f.sites - covered);
        }
        for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q, vlocity_cmt__ApprovalStatus__c s, COUNT(Id) c FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__QuoteId__c IN :ids
                                   AND vlocity_cmt__DiscountTemplateId__c = null WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c, vlocity_cmt__ApprovalStatus__c]) {
            String s = (String) ar.get('s');
            if (s == 'Pending' || s == 'Submitted') qs.get((Id) ar.get('q')).pending += (Integer) ar.get('c');
        }
        try {
            for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q, COUNT(Id) c FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__QuoteId__c IN :ids AND vlocity_cmt__ApprovalStatus__c = 'Approved'
                                       AND vlocity_cmt__DiscountTemplateId__c = null AND Id NOT IN (SELECT vlocity_cmt__QuoteDiscountId__c FROM vlocity_cmt__QuoteDiscountPricing__c) WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c])
                qs.get((Id) ar.get('q')).approvedNotApplied = (Integer) ar.get('c');
        } catch (Exception e) { }
        for (AggregateResult ar : [SELECT Quote__c q, COUNT(Id) c FROM ESM_Harness_Run__c WHERE Quote__c IN :ids AND Status__c = 'Previewed' AND CreatedById = :me AND CreatedDate = LAST_N_DAYS:14 WITH USER_MODE GROUP BY Quote__c])
            qs.get((Id) ar.get('q')).prepared = (Integer) ar.get('c');
        for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q FROM Order WHERE vlocity_cmt__QuoteId__c IN :ids WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c]) qs.get((Id) ar.get('q')).ordered = true;
        return qs.values();
    }

    /** Today: tiles, the quotes behind each, what agents prepared, and decisions waiting. */
    public static Map<String, Object> today() {
        List<QuoteFacts> fs = facts(150);
        Integer needing = 0, access = 0, noOffer = 0, discounts = 0, ready = 0;
        Integer accessQuotes = 0, noOfferQuotes = 0, discountQuotes = 0;
        for (QuoteFacts f : fs) {
            if (f.needsMe()) needing++;
            access += f.access; if (f.access > 0) accessQuotes++;
            noOffer += f.noOffer; if (f.noOffer > 0) noOfferQuotes++;
            discounts += f.pending + f.approvedNotApplied; if (f.pending + f.approvedNotApplied > 0) discountQuotes++;
            if (f.ready()) ready++;
        }
        List<Object> approvals = EsmNx_DealDesk.myApprovals();
        discounts += approvals.size();
        Map<String, Map<String, Object>> all = new Map<String, Map<String, Object>>{
            'needing' => tile('needing', 'Quotes needing you', needing, 'Which deals are waiting on you'),
            'access' => tile('access', 'Access still to check', access, 'Sites without a serviceability check on ' + accessQuotes + ' quote' + (accessQuotes == 1 ? '' : 's') + '. Partial + Fibre counts as not checked'),
            'nooffer' => tile('nooffer', 'Locations with no offer', noOffer, 'Sites on ' + noOfferQuotes + ' quote' + (noOfferQuotes == 1 ? '' : 's') + ' with nothing to sell there yet'),
            'discounts' => tile('discounts', 'Discounts waiting', discounts, approvals.isEmpty() ? 'Sitting for a decision or to apply' : approvals.size() + ' waiting for your decision'),
            'ready' => tile('ready', 'Ready to order', ready, 'Quotes with nothing left open') };
        List<Object> tiles = new List<Object>();
        for (String k : EsmNx.settings().tiles) if (all.containsKey(k)) tiles.add(all.get(k));
        String first = UserInfo.getFirstName();
        Integer h = System.now().hour();
        return new Map<String, Object>{ 'greeting' => (h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening') + (String.isBlank(first) ? '' : ', ' + first) + '.',
            'lead' => needing == 0 ? 'Nothing needs you right now.' : 'Here is what needs you.', 'tiles' => tiles, 'prepared' => prepared(), 'approvals' => approvals,
            'quotes' => quotes(fs, 'needing', 12), 'currency' => currency() };
    }
    static String currency() { try { return EsmHarnessSettings.get().currencyCode; } catch (Exception e) { return 'EUR'; } }
    static Map<String, Object> tile(String key, String title, Integer count, String detail) { return new Map<String, Object>{ 'key' => key, 'title' => title, 'count' => count, 'detail' => detail }; }

    /** My Quotes, narrowed to a tile's work, each with its reason. */
    public static List<Object> quotes(List<QuoteFacts> fs, String tile, Integer max) {
        if (fs == null) fs = facts(150);
        List<Object> out = new List<Object>();
        for (QuoteFacts f : fs) {
            Boolean keep = tile == null || tile == 'all' || (tile == 'needing' && f.needsMe()) || (tile == 'access' && f.access > 0) || (tile == 'nooffer' && f.noOffer > 0)
                || (tile == 'discounts' && f.pending + f.approvedNotApplied > 0) || (tile == 'ready' && f.ready());
            if (!keep) continue;
            out.add(new Map<String, Object>{ 'id' => f.id, 'name' => f.name, 'account' => f.account, 'status' => f.status, 'reason' => f.reason(), 'sites' => f.sites, 'access' => f.access,
                'noOffer' => f.noOffer, 'lines' => f.lines, 'pending' => f.pending, 'ready' => f.ready(), 'monthly' => f.monthly, 'expires' => f.expires, 'modified' => f.modified, 'prepared' => f.prepared });
            if (max != null && out.size() >= max) break;
        }
        return out;
    }

    /** What agents prepared before the seller asked: prepared changes, draft plans, processes that wait, questions. */
    public static List<Object> prepared() {
        Id me = UserInfo.getUserId();
        List<Object> out = new List<Object>();
        for (ESM_Harness_Run__c r : [SELECT Id, Quote__c, Quote__r.Name, Capability__c, Inputs__c, Request_Text__c, Message__c, CreatedDate, Caller__c FROM ESM_Harness_Run__c
                                     WHERE CreatedById = :me AND Status__c = 'Previewed' AND CreatedDate = LAST_N_DAYS:14 WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 30]) {
            EsmHarness.Capability c; try { c = EsmHarness.capability(r.Capability__c); } catch (Exception e) { }
            String workflow = workflowOf(r.Inputs__c);
            String title = c == null ? r.Capability__c : c.label;
            if (workflow != null) title = workflow;
            out.add(new Map<String, Object>{ 'kind' => 'change', 'runId' => r.Id, 'quoteId' => r.Quote__c, 'quoteName' => r.Quote__r?.Name, 'title' => title,
                'detail' => cleanDetail(r.Request_Text__c), 'by' => r.Caller__c == 'IDE' ? 'You' : 'Coworker', 'when' => r.CreatedDate,
                'capability' => r.Capability__c, 'workflow' => workflow, 'category' => categoryOf(r.Capability__c, workflow) });
        }
        for (EsmNx_Task__c t : [SELECT Id, Kind__c, Title__c, Status__c, Progress_Text__c, Quote__c, Quote__r.Name, LastModifiedDate FROM EsmNx_Task__c
                                WHERE CreatedById = :me AND Kind__c IN ('DocumentPlan', 'Fleet', 'Version') AND Status__c IN ('Waiting', 'Running') AND LastModifiedDate = LAST_N_DAYS:14 WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 8])
            out.add(new Map<String, Object>{ 'kind' => t.Kind__c == 'DocumentPlan' ? 'plan' : 'process', 'taskId' => t.Id, 'quoteId' => t.Quote__c, 'quoteName' => t.Quote__r?.Name,
                'title' => t.Kind__c == 'DocumentPlan' ? 'Draft plan ready: ' + t.Title__c : t.Title__c, 'detail' => t.Progress_Text__c, 'status' => t.Status__c, 'by' => 'Quote Planning Agent', 'when' => t.LastModifiedDate,
                'category' => t.Kind__c == 'DocumentPlan' ? 'Document plans' : 'Offers and lines' });
        for (EsmNx_Interaction_Card__c c : [SELECT Id, Type__c, Title__c, Quote__c, Quote__r.Name, CreatedDate FROM EsmNx_Interaction_Card__c WHERE Status__c = 'Pending'
                                            AND Type__c IN ('Question', 'Counter_Proposal', 'Notice') AND (Requested_By__c = :me OR Approver__c = :me) WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 8])
            out.add(new Map<String, Object>{ 'kind' => c.Type__c == 'Counter_Proposal' ? 'counter' : 'card', 'cardId' => c.Id, 'quoteId' => c.Quote__c, 'quoteName' => c.Quote__r?.Name, 'title' => c.Title__c, 'when' => c.CreatedDate,
                'category' => 'Decisions' });
        return out;
    }

    /** The workflow a prepared Start_Workflow run starts (its blueprint), so it is named for what it does. */
    @TestVisible static String workflowOf(String inputs) {
        if (String.isBlank(inputs)) return null;
        try { Object b = ((Map<String, Object>) JSON.deserializeUntyped(inputs)).get('blueprint'); return b == null ? null : String.valueOf(b); } catch (Exception e) { return null; }
    }
    @TestVisible static String cleanDetail(String t) { return t == null ? null : t.removeStart('Prepared for you: '); }
    /** One category per prepared item, so a long list is easy to scan: what kind of work it is. */
    @TestVisible static String categoryOf(String capability, String workflow) {
        String w = (workflow == null ? '' : workflow).toLowerCase(), c = capability == null ? '' : capability;
        if (w.contains('governance') || w.contains('sign') || w.contains('approval') || w.contains('legal') || w.contains('credit')) return 'Sign-offs';
        if (w.contains('missing') || w.contains('customer') || w.contains('detail')) return 'Customer follow-ups';
        if (w.contains('survey') || w.contains('access') || w.contains('serviceab') || c.contains('Access')) return 'Site checks';
        if (workflow != null) return 'Other workflows';
        if (c.contains('Discount') || c.contains('Price') || c.contains('Adjust') || c.contains('Promotion')) return 'Pricing';
        if (c.contains('Start_Deal') || c.contains('Clone') || c.contains('Version')) return 'New deals and versions';
        if (c.contains('Offer') || c.contains('Line') || c.contains('Product')) return 'Offers and lines';
        if (c.contains('Site') || c.contains('Group') || c.contains('Member')) return 'Sites';
        if (c.contains('Order')) return 'Orders';
        return 'Offers and lines';
    }

    /** The overnight work: agents prepare what the seller will likely want (the ESM harness' own preparation), and stalled processes resume. */
    public static Map<String, Object> prepareMyWork() {
        Map<String, Object> r = new Map<String, Object>();
        try { r = EsmNx_Coordinator.harness('POST', 'prep', new Map<String, Object>{ 'quoteId' => '' }); } catch (Exception e) { r.put('error', e.getMessage()); }
        Integer resumed = 0;
        for (EsmNx_Task__c t : [SELECT Id FROM EsmNx_Task__c WHERE CreatedById = :UserInfo.getUserId() AND Kind__c IN ('DocumentPlan', 'Fleet') AND Status__c IN ('Running', 'Waiting') WITH USER_MODE LIMIT 5]) {
            EsmNx_Coordinator.resume(t.Id); resumed++;
        }
        r.put('resumed', resumed);
        return r;
    }
}
