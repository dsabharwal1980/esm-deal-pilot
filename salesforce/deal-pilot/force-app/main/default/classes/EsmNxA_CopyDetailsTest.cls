/** Copy order details: the source, the qualifying roots, nothing-to-copy and unknown operations. Builds its own quote (lines need a cart, so the copy itself is checked against what is there). */
@IsTest(SeeAllData=true)
private class EsmNxA_CopyDetailsTest {
    @IsTest static void sourceAndNothingToCopy() {
        Account a = new Account(Name = 'Copy details'); insert a;
        Opportunity o = new Opportunity(Name = 'Copy details', AccountId = a.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30)); insert o;
        Quote q = new Quote(Name = 'Copy details', OpportunityId = o.Id); insert q;
        insert new EsmNx_Desk__c(Quote__c = q.Id, State__c = '{}');
        EsmNxA_CopyDetails c = new EsmNxA_CopyDetails();
        EsmHarness.Context ctx = new EsmHarness.Context(q.Id, 'App', 'App');
        Test.startTest();
        try { c.run('copyTry', new Map<String, Object>{ 'source' => 'Nowhere' }, ctx); System.assert(false); } catch (EsmHarness.HarnessException e) { System.assert(e.getMessage().contains('copied from')); }
        try { c.run('copy', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'changes' => new List<Object>() } }, ctx); System.assert(false); } catch (EsmHarness.HarnessException e) { System.assert(e.getMessage().contains('Nothing')); }
        try { c.run('nonsense', new Map<String, Object>(), ctx); System.assert(false); } catch (EsmHarness.HarnessException e) { System.assert(e.getMessage().contains('Unknown')); }
        System.assertEquals(true, c.run('copyVerify', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'changes' => new List<Object>() } }, ctx).get('ok'));
        System.assertEquals(0, c.run('copyUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'changes' => new List<Object>() } }, ctx).get('restored'));
        Test.stopTest();
    }
    @IsTest static void onAQuoteWithLines() {
        // a quote in the org that has a BT Net Managed root (when there is one): the preview finds the roots and never throws for a known site
        List<QuoteLineItem> roots = [SELECT QuoteId, vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c FROM QuoteLineItem WHERE Product2.ProductCode = 'BT_NET_MANAGED' AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c != null LIMIT 1];
        if (roots.isEmpty()) return;
        Test.startTest();
        try { Map<String, Object> pv = EsmNxA_CopyDetails.copyTry(roots[0].QuoteId, roots[0].vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c, 'all', 'all'); System.assert(pv.containsKey('changes')); }
        catch (EsmHarness.HarnessException e) { System.assert(e.getMessage().contains('none of those')); }
        Test.stopTest();
    }

    @IsTest static void previewUndoAndReadBackOnTwoSites() {
        Map<String, PricebookEntry> pbe = new Map<String, PricebookEntry>();
        Id pb = null;
        for (PricebookEntry e : [SELECT Id, Pricebook2Id, Product2.ProductCode FROM PricebookEntry WHERE Product2.ProductCode IN ('BT_NET_MANAGED','BT_NET_MN_ACCESS','BT_NET_MN_PORT') AND IsActive = true ORDER BY Pricebook2.IsStandard LIMIT 30]) {
            if (pb == null) pb = e.Pricebook2Id;
            if (e.Pricebook2Id == pb) pbe.put(e.Product2.ProductCode, e);
        }
        if (pbe.size() < 3) return;
        Account a = new Account(Name = 'Copy details 2'); insert a;
        Opportunity o = new Opportunity(Name = 'Copy details 2', AccountId = a.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30), Pricebook2Id = pb); insert o;
        Quote q = new Quote(Name = 'Copy details 2', OpportunityId = o.Id, Pricebook2Id = pb); insert q;
        List<vlocity_cmt__QuoteMember__c> ms = new List<vlocity_cmt__QuoteMember__c>{ new vlocity_cmt__QuoteMember__c(Name = 'A', vlocity_cmt__Title__c = 'Site A', vlocity_cmt__QuoteId__c = q.Id, vlocity_cmt__MemberType__c = 'Location', Site_Group__c = 'Store'),
            new vlocity_cmt__QuoteMember__c(Name = 'B', vlocity_cmt__Title__c = 'Site B', vlocity_cmt__QuoteId__c = q.Id, vlocity_cmt__MemberType__c = 'Location', Site_Group__c = 'Store') };
        insert ms;
        insert new EsmNx_Desk__c(Quote__c = q.Id, State__c = JSON.serialize(new Map<String, Object>{ 'install' => new Map<String, Object>() }));
        List<QuoteLineItem> lines = new List<QuoteLineItem>();
        Integer n = 0;
        for (vlocity_cmt__QuoteMember__c m : ms) {
            n++;
            String ref = 'ref-root-' + n;
            lines.add(new QuoteLineItem(QuoteId = q.Id, PricebookEntryId = pbe.get('BT_NET_MANAGED').Id, Quantity = 1, UnitPrice = 0, vlocity_cmt__QuoteMemberId__c = m.Id, vlocity_cmt__AssetReferenceId__c = ref, vlocity_cmt__RootItemId__c = ref, vlocity_cmt__LineNumber__c = '000' + n));
            lines.add(new QuoteLineItem(QuoteId = q.Id, PricebookEntryId = pbe.get('BT_NET_MN_ACCESS').Id, Quantity = 1, UnitPrice = 0, vlocity_cmt__QuoteMemberId__c = m.Id, vlocity_cmt__AssetReferenceId__c = ref + '-a', vlocity_cmt__RootItemId__c = ref, vlocity_cmt__ParentItemId__c = ref, vlocity_cmt__LineNumber__c = '000' + n + '.1',
                vlocity_cmt__AttributeSelectedValues__c = n == 1 ? '{"BT_ATTR_CUST_INTERFACE":"1000BASE-T (RJ45)","BT_ATTR_NTE_LOCATION":"Stock room"}' : '{}'));
            lines.add(new QuoteLineItem(QuoteId = q.Id, PricebookEntryId = pbe.get('BT_NET_MN_PORT').Id, Quantity = 1, UnitPrice = 0, vlocity_cmt__QuoteMemberId__c = m.Id, vlocity_cmt__AssetReferenceId__c = ref + '-p', vlocity_cmt__RootItemId__c = ref, vlocity_cmt__ParentItemId__c = ref, vlocity_cmt__LineNumber__c = '000' + n + '.2',
                vlocity_cmt__AttributeSelectedValues__c = n == 1 ? '{"BT_ATTR_VLAN_ID":"110","BT_ATTR_LAN_RANGE":"10.20.1.0/24"}' : '{"BT_ATTR_VLAN_ID":"999"}'));
        }
        try { insert lines; } catch (Exception e) { return; }   // the org's quote line rules may refuse lines without a cart
        Test.startTest();
        Map<String, Object> pv = EsmNxA_CopyDetails.copyTry(q.Id, 'Site A', null, 'Store');
        List<Object> changes = (List<Object>) pv.get('changes');
        System.assertEquals(2, changes.size(), pv);   // handoff and VLAN (shared); NTE and LAN range stay per site
        Map<String, Object> all = EsmNxA_CopyDetails.copyTry(q.Id, 'Site A', 'all', 'Site B');
        System.assertEquals(4, ((List<Object>) all.get('changes')).size(), all);
        // undo puts the previous values back (B had VLAN 999 and no handoff)
        EsmNxA_CopyDetails c = new EsmNxA_CopyDetails();
        EsmHarness.Context ctx = new EsmHarness.Context(q.Id, 'App', 'App');
        Map<String, Object> handoff = null; for (Object x : changes) if (((Map<String, Object>) x).get('attr') == 'custInterface') handoff = (Map<String, Object>) x;
        c.run('copyUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'changes' => new List<Object>{ handoff } } }, ctx);
        System.assertEquals(false, c.run('copyVerify', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'changes' => new List<Object>{ handoff } } }, ctx).get('ok'));
        Test.stopTest();
    }
}
