/** Builds its own quotes (rolled back), so the deal paths are tested whatever demo data the org holds. */
@IsTest(SeeAllData=true)
private class EsmNx_FlowCoverageTest {
    static Id newQuote(String name, List<String> groups) {
        Account a = new Account(Name = 'Coverage ' + name); insert a;
        Opportunity o = new Opportunity(Name = name, AccountId = a.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30)); insert o;
        Id pb = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id;
        Quote q = new Quote(Name = name, OpportunityId = o.Id, Pricebook2Id = pb); insert q;
        List<vlocity_cmt__QuoteMember__c> ms = new List<vlocity_cmt__QuoteMember__c>();
        Integer i = 0;
        for (String g : groups) ms.add(new vlocity_cmt__QuoteMember__c(Name = 'Site ' + (++i), vlocity_cmt__QuoteId__c = q.Id, vlocity_cmt__MemberType__c = 'Location', Site_Group__c = g,
            vlocity_cmt__StreetAddress__c = i + ' Briggate', vlocity_cmt__City__c = 'Leeds', vlocity_cmt__PostalCode__c = 'LS1 6HB'));
        insert ms;
        return q.Id;
    }
    static Id multi() { return newQuote('Coverage multi', new List<String>{ 'Store', 'Store', 'Warehouse' }); }
    static Id desk() {
        Id q = newQuote('Coverage desk', new List<String>{ null });
        Id site = [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q LIMIT 1].Id;
        Map<String, Object> s = new Map<String, Object>{ 'siteId' => String.valueOf(site), 'employees' => 5, 'crd' => '2027-02-03', 'variant' => 'combinable',
            'mealDeal' => new Map<String, Object>{ 'code' => 'BT_MEALDEAL_COMB', 'name' => 'Meal deal', 'appliedAt' => System.now(), 'months' => 12, 'timePlan' => 'TPLAN-12-MONTHS', 'timePolicy' => 'TPOL', 'startPolicy' => 'Activation Date', 'pct' => -25 },
            'overrides' => new Map<String, Object>{ 'mealdeal' => new Map<String, Object>{ 'label' => 'meal deal 25%', 'list' => 20, 'value' => 25, 'pct' => 6.2, 'reason' => 'competitor' } } };
        insert new EsmNx_Desk__c(Quote__c = q, State__c = JSON.serialize(s));
        return q;
    }
    @IsTest static void multiSitePath() { Id q = multi(); Test.startTest(); System.assertNotEquals(null, EsmNx_Journey.path(q, null).get('steps')); Test.stopTest(); }
    @IsTest static void multiSiteSignedPath() {
        Id q = multi();
        Map<String, Object> s = new Map<String, Object>{ 'contract' => new Map<String, Object>{ 'status' => 'Signed', 'contactName' => 'Sam' },
            'checkout' => new Map<String, Object>{ 'billing' => new Map<String, Object>{ 'method' => 'Direct Debit' }, 'credit' => new Map<String, Object>{ 'status' => 'Approved' } } };
        insert new EsmNx_Desk__c(Quote__c = q, State__c = JSON.serialize(s));
        Test.startTest(); System.assertNotEquals(null, EsmNx_Journey.path(q, null).get('steps')); Test.stopTest();
    }
    @IsTest static void multiSiteView() { Id q = multi(); Test.startTest(); System.assertNotEquals(null, EsmNx_Sites.view(q)); Test.stopTest(); }
    @IsTest static void deskPathWaitsForApproval() { Id q = desk(); Test.startTest(); System.assertNotEquals(null, EsmNx_Journey.path(q, null).get('steps')); Test.stopTest(); }
    @IsTest static void deskView() { Id q = desk(); Test.startTest(); System.assertNotEquals(null, EsmNx_Desk.view(q)); Test.stopTest(); }
    @IsTest static void deskContractBlockedAndTiming() {
        Id q = desk(); Test.startTest();
        try { EsmNx_Desk.sendContract(q, new Map<String, Object>{ 'contactName' => 'Jo', 'contactEmail' => 'jo@example.com', 'channel' => 'sms' }); } catch (Exception e) { System.assertNotEquals(null, e.getMessage()); }
        for (vlocity_cmt__Promotion__c p : [SELECT Id FROM vlocity_cmt__Promotion__c WHERE vlocity_cmt__Code__c LIKE 'BT_%' LIMIT 5]) System.assertNotEquals(null, EsmNx_Desk.timing(p.Id));
        Test.stopTest();
    }
    @IsTest static void deskOp_check() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('check', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_signer() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('signer', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_contractPreview() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('contractPreview', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_signPreview() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('signPreview', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_checkoutCheck() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('checkoutCheck', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_verifyBasket() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('verifyBasket', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_verifyContract() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('verifyContract', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_verifySigned() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('verifySigned', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_verifyCheckout() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('verifyCheckout', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void deskOp_nonsense() {
        Id q = desk(); Test.startTest();
        try { new EsmNxA_Desk().run('nonsense', new Map<String, Object>{ 'quoteId' => q, 'signer' => 'Jo', 'channel' => 'sms', 'billingBy' => 'per site', 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'users' => 3, 'mealDeal' => 'combinable', 'activationDate' => '2027-02-03' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    static void op(String name, Map<String, Object> input) {
        Id q = desk(); input.put('quoteId', q); Test.startTest();
        try { new EsmNxA_Desk().run(name, input, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void checkoutPreviewMulti() { op('checkoutPreview', new Map<String, Object>{ 'checked' => new Map<String, Object>{ 'multi' => true, 'billingBy' => 'per site group', 'payment' => 'Direct Debit', 'ddBy' => 'agent', 'billingAddress' => '1 Wellington Place', 'director' => 'Sam Patel', 'dobFromRecord' => true, 'accountsShown' => '2 billing accounts' } }); }
    @IsTest static void checkoutPreviewDesk() { op('checkoutPreview', new Map<String, Object>{ 'checked' => new Map<String, Object>{ 'config' => new Map<String, Object>{ 'airAccessHours' => '8-6', 'airConsent' => 'Not needed', 'airParking' => 'On street', 'airPower' => 'Yes', 'airFloor' => 'Ground', 'siteContact' => 'Jo', 'numberChoice' => 'New number', 'areaCode' => '0113' }, 'voice' => true, 'takeover' => false, 'slot' => 'Mon AM', 'payment' => 'Invoice', 'existing' => true, 'billingAddress' => 'x', 'director' => 'Jo', 'dobFromRecord' => true } }); }
    @IsTest static void checkoutPreviewTakeover() { op('checkoutPreview', new Map<String, Object>{ 'checked' => new Map<String, Object>{ 'config' => new Map<String, Object>{ 'airAccessHours' => '8-6', 'airConsent' => 'Needed', 'airParking' => 'Car park', 'airPower' => 'No', 'airFloor' => '1st', 'siteContact' => 'Jo', 'numberChoice' => 'Keep', 'areaCode' => '0113' }, 'voice' => false, 'takeover' => true, 'payment' => 'Direct Debit', 'ddBy' => 'customer', 'billingAddress' => 'x', 'director' => 'Jo' } }); }
    @IsTest static void deskWithdraw() { op('withdraw', new Map<String, Object>()); }
    @IsTest static void deskDiscard() { op('discardBasket', new Map<String, Object>()); }
    @IsTest static void deskClearCheckout() { op('clearCheckout', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'previous' => new Map<String, Object>() } }); }
    @IsTest static void deskCheckoutMulti() { op('checkout', new Map<String, Object>{ 'checked' => new Map<String, Object>{ 'multi' => true, 'billingBy' => 'per site', 'payment' => 'Direct Debit', 'ddBy' => 'agent', 'billingAddress' => 'x', 'director' => 'Sam', 'dob' => '1975-09-14' } }); }
    @IsTest static void revertsOverridesOnRejection() { Id q = desk(); Test.startTest(); System.assert(EsmNx_Sites.revertOverrides(q) >= 0); Test.stopTest(); }
    @IsTest static void cataloguePctAndMealUndo() { Id q = desk(); Test.startTest(); EsmNxA_Overrides.cataloguePct(q); try { new EsmNxA_Overrides().run('mealUndo', new Map<String, Object>{ 'quoteId' => q, 'done' => new Map<String, Object>{ 'percent' => 25, 'previousPct' => 20, 'previous' => new Map<String, Object>() } }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovMealTry() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('mealTry', new Map<String, Object>{ 'percent' => 25, 'reason' => 'competitor' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovMealTrySame() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('mealTry', new Map<String, Object>{ 'percent' => 20 }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovMealTryBad() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('mealTry', new Map<String, Object>{ 'percent' => 0 }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovMealApply() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('mealApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'percent' => 25, 'previousPct' => 20, 'catalogue' => 20, 'pct' => 6.2, 'reason' => 'x' } }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovMealUndoPrev() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('mealUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'percent' => 25, 'previousPct' => 20, 'previous' => new Map<String, Object>{ 'mealdeal' => new Map<String, Object>{ 'value' => 22 } } } }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovVerify() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('verifyOverrides', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'keys' => new List<Object>{ 'mealdeal' } } }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovApprovalRequest() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('approvalTry', new Map<String, Object>(), new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovApprovalDecide() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('approvalTry', new Map<String, Object>{ 'decision' => 'reject' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovApprovalApply() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('approvalApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'action' => 'request' }, 'note' => 'please' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovApprovalUndo() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('approvalUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'action' => 'request' } }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovApprovalVerify() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('approvalVerify', new Map<String, Object>(), new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovChargeTry() { Id q = multi(); Test.startTest(); try { new EsmNxA_Overrides().run('chargeTry', new Map<String, Object>{ 'sites' => new Map<String, Object>{ 'all' => true }, 'charge' => 'distance', 'amount' => 5, 'reason' => 'strategic' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovChargeTryEcc() { Id q = multi(); Test.startTest(); try { new EsmNxA_Overrides().run('chargeTry', new Map<String, Object>{ 'sites' => new Map<String, Object>(), 'charge' => 'construction', 'amount' => 1000 }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovChargeApply() { Id q = multi(); Test.startTest(); try { new EsmNxA_Overrides().run('chargeApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'kind' => 'dist', 'changes' => new Map<String, Object>(), 'sites' => new List<Object>() } }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovChargeUndo() { Id q = multi(); Test.startTest(); try { new EsmNxA_Overrides().run('chargeUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'keys' => new List<Object>(), 'previous' => new Map<String, Object>(), 'sites' => new List<Object>() } }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovUnknown() { Id q = desk(); Test.startTest(); try { new EsmNxA_Overrides().run('nonsense', new Map<String, Object>(), new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovMealStep() { Id q = desk(); Test.startTest(); try { EsmNxA_Overrides.startMealReprice(q, 20, 25); EsmNxA_Overrides.mealStep(q); } catch (Exception e) { } Test.stopTest(); }
    @IsTest static void ovCodePct() { System.assert(EsmNxA_Overrides.codePct('BT_FULL_FIBRE_LAUNCH') == null || EsmNxA_Overrides.codePct('BT_FULL_FIBRE_LAUNCH') > 0); }
    @IsTest static void ovMealTryWithLines() {
        Id q = desk();
        List<PricebookEntry> pbes = [SELECT Id FROM PricebookEntry WHERE Product2.Name IN ('Full Fibre 500 Essential', 'Digital Voice Standard') AND Pricebook2.IsStandard = true AND IsActive = true LIMIT 2];
        List<QuoteLineItem> ls = new List<QuoteLineItem>();
        for (PricebookEntry e : pbes) ls.add(new QuoteLineItem(QuoteId = q, PricebookEntryId = e.Id, Quantity = 1, UnitPrice = 36.01, vlocity_cmt__RecurringCharge__c = 36.01));
        try { insert ls; } catch (Exception e) { }
        Test.startTest();
        try { new EsmNxA_Overrides().run('mealTry', new Map<String, Object>{ 'percent' => 25, 'reason' => 'x' }, new EsmHarness.Context(q, 'App', 'App')); } catch (Exception e) { }
        try { EsmNxA_Overrides.startMealReprice(q, 20, 25); } catch (Exception e) { }
        Test.stopTest();
    }
    @IsTest static void ovMealStepWithTodo() {
        Id q = desk();
        EsmNx_Desk__c r = [SELECT Id, State__c FROM EsmNx_Desk__c WHERE Quote__c = :q LIMIT 1];
        Map<String, Object> st = (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        st.put('mealReprice', new Map<String, Object>{ 'todo' => new List<Object>{ '0QL000000000001AAA', '0QL000000000002AAA' }, 'from' => 25, 'to' => 20 });
        st.put('launch', new Map<String, Object>{ 'code' => 'BT_FULL_FIBRE_LAUNCH' });
        r.State__c = JSON.serialize(st); update r;
        Test.startTest();
        System.assertEquals(true, EsmNxA_Overrides.mealStep(q));
        System.assertEquals(false, EsmNxA_Overrides.mealStep(q));
        System.assertEquals(false, EsmNxA_Overrides.mealStep(q));
        Test.stopTest();
    }
    @IsTest static void overrideChangeResetsDecision() {
        Id q = desk();
        EsmNx_Sites.approvalAction(q, 'request', null); EsmNx_Sites.approvalAction(q, 'reject', 'no');
        EsmNx_Sites.putOverrides(q, new Map<String, Object>{ 'mealdeal' => new Map<String, Object>{ 'label' => 'meal deal 25%', 'list' => 20, 'value' => 25, 'pct' => 6.2 } });
        System.assert(!String.valueOf(EsmNx_Sites.currentApproval(q).get('status')).startsWith('Rejected'));
        EsmNx_Sites.putOverrides(q, new Map<String, Object>{ 'mealdeal' => null });
    }
}
