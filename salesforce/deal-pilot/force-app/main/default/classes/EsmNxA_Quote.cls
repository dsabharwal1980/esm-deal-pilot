/**
 * Harness adapter for two New Experience capabilities:
 *   Installed_Base (read, ES-5.7): everything installed at the customer, grouped by site, product and contract, with counts and end dates.
 *   Clone_Quote (change, ES-2b.2): a new version of the quote made by ESM's own clone procedure (ESM_CloneQuote); Undo deletes the copy.
 */
public with sharing class EsmNxA_Quote implements EsmHarness.Adapter {
    static EsmHarnessEsm E { get { return EsmHarnessEsm.svc; } }
    @TestVisible static Map<String, Object> cloneOverride;

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        String quoteId = input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId;
        switch on op {
            when 'installedBase' { return installedBase(quoteId, EsmNx.str(input.get('product')), EsmNx.str(input.get('customer'))); }
            when 'clonePreview' { return clonePreview(quoteId, realName(EsmNx.str(input.get('name')))); }
            when 'clone' { return cloneQuote(quoteId, realName(EsmNx.str(input.get('name')))); }
            when 'removeClone' { return removeClone(EsmNx.mapOf(input.get('created'))); }
            when 'verifyClone' { return verifyClone(EsmNx.mapOf(input.get('created'))); }
        }
        throw new EsmHarness.HarnessException('EsmNxA_Quote has no operation ' + op);
    }

    /* ------------------------------------------------------------------ installed base */
    public static Map<String, Object> installedBase(String quoteId, String product, String customer) {
        Id accountId = null; String accountName = null;
        if (String.isNotBlank(quoteId)) {
            Quote q = [SELECT Opportunity.AccountId, Opportunity.Account.Name, AccountId, Account.Name FROM Quote WHERE Id = :quoteId WITH USER_MODE];
            accountId = q.Opportunity?.AccountId != null ? q.Opportunity.AccountId : q.AccountId;
            accountName = q.Opportunity?.AccountId != null ? q.Opportunity.Account.Name : q.Account?.Name;
        } else if (String.isNotBlank(customer)) {
            String likeStr = '%' + customer + '%';
            List<Account> as2 = [SELECT Id, Name FROM Account WHERE Name LIKE :likeStr WITH USER_MODE LIMIT 1];
            if (!as2.isEmpty()) { accountId = as2[0].Id; accountName = as2[0].Name; }
        }
        if (accountId == null) return new Map<String, Object>{ 'questions' => new List<Object>{ new Map<String, Object>{ 'kind' => 'Clarify', 'input' => 'customer', 'prompt' => 'Which customer?', 'options' => new List<Object>() } } };
        String likeStr = String.isBlank(product) ? '%' : '%' + product + '%';
        List<Asset> assets = [SELECT Id, Name, Product2.Name, Product2.Family, Quantity, Status, UsageEndDate, vlocity_cmt__ContractNumber__c, vlocity_cmt__ContractId__c,
                                     vlocity_cmt__ServiceAccountId__r.Name, vlocity_cmt__PremisesId__r.Name, Account.Name, vlocity_cmt__RecurringTotal__c, vlocity_cmt__ProvisioningStatus__c
                              FROM Asset WHERE (AccountId = :accountId OR Account.ParentId = :accountId OR vlocity_cmt__ServiceAccountId__r.ParentId = :accountId)
                              AND Product2.Name LIKE :likeStr WITH USER_MODE ORDER BY vlocity_cmt__ServiceAccountId__r.Name, Product2.Name LIMIT 2000];
        Map<String, Map<String, Object>> groups = new Map<String, Map<String, Object>>();
        Set<String> sites = new Set<String>(), products = new Set<String>(); Decimal monthly = 0;
        for (Asset a : assets) {
            String site = a.vlocity_cmt__ServiceAccountId__r?.Name != null ? a.vlocity_cmt__ServiceAccountId__r.Name : (a.vlocity_cmt__PremisesId__r?.Name != null ? a.vlocity_cmt__PremisesId__r.Name : a.Account.Name);
            String prod = a.Product2?.Name == null ? a.Name : a.Product2.Name;
            String contract = String.isBlank(a.vlocity_cmt__ContractNumber__c) ? 'No contract' : a.vlocity_cmt__ContractNumber__c;
            String k = site + '|' + prod + '|' + contract;
            Map<String, Object> g = groups.get(k);
            if (g == null) { g = new Map<String, Object>{ 'site' => site, 'product' => prod, 'contract' => contract, 'count' => 0, 'ends' => null, 'monthly' => 0, 'status' => a.Status }; groups.put(k, g); }
            g.put('count', (Integer) g.get('count') + Integer.valueOf(a.Quantity == null ? 1 : a.Quantity));
            Date ends = a.UsageEndDate;
            if (ends != null && (g.get('ends') == null || ends < (Date) g.get('ends'))) g.put('ends', ends);
            Decimal m = a.vlocity_cmt__RecurringTotal__c == null ? 0 : a.vlocity_cmt__RecurringTotal__c;
            g.put('monthly', (Decimal) g.get('monthly') + m); monthly += m;
            sites.add(site); products.add(prod);
        }
        List<Object> rows = new List<Object>();
        for (Map<String, Object> g : groups.values()) rows.add(new Map<String, Object>{ 'Site' => g.get('site'), 'Product' => g.get('product'), 'Contract' => g.get('contract'),
            'Count' => g.get('count'), 'Ends' => g.get('ends') == null ? '—' : ((Date) g.get('ends')).format(), 'Monthly' => EsmNx.money((Decimal) g.get('monthly')), 'Status' => g.get('status') });
        return new Map<String, Object>{ 'title' => 'Installed at ' + accountName + ': ' + assets.size() + ' assets on ' + sites.size() + ' sites',
            'facts' => new List<Object>{ products.size() + ' products', sites.size() + ' sites', EsmNx.money(monthly) + ' a month today', 'Grouped by site, product and contract' },
            'rows' => rows, 'count' => rows.size(), 'customer' => accountName, 'accountId' => accountId };
    }

    /* ------------------------------------------------------------------ clone (versioned quotes) */
    Map<String, Object> clonePreview(String quoteId, String name) {
        Quote q = [SELECT Name, Opportunity.Name, (SELECT Id FROM QuoteLineItems LIMIT 5000) FROM Quote WHERE Id = :quoteId WITH USER_MODE];
        Integer sites = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE];
        String nm = String.isBlank(name) ? '"' + q.Name + '.<quote number>" (named by ESM)' : '"' + name + '"';
        return new Map<String, Object>{ 'kind' => 'clone', 'title' => 'New version of "' + q.Name + '"', 'locations' => sites,
            'facts' => new List<Object>{ 'ESM\'s own Create Version copies the quote with its ' + sites + ' sites, ' + q.QuoteLineItems.size() + ' lines, discounts and promotions',
                'The new version is called ' + nm + ' and stays on the same opportunity',
                'This quote stays as it is, so you can compare and go back', 'Undo deletes the new version' } };
    }
    /** a name the model filled from the input's description is not a name */
    static String realName(String n) { return n == null || n.containsIgnoreCase('name of the') || n.containsIgnoreCase('new version') ? null : n; }
    public static String nextVersionName(String name) {
        Matcher m = Pattern.compile('^(.*?)\\s*\\(v(\\d+)\\)$').matcher(name);
        return m.matches() ? m.group(1) + ' (v' + (Integer.valueOf(m.group(2)) + 1) + ')' : name + ' (v2)';
    }
    /**
     * ESM's own Create Version (as the Enterprise Sales App's Clone Quote > Create Version): the integration procedure ESM_createQuoteVersion
     * with the object graph ESM copies, in order. The quote's name is always passed: without it ESM cannot name the new version
     * ("Required fields are missing: [Name]") and stops. ESM names the version (name.quote number) and copies the sites, groups, lines,
     * relationships, discounts, promotions and price adjustments in the background.
     */
    @TestVisible static final String VERSION_GRAPH = '[' +
        '{"objectName":"Quote","className":"B2BCmexCloneImpl","filterFieldName":"Id","filterOnObject":"Quote","dependentFields":["Name"]},' +
        '{"objectName":"vlocity_cmt__QuoteGroup__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteId__c","filterOnObject":"Quote","dependentFields":["vlocity_cmt__QuoteId__c"]},' +
        '{"objectName":"vlocity_cmt__QuoteMember__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteId__c","filterOnObject":"Quote","dependentFields":["vlocity_cmt__QuoteId__c","vlocity_cmt__QuoteGroupId__c"]},' +
        '{"objectName":"QuoteLineItem","className":"B2BCmexQuoteLineItemCloneImpl","filterFieldName":"QuoteId","filterOnObject":"Quote","dependentFields":["QuoteId","vlocity_cmt__QuoteGroupId__c","vlocity_cmt__QuoteMemberId__c"],"orderBy":"vlocity_cmt__LineNumber__c"},' +
        '{"objectName":"vlocity_cmt__QuoteLineItemRelationship__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteId__c","filterOnObject":"Quote","dependentFields":["vlocity_cmt__QuoteId__c","vlocity_cmt__QuoteLineItemId__c","vlocity_cmt__RelatedQuoteLineItemId__c","vlocity_cmt__RelatedAssetReferenceId__c"]},' +
        '{"objectName":"vlocity_cmt__QuoteDiscount__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteId__c","filterOnObject":"Quote","dependentFields":["vlocity_cmt__QuoteId__c"]},' +
        '{"objectName":"vlocity_cmt__QuoteDiscountPricing__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteDiscountId__c","filterOnObject":"vlocity_cmt__QuoteDiscount__c","dependentFields":["vlocity_cmt__QuoteDiscountId__c"]},' +
        '{"objectName":"vlocity_cmt__QuoteDiscountItem__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteDiscountId__c","filterOnObject":"vlocity_cmt__QuoteDiscount__c","dependentFields":["vlocity_cmt__QuoteDiscountId__c"]},' +
        '{"objectName":"vlocity_cmt__QuoteAppliedPromotion__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteId__c","filterOnObject":"Quote","dependentFields":["vlocity_cmt__QuoteId__c","vlocity_cmt__QuoteDiscountId__c","vlocity_cmt__QuoteLineItemId__c"]},' +
        '{"objectName":"vlocity_cmt__QuotePricingAdjustment__c","className":"B2BCmexQuotePricingAdjustmentCloneImpl","filterFieldName":"vlocity_cmt__QuoteId__c","filterOnObject":"Quote","dependentFields":["vlocity_cmt__QuoteId__c","vlocity_cmt__QuoteItemId__c","vlocity_cmt__QuoteAppliedPromotionId__c"]},' +
        '{"objectName":"vlocity_cmt__QuoteAppliedPromotionItem__c","className":"B2BCmexCloneImpl","filterFieldName":"vlocity_cmt__QuoteAppliedPromotionId__c","filterOnObject":"vlocity_cmt__QuoteAppliedPromotion__c","dependentFields":["vlocity_cmt__QuoteAppliedPromotionId__c","vlocity_cmt__QuoteLineItemId__c"]}' +
        ']';
    Map<String, Object> cloneQuote(String quoteId, String name) {
        Quote src = [SELECT Name, OpportunityId FROM Quote WHERE Id = :quoteId WITH USER_MODE];
        Map<String, Object> res = cloneOverride != null ? cloneOverride
            : EsmHarness.esm.ip('ESM_createQuoteVersion', new Map<String, Object>{ 'quoteId' => quoteId, 'oldQuoteName' => src.Name,
                'objectDetailsInSortedOrder' => JSON.deserializeUntyped(VERSION_GRAPH) });
        String newId = null;
        Map<String, Object> resp = res.get('response') instanceof Map<String, Object> ? (Map<String, Object>) res.get('response') : res;
        if (resp.get('clonedQuote') instanceof Map<String, Object>) newId = EsmNx.str(((Map<String, Object>) resp.get('clonedQuote')).get('Id'));
        if (newId == null) newId = findId(resp.get('oldToNewDataMap') != null ? resp.get('oldToNewDataMap') : resp);
        if (newId == quoteId) newId = null;
        if (newId == null) throw new EsmHarness.HarnessException('ESM could not make the new version' + (resp.get('error') != null && resp.get('error') != 'OK' ? ': ' + resp.get('error') : '') + '.');
        String nm = [SELECT Name FROM Quote WHERE Id = :newId WITH USER_MODE].Name;
        if (String.isNotBlank(name)) { try { update as user new Quote(Id = newId, Name = name.left(255)); nm = name; } catch (Exception e) { } }
        return new Map<String, Object>{ 'quoteId' => newId, 'name' => nm, 'from' => quoteId };
    }
    static String findId(Object o) {
        if (o instanceof String && ((String) o).startsWith('0Q0') && (((String) o).length() == 18 || ((String) o).length() == 15)) return (String) o;
        if (o instanceof Map<String, Object>) for (Object v : ((Map<String, Object>) o).values()) { String f = findId(v); if (f != null) return f; }
        if (o instanceof List<Object>) for (Object v : (List<Object>) o) { String f = findId(v); if (f != null) return f; }
        return null;
    }
    Map<String, Object> removeClone(Map<String, Object> created) {
        String id = EsmNx.str(created.get('quoteId'));
        if (id != null) E.deleteQuote(id, null);
        return new Map<String, Object>{ 'removed' => id };
    }
    Map<String, Object> verifyClone(Map<String, Object> created) {
        String id = EsmNx.str(created.get('quoteId'));
        List<Quote> qs = id == null ? new List<Quote>() : [SELECT Id, Name, (SELECT Id FROM QuoteLineItems LIMIT 5000) FROM Quote WHERE Id = :id WITH USER_MODE];
        if (qs.isEmpty()) return new Map<String, Object>{ 'ok' => false, 'quoteId' => id, 'details' => 'The new version was not found' };
        Integer lines = qs[0].QuoteLineItems.size();
        return new Map<String, Object>{ 'ok' => true, 'quoteId' => id, 'details' => '"' + qs[0].Name + '" is created' + (lines > 0 ? ' with ' + lines + ' lines so far' : '') + '; ESM finishes copying sites, lines and discounts in the background' };
    }
}
