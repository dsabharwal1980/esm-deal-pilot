/**
 * Subscribers tab (ES-3.6): the mobile lines of a quote with their plan group, the plan ESM priced for the group and what order
 * enrichment has filled in (number, SIM or eSIM, porting). Also returns the counts the quote header uses to decide which tabs to show:
 * Sites when the quote has locations, Subscribers when it has mobile lines, both, or one combined start when it has neither.
 */
public with sharing class EsmNx_Subscribers {
    public static Boolean isSubscriber(vlocity_cmt__QuoteMember__c m) {
        return m.vlocity_cmt__MemberType__c == 'SubscriberAccount' || m.vlocity_cmt__MemberType__c == 'Subscriber' || (m.vlocity_cmt__MemberType__c == null && m.vlocity_cmt__FirstName__c != null);
    }

    /** How many locations and subscribers the quote has. */
    public static Map<String, Object> counts(Id quoteId) {
        Integer subs = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId
                        AND (vlocity_cmt__MemberType__c IN ('SubscriberAccount', 'Subscriber') OR (vlocity_cmt__MemberType__c = null AND vlocity_cmt__FirstName__c != null)) WITH USER_MODE];
        Integer all = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE];
        List<String> groups = new List<String>();
        if (subs > 0) for (AggregateResult ar : [SELECT vlocity_cmt__QuoteGroupId__r.Name n FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__QuoteGroupId__c != null
                                                 AND (vlocity_cmt__MemberType__c IN ('SubscriberAccount', 'Subscriber') OR (vlocity_cmt__MemberType__c = null AND vlocity_cmt__FirstName__c != null)) WITH USER_MODE GROUP BY vlocity_cmt__QuoteGroupId__r.Name LIMIT 200])
            groups.add((String) ar.get('n'));
        return new Map<String, Object>{ 'sites' => all - subs, 'subscribers' => subs, 'subscriberGroups' => groups };
    }

    public static Map<String, Object> subscribers(Id quoteId, String q, String planGroup) {
        Map<Id, Map<String, Object>> plans = new Map<Id, Map<String, Object>>();
        for (QuoteLineItem l : [SELECT vlocity_cmt__QuoteGroupId__c, vlocity_cmt__QuoteGroupId__r.Name, Product2.Name, Quantity, vlocity_cmt__EffectiveRecurringTotal__c, vlocity_cmt__EffectiveOneTimeTotal__c
                                FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteGroupId__c != null
                                AND vlocity_cmt__QuoteMemberId__c = null WITH USER_MODE LIMIT 2000]) {
            Map<String, Object> p = plans.get(l.vlocity_cmt__QuoteGroupId__c);
            if (p == null) { p = new Map<String, Object>{ 'groupId' => l.vlocity_cmt__QuoteGroupId__c, 'group' => l.vlocity_cmt__QuoteGroupId__r.Name, 'offers' => new List<String>(), 'monthly' => 0, 'oneTime' => 0, 'count' => 0 }; plans.put(l.vlocity_cmt__QuoteGroupId__c, p); }
            ((List<String>) p.get('offers')).add(l.Product2.Name);
            p.put('monthly', (Decimal) p.get('monthly') + (l.vlocity_cmt__EffectiveRecurringTotal__c == null ? 0 : l.vlocity_cmt__EffectiveRecurringTotal__c));
            p.put('oneTime', (Decimal) p.get('oneTime') + (l.vlocity_cmt__EffectiveOneTimeTotal__c == null ? 0 : l.vlocity_cmt__EffectiveOneTimeTotal__c));
        }
        Map<Id, EsmNx_Enrichment_Row__c> enr = new Map<Id, EsmNx_Enrichment_Row__c>();
        for (EsmNx_Enrichment_Row__c e : [SELECT Member_Ref__c, MSISDN__c, SIM_Type__c, Number_Type__c, Donor_Operator__c, Missing_Fields__c FROM EsmNx_Enrichment_Row__c
                                          WHERE Quote__c = :quoteId AND Member_Ref__c != null WITH USER_MODE LIMIT 5000]) {
            try { enr.put((Id) e.Member_Ref__c, e); } catch (Exception ex) { /* not an id */ }
        }
        List<Map<String, Object>> rows = new List<Map<String, Object>>();
        Map<String, Integer> perGroup = new Map<String, Integer>();
        String term = String.isBlank(q) ? null : q.trim().toLowerCase();
        Integer total = 0, ungrouped = 0, enriched = 0;
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__MemberType__c, vlocity_cmt__FirstName__c, vlocity_cmt__LastName__c, vlocity_cmt__QuoteGroupId__c,
                                                 vlocity_cmt__QuoteGroupId__r.Name, CreatedDate FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId
                                                 AND (vlocity_cmt__MemberType__c IN ('SubscriberAccount', 'Subscriber') OR (vlocity_cmt__MemberType__c = null AND vlocity_cmt__FirstName__c != null))
                                                 WITH USER_MODE ORDER BY vlocity_cmt__QuoteGroupId__r.Name, Name LIMIT 5000]) {
            total++;
            String g = m.vlocity_cmt__QuoteGroupId__c == null ? 'none' : String.valueOf(m.vlocity_cmt__QuoteGroupId__c);
            perGroup.put(g, (perGroup.containsKey(g) ? perGroup.get(g) : 0) + 1);
            if (g == 'none') ungrouped++;
            EsmNx_Enrichment_Row__c e = enr.get(m.Id);
            if (e != null && String.isNotBlank(e.MSISDN__c)) enriched++;
            if (planGroup != null && planGroup != '' && planGroup != g) continue;
            Map<String, Object> p = m.vlocity_cmt__QuoteGroupId__c == null ? null : plans.get(m.vlocity_cmt__QuoteGroupId__c);
            String plan = p == null ? null : String.join((List<String>) p.get('offers'), ' + ');
            if (term != null && !((m.Name + ' ' + (m.vlocity_cmt__QuoteGroupId__r?.Name ?? '') + ' ' + (plan ?? '') + ' ' + (e?.MSISDN__c ?? '')).toLowerCase().contains(term))) continue;
            if (rows.size() >= 500) continue;
            rows.add(new Map<String, Object>{ 'id' => m.Id, 'name' => m.Name, 'group' => m.vlocity_cmt__QuoteGroupId__r?.Name, 'groupId' => m.vlocity_cmt__QuoteGroupId__c,
                'plan' => plan, 'msisdn' => e?.MSISDN__c, 'sim' => e?.SIM_Type__c, 'numberType' => e?.Number_Type__c, 'donor' => e?.Donor_Operator__c,
                'missing' => e?.Missing_Fields__c, 'createdDate' => m.CreatedDate });
        }
        List<Map<String, Object>> planList = new List<Map<String, Object>>();
        for (Map<String, Object> p : plans.values()) {
            Integer c = perGroup.get(String.valueOf(p.get('groupId')));
            if (c == null || c == 0) continue;
            p.put('count', c); p.put('plan', String.join((List<String>) p.get('offers'), ' + ')); p.remove('offers');
            p.put('perLine', ((Decimal) p.get('monthly')).divide(c, 2));
            planList.add(p);
        }
        // groups of subscribers with no plan yet (for example right after the lines were created)
        for (vlocity_cmt__QuoteGroup__c qg : [SELECT Id, Name FROM vlocity_cmt__QuoteGroup__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE LIMIT 500]) {
            if (plans.containsKey(qg.Id) || !perGroup.containsKey(String.valueOf(qg.Id))) continue;
            planList.add(new Map<String, Object>{ 'groupId' => qg.Id, 'group' => qg.Name, 'count' => perGroup.get(String.valueOf(qg.Id)), 'plan' => null, 'monthly' => 0, 'oneTime' => 0 });
        }
        Map<String, Object> out = counts(quoteId);
        out.putAll(new Map<String, Object>{ 'total' => total, 'rows' => rows, 'plans' => planList, 'ungrouped' => ungrouped, 'enriched' => enriched });
        return out;
    }
}
