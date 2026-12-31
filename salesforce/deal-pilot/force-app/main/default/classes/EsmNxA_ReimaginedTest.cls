@IsTest(SeeAllData=true)
private class EsmNxA_ReimaginedTest {
    static EsmHarness.Context ctx(Id q) { return new EsmHarness.Context(q, 'App', 'App'); }
    static Object call(EsmHarness.Adapter a, String op, Map<String, Object> input, Id q) {
        try { return a.run(op, input, ctx(q)); } catch (Exception e) { return e.getMessage(); }
    }

    @IsTest static void deskOffersAndQuestions() {
        List<EsmNx_Desk.Offer> cat = EsmNx_Desk.catalogue(new Map<String, Object>{ 'fttp' => true, 'gold' => true, 'sogea' => true, 'maxSpeed' => 1600 });
        EsmNx_Desk.Offer o = EsmNxA_Desk.bestOffer('Full Fibre 500 Essential', 'Broadband', cat);
        if (!cat.isEmpty()) System.assertNotEquals(null, o);
        System.assertEquals(null, EsmNxA_Desk.bestOffer('', 'Broadband', cat));
        System.assertEquals('2027-01-20', EsmNxA_Desk.isoDate('20 January 2027'));
        System.assertEquals('2027-01-20', EsmNxA_Desk.isoDate('20/01/2027'));
        System.assertEquals('2027-01-20', EsmNxA_Desk.isoDate('2027-01-20'));
        System.assertEquals('2027-01-20', EsmNxA_Desk.isoDate('January 20, 2027'));
        System.assertEquals(null, EsmNxA_Desk.isoDate('soon'));
        System.assertEquals('combinable', EsmNxA_Desk.dealVariant('the combinable meal deal'));
        System.assertEquals('exclusive', EsmNxA_Desk.dealVariant('the meal deal that cannot be combined'));
        System.assertEquals('exclusive', EsmNxA_Desk.dealVariant('exclusive'));
        List<Object> sl = new List<Object>{ 'Wed 20 Jan 2027 AM', 'Thu 21 Jan 2027 PM' };
        System.assertEquals('Wed 20 Jan 2027 AM', EsmNxA_Desk.pickSlot('first', sl));
        System.assertEquals('Thu 21 Jan 2027 PM', EsmNxA_Desk.pickSlot('Thursday PM', sl));
        System.assertEquals('Wed 20 Jan 2027 AM', EsmNxA_Desk.pickSlot(null, sl));
        System.assertEquals(null, EsmNxA_Desk.bestOffer('zzz', 'Digital Voice', cat));
        List<vlocity_cmt__QuoteMember__c> one = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__r.Name LIKE 'Kirkgate Bakery%' AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (one.isEmpty()) return;
        Id q = one[0].vlocity_cmt__QuoteId__c;
        EsmHarness.Adapter a = new EsmNxA_Desk();
        Test.startTest();
        call(a, 'check', new Map<String, Object>(), q);
        call(a, 'check', new Map<String, Object>{ 'broadband' => 'nonsense words', 'voice' => 'nothing', 'addons' => 'unicorn' }, q);
        Object c = call(a, 'check', new Map<String, Object>{ 'broadband' => 'Full Fibre 500 Essential', 'voice' => 'Digital Voice Standard', 'addons' => 'static IP', 'users' => 3, 'employees' => 6, 'activationDate' => '2027-01-20' }, q);
        call(a, 'check', new Map<String, Object>{ 'broadband' => 'Full Fibre 500 Essential', 'employees' => 4 }, q);
        call(a, 'signer', new Map<String, Object>(), q);
        call(a, 'signer', new Map<String, Object>{ 'signer' => 'Jo', 'channel' => 'sms' }, q);
        call(a, 'contractPreview', new Map<String, Object>{ 'signer' => new Map<String, Object>{ 'name' => 'Jo', 'channel' => 'sms', 'phone' => '07700' } }, q);
        call(a, 'signPreview', new Map<String, Object>(), q);
        Test.stopTest();
    }
    @IsTest static void deskOffersAndQuestions2() {
        List<vlocity_cmt__QuoteMember__c> one = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__r.Name LIKE 'Kirkgate Bakery%' AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (one.isEmpty()) return;
        Id q = one[0].vlocity_cmt__QuoteId__c;
        EsmHarness.Adapter a = new EsmNxA_Desk();
        Test.startTest();
        call(a, 'checkoutCheck', new Map<String, Object>(), q);
        call(a, 'checkoutCheck', new Map<String, Object>{ 'director' => 'Jo Kirk', 'directorDob' => '1980-01-01' }, q);
        call(a, 'checkoutPreview', new Map<String, Object>{ 'checked' => new Map<String, Object>{ 'config' => new Map<String, Object>{ 'siteContact' => 'Jo', 'numberChoice' => 'New number', 'areaCode' => '0113' }, 'voice' => true, 'slot' => 'Mon AM', 'payment' => 'Direct Debit', 'ddBy' => 'agent', 'billingAddress' => 'x', 'director' => 'Jo' } }, q);
        call(a, 'verifyBasket', new Map<String, Object>(), q);
        call(a, 'verifyContract', new Map<String, Object>(), q);
        call(a, 'verifySigned', new Map<String, Object>(), q);
        call(a, 'verifyCheckout', new Map<String, Object>(), q);
        Test.stopTest();
    }
    @IsTest static void deskOffersAndQuestions3() {
        List<vlocity_cmt__QuoteMember__c> one = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__r.Name LIKE 'Kirkgate Bakery%' AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (one.isEmpty()) return;
        Id q = one[0].vlocity_cmt__QuoteId__c;
        EsmHarness.Adapter a = new EsmNxA_Desk();
        Test.startTest();
        call(a, 'clearCheckout', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'previous' => new Map<String, Object>() } }, q);
        call(a, 'withdraw', new Map<String, Object>(), q);
        call(a, 'send', new Map<String, Object>{ 'signer' => new Map<String, Object>{ 'name' => 'Jo', 'channel' => 'email', 'email' => 'a@b.c' } }, q);
        call(a, 'sign', new Map<String, Object>(), q);
        call(a, 'takeOff', new Map<String, Object>(), q);
        call(a, 'confirm', new Map<String, Object>(), q);
        call(a, 'nonsense', new Map<String, Object>(), q);
        Test.stopTest();
    }
    @IsTest static void deskDealPath() {
        List<vlocity_cmt__QuoteMember__c> one = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__r.Name LIKE 'Kirkgate Bakery%' AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (one.isEmpty()) return;
        Id q = one[0].vlocity_cmt__QuoteId__c;
        EsmNx_Journey.isDesk(q);
        Map<String, Object> j = EsmNx_Journey.desk(q, EsmNx_Journey.facts(q));
        System.assertEquals('desk', j.get('type'));
        System.assert(((List<Object>) j.get('steps')).size() >= 5);   // variants add steps (existing services, switching, working line)
        EsmNx_Journey.path(q, null);
    }
    @IsTest static void deskCheckoutApply() {
        List<vlocity_cmt__QuoteMember__c> one = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__r.Name LIKE 'Kirkgate Bakery%' AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (one.isEmpty()) return;
        Test.startTest();
        call(new EsmNxA_Desk(), 'checkout', new Map<String, Object>{ 'checked' => new Map<String, Object>{ 'config' => new Map<String, Object>{ 'siteContact' => 'Jo' }, 'billingAddress' => 'x', 'payment' => 'Direct Debit', 'ddBy' => 'customer', 'director' => 'Jo', 'dob' => '1980-01-01', 'slot' => 'Mon AM' } }, one[0].vlocity_cmt__QuoteId__c);
        Test.stopTest();
    }
    @IsTest static void deskBasketBuild() {
        List<vlocity_cmt__QuoteMember__c> one = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__r.Name LIKE 'Kirkgate Bakery%SoGEA%' AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (one.isEmpty()) return;
        Id q = one[0].vlocity_cmt__QuoteId__c;
        EsmHarness.Adapter a = new EsmNxA_Desk();
        Id sf = [SELECT Id FROM Product2 WHERE Name = 'Standard Fibre 76 Essential' LIMIT 1].Id, dv = [SELECT Id FROM Product2 WHERE Name = 'Digital Voice Standard' LIMIT 1].Id;
        Test.startTest();
        call(a, 'basket', new Map<String, Object>{ 'checked' => new Map<String, Object>{ 'siteId' => one[0].Id, 'employees' => 4, 'crd' => '2027-01-20', 'variant' => 'combinable',
            'broadband' => new Map<String, Object>{ 'id' => sf }, 'voice' => new Map<String, Object>{ 'id' => dv }, 'addons' => new List<Object>(), 'users' => 2 } }, q);
        System.assertNotEquals(null, EsmNxA_Desk.preview(q));
        EsmNxA_Desk.building(q);
        call(a, 'confirm', new Map<String, Object>(), q);
        try { EsmNxA_Desk.finishRun(q); } catch (Exception e) { }
        try { new EsmNxA_Desk.BuildJob(q).execute(null); } catch (Exception e) { }
        call(a, 'discardBasket', new Map<String, Object>(), q);
        Test.stopTest();
    }
    @IsTest static void prefillFromRecords() {
        Account a = new Account(Name = 'Prefill Test Ltd'); insert a;
        Contact c = new Contact(LastName = 'Kirk', FirstName = 'Jo', AccountId = a.Id, Phone = '0113 000 0000', Birthdate = Date.newInstance(1979, 4, 2)); insert c;
        List<Quote> qs = [SELECT Id FROM Quote WHERE Name LIKE 'Kirkgate Bakery%' LIMIT 1];
        if (qs.isEmpty()) return;
        Quote q = qs[0]; Id was = [SELECT AccountId FROM Quote WHERE Id = :q.Id].AccountId;
        try { update new Quote(Id = q.Id, ContactId = c.Id); } catch (Exception e) { }
        Map<String, Object> plan = new Map<String, Object>();
        List<String> f = EsmNxA_SiteGroups.prefill(q.Id, plan);
        System.assertNotEquals(null, f);
        Map<String, Object> plan2 = new Map<String, Object>{ 'siteContact' => 'Ann' };
        EsmNxA_SiteGroups.prefill(q.Id, plan2);
        System.assertEquals('to confirm with the site', plan2.get('installLocation'));
        EsmNxA_Desk.birthdate(q.Id, 'Jo Kirk', String.valueOf(c.Id));
        EsmNxA_Desk.birthdate(q.Id, 'Nobody', null);
    }
    @IsTest static void nextSteps() {
        Map<String, Object> a = EsmNx_NextStep.action('Check_Site_Distance', new Map<String, Object>{ 'sites' => 'the Warehouse group', 'empty' => '' });
        System.assertNotEquals(null, a);
        System.assert(String.valueOf(a.get('ask')).endsWith('the Warehouse group'));
        System.assertEquals('Check_Site_Distance', ((Map<String, Object>) a.get('prepare')).get('capability'));
        System.assertEquals(null, EsmNx_NextStep.action('Not_A_Capability', new Map<String, Object>()));
        System.assertEquals(null, EsmNx_NextStep.said(null));
        System.assertEquals('x', EsmNx_NextStep.hint('x').get('placeholder'));
        Map<String, Object> st = EsmNx_NextStep.onStep(new Map<String, Object>(), a);
        System.assertNotEquals(null, st.get('prepare'));
        EsmNx_Journey.Facts f = new EsmNx_Journey.Facts();
        for (String k : EsmNx_Journey.KEYS) { EsmNx_Journey.nextFor(k, f, 'small'); EsmNx_Journey.nextFor(k, f, 'mobile'); }
        Map<String, Object> j = EsmNx_Journey.exact(EsmNx_Journey.build(f, 'small', 'small'));
        System.assertNotEquals(null, j.get('steps'));
        List<Object> gs = new List<Object>{ new Map<String, Object>{ 'name' => 'Store', 'sites' => 4, 'products' => new List<Object>{ new Map<String, Object>{ 'name' => 'Y', 'sites' => 1 }, new Map<String, Object>{ 'name' => 'X', 'sites' => 3 } } } };
        System.assertEquals('X', EsmNx_Journey.commonOffer(gs, 'Store'));
        System.assertEquals(null, EsmNx_Journey.commonOffer(gs, null));
        System.assert(!EsmNx_Sites.isDistancePriced(null));
        EsmNx_Sites.isDistancePriced('BT Net Managed');
    }
    @IsTest static void historySaysWhatChanged() {
        List<ESM_Harness_Run__c> rs = [SELECT Quote__c FROM ESM_Harness_Run__c WHERE Quote__c != null AND Request_Text__c != null ORDER BY CreatedDate DESC LIMIT 1];
        if (rs.isEmpty()) return;
        Map<String, Object> h = EsmHA_Quote.history(rs[0].Quote__c, 5);
        for (Object o : (List<Object>) h.get('rows')) System.assert(!String.valueOf(((Map<String, Object>) o).get('name')).startsWith('HR-'));
    }
    @IsTest static void multiSiteContractAndCheckout() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE Site_Group__c != null AND vlocity_cmt__QuoteId__r.Status != 'Denied' ORDER BY CreatedDate DESC LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        System.assert(EsmNx_Desk.isMulti(q));
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        System.assertEquals(null, EsmNx_Desk.scope(q, s));
        Map<String, Object> all = EsmNx_Desk.lines(q, null);
        List<Object> sum = EsmNx_Desk.siteSummary(q, all);
        System.assertNotEquals(null, sum);
        System.assertNotEquals(null, EsmNx_Desk.multiBlockers(s, all));
        EsmNx_Desk.submitBlockers(q);
        EsmHarness.Adapter a = new EsmNxA_Desk();
        Test.startTest();
        Object pv = call(a, 'contractPreview', new Map<String, Object>{ 'signer' => new Map<String, Object>{ 'name' => 'Sam Patel', 'channel' => 'email', 'email' => 'sam@example.com' } }, q);
        call(a, 'send', new Map<String, Object>{ 'signer' => new Map<String, Object>{ 'name' => 'Sam Patel', 'channel' => 'email', 'email' => 'sam@example.com' } }, q);
        call(a, 'signPreview', new Map<String, Object>(), q);
        call(a, 'sign', new Map<String, Object>(), q);
        Object chk = call(a, 'checkoutCheck', new Map<String, Object>{ 'director' => 'Sam Patel', 'directorDob' => '1980-01-01', 'billingAddress' => '1 Briggate, Leeds LS1 6HB' }, q);
        if (chk instanceof Map<String, Object>) {
            call(a, 'checkoutPreview', new Map<String, Object>{ 'checked' => chk }, q);
            call(a, 'checkout', new Map<String, Object>{ 'checked' => chk }, q);
        }
        Test.stopTest();
    }
    @IsTest static void referencesAndMessages() {
        System.assertEquals('BT-AGT1-1-07', EsmNx_References.subRef('BT-AGT1-1', 7, 9));
        System.assertEquals('BT-AGT1-1-007', EsmNx_References.subRef('BT-AGT1-1', 7, 120));
        System.assert(EsmNx_References.find('x').isEmpty());
        EsmNx_References.find('AGT00002634-1');
        EsmNx_References.find('BT-AGT00002634-1-02');
        System.assertNotEquals(null, EsmNx_Journey.approvalNext('Needs Sales Manager approval'));
        System.assertEquals(null, ((Map<String, Object>) EsmNx_Journey.approvalNext('Submitted to Sales Manager')).get('prepare'));
        System.assertNotEquals(null, EsmNx_Journey.approvalNext('Rejected by Sales Manager'));
        System.assertEquals(null, EsmNx_Journey.approvalNext('Approved by Sales Manager'));
        System.assertEquals('approve', EsmNx_Coordinator.approvalDecision('Approve the quote: strategic customer').get('decision'));
        System.assertEquals('strategic customer', EsmNx_Coordinator.approvalDecision('Approve the quote: strategic customer').get('note'));
        System.assertEquals('reject', EsmNx_Coordinator.approvalDecision('reject the quote: the discount is too deep').get('decision'));
        System.assertEquals(null, EsmNx_Coordinator.approvalDecision('Request approval for this quote'));
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE Site_Group__c != null ORDER BY CreatedDate DESC LIMIT 1];
        if (ms.isEmpty()) return;
        Map<String, Object> st = new Map<String, Object>{ 'masterRef' => 'BT-AGTTEST-1' };
        EsmNx_References.onSent(ms[0].vlocity_cmt__QuoteId__c, 'BT-AGTTEST-1');
        EsmNx_References.onSigned(ms[0].vlocity_cmt__QuoteId__c, st);
        EsmNx_References.siteMessage(ms[0].vlocity_cmt__QuoteId__c, new List<String>{ ms[0].Id }, 'Date booked', 'test');
    }
    @IsTest static void journeyVariants() {
        System.assertEquals('fttp-working', EsmNx_Desk.defaultScenario('BD1 1AA'));
        System.assertNotEquals(null, EsmNx_Desk.simulate('fttp-working').get('workingLine'));
        System.assertNotEquals(null, EsmNx_Desk.simulate('sogea').get('workingLine'));
        List<vlocity_cmt__QuoteMember__c> one = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__r.Name LIKE 'Kirkgate Bakery%' AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (one.isEmpty()) return;
        Id q = one[0].vlocity_cmt__QuoteId__c;
        EsmHarness.Adapter a = new EsmNxA_Journeys();
        Object qn = call(a, 'winbackTry', new Map<String, Object>(), q);
        System.assert(qn instanceof Map<String, Object> && ((Map<String, Object>) qn).containsKey('questions'));
        Object wb = call(a, 'winbackTry', new Map<String, Object>{ 'provider' => 'Vodafone', 'contractEnd' => '30 March 2027', 'currentMonthly' => '£40' }, q);
        System.assert(wb instanceof Map<String, Object>);
        Object done = call(a, 'winbackApply', new Map<String, Object>{ 'preview' => wb }, q);
        System.assertEquals(true, ((Map<String, Object>) call(a, 'winbackVerify', new Map<String, Object>(), q)).get('ok'));
        call(a, 'winbackUndo', new Map<String, Object>{ 'done' => done }, q);
        // a working line on the site
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> st = EsmNx_Desk.st(r);
        st.put('siteId', String.valueOf(one[0].Id));
        Map<String, Object> qual = EsmNx.mapOf(st.get('qual')); qual.put(String.valueOf(one[0].Id), EsmNx_Desk.simulate('fttp-working')); st.put('qual', qual);
        EsmNx_Desk.save(r, st);
        Object tk = call(a, 'takeoverTry', new Map<String, Object>(), q);
        System.assert(tk instanceof Map<String, Object>);
        Object td = call(a, 'takeoverApply', new Map<String, Object>{ 'preview' => tk }, q);
        call(a, 'takeoverVerify', new Map<String, Object>(), q);
        EsmNx_Desk.view(q);
        EsmNx_Journey.desk(q, EsmNx_Journey.facts(q));
        call(a, 'takeoverUndo', new Map<String, Object>{ 'done' => td }, q);
        call(a, 'nonsense', new Map<String, Object>(), q);
        System.assert(EsmNxA_Journeys.installed(q) >= 0);
    }
    @IsTest static void planColumns() {
        Map<String, String> c = EsmNx_Planning.columns(new List<Object>{ new Map<String, Object>{ 'Site' => 'Leeds', 'Postcode' => 'LS1 6HB', 'Set-up' => 'Managed', 'What they need' => 'BT Net Managed' } });
        System.assertEquals('What they need', c.get('service'));
        System.assertEquals('Set-up', c.get('group'));
        System.assert(EsmNx_Planning.distancePriced('BT Net Managed'));
        System.assert(!EsmNx_Planning.distancePriced('Digital Voice Standard'));
        System.assert(EsmNx_Coordinator.waitsForEsm(new ESM_Harness_Run__c(Message__c = 'ESM is still processing a background job on this quote; try again in a few minutes.')));
        System.assert(!EsmNx_Coordinator.waitsForEsm(new ESM_Harness_Run__c(Message__c = 'Not allowed')));
    }
    @IsTest static void multiSitePath() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE Site_Group__c != null LIMIT 1];
        if (ms.isEmpty()) return;
        Map<String, Object> j = EsmNx_Journey.multiSite(ms[0].vlocity_cmt__QuoteId__c, EsmNx_Journey.facts(ms[0].vlocity_cmt__QuoteId__c));
        System.assertEquals('multisite', j.get('type'));
        Integer nSteps = ((List<Object>) j.get('steps')).size(); System.assert(nSteps == 9 || nSteps == 10, 'steps ' + nSteps);   // 10 with Existing services
    }
    @IsTest static void overridesAndApproval() {
        System.assertEquals(0, EsmNx_Sites.levelFor(4)); System.assertEquals(1, EsmNx_Sites.levelFor(8)); System.assertEquals(2, EsmNx_Sites.levelFor(15)); System.assertEquals(3, EsmNx_Sites.levelFor(30));
        System.assert(EsmNx_Sites.isApproved('Approved by Sales Manager')); System.assert(!EsmNx_Sites.isApproved('Needs Commercial approval'));
        System.assertEquals(20.0, EsmNxA_Overrides.reduction(25, 20)); System.assertEquals(0, EsmNxA_Overrides.reduction(25, 30));
        System.assertEquals('ecc', EsmNxA_Overrides.chargeKind('excess construction')); System.assertEquals('dist', EsmNxA_Overrides.chargeKind('distance'));
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE Site_Group__c != null LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c; EsmHarness.Adapter a = new EsmNxA_Overrides();
        Map<String, Object> sites = new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) } };
        Test.startTest();
        Object pv = call(a, 'chargeTry', new Map<String, Object>{ 'sites' => sites, 'charge' => 'distance', 'amount' => 5, 'reason' => 'test' }, q);
        if (pv instanceof Map<String, Object>) { Object done = call(a, 'chargeApply', new Map<String, Object>{ 'preview' => pv }, q); if (done instanceof Map<String, Object>) { call(a, 'verifyOverrides', new Map<String, Object>{ 'done' => done }, q); call(a, 'chargeUndo', new Map<String, Object>{ 'done' => done }, q); } }
        call(a, 'chargeTry', new Map<String, Object>{ 'sites' => sites, 'charge' => 'construction', 'amount' => 100 }, q);
        call(a, 'mealTry', new Map<String, Object>{ 'percent' => 25 }, q);
        call(a, 'mealApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'percent' => 25, 'previousPct' => 20, 'catalogue' => 20, 'pct' => 6.3 } }, q);
        call(a, 'mealUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'percent' => 25, 'previousPct' => 20, 'previous' => new Map<String, Object>() } }, q);
        EsmNxA_Overrides.mealStep(q);
        Object ap = call(a, 'approvalTry', new Map<String, Object>(), q);
        if (ap instanceof Map<String, Object> && ((Map<String, Object>) ap).get('action') != null) { Object d = call(a, 'approvalApply', new Map<String, Object>{ 'preview' => ap }, q); call(a, 'approvalVerify', new Map<String, Object>(), q); if (d instanceof Map<String, Object>) call(a, 'approvalUndo', new Map<String, Object>{ 'done' => d }, q); }
        call(a, 'approvalTry', new Map<String, Object>{ 'decision' => 'approve' }, q);
        call(a, 'nonsense', new Map<String, Object>(), q);
        Test.stopTest();
    }
    @IsTest static void siteSharing() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location' AND Site_Group__c != null LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c; EsmHarness.Adapter a = new EsmNxA_SiteGroups();
        Map<String, Object> sites = new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) } };
        Product2 p = [SELECT Id, Name, ProductCode FROM Product2 WHERE Name = 'BT Net Managed' LIMIT 1];
        Test.startTest();
        Map<String, Object> off = new Map<String, Object>{ 'id' => p.Id, 'name' => 'BT Net 100M', 'code' => p.ProductCode };
        System.assertEquals('shared', EsmNxA_SiteGroups.linesChoice(q, 'one shared line', off, sites).get('mode'));
        System.assertEquals('per site', EsmNxA_SiteGroups.linesChoice(q, 'one line per site', off, sites).get('mode'));
        EsmNxA_SiteGroups.linesChoice(q, null, off, new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id), String.valueOf(ms[0].Id) } });
        call(a, 'eachSite', new Map<String, Object>{ 'offer' => off, 'sites' => sites, 'lines' => new Map<String, Object>{ 'mode' => 'shared' } }, q);
        call(a, 'eachSiteVerify', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'shared' => true, 'productId' => p.Id } }, q);
        call(a, 'eachSiteRemove', new Map<String, Object>{ 'applied' => new Map<String, Object>{ 'shared' => true, 'lineIds' => new List<Object>(), 'createdGroup' => false } }, q);
        call(a, 'shareTry', new Map<String, Object>{ 'to' => 'shared', 'offer' => off, 'sites' => sites }, q);
        call(a, 'shareTry', new Map<String, Object>{ 'to' => 'per site', 'offer' => off, 'sites' => sites }, q);
        call(a, 'shareVerify', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'to' => 'shared', 'productId' => p.Id, 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) } } }, q);
        call(a, 'shareUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'to' => 'shared', 'productId' => p.Id, 'groupLines' => new List<Object>() } }, q);
        Test.stopTest();
    }
    @IsTest static void siteGroupsMore() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c, Site_Group__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location' AND Site_Group__c != null LIMIT 2];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c; EsmHarness.Adapter a = new EsmNxA_SiteGroups();
        Product2 p = [SELECT Id, Name, ProductCode FROM Product2 WHERE Name = 'BT Net Managed' LIMIT 1];
        String m0 = String.valueOf(ms[0].Id);
        Test.startTest();
        EsmNxA_SiteGroups.siteGroupSites(q, ms[0].Site_Group__c);
        EsmNxA_SiteGroups.siteGroupSites(q, 'the ' + ms[0].Site_Group__c + ' group');
        EsmNxA_SiteGroups.siteGroupSites(q, 'every site in ' + ms[0].Site_Group__c);
        EsmNxA_SiteGroups.siteGroupSites(q, ms[0].Site_Group__c + ', ' + ms[0].Site_Group__c);
        EsmNxA_SiteGroups.siteGroupSites(q, 'plan:a7zWs000000g9N3IAI:Store');
        call(a, 'findSites', new Map<String, Object>{ 'group' => ms[0].Site_Group__c }, q);
        call(a, 'findSites', new Map<String, Object>{ 'city' => 'Leeds' }, q);
        call(a, 'proposal', new Map<String, Object>{ 'by' => 'site group' }, q);
        call(a, 'sites', new Map<String, Object>{ 'sites' => ms[0].Site_Group__c }, q);
        call(a, 'eachSiteApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'shared' => true, 'memberIds' => new List<Object>{ m0 }, 'productId' => p.Id, 'groupName' => 'zz test group', 'cartId' => q } }, q);
        call(a, 'eachSiteRemove', new Map<String, Object>{ 'applied' => new Map<String, Object>{ 'shared' => true, 'lineIds' => new List<Object>(), 'createdGroup' => true, 'groupId' => 'a4eWs000000zzzzIAA' } }, q);
        call(a, 'shareApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'to' => 'shared', 'template' => m0, 'lineIds' => new List<Object>(), 'memberIds' => new List<Object>{ m0 }, 'productId' => p.Id, 'groupName' => 'zz test group' } }, q);
        call(a, 'shareApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'to' => 'per site', 'groupLine' => m0, 'groupId' => 'a4eWs000000zzzzIAA', 'memberIds' => new List<Object>{ m0 }, 'productId' => p.Id } }, q);
        call(a, 'shareUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'to' => 'per site', 'productId' => p.Id, 'siteLines' => new List<Object>{ m0 }, 'memberIds' => new List<Object>{ m0 } } }, q);
        call(a, 'shareVerify', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'to' => 'per site', 'productId' => p.Id, 'memberIds' => new List<Object>{ m0 } } }, q);
        call(a, 'createSites', new Map<String, Object>{ 'rows' => new List<Object>{ new Map<String, Object>{ 'site' => 'X', 'street' => '1 High Street', 'city' => 'Leeds', 'postcode' => 'LS1 1AA', 'group' => 'Store' } } }, q);
        call(a, 'verifySites', new Map<String, Object>{ 'memberIds' => new List<Object>{ m0 }, 'expected' => 1 }, q);
        call(a, 'moveTry', new Map<String, Object>{ 'sites' => new Map<String, Object>{ 'memberIds' => new List<Object>{ m0 } }, 'group' => 'Brand new group' }, q);
        call(a, 'moveTry', new Map<String, Object>{ 'sites' => new Map<String, Object>{ 'memberIds' => new List<Object>{ m0 } }, 'group' => 'none' }, q);
        call(a, 'splitTry', new Map<String, Object>{ 'group' => ms[0].Site_Group__c, 'sites' => new Map<String, Object>{ 'memberIds' => new List<Object>{ m0 } }, 'name' => 'T2' }, q);
        call(a, 'split', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'memberIds' => new List<Object>{ m0 }, 'groupId' => ms[0].Site_Group__c, 'name' => 'T2' } }, q);
        call(a, 'move', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'memberIds' => new List<Object>{ m0 }, 'groupId' => ms[0].Site_Group__c, 'takeSetup' => false } }, q);
        Test.stopTest();
    }
    @IsTest static void lineFreeRuns() {
        ESM_Harness_Run__c r = new ESM_Harness_Run__c(Status__c = 'Previewed', Capability__c = 'Plan_Site_Installation', Preview__c = '{"vars":{"_quoteStamp":"x","a":1},"summary":{}}');
        EsmNx_Coordinator.lineFree(new List<ESM_Harness_Run__c>{ r });
        System.assert(!r.Preview__c.contains('_quoteStamp'));
        ESM_Harness_Run__c k = new ESM_Harness_Run__c(Status__c = 'Previewed', Capability__c = 'Build_Desk_Basket', Preview__c = '{"vars":{"_quoteStamp":"x"}}');
        EsmNx_Coordinator.lineFree(new List<ESM_Harness_Run__c>{ k });
        System.assert(k.Preview__c.contains('_quoteStamp'));
    }
    @IsTest static void siteGroups() {
        System.assertEquals('none', EsmNxA_SiteGroups.shown(new List<String>()));
        System.assert(EsmNxA_SiteGroups.shown(new List<String>{ 'a', 'b', 'c', 'd', 'e' }).contains('2 more'));
        System.assertEquals('Retail Park', EsmNxA_SiteGroups.namePhrase('the Retail Park stores'));
        System.assertEquals('Flagships', EsmNxA_SiteGroups.newGroupName('a new group called Flagships'));
        System.assertEquals('Flagships', EsmNxA_SiteGroups.newGroupName('the Flagships group'));
        System.assertEquals('Outlet', EsmNxA_SiteGroups.namePhrase('sites with Outlet in their name'));
        System.assertEquals(null, EsmNxA_SiteGroups.namePhrase('the sites'));
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c, vlocity_cmt__QuoteGroupId__c, vlocity_cmt__QuoteGroupId__r.Name FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c != null AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        Map<String, Object> sites = new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) }, 'groupIds' => new List<Object>{ String.valueOf(ms[0].vlocity_cmt__QuoteGroupId__c) } };
        EsmHarness.Adapter a = new EsmNxA_SiteGroups();
        System.assert(EsmNxA_SiteGroups.memberIds(sites).size() >= 1);
        Product2 p = [SELECT Id, Name, ProductCode FROM Product2 WHERE Name = 'BT Net Managed' LIMIT 1];
        Test.startTest();
        call(a, 'eachSite', new Map<String, Object>{ 'offer' => new Map<String, Object>{ 'id' => p.Id, 'name' => p.Name, 'code' => p.ProductCode }, 'sites' => sites }, q);
        call(a, 'eachSite', new Map<String, Object>{ 'offer' => new Map<String, Object>{ 'id' => p.Id, 'name' => p.Name, 'code' => p.ProductCode }, 'sites' => new Map<String, Object>() }, q);
        call(a, 'eachSiteVerify', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) }, 'productId' => p.Id } }, q);
        call(a, 'eachSiteRemove', new Map<String, Object>{ 'applied' => new Map<String, Object>{ 'lineIds' => new List<Object>(), 'batch' => true, 'productId' => p.Id, 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) }, 'appliedAt' => System.now() } }, q);
        call(a, 'eachSiteDiscard', new Map<String, Object>{ 'preview' => new Map<String, Object>() }, q);
        Object mv = call(a, 'moveTry', new Map<String, Object>{ 'sites' => sites, 'group' => ms[0].vlocity_cmt__QuoteGroupId__r.Name, 'takeSetup' => true }, q);
        call(a, 'moveTry', new Map<String, Object>{ 'sites' => sites, 'group' => 'none' }, q);
        call(a, 'moveTry', new Map<String, Object>{ 'sites' => sites, 'group' => 'No such group zz' }, q);
        call(a, 'splitTry', new Map<String, Object>{ 'group' => ms[0].vlocity_cmt__QuoteGroupId__r.Name, 'sites' => new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) } }, 'name' => 'T' }, q);
        call(a, 'splitTry', new Map<String, Object>{ 'group' => 'zz none', 'sites' => sites }, q);
        call(a, 'verifyGroups', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) }, 'groupId' => String.valueOf(ms[0].vlocity_cmt__QuoteGroupId__c) } }, q);
        call(a, 'restore', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'previous' => new Map<String, Object>{ String.valueOf(ms[0].Id) => String.valueOf(ms[0].vlocity_cmt__QuoteGroupId__c) } } }, q);
        Object d = call(a, 'distanceTry', new Map<String, Object>{ 'sites' => sites }, q);
        if (d instanceof Map<String, Object>) { call(a, 'distanceApply', new Map<String, Object>{ 'preview' => d }, q); call(a, 'distanceUndo', new Map<String, Object>{ 'preview' => d }, q); }
        call(a, 'distanceVerify', new Map<String, Object>(), q);
        Test.stopTest();
    }
    @IsTest static void siteGroupsPlanning() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c, vlocity_cmt__QuoteGroupId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c != null AND vlocity_cmt__MemberType__c = 'Location' LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        Map<String, Object> sites = new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) }, 'groupIds' => new List<Object>{ String.valueOf(ms[0].vlocity_cmt__QuoteGroupId__c) } };
        EsmHarness.Adapter a = new EsmNxA_SiteGroups();
        Test.startTest();
        EsmNxA_SiteGroups.remaining(q);
        try { EsmNx_DistanceBatch b = new EsmNx_DistanceBatch(q, 1); b.start(null); b.execute(null, new List<Integer>{ 0 }); b.finish(null); } catch (Exception e) { }
        Object i = call(a, 'installTry', new Map<String, Object>{ 'sites' => sites, 'siteContact' => 'Ann', 'sitePhone' => '0113', 'installLocation' => 'Comms room', 'hazards' => 'None', 'dateType' => 'activation' }, q);
        if (i instanceof Map<String, Object>) { Object done = call(a, 'install', new Map<String, Object>{ 'preview' => i }, q); call(a, 'installVerify', new Map<String, Object>{ 'preview' => i }, q); if (done instanceof Map<String, Object>) call(a, 'installUndo', new Map<String, Object>{ 'done' => done }, q); }
        call(a, 'sites', new Map<String, Object>{ 'sites' => 'zz Retail Park zz stores' }, q);
        call(a, 'sites', new Map<String, Object>{ 'sites' => 'A, B and C' }, q);
        call(a, 'verifySites', new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) }, 'expected' => 1, 'group' => 'Store' }, q);
        call(a, 'createSites', new Map<String, Object>{ 'rows' => new List<Object>(), 'group' => 'Store' }, q);
        call(a, 'nonsense', new Map<String, Object>(), q);
        Test.stopTest();
    }
}
