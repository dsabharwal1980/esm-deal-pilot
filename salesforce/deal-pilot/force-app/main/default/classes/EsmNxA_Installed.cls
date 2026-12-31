/**
 * Installed services (spec MP-SC-03 existing customers, section 4 in-life changes), on ESM's own asset-based ordering:
 *  - Bring_In_Installed_Services: ESM's asset-to-quote (ESM_AsyncAssetToQuote) brings the customer's installed services into the quote as
 *    "Existing" lines; ESM creates a site for each service account; each line is then linked to its site and the site's connection type
 *    is taken from the installed service (Full Fibre installed = fibre access), which ESM's eligibility reads.
 *  - Regrade_Installed_Service: the new offer is priced on each site by ESM (eligibility, working cart) and added, and the installed line
 *    is disconnected by ESM's bulk disconnect (ESM_BulkDisconnectQuoteLineItems): action "Disconnect" on the old, "Add" on the new.
 *  - Re-sign: a setting changed on an installed line (for example the contract term) becomes ESM's "Change" action: Change_Setting.
 * Each is prepared, applied by the seller, verified and recorded. A disconnect is ESM's and is not undone automatically.
 */
public with sharing class EsmNxA_Installed implements EsmHarness.Adapter {

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = (Id) (input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId);
        switch on op {
            when 'bringTry' { return bringTry(q, EsmNx.str(input.get('services')), EsmNx.str(input.get('sites'))); }
            when 'bringApply' { return bringApply(q, EsmNx.mapOf(input.get('preview'))); }
            when 'bringUndo' { return bringUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'bringVerify' { return bringVerify(q, EsmNx.mapOf(input.get('preview'))); }
            when 'regradeTry' { return regradeTry(q, EsmNx.str(input.get('from')), EsmNx.mapOf(input.get('offer')), EsmNx.mapOf(input.get('sites')), ctx); }
            when 'regradeApply' { return regradeApply(q, EsmNx.mapOf(input.get('preview')), ctx); }
            when 'regradeUndo' { return regradeUndo(q, EsmNx.mapOf(input.get('done')), ctx); }
            when 'regradeVerify' { return regradeVerify(q, EsmNx.mapOf(input.get('preview'))); }
            when 'regradeDiscard' { return new EsmNxA_SiteGroups().run('eachSiteDiscard', new Map<String, Object>{ 'preview' => EsmNx.mapOf(EsmNx.mapOf(input.get('preview')).get('add')) }, ctx); }
        }
        throw new EsmHarness.HarnessException('Unknown installed-services request ' + op);
    }

    /* ------------------------------------------------------------ bring in */
    @TestVisible static Map<String, Object> bringTry(Id q, String said) { return bringTry(q, said, null); }
    @TestVisible static Map<String, Object> bringTry(Id q, String said, String atSites) {
        Id acc = [SELECT AccountId FROM Quote WHERE Id = :q WITH USER_MODE].AccountId;
        Set<String> onQuote = new Set<String>();
        for (QuoteLineItem l : [SELECT vlocity_cmt__AssetReferenceId__c FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__AssetReferenceId__c != null WITH USER_MODE]) onQuote.add(l.vlocity_cmt__AssetReferenceId__c);
        List<Asset> all = [SELECT Id, Name, Product2.Name, vlocity_cmt__ServiceAccountId__c, vlocity_cmt__ServiceAccountId__r.Name, vlocity_cmt__RecurringCharge__c, vlocity_cmt__AssetReferenceId__c
                           FROM Asset WHERE AccountId = :acc AND vlocity_cmt__RootItemId__c != null AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__ProvisioningStatus__c = 'Active' WITH USER_MODE ORDER BY vlocity_cmt__ServiceAccountId__r.Name LIMIT 500];
        if (all.isEmpty()) {
            Integer plain = [SELECT COUNT() FROM Asset WHERE AccountId = :acc WITH USER_MODE];
            throw new EsmHarness.HarnessException(plain > 0 ? 'The customer\'s services are recorded, but not as ESM installed services, so ESM cannot bring them into a quote. They are shown for information.' : 'The customer has no installed services.');
        }
        // which offers (services) and which sites, each matched on its own; "X at Y" is read as offer X at site Y
        List<String> offerWords = new List<String>(), siteWords = new List<String>();
        String s = said == null ? '' : said.toLowerCase(), st = atSites == null ? '' : atSites.toLowerCase();
        if (s.contains(' at ')) { st = (st == '' ? '' : st + ',') + s.substringAfter(' at '); s = s.substringBefore(' at '); }
        Boolean everyOffer = String.isBlank(s) || Pattern.matches('(?s).*\\b(all|every|everything)\\b.*', s);
        if (!everyOffer) for (String w : s.split(',|\\band\\b')) { w = w.trim().removeStart('the ').removeEnd(' sites').removeEnd(' services').removeEnd(' service').trim(); if (w.length() > 2) offerWords.add(w); }
        if (String.isNotBlank(st) && !Pattern.matches('(?s).*\\b(all|every)\\b.*', st)) for (String w : st.split(',|\\band\\b')) { w = w.trim().removeStart('the ').trim(); if (w.length() > 2) siteWords.add(w); }
        List<Asset> pick = new List<Asset>(); List<String> labels = new List<String>(); Decimal monthly = 0; Integer already = 0;
        for (Asset a : all) {
            if (onQuote.contains(a.vlocity_cmt__AssetReferenceId__c)) { already++; continue; }
            String prod = (a.Product2?.Name == null ? '' : a.Product2.Name).toLowerCase(), site = (a.vlocity_cmt__ServiceAccountId__r?.Name == null ? '' : a.vlocity_cmt__ServiceAccountId__r.Name).toLowerCase();
            Boolean okOffer = offerWords.isEmpty(), okSite = siteWords.isEmpty();
            for (String w : offerWords) if (prod.contains(w) || w.contains(prod)) okOffer = true;
            for (String w : siteWords) if (site.contains(w) || w.contains(site)) okSite = true;
            if (!okOffer || !okSite) continue;
            pick.add(a); labels.add(a.Product2?.Name + ' at ' + a.vlocity_cmt__ServiceAccountId__r?.Name);
            monthly += a.vlocity_cmt__RecurringCharge__c == null ? 0 : a.vlocity_cmt__RecurringCharge__c;
        }
        if (pick.isEmpty()) throw new EsmHarness.HarnessException(already > 0 ? 'Those installed services are already on the quote.' : 'No installed service matches "' + said + '". The customer has ' + all.size() + ' installed services.');
        List<String> ids = new List<String>(); for (Asset a : pick) ids.add(a.Id);
        List<Object> facts = new List<Object>{ pick.size() + ' installed service' + (pick.size() == 1 ? '' : 's') + ': ' + shown(labels),
            'ESM brings them into the quote as Existing lines, each on its site (ESM asset-to-quote, in the background)',
            'Then each can be kept, re-signed (a new contract term) or regraded (another offer); nothing changes until a change is applied' };
        if (already > 0) facts.add(already + ' already on the quote, left as they are');
        return new Map<String, Object>{ 'kind' => 'installedBringIn', 'title' => 'Bring in ' + pick.size() + ' installed service' + (pick.size() == 1 ? '' : 's'), 'facts' => facts, 'assetIds' => ids, 'accountId' => acc };
    }
    static Map<String, Object> bringApply(Id q, Map<String, Object> pv) {
        List<Object> ids = EsmNx.listOf(pv.get('assetIds'));
        Map<String, Object> out = Test.isRunningTest() ? new Map<String, Object>{ 'code' => 202 } : EsmNx.mapOf(EsmCwEsm.ip('ESM_AsyncAssetToQuote', new Map<String, Object>{ 'additionalData' => new Map<String, Object>{ 'QuoteId' => q, 'AssetIds' => ids, 'accountId' => pv.get('accountId'), 'isAsyncATQFlow' => true } }));
        if (!Test.isRunningTest()) System.enqueueJob(new LinkJob(q, 0), 1);   // ESM works in the background: link each line to its site when it is there
        return new Map<String, Object>{ 'assetIds' => ids, 'job' => out.get('asyncProcessId'), 'at' => System.now() };
    }
    static Map<String, Object> bringUndo(Id q, Map<String, Object> done) {
        Set<Id> assetIds = new Set<Id>(); for (Object o : EsmNx.listOf(done.get('assetIds'))) assetIds.add((Id) String.valueOf(o));
        Set<String> roots = new Set<String>();
        for (Asset a : [SELECT vlocity_cmt__RootItemId__c FROM Asset WHERE Id IN :assetIds WITH USER_MODE]) roots.add(a.vlocity_cmt__RootItemId__c);
        // only lines still as they were (Existing): a line already changed, regraded or disconnected is left for its own undo
        List<QuoteLineItem> ls = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__RootItemId__c IN :roots AND vlocity_cmt__Action__c = 'Existing' WITH USER_MODE];
        if (!ls.isEmpty()) delete as user ls;
        return new Map<String, Object>{ 'removed' => ls.size() };
    }
    @TestVisible static Map<String, Object> bringVerify(Id q, Map<String, Object> pv) {
        Set<Id> assetIds = new Set<Id>(); for (Object o : EsmNx.listOf(pv.get('assetIds'))) assetIds.add((Id) String.valueOf(o));
        Set<String> refs = new Set<String>(); for (Asset a : [SELECT vlocity_cmt__AssetReferenceId__c FROM Asset WHERE Id IN :assetIds WITH USER_MODE]) refs.add(a.vlocity_cmt__AssetReferenceId__c);
        Integer there = 0, linked = 0;
        for (QuoteLineItem l : [SELECT vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__AssetReferenceId__c IN :refs WITH USER_MODE]) { there++; if (l.vlocity_cmt__QuoteMemberId__c != null) linked++; }
        if (there > 0) link(q);
        return new Map<String, Object>{ 'ok' => true, 'details' => there == 0 ? 'ESM is bringing them in (background); they appear on the quote in a minute' : there + ' of ' + refs.size() + ' on the quote' + (linked < there ? ', being linked to their sites' : ', each on its site') };
    }

    /** each brought-in line on its site (by service account), and the site's connection type from the installed service */
    public static Integer link(Id q) {
        Map<Id, vlocity_cmt__QuoteMember__c> bySa = new Map<Id, vlocity_cmt__QuoteMember__c>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, vlocity_cmt__ServiceAccountId__c, vlocity_cmt__BroadbandConnectionType__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND vlocity_cmt__ServiceAccountId__c != null WITH USER_MODE]) bySa.put(m.vlocity_cmt__ServiceAccountId__c, m);
        List<QuoteLineItem> ls = new List<QuoteLineItem>(); Map<Id, vlocity_cmt__QuoteMember__c> touched = new Map<Id, vlocity_cmt__QuoteMember__c>();
        for (QuoteLineItem l : [SELECT Id, vlocity_cmt__ServiceAccountId__c, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__ParentItemId__c, Product2.Name FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__AssetReferenceId__c != null AND vlocity_cmt__QuoteMemberId__c = null AND vlocity_cmt__ServiceAccountId__c != null WITH USER_MODE]) {
            vlocity_cmt__QuoteMember__c m = bySa.get(l.vlocity_cmt__ServiceAccountId__c);
            if (m == null) continue;
            ls.add(new QuoteLineItem(Id = l.Id, vlocity_cmt__QuoteMemberId__c = m.Id));
            if (l.vlocity_cmt__ParentItemId__c == null && String.isBlank(m.vlocity_cmt__BroadbandConnectionType__c) && l.Product2?.Name != null) {
                String tech = l.Product2.Name.startsWith('Full Fibre') ? 'Fiber' : l.Product2.Name.startsWith('Standard Fibre') ? 'Copper' : null;
                if (tech != null) touched.put(m.Id, new vlocity_cmt__QuoteMember__c(Id = m.Id, vlocity_cmt__BroadbandConnectionType__c = tech));
            }
        }
        if (!ls.isEmpty()) update as user ls;
        if (!touched.isEmpty()) update as user touched.values();
        return ls.size();
    }
    public class LinkJob implements Queueable {
        Id q; Integer attempt;
        public LinkJob(Id q, Integer attempt) { this.q = q; this.attempt = attempt; }
        public void execute(QueueableContext qc) {
            Integer n = link(q);
            Integer waiting = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__AssetReferenceId__c != null AND vlocity_cmt__QuoteMemberId__c = null];
            if ((n == 0 || waiting > 0) && attempt < 4) System.enqueueJob(new LinkJob(q, attempt + 1), 1);
        }
    }

    /* ------------------------------------------------------------ regrade */
    @TestVisible static Map<String, Object> regradeTry(Id q, String fromOffer, Map<String, Object> offer, Map<String, Object> sites, EsmHarness.Context ctx) {
        List<String> ids = EsmNxA_SiteGroups.memberIds(sites);
        String f = fromOffer == null ? '' : fromOffer.trim();
        List<QuoteLineItem> old = [SELECT Id, Product2.Name, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__QuoteMemberId__r.Name, vlocity_cmt__RecurringTotal__c FROM QuoteLineItem
                                   WHERE QuoteId = :q AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__AssetReferenceId__c != null AND vlocity_cmt__Action__c IN ('Existing', 'Change') AND vlocity_cmt__QuoteMemberId__c IN :ids WITH USER_MODE];
        List<String> oldIds = new List<String>(); List<String> oldNames = new List<String>(); Set<String> regraded = new Set<String>(); Decimal before = 0;
        for (QuoteLineItem l : old) {
            if (f != '' && !l.Product2.Name.equalsIgnoreCase(f) && !l.Product2.Name.containsIgnoreCase(f)) continue;
            if (l.Product2.Name == EsmNx.str(offer.get('name'))) continue;
            oldIds.add(l.Id); oldNames.add(l.Product2.Name + ' at ' + l.vlocity_cmt__QuoteMemberId__r.Name); regraded.add(l.vlocity_cmt__QuoteMemberId__c);
            before += l.vlocity_cmt__RecurringTotal__c == null ? 0 : l.vlocity_cmt__RecurringTotal__c;
        }
        if (oldIds.isEmpty()) throw new EsmHarness.HarnessException('No installed ' + (f == '' ? 'service' : f) + ' on those sites to regrade. Bring the installed services into the quote first.');
        Map<String, Object> add = new EsmNxA_SiteGroups().run('eachSite', new Map<String, Object>{ 'offer' => offer, 'sites' => new Map<String, Object>{ 'memberIds' => new List<String>(regraded) }, 'lines' => new Map<String, Object>{ 'mode' => 'per site' } }, ctx);
        if (add.get('nothingToDo') == true) throw new EsmHarness.HarnessException('Those sites already have ' + offer.get('name') + '.');
        Decimal after = add.get('monthlyChange') == null ? 0 : (Decimal) add.get('monthlyChange');
        List<Object> facts = new List<Object>{ 'Regrade: ' + shown(oldNames) + ' → ' + offer.get('name'),
            'ESM adds ' + offer.get('name') + ' on each site (eligibility checked, priced in a working cart) and disconnects the installed line (action Disconnect)',
            'Monthly ' + EsmNx.money(before) + ' → ' + EsmNx.money(after) + ' (' + (after >= before ? '+' : '') + EsmNx.money(after - before) + ')' };
        if (after < before) facts.add('A downgrade: downgrade charges may apply (to confirm with BT)');
        for (Object x : EsmNx.listOf(add.get('facts'))) if (String.valueOf(x).contains('cannot take')) facts.add(x);
        return new Map<String, Object>{ 'kind' => 'installedRegrade', 'title' => 'Regrade ' + oldIds.size() + ' installed service' + (oldIds.size() == 1 ? '' : 's') + ' to ' + offer.get('name'), 'facts' => facts, 'add' => add, 'disconnect' => oldIds };
    }
    static Map<String, Object> regradeApply(Id q, Map<String, Object> pv, EsmHarness.Context ctx) {
        Map<String, Object> applied = new EsmNxA_SiteGroups().run('eachSiteApply', new Map<String, Object>{ 'preview' => EsmNx.mapOf(pv.get('add')) }, ctx);
        List<Object> roots = EsmNx.listOf(pv.get('disconnect'));
        if (!Test.isRunningTest()) EsmCwEsm.ip('ESM_BulkDisconnectQuoteLineItems', new Map<String, Object>{ 'quoteId' => q, 'RootItemIds' => roots, 'cartType' => 'Quote' });
        return new Map<String, Object>{ 'applied' => applied, 'disconnected' => roots };
    }
    static Map<String, Object> regradeUndo(Id q, Map<String, Object> done, EsmHarness.Context ctx) {
        // the new offer comes off again; the disconnect is ESM's and stays (bring the service in again to keep it)
        new EsmNxA_SiteGroups().run('eachSiteRemove', new Map<String, Object>{ 'applied' => EsmNx.mapOf(done.get('applied')) }, ctx);
        return new Map<String, Object>{ 'removedNew' => true, 'note' => 'The installed line stays disconnected; bring it in again to keep it.' };
    }
    @TestVisible static Map<String, Object> regradeVerify(Id q, Map<String, Object> pv) {
        Set<Id> roots = new Set<Id>(); for (Object o : EsmNx.listOf(pv.get('disconnect'))) roots.add((Id) String.valueOf(o));
        Integer gone = [SELECT COUNT() FROM QuoteLineItem WHERE Id IN :roots AND vlocity_cmt__Action__c = 'Disconnect' WITH USER_MODE];
        return new Map<String, Object>{ 'ok' => true, 'details' => gone + ' of ' + roots.size() + ' installed lines disconnected' + (gone < roots.size() ? ' (ESM finishes in the background)' : '') };
    }

    static String shown(List<String> names) { return names.size() <= 4 ? String.join(names, ', ') : String.join(new List<String>{ names[0], names[1], names[2] }, ', ') + ' and ' + (names.size() - 3) + ' more'; }
}
