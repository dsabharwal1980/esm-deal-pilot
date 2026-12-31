@IsTest(SeeAllData=true)
private class EsmNx_DeskCheckoutTest {
    static Map<String, Object> basket() {
        return new Map<String, Object>{ 'roots' => new List<Object>{
            new Map<String, Object>{ 'name' => 'Full Fibre 500 Essential', 'code' => 'BT_BB_500_ESSENTIAL', 'monthlyList' => 52.95, 'monthlyTotal' => 42.36, 'oneTimeTotal' => 49,
                'adjustments' => new List<Object>{ new Map<String, Object>{ 'value' => -20 } },
                'children' => new List<Object>{ new Map<String, Object>{ 'name' => 'Expert Setup', 'code' => 'BT_BB_ADD_EXPERT', 'quantity' => 2, 'monthly' => 0, 'oneTime' => 99 } } },
            new Map<String, Object>{ 'name' => 'Digital Voice Standard', 'code' => 'BT_DV_STANDARD', 'monthlyList' => 18, 'monthlyTotal' => 14.4, 'oneTimeTotal' => 0, 'adjustments' => new List<Object>(), 'children' => new List<Object>() } },
            'monthly' => 56.76, 'oneTime' => 49 };
    }
    @IsTest static void rules() {
        System.assertEquals('Declined', EsmNx_DeskCheckout.decide('Pat Decline').get('status'));
        System.assertEquals('Referred', EsmNx_DeskCheckout.decide('Sam Refer').get('status'));
        System.assertEquals('Approved', EsmNx_DeskCheckout.decide('Ann Jones').get('status'));
        System.assertEquals(12, EsmNx_DeskCheckout.slots(null).size());
        System.assertEquals(12, EsmNx_DeskCheckout.slots(String.valueOf(Date.today().addDays(10))).size());
        Map<String, Object> s = new Map<String, Object>{ 'mealDeal' => new Map<String, Object>{ 'code' => 'BT_MEALDEAL_EXCL' }, 'launch' => new Map<String, Object>{ 'code' => 'BT_FULL_FIBRE_LAUNCH' } };
        System.assertNotEquals(null, EsmNx_DeskCheckout.offerValidity(s));
        List<Object> b = EsmNx_DeskCheckout.blockers(s, basket());
        System.assert(b.size() >= 4, b);
        System.assertEquals(0, EsmNx_DeskCheckout.blockers(s, null).size());
    }
    @IsTest static void flow() {
        List<Quote> qs = [SELECT Id FROM Quote WHERE Id IN (SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location') AND OpportunityId != null LIMIT 1];
        if (qs.isEmpty()) return;
        Id q = qs[0].Id;
        delete [SELECT Id FROM EsmNx_Desk__c WHERE Quote__c = :q];
        Test.startTest();
        EsmNx_DeskCheckout.handle('checkout', q, new Map<String, Object>{ 'billing' => new Map<String, Object>{ 'method' => 'Direct Debit', 'ddBy' => 'agent', 'address' => '1 High St' }, 'delivery' => new Map<String, Object>{ 'x' => 'site' } });
        EsmNx_DeskCheckout.handle('checkout', q, new Map<String, Object>{ 'billing' => new Map<String, Object>{ 'ddBy' => 'customer', 'ddStatus' => null } });
        EsmNx_DeskCheckout.handle('book', q, new Map<String, Object>{ 'kind' => 'openreach', 'slot' => 'Mon AM' });
        for (Map<String, Object> bad : new List<Map<String, Object>>{ new Map<String, Object>{ 'kind' => 'x' }, new Map<String, Object>{ 'kind' => 'expert' } })
            try { EsmNx_DeskCheckout.handle('book', q, bad); System.assert(false); } catch (EsmNx_DeskCheckout.CheckoutException e) { }
        try { EsmNx_DeskCheckout.handle('credit', q, new Map<String, Object>()); System.assert(false); } catch (EsmNx_DeskCheckout.CheckoutException e) { }
        try { EsmNx_DeskCheckout.handle('nonsense', q, new Map<String, Object>()); System.assert(false); } catch (EsmNx_DeskCheckout.CheckoutException e) { }
        EsmNx_DeskCheckout.handle('checkout', q, new Map<String, Object>{ 'director' => new Map<String, Object>{ 'name' => 'Ann Jones', 'dob' => '1980-01-01' } });
        Map<String, Object> v = EsmNx_DeskCheckout.handle('credit', q, new Map<String, Object>());
        System.assertNotEquals(null, v.get('checkout'));
        // contract sent and signed: document on the quote, opportunity closed once credit is approved
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> ct = new Map<String, Object>{ 'id' => 'CTR-T', 'channel' => 'sms', 'contactName' => 'Ann', 'contactEmail' => 'a@b.c', 'lines' => basket().get('roots'), 'monthly' => 56.76, 'oneTime' => 49, 'masterRef' => 'BT-1' };
        try { EsmNx_DeskCheckout.onContractSent(q, s, ct, new Map<String, Object>()); System.assert(false); } catch (EsmNx_DeskCheckout.CheckoutException e) { }
        EsmNx_DeskCheckout.onContractSent(q, s, ct, new Map<String, Object>{ 'contactPhone' => '07700900000' });
        System.assertNotEquals(null, ct.get('documentId'));
        ct.put('status', 'Signed'); s.put('contract', ct); s.put('masterRef', 'BT-1');
        EsmNx_DeskCheckout.onSigned(q, s);
        Map<String, Object> cv = EsmNx_DeskCheckout.view(q, s, basket());
        System.assertNotEquals(null, cv.get('orders'));
        Test.stopTest();
    }
}
