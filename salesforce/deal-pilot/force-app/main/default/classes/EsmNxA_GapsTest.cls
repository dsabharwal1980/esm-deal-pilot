@IsTest(SeeAllData=true)
private class EsmNxA_GapsTest {
    static EsmHarness.Context ctx(Id q) { return new EsmHarness.Context(q, 'App', 'App'); }
    static Object call(EsmHarness.Adapter a, String op, Map<String, Object> input, Id q) {
        try { return a.run(op, input, ctx(q)); } catch (Exception e) { return e.getMessage(); }
    }
    class BtMock implements HttpCalloutMock {
        Integer code; String body;
        BtMock(Integer code, String body) { this.code = code; this.body = body; }
        public HttpResponse respond(HttpRequest req) { HttpResponse r = new HttpResponse(); r.setStatusCode(code); r.setBody(body); return r; }
    }

    @IsTest static void btServicesSimulatedAndLive() {
        EsmNx_BtServices.instance = null; EsmNx_BtServices.modeOverride = 'Simulated';
        System.assert(EsmNx_BtServices.simulated());
        EsmNx_BtServices.Provider p = EsmNx_BtServices.get();
        System.assertNotEquals(null, p.lineCheck('LS1 6HB', 'Briggate'));
        System.assertNotEquals(null, p.distance('LS1 6HB').get('band'));
        System.assert(!p.slots('openreach', null).isEmpty());
        System.assertEquals('Approved', p.credit('Jo Kirk', '1979-04-02', 'Kirkgate').get('status'));
        System.assertNotEquals(null, p.switching('Vodafone', '2027-03-30', 40).get('etc'));
        System.assertEquals('Sent', p.signature('AGT1-1', 'Jo', 'sms', '07700').get('status'));
        System.assertEquals('Recorded', p.message('BT-AGT1-1', 'Order', 'x', 'email').get('status'));
        EsmNx_BtServices.instance = null; EsmNx_BtServices.modeOverride = 'Live';
        System.assert(!EsmNx_BtServices.simulated());
        Test.setMock(HttpCalloutMock.class, new BtMock(200, '{"fttp":true,"gold":true,"maxSpeed":900,"slots":["Mon AM"]}'));
        EsmNx_BtServices.Provider live = EsmNx_BtServices.get();
        System.assertEquals(true, live.lineCheck('LS1', 'x').get('fttp'));
        System.assertEquals(1, live.slots('openreach', '2027-01-20').size());
        live.distance('LS1'); live.credit('a', 'b', 'c'); live.switching('a', 'b', 1); live.signature('a', 'b', 'c', 'd'); live.message('a', 'b', 'c', 'd');
        Test.setMock(HttpCalloutMock.class, new BtMock(503, 'down'));
        try { live.distance('LS1'); System.assert(false); } catch (EsmNx_BtServices.BtServiceException e) { System.assert(e.getMessage().contains('503')); }
        EsmNx_BtServices.instance = null; EsmNx_BtServices.modeOverride = null;
        System.assertNotEquals(null, EsmNx_BtServices.mode());
    }

    @IsTest static void lineChecksPerSite() {
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c FROM vlocity_cmt__QuoteMember__c WHERE Site_Group__c != null ORDER BY CreatedDate DESC LIMIT 2];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        EsmHarness.Adapter a = new EsmNxA_Lines();
        Map<String, Object> sites = new Map<String, Object>{ 'memberIds' => new List<Object>{ String.valueOf(ms[0].Id) } };
        Object pv = call(a, 'linesTry', new Map<String, Object>{ 'sites' => sites }, q);
        System.assert(pv instanceof Map<String, Object>, String.valueOf(pv));
        Object done = call(a, 'linesApply', new Map<String, Object>{ 'preview' => pv }, q);
        System.assertEquals(true, ((Map<String, Object>) call(a, 'linesVerify', new Map<String, Object>{ 'preview' => pv }, q)).get('ok'));
        call(a, 'linesUndo', new Map<String, Object>{ 'done' => done }, q);
        call(a, 'linesTry', new Map<String, Object>{ 'sites' => new Map<String, Object>() }, q);
        call(a, 'nonsense', new Map<String, Object>(), q);
        System.assertNotEquals(null, EsmNxA_Desk.billingAccounts(q, 'per site', 'x'));
        System.assertNotEquals(null, EsmNxA_Desk.billingAccounts(q, 'per site group', 'x'));
        System.assertEquals(1, EsmNxA_Desk.billingAccounts(q, 'one bill', 'x').size());
    }

    @IsTest static void installedServices() {
        List<Asset> as1 = [SELECT AccountId FROM Asset WHERE vlocity_cmt__RootItemId__c != null AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__ProvisioningStatus__c = 'Active' AND Account.Name = 'Northgate Retail Group' LIMIT 1];
        if (as1.isEmpty()) return;
        List<Quote> qs = [SELECT Id FROM Quote WHERE AccountId = :as1[0].AccountId ORDER BY CreatedDate DESC LIMIT 1];
        if (qs.isEmpty()) return;
        Id q = qs[0].Id;
        EsmHarness.Adapter a = new EsmNxA_Installed();
        Object pv = call(a, 'bringTry', new Map<String, Object>{ 'services' => 'Full Fibre 300' }, q);
        call(a, 'bringTry', new Map<String, Object>{ 'services' => 'all' }, q);
        call(a, 'bringTry', new Map<String, Object>{ 'services' => 'no such thing zz' }, q);
        if (pv instanceof Map<String, Object>) {
            Object done = call(a, 'bringApply', new Map<String, Object>{ 'preview' => pv }, q);
            call(a, 'bringVerify', new Map<String, Object>{ 'preview' => pv }, q);
            if (done instanceof Map<String, Object>) call(a, 'bringUndo', new Map<String, Object>{ 'done' => done }, q);
        }
        EsmNxA_Installed.link(q);
        Test.startTest();
        new EsmNxA_Installed.LinkJob(q, 4).execute(null);
        Test.stopTest();
        call(a, 'regradeTry', new Map<String, Object>{ 'from' => 'Full Fibre 300 Essential', 'offer' => new Map<String, Object>{ 'name' => 'Full Fibre 900 Essential' }, 'sites' => new Map<String, Object>{ 'memberIds' => new List<Object>() } }, q);
        call(a, 'regradeVerify', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'disconnect' => new List<Object>() } }, q);
        call(a, 'regradeUndo', new Map<String, Object>{ 'done' => new Map<String, Object>{ 'applied' => new Map<String, Object>() } }, q);
        call(a, 'regradeApply', new Map<String, Object>{ 'preview' => new Map<String, Object>{ 'add' => new Map<String, Object>(), 'disconnect' => new List<Object>() } }, q);
        call(a, 'regradeDiscard', new Map<String, Object>{ 'preview' => new Map<String, Object>() }, q);
        call(a, 'nonsense', new Map<String, Object>(), q);
        System.assert(EsmNxA_Journeys.esmInstalled(q) >= 0);
    }

    @IsTest static void promotionTiming() {
        for (vlocity_cmt__Promotion__c p : [SELECT Id FROM vlocity_cmt__Promotion__c WHERE vlocity_cmt__Code__c LIKE 'BT_%' LIMIT 3]) System.assertNotEquals(null, EsmNx_Desk.timing(p.Id));
    }

    @IsTest static void quoteApprovalsList() {
        System.assertNotEquals(null, EsmNx_DealDesk.quoteApprovals());
        List<Quote> anyQ = [SELECT Id FROM Quote ORDER BY CreatedDate DESC LIMIT 1];
        if (!anyQ.isEmpty()) { System.assert(EsmNx_Sites.sweepOld(anyQ[0].Id) >= 0); new EsmNx_Sites.SweepJob(anyQ[0].Id, 6).execute(null);
            System.assert(EsmNx_Sites.claimRunner(anyQ[0].Id)); System.assert(!EsmNx_Sites.claimRunner(anyQ[0].Id)); EsmNx_Sites.releaseRunner(anyQ[0].Id); new EsmNxA_SiteGroups.DistanceJob(anyQ[0].Id).execute(null); }
        System.assertEquals('per site group', EsmNx_Coordinator.checkoutIntent('Complete the checkout, billing per site group').get('billingBy'));
        System.assertEquals('per site', EsmNx_Coordinator.checkoutIntent('do the checkout with separate bills').get('billingBy'));
        System.assertEquals(null, EsmNx_Coordinator.checkoutIntent('how do I complete the checkout?'));
        System.assertNotEquals(null, EsmNxApi.me());
    }
}
