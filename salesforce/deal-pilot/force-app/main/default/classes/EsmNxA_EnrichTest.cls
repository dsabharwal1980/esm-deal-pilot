/** Order enrichment from customer documents (desk and multi-site), and the desk's connection type from the line check. Builds its own quotes. */
@IsTest(SeeAllData=true)
private class EsmNxA_EnrichTest {
    static Id newQuote(String name, List<String> groups) {
        Account a = new Account(Name = 'Enrich ' + name); insert a;
        Opportunity o = new Opportunity(Name = name, AccountId = a.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30)); insert o;
        Quote q = new Quote(Name = name, OpportunityId = o.Id); insert q;
        List<vlocity_cmt__QuoteMember__c> ms = new List<vlocity_cmt__QuoteMember__c>();
        Integer i = 0;
        for (String g : groups) { i++; ms.add(new vlocity_cmt__QuoteMember__c(Name = 'Store ' + i, vlocity_cmt__QuoteId__c = q.Id, vlocity_cmt__MemberType__c = 'Location', Site_Group__c = g,
            vlocity_cmt__StreetAddress__c = i + ' Briggate', vlocity_cmt__City__c = 'Leeds', vlocity_cmt__PostalCode__c = 'LS1 ' + i + 'AA')); }
        insert ms;
        return q.Id;
    }
    static Map<String, Object> doc(String name, List<Map<String, Object>> rows) { return new Map<String, Object>{ 'fileName' => name, 'rows' => rows }; }
    static EsmHarness.Context ctx(Id q) { return new EsmHarness.Context(q, 'App', 'App'); }

    @IsTest static void multiSiteTwoDocumentsReviewApplyUndo() {
        Id q = newQuote('multi', new List<String>{ 'Store', 'Store', 'Store' });
        List<Object> docs = new List<Object>{
            doc('Site contacts.xlsx', new List<Map<String, Object>>{
                new Map<String, Object>{ 'Site' => 'Store 1', 'Site contact' => 'Ann Lee', 'Contact phone' => '0113 111', 'Hazards' => 'Ramp at rear' },
                new Map<String, Object>{ 'Postcode' => 'LS1 2AA', 'Site contact' => 'Ben Hall', 'Installation location' => 'Back office' },
                new Map<String, Object>{ 'Site' => 'Nowhere', 'Site contact' => 'Nobody' } }),
            doc('Survey.csv', new List<Map<String, Object>>{
                new Map<String, Object>{ 'Store' => 'Store 1', 'Hazards and access' => 'Ramp at rear, key at bakery', 'Access hours' => '7-5', 'Parking' => 'Car park' } }) };
        Test.startTest();
        EsmNxA_Enrich a = new EsmNxA_Enrich();
        Map<String, Object> pv = EsmNxA_Enrich.expand(a.run('enrichTry', new Map<String, Object>{ 'documents' => docs, 'edits' => new Map<String, Object>() }, ctx(q)));
        List<Object> changes = (List<Object>) pv.get('changes');
        System.assertEquals(1, ((List<Object>) pv.get('unmatched')).size());
        System.assert(changes.size() >= 7, pv);
        String store1 = [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND Name = 'Store 1'].Id;
        // the seller changes one value and leaves one out, and prepares it again
        Map<String, Object> edits = new Map<String, Object>{ store1 + '|siteContact' => 'Ann Lee-Smith', store1 + '|airParking' => '' };
        pv = EsmNxA_Enrich.expand(a.run('enrichTry', new Map<String, Object>{ 'documents' => docs, 'edits' => edits }, ctx(q)));
        Boolean conflict = false, edited = false;
        for (Object o : (List<Object>) pv.get('changes')) {
            Map<String, Object> c = (Map<String, Object>) o;
            if (c.get('attr') == 'hazards' && c.get('siteId') == store1) { conflict = !((List<Object>) c.get('others')).isEmpty(); System.assertEquals('Ramp at rear, key at bakery', c.get('proposed')); }
            if (c.get('attr') == 'siteContact' && c.get('siteId') == store1) edited = c.get('proposed') == 'Ann Lee-Smith';
        }
        System.assert(conflict && edited);
        System.assertEquals(1, ((List<Object>) pv.get('excluded')).size());
        Map<String, Object> done = a.run('enrich', new Map<String, Object>{ 'preview' => pv }, ctx(q));
        System.assertEquals(true, a.run('enrichVerify', new Map<String, Object>{ 'preview' => pv }, ctx(q)).get('ok'));
        Map<String, Object> plan = (Map<String, Object>) ((Map<String, Object>) EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('install')).get(store1);
        System.assertEquals('Ann Lee-Smith', plan.get('siteContact'));
        vlocity_cmt__QuoteMember__c sm = [SELECT vlocity_cmt__FirstName__c, vlocity_cmt__LastName__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :store1];
        System.assertEquals('Ann', sm.vlocity_cmt__FirstName__c); System.assertEquals('Lee-Smith', sm.vlocity_cmt__LastName__c);
        System.assertEquals('Ramp at rear, key at bakery', [SELECT ESM_Hazards_Access__c FROM vlocity_cmt__Premises__c WHERE Id IN (SELECT vlocity_cmt__PremisesId__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :store1)].ESM_Hazards_Access__c);
        System.assertEquals(1, [SELECT COUNT() FROM Contact WHERE LastName = 'Lee-Smith' AND Phone = '0113 111']);
        // nothing left to change the second time
        Map<String, Object> again = EsmNxA_Enrich.expand(a.run('enrichTry', new Map<String, Object>{ 'documents' => docs, 'edits' => edits }, ctx(q)));
        System.assertEquals(0, ((List<Object>) again.get('changes')).size());
        Map<String, Object> det = EsmNxA_Enrich.details(q);
        System.assert(!((List<Object>) det.get('sites')).isEmpty());
        a.run('enrichUndo', new Map<String, Object>{ 'done' => done }, ctx(q));
        plan = (Map<String, Object>) ((Map<String, Object>) EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('install')).get(store1);
        System.assertEquals(null, plan.get('siteContact'));
        Test.stopTest();
    }

    @IsTest static void splitGroupTakesTheGroupItCameFrom() {
        Id q = newQuote('split', new List<String>{ 'Store', 'Store', 'Retail Parks' });
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, Name FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q ORDER BY Name];
        for (vlocity_cmt__QuoteMember__c m : ms) m.vlocity_cmt__Title__c = m.Name + ' site';
        update ms;
        // the customer's list had all three as Store; Store 3 was split into Retail Parks on the quote
        EsmNx_Task__c t = new EsmNx_Task__c(Quote__c = q, Kind__c = 'DocumentPlan', Status__c = 'Done'); insert t;
        insert new EsmNx_Plan_Row__c(Task__c = t.Id, Site_Name__c = 'Store 3 site', Group__c = 'Store');
        List<Object> docs = new List<Object>{ doc('Group standards.xlsx', new List<Map<String, Object>>{
            new Map<String, Object>{ 'Site group' => 'Store', 'Access hours' => '06:00-22:00', 'Parking' => 'Rear bays' } }) };
        Test.startTest();
        Map<String, Object> pv = EsmNxA_Enrich.expand(new EsmNxA_Enrich().run('enrichTry', new Map<String, Object>{ 'documents' => docs, 'edits' => new Map<String, Object>() }, ctx(q)));
        Test.stopTest();
        Set<String> sitesHit = new Set<String>(); Boolean saysWhy = false;
        for (Object o : (List<Object>) pv.get('changes')) {
            Map<String, Object> c = (Map<String, Object>) o; sitesHit.add(String.valueOf(c.get('siteId')));
            if (String.valueOf(c.get('source')).contains('which Retail Parks came from')) saysWhy = true;
        }
        System.assertEquals(3, sitesHit.size(), 'the split site takes the Store standards too: ' + pv);
        System.assert(saysWhy, 'the review says which group the value came from');
    }

    @IsTest static void deskOneSiteNoSiteColumn() {
        Id q = newQuote('desk', new List<String>{ null });
        Id site = [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q LIMIT 1].Id;
        insert new EsmNx_Desk__c(Quote__c = q, State__c = JSON.serialize(new Map<String, Object>{ 'siteId' => String.valueOf(site), 'config' => new Map<String, Object>{ 'siteContact' => 'Jo Kirk', 'accessInfo' => 'Front entrance' } }));
        List<Object> docs = new List<Object>{ doc('Porting form.xlsx', new List<Map<String, Object>>{
            new Map<String, Object>{ 'Number to keep' => '0113 496 0000', 'Current provider' => 'Vodafone', 'Directory' => 'ex-directory', 'Hazards' => 'Steps at the front', 'Floor' => 'Ground floor, back office', 'Landlord consent' => 'Not needed', 'Power' => 'Yes', 'Delivery address' => '12 Briggate' } }) };
        Test.startTest();
        EsmNxA_Enrich a = new EsmNxA_Enrich();
        Map<String, Object> pv = EsmNxA_Enrich.expand(a.run('enrichTry', new Map<String, Object>{ 'documents' => docs }, ctx(q)));
        System.assert(((List<Object>) pv.get('changes')).size() >= 7, pv);
        Map<String, Object> done = a.run('enrich', new Map<String, Object>{ 'preview' => pv }, ctx(q));
        Map<String, Object> cfg = (Map<String, Object>) EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('config');
        System.assertEquals('Steps at the front', cfg.get('accessInfo'));
        System.assertEquals('Keep my number', cfg.get('numberChoice'));
        System.assertEquals('Ex-directory', cfg.get('directory'));
        System.assertEquals('12 Briggate', [SELECT ShippingStreet FROM Quote WHERE Id = :q].ShippingStreet);
        System.assertEquals('Steps at the front', [SELECT ESM_Hazards_Access__c FROM vlocity_cmt__Premises__c WHERE Id IN (SELECT vlocity_cmt__PremisesId__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :site)].ESM_Hazards_Access__c);
        System.assertEquals(true, a.run('enrichVerify', new Map<String, Object>{ 'preview' => pv }, ctx(q)).get('ok'));
        a.run('enrichUndo', new Map<String, Object>{ 'done' => done }, ctx(q));
        System.assertEquals('Front entrance', ((Map<String, Object>) EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('config')).get('accessInfo'));
        System.assertEquals('Front entrance', [SELECT ESM_Hazards_Access__c FROM vlocity_cmt__Premises__c WHERE Id IN (SELECT vlocity_cmt__PremisesId__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :site)].ESM_Hazards_Access__c);
        EsmNxA_Enrich.syncToEsm(q);
        a.run('syncEsm', new Map<String, Object>(), ctx(q)); a.run('none', new Map<String, Object>(), ctx(q));
        System.assertEquals('Jo', [SELECT vlocity_cmt__FirstName__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :site].vlocity_cmt__FirstName__c);
        Test.stopTest();
    }

    @IsTest static void nothingToReadAndUnknownOp() {
        Id q = newQuote('empty', new List<String>{ 'Store', 'Store' });
        Test.startTest();
        EsmNxA_Enrich a = new EsmNxA_Enrich();
        try { a.run('enrichTry', new Map<String, Object>{ 'documents' => new List<Object>() }, ctx(q)); System.assert(false); } catch (EsmHarness.HarnessException e) { System.assert(e.getMessage().contains('document')); }
        try { a.run('enrich', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'changes' => new List<Object>() } }, ctx(q)); System.assert(false); } catch (EsmHarness.HarnessException e) { System.assert(e.getMessage().contains('Nothing')); }
        try { a.run('nonsense', new Map<String, Object>(), ctx(q)); System.assert(false); } catch (EsmHarness.HarnessException e) { System.assert(e.getMessage().contains('Unknown')); }
        System.assertEquals('New number', EsmNxA_Enrich.normalise('numberChoice', 'new'));
        System.assertEquals(4, EsmNxA_Enrich.attrValues('{"BT_ATTR_PORT_NUMBER":"0113 496 0777"}').size());
        System.assertEquals(2, EsmNxA_Enrich.attrValues('{"BT_ATTR_LAN_RANGE":"10.0.0.0/24"}', 'BT_NET_MN_PORT').size());
        System.assertEquals(4, EsmNxA_Enrich.attrValues('{"BT_ATTR_CAT_DV_PORTING":[{"attributeuniquecode__c":"BT_ATTR_PORT_NUMBER","attributeRunTimeInfo":{"value":"0113 496 0777"}}]}').size());
        System.assertEquals(0, EsmNxA_Enrich.attrValues('not json').size());
        System.assertEquals('Listed', EsmNxA_Enrich.normalise('directory', 'listed'));
        System.assertEquals('Store 2', EsmNxA_Enrich.matchSite([SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__City__c, vlocity_cmt__PostalCode__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q], null, null, '2 Briggate').Name);
        Test.stopTest();
    }

    @IsTest static void deskConnectionTypeAndBuildStep() {
        Id q = newQuote('conn', new List<String>{ null });
        Id site = [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q LIMIT 1].Id;
        insert new EsmNx_Desk__c(Quote__c = q, State__c = JSON.serialize(new Map<String, Object>{ 'siteId' => String.valueOf(site), 'build' => new Map<String, Object>{ 'actions' => new List<Object>(), 'next' => 0 } }));
        Test.startTest();
        System.assertEquals('Fiber', EsmNxA_Desk.setConnection(String.valueOf(site), new Map<String, Object>{ 'fttp' => true }));
        System.assertEquals('Copper', EsmNxA_Desk.setConnection(String.valueOf(site), new Map<String, Object>{ 'fttp' => false }));
        System.assertEquals(null, EsmNxA_Desk.setConnection(null, new Map<String, Object>()));
        System.assertEquals(true, EsmNxA_Desk.step(q));
        System.assert(EsmNx_Journey.submitNext(q).containsKey('placeholder'));
        System.assertEquals(false, EsmNxA_Desk.building(q));
        Test.stopTest();
        System.assertEquals('Copper', [SELECT vlocity_cmt__BroadbandConnectionType__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :site].vlocity_cmt__BroadbandConnectionType__c);
    }
}
