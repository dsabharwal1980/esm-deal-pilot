/**
 * Deal Desk Agent (ES-7.1, 7.2, 7.4, 7.5): discounts above the seller's authority go to the deal desk with margin, risk and justification,
 * where the approver works (ESM Deal Pilot, Slack). The approver approves, rejects or counter-proposes; a counter-proposal comes back to the
 * seller as a prepared change. Approval is recorded against the exact discount (ESM's approval process); nothing is repriced until it
 * is approved, and an approved discount is applied and repriced in one click.
 */
public with sharing class EsmNx_DealDesk {
    @TestVisible static String cannedNarrative;
    @TestVisible static Map<String, Object> discountsStub;

    /* ================================================================== the approver's queue */
    public static List<Object> myApprovals() {
        List<Object> out = new List<Object>();
        Map<Id, ProcessInstanceWorkitem> items = new Map<Id, ProcessInstanceWorkitem>();
        for (ProcessInstanceWorkitem w : [SELECT Id, ProcessInstance.TargetObjectId, ProcessInstance.SubmittedBy.Name, ProcessInstance.SubmittedById, CreatedDate FROM ProcessInstanceWorkitem
                                          WHERE ActorId = :UserInfo.getUserId() ORDER BY CreatedDate DESC LIMIT 200])
            if (w.ProcessInstance.TargetObjectId.getSObjectType() == vlocity_cmt__QuoteDiscount__c.SObjectType) items.put(w.ProcessInstance.TargetObjectId, w);
        if (items.isEmpty()) return out;
        for (vlocity_cmt__QuoteDiscount__c d : [SELECT Id, Name, vlocity_cmt__QuoteId__c, vlocity_cmt__QuoteId__r.Name, vlocity_cmt__QuoteId__r.Opportunity.Account.Name, vlocity_cmt__Description__c, vlocity_cmt__ApprovalStatus__c
                                                FROM vlocity_cmt__QuoteDiscount__c WHERE Id IN :items.keySet()]) {
            ProcessInstanceWorkitem w = items.get(d.Id);
            out.add(new Map<String, Object>{ 'discountId' => d.Id, 'name' => d.Name, 'quoteId' => d.vlocity_cmt__QuoteId__c, 'quoteName' => d.vlocity_cmt__QuoteId__r.Name,
                'customer' => d.vlocity_cmt__QuoteId__r.Opportunity?.Account?.Name, 'reason' => reasonOf(d.Id, d.vlocity_cmt__Description__c), 'requestedBy' => w.ProcessInstance.SubmittedBy.Name,
                'since' => w.CreatedDate, 'counterMatch' => counterMatch(d) });
        }
        return out;
    }
    /** BT quote approvals waiting for a decision (desk sale and multi-site): level, reasons, overrides and totals, for the Approvals screen. */
    public static List<Object> quoteApprovals() {
        List<Object> out = new List<Object>();
        for (EsmNx_Desk__c r : [SELECT Quote__c, Quote__r.Name, Quote__r.QuoteNumber, Quote__r.Account.Name, Quote__r.Status, LastModifiedDate FROM EsmNx_Desk__c
                                WHERE Approval_Status__c LIKE 'Submitted to%' AND Quote__c != null AND Quote__r.Status != 'Denied' WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 25]) {
            Map<String, Object> a = EsmNx_Sites.currentApproval(r.Quote__c);
            if (!String.valueOf(a.get('status')).startsWith('Submitted')) continue;
            List<Object> hist = EsmNx.listOf(a.get('history')); Map<String, Object> last = hist.isEmpty() ? new Map<String, Object>() : EsmNx.mapOf(hist[hist.size() - 1]);
            List<Object> ov = new List<Object>();
            for (Object o : EsmNx_Sites.overrides(r.Quote__c).values()) { Map<String, Object> x = EsmNx.mapOf(o); ov.add(new Map<String, Object>{ 'label' => x.get('label'), 'list' => x.get('list'), 'value' => x.get('value'), 'pct' => x.get('pct'), 'reason' => x.get('reason'), 'by' => x.get('by') }); }
            Decimal monthly = 0; for (AggregateResult ar : [SELECT SUM(vlocity_cmt__RecurringTotal__c) t FROM QuoteLineItem WHERE QuoteId = :r.Quote__c AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) monthly = ar.get('t') == null ? 0 : (Decimal) ar.get('t');
            Integer sites = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :r.Quote__c AND vlocity_cmt__MemberType__c = 'Location' WITH USER_MODE];
            out.add(new Map<String, Object>{ 'quoteId' => r.Quote__c, 'quoteName' => r.Quote__r.Name, 'quoteNumber' => r.Quote__r.QuoteNumber, 'customer' => r.Quote__r.Account?.Name,
                'role' => a.get('role'), 'status' => a.get('status'), 'reasons' => a.get('reasons'), 'overrides' => ov, 'monthly' => monthly, 'sites' => sites,
                'requestedBy' => last.get('by'), 'since' => last.get('at'), 'note' => last.get('note') });
        }
        return out;
    }
    /**
     * The seller's reason: what the discount's description says (without ESM Deal Pilot's internal hold marker), otherwise the comment the
     * seller sent with the approval request (kept in ESM's approval history).
     */
    @TestVisible static String reasonOf(Id discountId, String description) {
        String r = description == null ? '' : description.replaceAll('\\[esm-held[^\\]]*\\]', '').trim();
        if (String.isNotBlank(r)) return r;
        for (ProcessInstanceStep st : [SELECT Comments FROM ProcessInstanceStep WHERE ProcessInstance.TargetObjectId = :discountId AND StepStatus = 'Started' ORDER BY CreatedDate DESC LIMIT 1])
            if (String.isNotBlank(st.Comments)) return st.Comments;
        return null;
    }
    /** A discount that matches a counter-proposal this approver made earlier on the same quote. */
    static String counterMatch(vlocity_cmt__QuoteDiscount__c d) {
        String text = (d.vlocity_cmt__Description__c == null ? '' : d.vlocity_cmt__Description__c) + ' ' + d.Name;
        return text.containsIgnoreCase('counter-proposal') || d.Name.startsWithIgnoreCase('Agreed discount') ? 'Matches your counter-proposal' : null;
    }

    /* ================================================================== the review card: margin, risk, justification */
    public static Map<String, Object> review(String discountId) {
        vlocity_cmt__QuoteDiscount__c d = [SELECT Id, Name, vlocity_cmt__QuoteId__c, vlocity_cmt__QuoteId__r.Name, vlocity_cmt__QuoteId__r.OpportunityId, vlocity_cmt__QuoteId__r.Opportunity.AccountId, vlocity_cmt__QuoteId__r.Opportunity.Account.Name,
                                                  vlocity_cmt__Description__c, vlocity_cmt__ApprovalStatus__c, CreatedBy.Name, CreatedDate, vlocity_cmt__AppliesToAllItems__c
                                           FROM vlocity_cmt__QuoteDiscount__c WHERE Id = :discountId];
        Map<String, Object> info = discountInfo(d.vlocity_cmt__QuoteId__c, d.Id);
        Decimal esm = esmTakesOff(d.vlocity_cmt__QuoteId__c, d.Id);
        if (esm != null) info.put('esmTakesOff', esm);
        Map<String, Object> m = margin(d.vlocity_cmt__QuoteId__c, info);
        EsmNx.Settings s = EsmNx.settings();
        Decimal after = EsmNx.dec(m.get('marginAfter'));
        Boolean belowThreshold = after != null && after < s.marginThreshold;
        // precedent: custom discounts approved in the last 6 months, and on this customer
        Integer approved6m = [SELECT COUNT() FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__ApprovalStatus__c = 'Approved' AND vlocity_cmt__DiscountTemplateId__c = null AND CreatedDate = LAST_N_DAYS:180];
        Integer rejected6m = [SELECT COUNT() FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__ApprovalStatus__c = 'Rejected' AND vlocity_cmt__DiscountTemplateId__c = null AND CreatedDate = LAST_N_DAYS:180];
        Id accId = d.vlocity_cmt__QuoteId__r.Opportunity?.AccountId;
        Integer customerApproved = accId == null ? 0 : [SELECT COUNT() FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__ApprovalStatus__c = 'Approved' AND vlocity_cmt__QuoteId__r.Opportunity.AccountId = :accId];
        List<String> competitors = new List<String>();
        try { for (OpportunityCompetitor c : [SELECT CompetitorName FROM OpportunityCompetitor WHERE OpportunityId = :d.vlocity_cmt__QuoteId__r.OpportunityId LIMIT 5]) competitors.add(c.CompetitorName); } catch (Exception e) { }
        List<Object> risks = new List<Object>();
        risks.add(new Map<String, Object>{ 'label' => 'Margin', 'level' => belowThreshold ? 'high' : 'low',
            'text' => after == null ? 'No cost data on the lines: margin cannot be worked out' : 'Margin ' + pct(EsmNx.dec(m.get('marginBefore'))) + ' → ' + pct(after) + ' against a ' + pct(s.marginThreshold) + ' threshold' });
        risks.add(new Map<String, Object>{ 'label' => 'Authority', 'level' => 'medium', 'text' => 'Above the seller\'s ' + pct(s.sellerAuthority) + ' authority: ' + info.get('label') });
        risks.add(new Map<String, Object>{ 'label' => 'Precedent', 'level' => customerApproved > 0 ? 'low' : 'medium',
            'text' => approved6m + ' custom discounts approved and ' + rejected6m + ' rejected in the last 6 months; ' + customerApproved + ' approved for this customer' });
        risks.add(new Map<String, Object>{ 'label' => 'Competition', 'level' => competitors.isEmpty() ? 'low' : 'medium', 'text' => competitors.isEmpty() ? 'No competitor recorded on the opportunity' : 'Competing with ' + String.join(competitors, ', ') });
        String facts = 'Customer: ' + d.vlocity_cmt__QuoteId__r.Opportunity?.Account?.Name + '. Discount: ' + d.Name + ' (' + info.get('label') + '). Reason given: ' + reasonOf(d.Id, d.vlocity_cmt__Description__c) + '. ';
        for (Object r : risks) facts += ((Map<String, Object>) r).get('label') + ': ' + ((Map<String, Object>) r).get('text') + '. ';
        return new Map<String, Object>{ 'discountId' => d.Id, 'name' => d.Name, 'quoteId' => d.vlocity_cmt__QuoteId__c, 'quoteName' => d.vlocity_cmt__QuoteId__r.Name,
            'customer' => d.vlocity_cmt__QuoteId__r.Opportunity?.Account?.Name, 'reason' => reasonOf(d.Id, d.vlocity_cmt__Description__c), 'requestedBy' => d.CreatedBy.Name, 'status' => d.vlocity_cmt__ApprovalStatus__c,
            'discount' => info, 'margin' => m, 'threshold' => s.marginThreshold, 'belowThreshold' => belowThreshold, 'risks' => risks,
            'summary' => narrative(facts, belowThreshold), 'recommendation' => belowThreshold ? 'Counter-propose: the margin falls below the threshold' : 'Approve: the margin stays above the threshold' };
    }
    public static Map<String, Object> discountInfo(String quoteId, String discountId) {
        Map<String, Object> all = discountsStub != null ? discountsStub : EsmCartApi.getDiscounts(quoteId);
        for (Object o : EsmNx.listOf(all.get('discounts'))) {
            Map<String, Object> x = (Map<String, Object>) o;
            if (String.valueOf(x.get('id')) != discountId) continue;
            List<String> parts = new List<String>(); Decimal pctV = null, amount = null; String charge = 'recurring';
            for (Object po : EsmNx.listOf(x.get('pricing'))) {
                Map<String, Object> p = (Map<String, Object>) po;
                Decimal v = EsmNx.dec(p.get('value'));
                charge = String.valueOf(p.get('charge'));
                if (p.get('method') == 'percent') { pctV = v; parts.add(pct(v) + (charge == 'oneTime' ? ' one-time' : ' monthly')); }
                else { amount = v; parts.add(EsmNx.money(v) + (charge == 'oneTime' ? ' one-time' : ' a month')); }
            }
            return new Map<String, Object>{ 'label' => String.join(parts, ', ') + ' on ' + (x.get('appliesToAll') == true ? 'the whole quote' : String.join((List<String>) JSON.deserialize(JSON.serialize(x.get('productNames') == null ? new List<Object>() : x.get('productNames')), List<String>.class), ', ')),
                'percent' => pctV, 'amount' => amount, 'charge' => charge, 'appliesToAll' => x.get('appliesToAll'), 'productIds' => x.get('productIds'), 'productNames' => x.get('productNames') };
        }
        return new Map<String, Object>{ 'label' => 'a custom discount' };
    }
    /** Margin before and after the discount, from ESM's prices and costs on the quote's lines. */
    public static Map<String, Object> margin(String quoteId, Map<String, Object> info) {
        Set<String> products = new Set<String>();
        for (Object o : EsmNx.listOf(info.get('productIds'))) products.add(String.valueOf(o));
        Decimal revenue = 0, cost = 0, affected = 0, oneTime = 0, affectedOneTime = 0; Integer affectedLines = 0;
        for (QuoteLineItem l : [SELECT Product2Id, vlocity_cmt__ParentItemId__c, vlocity_cmt__EffectiveRecurringTotal__c, vlocity_cmt__EffectiveRecurringCostTotal__c, vlocity_cmt__RecurringCostTotal__c, vlocity_cmt__RecurringCost__c, Quantity,
                                vlocity_cmt__EffectiveOneTimeTotal__c FROM QuoteLineItem WHERE QuoteId = :quoteId WITH USER_MODE LIMIT 20000]) {
            Decimal ot = l.vlocity_cmt__EffectiveOneTimeTotal__c == null ? 0 : l.vlocity_cmt__EffectiveOneTimeTotal__c;
            oneTime += ot;
            if (info.get('appliesToAll') == true || products.contains(String.valueOf(l.Product2Id))) affectedOneTime += ot;
            Decimal r = l.vlocity_cmt__EffectiveRecurringTotal__c == null ? 0 : l.vlocity_cmt__EffectiveRecurringTotal__c;
            // ESM's cost totals when it fills them; otherwise the unit cost ESM priced on the line times its quantity (a group line counts its sites)
            Decimal c = l.vlocity_cmt__EffectiveRecurringCostTotal__c != null ? l.vlocity_cmt__EffectiveRecurringCostTotal__c
                : l.vlocity_cmt__RecurringCostTotal__c != null ? l.vlocity_cmt__RecurringCostTotal__c
                : (l.vlocity_cmt__RecurringCost__c == null ? 0 : l.vlocity_cmt__RecurringCost__c * (l.Quantity == null ? 1 : l.Quantity));
            revenue += r; cost += c;
            if (info.get('appliesToAll') == true || products.contains(String.valueOf(l.Product2Id))) { affected += r; if (l.vlocity_cmt__ParentItemId__c == null) affectedLines++; }
        }
        if (info.get('percent') != null) info.put('percent', EsmNx.dec(info.get('percent')).abs());
        if (info.get('amount') != null) info.put('amount', EsmNx.dec(info.get('amount')).abs());
        Decimal offOneTime = 0;
        if (info.get('charge') == 'oneTime') offOneTime = info.get('percent') != null ? affectedOneTime * EsmNx.dec(info.get('percent')) / 100 : (info.get('amount') != null ? EsmNx.dec(info.get('amount')) * Math.max(1, affectedLines) : 0);
        Decimal off = 0;
        // ESM stores a discount as a negative value (-10%): what it takes off is its size
        if (info.get('percent') != null) info.put('percent', EsmNx.dec(info.get('percent')).abs());
        if (info.get('amount') != null) info.put('amount', EsmNx.dec(info.get('amount')).abs());
        if (info.get('percent') != null && info.get('charge') != 'oneTime') off = affected * EsmNx.dec(info.get('percent')) / 100;
        else if (info.get('amount') != null && info.get('charge') != 'oneTime') off = EsmNx.dec(info.get('amount')) * Math.max(1, affectedLines);
        // what ESM priced when the discount was prepared is what the approver sees (ESM discounts the product's own charge, not its components)
        if (info.get('esmTakesOff') != null && info.get('charge') != 'oneTime') off = EsmNx.dec(info.get('esmTakesOff')).abs();
        // no costs on the lines: the org's average standard margin is assumed unknown (null), never invented
        Decimal mBefore = revenue == 0 || cost == 0 ? null : ((revenue - cost) / revenue * 100).setScale(1);
        Decimal mAfter = revenue - off == 0 || cost == 0 ? null : ((revenue - off - cost) / (revenue - off) * 100).setScale(1);
        return new Map<String, Object>{ 'monthlyBefore' => revenue.setScale(2), 'monthlyAfter' => (revenue - off).setScale(2), 'takesOff' => off.setScale(2), 'cost' => cost.setScale(2),
            'marginBefore' => mBefore, 'marginAfter' => mAfter,
            'oneTimeBefore' => oneTime.setScale(2), 'oneTimeAfter' => (oneTime - offOneTime).setScale(2), 'takesOffOneTime' => offOneTime.setScale(2), 'charge' => info.get('charge') == 'oneTime' ? 'oneTime' : 'recurring' };
    }
    /** The amount ESM worked out when the discount was prepared (the Draft_Discount run that created it), or null. */
    @TestVisible static Decimal esmTakesOff(Id quoteId, Id discountId) {
        String key = String.valueOf(discountId).left(15);
        for (ESM_Harness_Run__c r : [SELECT Preview__c, Result__c FROM ESM_Harness_Run__c WHERE Quote__c = :quoteId AND Capability__c = 'Draft_Discount' ORDER BY CreatedDate DESC LIMIT 50]) {
            if (r.Result__c == null || !r.Result__c.contains(key)) continue;
            try {
                Map<String, Object> d = (Map<String, Object>) ((Map<String, Object>) ((Map<String, Object>) JSON.deserializeUntyped(r.Preview__c)).get('vars')).get('discount');
                return d == null || d.get('takesOff') == null ? null : EsmNx.dec(d.get('takesOff'));
            } catch (Exception e) { return null; }
        }
        return null;
    }
    static String pct(Decimal d) { return d == null ? '—' : d.setScale(1).stripTrailingZeros().toPlainString() + '%'; }

    /** The AI risk summary (prompt template EsmNx_Deal_Risk); if the model is unavailable, the facts in plain words. */
    static String narrative(String facts, Boolean belowThreshold) {
        String plain = (belowThreshold ? 'Higher risk: ' : 'Lower risk: ') + facts;
        try {
            if (Test.isRunningTest()) return cannedNarrative == null ? plain : cannedNarrative;
            ConnectApi.EinsteinPromptTemplateGenerationsInput input = new ConnectApi.EinsteinPromptTemplateGenerationsInput();
            input.isPreview = false;
            ConnectApi.WrappedValue w = new ConnectApi.WrappedValue(); w.value = facts;
            input.inputParams = new Map<String, ConnectApi.WrappedValue>{ 'Input:Deal_Facts' => w };
            input.additionalConfig = new ConnectApi.EinsteinLlmAdditionalConfigInput();
            input.additionalConfig.applicationName = 'PromptTemplateGenerationsInvocable';
            ConnectApi.EinsteinPromptTemplateGenerationsRepresentation out = ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate('EsmNx_Deal_Risk', input);
            String t = out.generations[0].text;
            return String.isBlank(t) ? plain : t.trim();
        } catch (Exception e) { return plain; }
    }

    /* ================================================================== decisions (the approver) */
    public static Map<String, Object> decide(Map<String, Object> b) {
        String discountId = EsmNx.str(b.get('discountId')), decision = EsmNx.str(b.get('decision')), comments = EsmNx.str(b.get('comments'));
        vlocity_cmt__QuoteDiscount__c d = [SELECT Id, Name, vlocity_cmt__QuoteId__c, CreatedById, vlocity_cmt__Description__c FROM vlocity_cmt__QuoteDiscount__c WHERE Id = :discountId];
        EsmNx_Task__c t = EsmNx.startTask('Decision', decision + ' ' + d.Name, d.vlocity_cmt__QuoteId__c, EsmNx.str(b.get('surface')), b, EsmNx.str(b.get('requestKey')));
        Map<String, Object> rev = review(discountId);
        EsmNx_Write_Intent__c w = EsmNx.intent(t.Id, null, d.vlocity_cmt__QuoteId__c, 'Decide_Discount', decision + ' ' + d.Name, new Map<String, Object>{ 'discountId' => discountId, 'decision' => decision, 'comments' => comments, 'counter' => b.get('counterValue') }, null, 'Seller', null);
        Decimal counter = EsmNx.dec(b.get('counterValue'));
        String action = decision == 'Approve' ? 'Approve' : 'Reject';
        if (decision == 'Counter') {
            if (counter == null) throw new EsmNx.NxException('Say the discount you would approve instead (for example 15).');
            comments = 'Counter-proposal: ' + counter.stripTrailingZeros().toPlainString() + '% instead of ' + EsmNx.mapOf(rev.get('discount')).get('label') + (String.isBlank(comments) ? '' : '. ' + comments);
        }
        if (action == 'Reject' && String.isBlank(comments)) throw new EsmNx.NxException('Say why, so the seller knows what to change.');
        EsmHarnessEsm.svc.decideDiscount(d.vlocity_cmt__QuoteId__c, discountId, action, comments);
        update as user new EsmNx_Write_Intent__c(Id = w.Id, Status__c = 'Applied');
        EsmNx.outcome(w, 'Applied', discountId, new Map<String, Object>{ 'decision' => decision, 'version' => discountId, 'approver' => UserInfo.getName() });
        // the decision card, recorded against this exact discount; a counter-proposal goes back to the seller
        EsmNx_Interaction_Card__c c = EsmNx.card(t.Id, w.Id, d.vlocity_cmt__QuoteId__c, decision == 'Counter' ? 'Counter_Proposal' : 'Discount_Approval',
            decision == 'Counter' ? 'Counter-proposal on ' + d.Name + ': ' + counter.stripTrailingZeros().toPlainString() + '%' : (action == 'Approve' ? 'Approved: ' : 'Rejected: ') + d.Name,
            new Map<String, Object>{ 'discountId' => discountId, 'review' => rev, 'comments' => comments, 'charge' => EsmNx.mapOf(rev.get('discount')).get('charge'),
                'productNames' => EsmNx.mapOf(rev.get('discount')).get('productNames') }, d.CreatedById, EsmNx.str(b.get('channel')) == 'Slack' ? 'Slack' : 'App');
        update as user new EsmNx_Interaction_Card__c(Id = c.Id, Status__c = decision == 'Counter' ? 'Pending' : 'Decided', Decision__c = decision == 'Counter' ? 'Countered' : (action == 'Approve' ? 'Approved' : 'Rejected'),
            Counter_Value__c = counter, Decision_Comment__c = EsmNx.left(comments, 255), Decided_At__c = System.now(), Discount_Ref__c = discountId);
        EsmNx.finishTask(t.Id, 'Done', new Map<String, Object>{ 'decision' => decision }, null);
        EsmNx_Slack.decision(c.Id);
        EsmNx.changed(d.vlocity_cmt__QuoteId__c, t.Id, w.Id, 'decision');
        return new Map<String, Object>{ 'ok' => true, 'cardId' => c.Id, 'decision' => decision, 'approvals' => myApprovals() };
    }

    /* ================================================================== the seller: counter-proposal, apply approved */
    public static Map<String, Object> answerCounter(Map<String, Object> b) {
        EsmNx_Interaction_Card__c c = [SELECT Id, Quote__c, Counter_Value__c, Body__c, Status__c, Discount_Ref__c, Title__c FROM EsmNx_Interaction_Card__c WHERE Id = :EsmNx.str(b.get('cardId')) WITH USER_MODE];
        if (c.Status__c != 'Pending') throw new EsmNx.NxException('This counter-proposal was already answered.');
        Boolean accept = b.get('accept') == true || String.valueOf(b.get('accept')) == 'true';
        update as user new EsmNx_Interaction_Card__c(Id = c.Id, Status__c = 'Decided', Decision__c = accept ? 'Accepted' : 'Declined', Decided_At__c = System.now());
        if (!accept) return new Map<String, Object>{ 'ok' => true, 'declined' => true };
        Map<String, Object> body = EsmNx.parse(c.Body__c);
        List<Object> names = EsmNx.listOf(body.get('productNames'));
        Map<String, Object> inputs = new Map<String, Object>{ 'value' => c.Counter_Value__c, 'method' => 'percent', 'charge' => body.get('charge') == 'oneTime' ? 'oneTime' : 'recurring',
            'name' => 'Agreed discount ' + c.Counter_Value__c.stripTrailingZeros().toPlainString() + '%', 'reason' => 'Counter-proposal accepted (' + c.Title__c + ')' };
        if (names.size() == 1) inputs.put('offer', names[0]);
        // the Deal Desk Agent prepares it; the seller applies it; it goes back to the approver, marked as matching their counter-proposal
        return EsmNx_Coordinator.prepare(new Map<String, Object>{ 'quoteId' => c.Quote__c, 'capability' => 'Draft_Discount', 'inputs' => inputs, 'by' => 'Agent', 'agent' => 'Deal Desk Agent' }, 'App', null);
    }
    /** One click: the approved discount is applied and the quote repriced by ESM (prepared and applied as one approved step). */
    public static Map<String, Object> applyApproved(Map<String, Object> b) {
        String quoteId = EsmNx.str(b.get('quoteId')), discountId = EsmNx.str(b.get('discountId'));
        EsmNx_Task__c t = EsmNx.startTask('Decision', 'Apply approved discount', quoteId, 'App', b, EsmNx.str(b.get('requestKey')));
        EsmNx_Coordinator.Process p = new EsmNx_Coordinator.Process();
        p.kind = 'Decision'; p.quoteId = quoteId;
        // one discount, or every approved discount not yet applied (several discounts on a quote, one-time and/or recurring)
        List<String> names = new List<String>();
        if (String.isNotBlank(discountId)) {
            String dname = discountId;
            try { dname = [SELECT Name FROM vlocity_cmt__QuoteDiscount__c WHERE Id = :discountId].Name; } catch (Exception e) { }
            names.add(dname);
        } else {
            for (Object o : EsmNx.listOf(EsmNxA_Price.pricing(quoteId).get('discounts'))) { Map<String, Object> d = (Map<String, Object>) o; if (d.get('status') == 'Approved' && d.get('applied') != true) names.add(String.valueOf(d.get('name'))); }
            if (names.isEmpty()) throw new EsmNx.NxException('No approved discount is waiting to be applied on this quote.');
        }
        for (String dname : names) {
            EsmNx_Coordinator.Step one = new EsmNx_Coordinator.Step();
            one.capability = 'Apply_Approved_Discount'; one.setInputs(new Map<String, Object>{ 'discount' => dname }); one.label = 'Apply ' + dname + ' and reprice'; one.auto = true;
            p.steps.add(one);
        }
        return EsmNx_Coordinator.run(t, p);
    }

    /** After a seller's discount request is applied (submitted for approval): the approval card goes to the deal desk (app + Slack). */
    public static void onSubmitted(ESM_Harness_Run__c run) {
        try {
            Map<String, Object> vars = EsmNx.mapOf(EsmNx.parse(run.Preview__c).get('vars'));
            String discountId = EsmNx.str(EsmNx.mapOf(vars.get('created')).get('id'));
            if (discountId == null) discountId = EsmNx.str(EsmNx.mapOf(vars.get('created')).get('discountId'));
            if (discountId == null) {
                List<vlocity_cmt__QuoteDiscount__c> ds = [SELECT Id FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__QuoteId__c = :run.Quote__c AND CreatedById = :UserInfo.getUserId() ORDER BY CreatedDate DESC LIMIT 1];
                if (!ds.isEmpty()) discountId = ds[0].Id;
            }
            if (discountId == null) return;
            List<ProcessInstanceWorkitem> ws = [SELECT ActorId FROM ProcessInstanceWorkitem WHERE ProcessInstance.TargetObjectId = :discountId LIMIT 1];
            EsmNx_Interaction_Card__c c = EsmNx.card(null, null, run.Quote__c, 'Discount_Approval', 'Discount waiting for approval', new Map<String, Object>{ 'discountId' => discountId },
                ws.isEmpty() ? null : ws[0].ActorId, 'Slack');
            update as user new EsmNx_Interaction_Card__c(Id = c.Id, Discount_Ref__c = discountId);
            EsmNx_Slack.approvalCard(c.Id);
        } catch (Exception e) { System.debug(LoggingLevel.WARN, 'approval card: ' + e.getMessage()); }
    }
}
