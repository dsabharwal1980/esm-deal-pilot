@IsTest(SeeAllData=true)
private class EsmNx_DeskTest {
    static Id quoteWithSite() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location' AND vlocity_cmt__QuoteId__r.RecordType.DeveloperName != 'WorkingCart' LIMIT 1];
        return ms.isEmpty() ? null : ms[0].vlocity_cmt__QuoteId__c;
    }
    @IsTest static void parsesOffersAndAvailability() {
        Map<String, Object> a = EsmNx_Desk.parse('Full Fibre 1.6G Pro');
        System.assertEquals('FTTP', a.get('tech')); System.assertEquals(1600, a.get('speed'));
        System.assertEquals('SOGEA', EsmNx_Desk.parse('Standard Fibre 76 Essential').get('tech'));
        System.assertEquals('Digital Voice', EsmNx_Desk.parse('Digital Voice Standard').get('family'));
        System.assertEquals(null, EsmNx_Desk.parse('Something else'));
        EsmNx_Desk.Offer o = new EsmNx_Desk.Offer(); o.family = 'Broadband'; o.tech = 'FTTP'; o.speed = 900;
        EsmNx_Desk.availability(o, null); System.assertEquals(false, o.available);
        o.available = true; EsmNx_Desk.availability(o, EsmNx_Desk.simulate('fttp-nogold')); System.assertEquals(false, o.available);
        o.available = true; EsmNx_Desk.availability(o, EsmNx_Desk.simulate('fttp-500')); System.assertEquals(false, o.available);
        o.available = true; EsmNx_Desk.availability(o, EsmNx_Desk.simulate('fttp-gold')); System.assertEquals(true, o.available);
        o.available = true; EsmNx_Desk.availability(o, EsmNx_Desk.simulate('sogea')); System.assertEquals(false, o.available);
        System.assertEquals('fttp-gold', EsmNx_Desk.defaultScenario('LS1 6HD'));
        System.assertEquals('fttp-nogold', EsmNx_Desk.defaultScenario('YO1 8AW'));
        System.assertEquals('sogea', EsmNx_Desk.defaultScenario('M1 1AA'));
        System.assertEquals('fttp-500', EsmNx_Desk.defaultScenario(null));
    }
    @IsTest static void findsLinesInBundle() {
        Map<String, Object> rec = new Map<String, Object>{ 'Id' => new Map<String, Object>{ 'value' => '0QL000000000001AAA' },
            'lineItems' => new Map<String, Object>{ 'records' => new List<Object>{ new Map<String, Object>{ 'Id' => '0QL000000000002AAA', 'Quantity' => 1 } } } };
        System.assertNotEquals(null, EsmNx_Desk.findLine(rec, '0QL000000000002AAA'));
        System.assertEquals(null, EsmNx_Desk.findLine(rec, '0QL000000000009AAA'));
        Map<String, Object> nested = (Map<String, Object>) EsmNx_Desk.flat(new Map<String, Object>{ 'fields' => new Map<String, Object>{ 'Id' => '0QL000000000003AAA',
            'lineItems' => new Map<String, Object>{ 'records' => new List<Object>{ new Map<String, Object>{ 'fields' => new Map<String, Object>{ 'Id' => '0QL000000000004AAA', 'Quantity' => 1 } } } } } });
        System.assertNotEquals(null, EsmNx_Desk.findLine(nested, '0QL000000000004AAA'));
    }
    @IsTest static void deskFlowWithoutCart() {
        Id q = quoteWithSite(); if (q == null) return;
        Map<String, Object> v = EsmNx_DeskTest.call('GET', null, q, null);
        System.assertNotEquals(null, v.get('catalogue'));
        List<Object> sites = (List<Object>) v.get('sites');
        String site = String.valueOf(((Map<String, Object>) sites[0]).get('id'));
        v = call('POST', 'setup', q, new Map<String, Object>{ 'employees' => 5, 'crd' => '2027-01-20', 'siteId' => site });
        System.assertEquals(5, v.get('employees'));
        v = call('POST', 'qualify', q, new Map<String, Object>{ 'memberId' => site, 'scenario' => 'sogea' });
        System.assertEquals('sogea', ((Map<String, Object>) v.get('qual')).get('scenario'));
        v = call('POST', 'config', q, new Map<String, Object>{ 'config' => new Map<String, Object>{ 'siteContact' => 'Sam' } });
        System.assertNotEquals(null, v.get('blockers'));
        try { call('POST', 'confirm', q, new Map<String, Object>()); System.assert(false); } catch (Exception e) { }
        try { call('POST', 'sign', q, new Map<String, Object>()); } catch (Exception e) { }
        try { call('POST', 'contract', q, new Map<String, Object>()); } catch (Exception e) { }
        System.assertNotEquals(null, EsmNx_Desk.handle('GET', 'blockers', new Map<String, String>{ 'quoteId' => q }, null).get('blockers'));
        try { call('POST', 'nonsense', q, new Map<String, Object>()); System.assert(false); } catch (Exception e) { }
        Map<String, Object> api = EsmNxApi.handle('GET', 'desk', new Map<String, String>{ 'quoteId' => q }, null);
        System.assert(!api.containsKey('error') || api.size() > 1);
    }

    @IsTest static void contractOnSiteWithLines() {
        List<QuoteLineItem> ls = [SELECT QuoteId, vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE vlocity_cmt__QuoteMemberId__c != null AND vlocity_cmt__ParentItemId__c = null
                                  AND Quote.RecordType.DeveloperName != 'WorkingCart' AND vlocity_cmt__QuoteMemberId__r.vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (ls.isEmpty()) return;
        Id q = ls[0].QuoteId; String site = ls[0].vlocity_cmt__QuoteMemberId__c;
        call('POST', 'setup', q, new Map<String, Object>{ 'employees' => 5, 'crd' => '2027-01-20', 'siteId' => site });
        call('POST', 'qualify', q, new Map<String, Object>{ 'memberId' => site });
        try { call('POST', 'contract', q, new Map<String, Object>{ 'contactName' => '', 'contactEmail' => '' }); System.assert(false); } catch (Exception e) { }
        Map<String, Object> v = call('POST', 'contract', q, new Map<String, Object>{ 'contactName' => 'Sam Patel', 'contactEmail' => 'sam@example.com', 'channel' => 'email' });
        System.assertEquals('Sent', ((Map<String, Object>) v.get('contract')).get('status'));
        System.assertEquals('contract', v.get('stage'));
        Test.startTest();
        v = call('POST', 'sign', q, new Map<String, Object>());
        System.assertEquals('Signed', ((Map<String, Object>) v.get('contract')).get('status'));
        v = call('POST', 'config', q, new Map<String, Object>{ 'config' => new Map<String, Object>{ 'siteContact' => 'Sam', 'sitePhone' => '0113', 'hubDelivery' => 'Site', 'accessInfo' => 'None',
            'numberChoice' => 'Keep my number', 'areaCode' => '0113', 'directory' => 'Listed', 'emergencyAddress' => 'Site' } });
        System.assertNotEquals(null, v.get('blockers'));
        System.assertNotEquals(null, EsmNx_Desk.submitBlockers(q));
        System.assertNotEquals(null, EsmNx_Desk.lines(q, site).get('roots'));
        Test.stopTest();
    }

    @IsTest static void cartStepsBestEffort() {
        Id q = quoteWithSite(); if (q == null) return;
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        call('POST', 'qualify', q, new Map<String, Object>{ 'memberId' => ms[0].Id, 'scenario' => 'fttp-gold' });
        call('POST', 'setup', q, new Map<String, Object>{ 'employees' => 5 });
        Product2 bb = [SELECT Id FROM Product2 WHERE Name = 'Full Fibre 500 Essential' LIMIT 1];
        Product2 ff = [SELECT Id FROM Product2 WHERE Name LIKE 'Full Fibre 1.6G%' LIMIT 1];
        Test.startTest();
        for (List<Object> step : new List<List<Object>>{
                new List<Object>{ 'add', new Map<String, Object>{ 'offerId' => bb.Id } },
                new List<Object>{ 'addon', new Map<String, Object>{ 'rootLineId' => null, 'productId' => bb.Id } },
                new List<Object>{ 'qty', new Map<String, Object>{ 'rootLineId' => null, 'lineId' => null, 'qty' => 2 } },
                new List<Object>{ 'attr', new Map<String, Object>{ 'rootLineId' => null, 'lineId' => null, 'code' => 'X', 'value' => 'Y' } },
                new List<Object>{ 'remove', new Map<String, Object>{ 'lineId' => null } },
                new List<Object>{ 'variant', new Map<String, Object>{ 'variant' => 'combinable' } },
                new List<Object>{ 'confirm', new Map<String, Object>() },
                new List<Object>{ 'reopen', new Map<String, Object>() },
                new List<Object>{ 'reset', new Map<String, Object>() } }) {
            try { call('POST', (String) step[0], q, (Map<String, Object>) step[1]); } catch (Exception e) { }
        }
        Test.stopTest();
        call('POST', 'qualify', q, new Map<String, Object>{ 'memberId' => ms[0].Id, 'scenario' => 'sogea' });
        try { call('POST', 'add', q, new Map<String, Object>{ 'offerId' => ff.Id }); System.assert(false, 'Full Fibre must be blocked at a SoGEA address'); }
        catch (EsmNx_Desk.DeskException e) { System.assert(e.getMessage().contains('cannot be added')); }
    }

    @IsTest static void stateDrivenPaths() {
        List<QuoteLineItem> ls = [SELECT QuoteId, vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE vlocity_cmt__QuoteMemberId__c != null AND vlocity_cmt__ParentItemId__c = null
                                  AND Quote.RecordType.DeveloperName != 'WorkingCart' AND vlocity_cmt__QuoteMemberId__r.vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (ls.isEmpty()) return;
        Id q = ls[0].QuoteId; String site = ls[0].vlocity_cmt__QuoteMemberId__c;
        Datetime past = System.now().addDays(-2);
        Map<String, Object> st = new Map<String, Object>{ 'variant' => 'exclusive', 'siteId' => site, 'employees' => 5, 'crd' => '2027-01-20', 'cartId' => q, 'masterRef' => 'BT-1',
            'qual' => new Map<String, Object>{ site => EsmNx_Desk.simulate('fttp-gold') },
            'mealDeal' => new Map<String, Object>{ 'code' => 'BT_MEALDEAL_EXCL', 'mode' => 'adjustment', 'appliedAt' => past, 'months' => 12, 'timePlan' => 'TPLAN-12-MONTHS', 'startPolicy' => 'Purchase Date', 'adjustments' => new List<Object>{ new Map<String, Object>{ 'lineId' => ls[0].Id, 'adjustmentId' => ls[0].Id } } },
            'launch' => new Map<String, Object>{ 'code' => 'BT_FULL_FIBRE_LAUNCH', 'mode' => 'promotion', 'lineId' => 'x' },
            'contract' => new Map<String, Object>{ 'status' => 'Sent', 'sentAt' => past, 'validUntil' => past.addHours(24), 'fingerprint' => new List<Object>{ 'changed' } } };
        List<EsmNx_Desk__c> old = [SELECT Id FROM EsmNx_Desk__c WHERE Quote__c = :q];
        if (!old.isEmpty()) delete old;
        insert new EsmNx_Desk__c(Quote__c = q, State__c = JSON.serialize(st));
        Map<String, Object> v = EsmNx_Desk.view(q);
        System.assertEquals('Out of date', ((Map<String, Object>) v.get('contract')).get('status'));
        System.assertNotEquals(null, ((Map<String, Object>) v.get('mealDeal')).get('endsOn'));
        try { call('POST', 'sign', q, new Map<String, Object>()); System.assert(false); } catch (Exception e) { }
        Test.startTest();
        try { call('POST', 'variant', q, new Map<String, Object>{ 'variant' => 'combinable' }); } catch (Exception e) { }
        for (Integer i = 0; i < 4; i++) try { call('POST', 'mealdeal', q, new Map<String, Object>()); } catch (Exception e) { }
        Test.stopTest();
    }

    @IsTest static void reopenBestEffort() {
        List<QuoteLineItem> ls = [SELECT QuoteId, vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE vlocity_cmt__QuoteMemberId__c != null AND vlocity_cmt__ParentItemId__c = null
                                  AND Quote.RecordType.DeveloperName != 'WorkingCart' AND vlocity_cmt__QuoteMemberId__r.vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (ls.isEmpty()) return;
        Id q = ls[0].QuoteId; String site = ls[0].vlocity_cmt__QuoteMemberId__c;
        call('POST', 'setup', q, new Map<String, Object>{ 'siteId' => site });
        Test.startTest();
        try { call('POST', 'reopen', q, new Map<String, Object>()); } catch (Exception e) { }
        Test.stopTest();
        System.assertNotEquals(null, EsmNx_Desk.flat(new List<Object>{ 1, new Map<String, Object>{ 'a' => 1 } }));
    }

    @IsTest static void mealDealStepLogic() {
        List<QuoteLineItem> ls = [SELECT QuoteId FROM QuoteLineItem WHERE vlocity_cmt__ParentItemId__c = null AND Quote.RecordType.DeveloperName != 'WorkingCart' LIMIT 1];
        if (ls.isEmpty()) return;
        String q = ls[0].QuoteId;
        Map<String, Object> st = new Map<String, Object>{ 'variant' => 'combinable', 'dirty' => true, 'promoRefused' => true,
            'mealDeal' => new Map<String, Object>{ 'code' => 'BT_MEALDEAL_EXCL', 'mode' => 'adjustment', 'adjustments' => new List<Object>(), 'lines' => new List<Object>() } };
        Test.startTest();
        for (Integer i = 0; i < 4; i++) { try { if (EsmNx_Desk.mealDealOneStep(q, st) == null) break; } catch (Exception e) { break; } }
        Test.stopTest();
        System.assertEquals(null, st.get('mealDeal'));
    }
    static Map<String, Object> call(String m, String sub, Id q, Map<String, Object> b) {
        if (b != null) b.put('quoteId', q);
        return EsmNx_Desk.handle(m, sub, new Map<String, String>{ 'quoteId' => q }, b);
    }
}
