@IsTest(SeeAllData=true)
private class EsmNx_SitesTest {
    @IsTest static void distanceRules() {
        Map<String, Object> d = EsmNx_Sites.distanceOf('LS1 5HD');
        System.assertNotEquals(null, d.get('km'));
        System.assertEquals('A', EsmNx_Sites.band(1.5)); System.assertEquals('B', EsmNx_Sites.band(4)); System.assertEquals('C', EsmNx_Sites.band(7));
        System.assertEquals(null, EsmNx_Sites.construction(0)); System.assertEquals('Up to 200 m', EsmNx_Sites.construction(150));
        System.assertEquals('200 m to 1 km', EsmNx_Sites.construction(450)); System.assertEquals('Over 1 km', EsmNx_Sites.construction(1200));
    }
    @IsTest static void planningDatesApproval() {
        System.assert(EsmNx_Sites.leadTimeDate() > Date.today());
        System.assertEquals(new List<Object>{ 'no products' }, EsmNx_Sites.siteMissing(null, null, false));
        System.assertEquals(5, EsmNx_Sites.siteMissing(null, null, true).size());
        System.assertEquals(0, EsmNx_Sites.siteMissing(new Map<String, Object>{ 'siteContact' => 'a', 'sitePhone' => '1', 'installLocation' => 'x', 'hazards' => 'none' }, new Map<String, Object>(), true).size());
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location' AND vlocity_cmt__QuoteGroupId__c != null LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        Map<String, Object> b = new Map<String, Object>{ 'quoteId' => q, 'memberIds' => new List<Object>{ ms[0].Id } };
        try { EsmNx_Sites.handle('POST', 'install', new Map<String, String>(), b.clone()); System.assert(false); } catch (EsmNx_Sites.SitesException e) { }
        Map<String, Object> b2 = b.clone(); b2.put('plan', new Map<String, Object>{ 'siteContact' => 'Ann', 'sitePhone' => '0113', 'installLocation' => 'Comms room', 'hazards' => 'None' });
        EsmNx_Sites.handle('POST', 'install', new Map<String, String>(), b2);
        for (String t : new List<String>{ 'x', 'appointment' }) { Map<String, Object> b3 = b.clone(); b3.put('type', t); try { EsmNx_Sites.handle('POST', 'date', new Map<String, String>(), b3); System.assert(false); } catch (EsmNx_Sites.SitesException e) { } }
        Map<String, Object> b4 = b.clone(); b4.put('type', 'activation');
        Map<String, Object> v = EsmNx_Sites.handle('POST', 'date', new Map<String, String>(), b4);
        System.assertNotEquals(null, v.get('approval'));
        System.assertNotEquals(null, EsmNx_Sites.submitBlockers(q));
        System.assertNotEquals(null, EsmNx_Desk.submitBlockers(q));
        Test.startTest();
        Map<String, Object> a = EsmNx_Sites.approval(q, 20000, 12);
        System.assertEquals(2, EsmNx.listOf(a.get('reasons')).size() >= 2 ? 2 : 0);
        for (String act : new List<String>{ 'bad', 'request', 'approve' }) try { EsmNx_Sites.handle('POST', 'approval', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q, 'action' => act }); } catch (EsmNx_Sites.SitesException e) { }
        Test.stopTest();
    }
    @IsTest static void pricesFromCatalogue() {
        System.assertNotEquals(null, EsmNx_Sites.price('DIST', 'B'));
        System.assertEquals(0, EsmNx_Sites.price('ECC', 'nothing'));
    }
    @IsTest static void adjustmentPricedView() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        delete [SELECT Id FROM EsmNx_Desk__c WHERE Quote__c = :q];
        insert new EsmNx_Desk__c(Quote__c = q, State__c = JSON.serialize(new Map<String, Object>{ 'distance' => new Map<String, Object>{ ms[0].Id => new Map<String, Object>{ 'band' => 'B', 'construction' => 'Up to 200 m', 'applied' => 'Band B' } } }));
        Map<String, Object> v = EsmNx_Sites.view(q);
        System.assertNotEquals(null, v.get('sites'));
        List<vlocity_cmt__QuoteMember__c> bare = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location' AND Id NOT IN (SELECT vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE vlocity_cmt__QuoteMemberId__c != null) LIMIT 1];
        if (!bare.isEmpty()) System.assertEquals('No BT Net network product on this site', EsmNx_Sites.applyDistance(bare[0].vlocity_cmt__QuoteId__c, bare[0].Id, 'A', null));
        try { EsmNx_Sites.adjustmentMode(q, 10, 100); } catch (Exception e) { }
        try { EsmNx_Sites.chargeMode(q, ms[0].Id, 'A', null); } catch (Exception e) { }
    }
    @IsTest static void viewAndGuards() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c, vlocity_cmt__QuoteGroupId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c != null AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        Map<String, Object> v = EsmNx_Sites.handle('GET', null, new Map<String, String>{ 'quoteId' => q }, null);
        System.assertNotEquals(null, v.get('groups'));
        System.assertNotEquals(null, EsmNxApi.handle('GET', 'sites', new Map<String, String>{ 'quoteId' => q }, null));
        for (List<Object> c : new List<List<Object>>{ new List<Object>{ 'move', new Map<String, Object>{ 'memberIds' => new List<Object>() } },
                new List<Object>{ 'split', new Map<String, Object>{ 'groupId' => ms[0].vlocity_cmt__QuoteGroupId__c, 'memberIds' => new List<Object>{ ms[0].Id } } },
                new List<Object>{ 'group', new Map<String, Object>{ 'memberIds' => new List<Object>{ ms[0].Id }, 'name' => '' } },
                new List<Object>{ 'group', new Map<String, Object>{ 'memberIds' => new List<Object>(), 'name' => 'X' } },
                new List<Object>{ 'addproduct', new Map<String, Object>{ 'memberIds' => new List<Object>{ ms[0].Id } } },
                new List<Object>{ 'removeproduct', new Map<String, Object>{ 'memberIds' => new List<Object>{ ms[0].Id }, 'productId' => ms[0].Id } },
                new List<Object>{ 'addproduct', new Map<String, Object>{ 'memberIds' => new List<Object>() } },
                new List<Object>{ 'removegroup', new Map<String, Object>{ 'groupId' => ms[0].vlocity_cmt__QuoteGroupId__c } },
                new List<Object>{ 'nonsense', new Map<String, Object>() } }) {
            Map<String, Object> b = (Map<String, Object>) c[1]; b.put('quoteId', q);
            try { EsmNx_Sites.handle('POST', (String) c[0], new Map<String, String>(), b); } catch (Exception e) { }
        }
        Test.startTest();
        Map<String, Object> r = EsmNx_Sites.handle('POST', 'distance', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q, 'memberIds' => new List<Object>{ ms[0].Id } });
        System.assertEquals('distancestep', r.get('next'));
        for (Integer i = 0; i < 2; i++) EsmNx_Sites.handle('POST', 'distancestep', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q });
        try { EsmNx_Sites.handle('POST', 'move', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q, 'memberIds' => new List<Object>{ ms[0].Id }, 'toGroupId' => '' }); } catch (Exception e) { }
        try { EsmNx_Sites.handle('POST', 'move', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q, 'memberIds' => new List<Object>{ ms[0].Id }, 'toGroupId' => ms[0].vlocity_cmt__QuoteGroupId__c, 'takeSetup' => true }); } catch (Exception e) { }
        Test.stopTest();
    }
}
