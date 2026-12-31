/**
 * Proposals: the options the seller can put to the customer, side by side. Every option is a real version of the quote (ESM's own
 * Create Version), so every figure is priced by ESM: monthly and one-time totals, sites, lines and discounts. The seller changes an option
 * the usual way (sites, offers, discounts) and sends the one the customer should see.
 *
 * Two views of the same options: the seller sees margin; the customer view hides margin and internal figures.
 */
public with sharing class EsmNx_Proposals {

    static final Pattern VERSION_SUFFIX = Pattern.compile('^(.*?)(\\.\\d{5,}|\\s*\\(v\\d+\\))$');
    public static String baseName(String n) {
        if (n == null) return null;
        Matcher m = VERSION_SUFFIX.matcher(n.trim());
        return m.matches() ? m.group(1).trim() : n.trim();
    }

    /** The quote and its versions (same opportunity, same name), oldest first, with ESM's figures; view = 'customer' hides margin. */
    public static Map<String, Object> options(Id quoteId, String view) {
        Boolean customer = view == 'customer';
        Quote q = [SELECT Id, Name, OpportunityId FROM Quote WHERE Id = :quoteId WITH USER_MODE];
        String base = baseName(q.Name), likeDot = base + '.%', likeV = base + ' (v%';
        List<Quote> qs = q.OpportunityId == null ? new List<Quote>{ q } :
            [SELECT Id, Name, Status, CreatedDate, vlocity_cmt__EffectiveRecurringTotal__c, vlocity_cmt__EffectiveOneTimeTotal__c, vlocity_cmt__RecurringMarginTotal__c,
                    vlocity_cmt__EffectiveRecurringCostTotal__c, ExpirationDate
             FROM Quote WHERE OpportunityId = :q.OpportunityId AND (Name = :base OR Name LIKE :likeDot OR Name LIKE :likeV OR Id = :quoteId) WITH USER_MODE ORDER BY CreatedDate ASC LIMIT 10];
        Set<Id> ids = new Map<Id, Quote>(qs).keySet();
        Map<Id, Integer> sites = new Map<Id, Integer>(), lines = new Map<Id, Integer>(), discounts = new Map<Id, Integer>();
        for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q, COUNT(Id) c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c IN :ids
                                   AND (vlocity_cmt__MemberType__c = 'Location' OR vlocity_cmt__MemberType__c = 'Premises' OR vlocity_cmt__MemberType__c = null) WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c])
            sites.put((Id) ar.get('q'), (Integer) ar.get('c'));
        for (AggregateResult ar : [SELECT QuoteId q, COUNT(Id) c FROM QuoteLineItem WHERE QuoteId IN :ids AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE GROUP BY QuoteId])
            lines.put((Id) ar.get('q'), (Integer) ar.get('c'));
        for (AggregateResult ar : [SELECT vlocity_cmt__QuoteId__c q, COUNT(Id) c FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__QuoteId__c IN :ids
                                   AND vlocity_cmt__DiscountTemplateId__c = null WITH USER_MODE GROUP BY vlocity_cmt__QuoteId__c])
            discounts.put((Id) ar.get('q'), (Integer) ar.get('c'));
        List<Object> out = new List<Object>();
        Integer i = 0;
        Decimal cheapest = null;
        for (Quote x : qs) { Decimal m = x.vlocity_cmt__EffectiveRecurringTotal__c; if (m != null && m > 0 && (cheapest == null || m < cheapest)) cheapest = m; }
        for (Quote x : qs) {
            Decimal monthly = x.vlocity_cmt__EffectiveRecurringTotal__c == null ? 0 : x.vlocity_cmt__EffectiveRecurringTotal__c;
            Map<String, Object> o = new Map<String, Object>{ 'id' => x.Id, 'letter' => String.fromCharArray(new List<Integer>{ 65 + i }), 'name' => x.Name, 'status' => x.Status,
                'monthly' => monthly, 'oneTime' => x.vlocity_cmt__EffectiveOneTimeTotal__c == null ? 0 : x.vlocity_cmt__EffectiveOneTimeTotal__c,
                'sites' => sites.containsKey(x.Id) ? sites.get(x.Id) : 0, 'lines' => lines.containsKey(x.Id) ? lines.get(x.Id) : 0,
                'discounts' => discounts.containsKey(x.Id) ? discounts.get(x.Id) : 0, 'current' => x.Id == quoteId, 'sent' => x.Status == 'Presented' || x.Status == 'Accepted',
                'lowest' => cheapest != null && monthly == cheapest && qs.size() > 1, 'expires' => x.ExpirationDate };
            if (!customer) {
                Decimal margin = x.vlocity_cmt__RecurringMarginTotal__c;
                Boolean hasCost = x.vlocity_cmt__EffectiveRecurringCostTotal__c != null && x.vlocity_cmt__EffectiveRecurringCostTotal__c > 0;
                if (margin == 0 && !hasCost) margin = null;   // no cost data in the catalogue: margin is not known, not zero
                if (margin == null && x.vlocity_cmt__EffectiveRecurringCostTotal__c != null && x.vlocity_cmt__EffectiveRecurringCostTotal__c > 0) margin = monthly - x.vlocity_cmt__EffectiveRecurringCostTotal__c;
                Decimal pctM = margin == null || monthly == 0 ? null : (100 * margin / monthly).setScale(1);
                // ESM leaves cost totals empty when only unit costs are priced: the deal desk's reading (unit cost x quantity) is used
                if (pctM == null) pctM = EsmNx.dec(EsmNx_DealDesk.margin(x.Id, new Map<String, Object>{ 'appliesToAll' => true }).get('marginBefore'));
                o.put('marginPct', pctM);
            }
            out.add(o);
            i++;
        }
        return new Map<String, Object>{ 'options' => out, 'base' => base, 'view' => customer ? 'customer' : 'seller', 'quoteId' => quoteId,
            'note' => customer ? 'Customer view: margin and internal figures are hidden.' : 'Every figure is priced by ESM. Make another option as a new version, change it, and compare.' };
    }

    /** The option the customer should see is marked Presented (the others stay as they are). */
    public static Map<String, Object> present(Map<String, Object> b) {
        Id quoteId = (Id) EsmNx.str(b.get('quoteId')), optionId = (Id) EsmNx.str(b.get('optionId'));
        Quote x = [SELECT Id, Name, Status FROM Quote WHERE Id = :optionId WITH USER_MODE];
        if (x.Status != 'Presented' && x.Status != 'Accepted') update as user new Quote(Id = optionId, Status = 'Presented');
        EsmNx.changed(optionId, null, null, 'proposal');
        Map<String, Object> r = options(quoteId, EsmNx.str(b.get('view')));
        r.put('reply', '"' + x.Name + '" is marked as presented to the customer.');
        return r;
    }
}
