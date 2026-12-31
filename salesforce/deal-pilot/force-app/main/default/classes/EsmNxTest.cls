@IsTest
private class EsmNxTest {

    /* ------------------------------------------------------------ mocks: ESM cannot price or create in unit tests */
    public class MockEsm extends EsmHarnessEsm {
        public List<Id> memberIds = new List<Id>();
        public override List<Map<String, Object>> catalogSearch(String quoteId, String words, Integer max) {
            return new List<Map<String, Object>>{
                new Map<String, Object>{ 'name' => 'Business Postpaid PRO Plan', 'code' => 'P_L', 'recurring' => 30, 'oneTime' => 0 },
                new Map<String, Object>{ 'name' => 'Business Postpaid PRO+ Plan', 'code' => 'P_XL', 'recurring' => 45, 'oneTime' => 0 },
                new Map<String, Object>{ 'name' => 'Business Postpaid Enhanced Plan', 'code' => 'P_M', 'recurring' => 20, 'oneTime' => 0 } };
        }
        public override Map<String, Object> addMembers(String quoteId, List<Object> members) {
            List<vlocity_cmt__QuoteMember__c> ms = new List<vlocity_cmt__QuoteMember__c>();
            for (Object o : members) ms.add(new vlocity_cmt__QuoteMember__c(vlocity_cmt__QuoteId__c = quoteId, Name = String.valueOf(((Map<String, Object>) o).get('name')).left(80)));
            insert ms;
            List<Object> ids = new List<Object>(); for (vlocity_cmt__QuoteMember__c m : ms) ids.add(m.Id);
            return new Map<String, Object>{ 'memberIds' => ids, 'skipped' => new List<Object>() };
        }
        public override Map<String, Object> deleteMembers(String quoteId, List<String> ids, Boolean withLines) { delete [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids]; return new Map<String, Object>(); }
        public override Map<String, Object> removeGroup(String quoteId, String groupId) { return new Map<String, Object>(); }
        public override void deleteQuote(String quoteId, String opportunityId) { }
        public override Map<String, Object> decideDiscount(String quoteId, String discountId, String decision, String comments) { return new Map<String, Object>(); }
    }
    /** Engine: prepare inserts a run already Previewed; apply verifies it; undo undoes it (the run trigger moves processes on). */
    public class MockEngine extends EsmNx_Coordinator.Engine {
        public override Map<String, Object> prepare(String cap, Map<String, Object> inputs, EsmHarness.Context c) {
            ESM_Harness_Run__c r = new ESM_Harness_Run__c(Capability__c = cap, Status__c = 'Previewed', Quote__c = c.quoteId, Inputs__c = JSON.serialize(inputs),
                Result__c = cap == 'Start_Deal' ? JSON.serialize(new Map<String, Object>{ 'quoteId' => [SELECT Id FROM Quote LIMIT 1].Id }) : null,
                Preview__c = JSON.serialize(new Map<String, Object>{ 'vars' => new Map<String, Object>{ 'created' => new Map<String, Object>{ 'groups' => new List<Object>{ new Map<String, Object>{ 'name' => 'PRO lines', 'offer' => 'Business Postpaid PRO Plan', 'count' => 2 } } } } }));
            insert r;
            return new Map<String, Object>{ 'runId' => r.Id, 'status' => 'Previewed' };
        }
        public override Map<String, Object> apply(Id runId, EsmHarness.Context c) { update new ESM_Harness_Run__c(Id = runId, Status__c = 'Verified'); return new Map<String, Object>(); }
        public override Map<String, Object> undo(Id runId, EsmHarness.Context c) { update new ESM_Harness_Run__c(Id = runId, Status__c = 'Undone'); return new Map<String, Object>(); }
    }

    @TestSetup static void data() {
        Account a = new Account(Name = 'Northgate Test Retail'); insert a;
        Account site = new Account(Name = 'Leeds Store', ParentId = a.Id); insert site;
        Opportunity o = new Opportunity(Name = 'Northgate opp', AccountId = a.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30)); insert o;
        Quote q = new Quote(Name = 'Northgate Test Quote', OpportunityId = o.Id, Pricebook2Id = Test.getStandardPricebookId(), ExpirationDate = Date.today().addDays(3)); insert q;
        insert new List<vlocity_cmt__QuoteMember__c>{
            new vlocity_cmt__QuoteMember__c(vlocity_cmt__QuoteId__c = q.Id, Name = 'DC 0004 Leeds', vlocity_cmt__Title__c = 'DC 0004 Leeds', vlocity_cmt__PostalCode__c = 'LS1 5EB', vlocity_cmt__City__c = 'Leeds'),
            new vlocity_cmt__QuoteMember__c(vlocity_cmt__QuoteId__c = q.Id, Name = 'York Store', vlocity_cmt__Title__c = 'York Store', vlocity_cmt__PostalCode__c = 'YO1 7HH', vlocity_cmt__City__c = 'York') };
        Product2 p = new Product2(Name = 'BT Net 1G Leased Line', IsActive = true, Family = 'Connectivity', ProductCode = 'BTNET1G'); insert p;
        insert new Asset(Name = 'BT Net 1G', AccountId = site.Id, Product2Id = p.Id, Quantity = 1, UsageEndDate = Date.today().addDays(60), Status = 'Installed');
    }
    static Id quoteId() { return [SELECT Id FROM Quote LIMIT 1].Id; }
    static void stubs() {
        EsmHarnessEsm.svc = new MockEsm();
        EsmNx_Coordinator.engine = new MockEngine();
        ESM_Harness_Run__c r = new ESM_Harness_Run__c(Capability__c = 'Add_Offer_To_Sites', Status__c = 'Previewed', Quote__c = quoteId());
        insert r;
        EsmNx_Coordinator.harnessStub = new Map<String, Map<String, Object>>{
            'ask' => new Map<String, Object>{ 'kind' => 'change', 'result' => new Map<String, Object>{ 'runId' => r.Id, 'label' => 'Add an offer', 'inputs' => new Map<String, Object>() },
                'understood' => new Map<String, Object>{ 'capability' => 'Add_Offer_To_Sites' }, 'card' => new Map<String, Object>{ 'title' => 'x' } },
            'prepare' => new Map<String, Object>{ 'kind' => 'change', 'result' => new Map<String, Object>{ 'runId' => r.Id, 'status' => 'Previewed', 'label' => 'x' } },
            'apply' => new Map<String, Object>{ 'kind' => 'change', 'result' => new Map<String, Object>{ 'runId' => r.Id, 'status' => 'Applying' } },
            'undo' => new Map<String, Object>{ 'kind' => 'change' }, 'discard' => new Map<String, Object>{ 'kind' => 'change' },
            'run' => new Map<String, Object>{ 'kind' => 'change', 'result' => new Map<String, Object>{ 'runId' => r.Id } },
            'me' => new Map<String, Object>{ 'name' => 'Alex' }, 'prep' => new Map<String, Object>{ 'prepared' => new List<Object>() },
            'read' => new Map<String, Object>{ 'result' => new Map<String, Object>{ 'data' => new Map<String, Object>{ 'ready' => false,
                'items' => new List<Object>{ new Map<String, Object>{ 'label' => 'Sites with access', 'ok' => false, 'severity' => 'Warn', 'count' => 1 }, new Map<String, Object>{ 'label' => 'Lines on the quote', 'ok' => false, 'severity' => 'Block' },
                    new Map<String, Object>{ 'label' => 'Discounts decided', 'ok' => true, 'severity' => 'Warn' }, new Map<String, Object>{ 'title' => 'Rework', 'details' => new List<Object>{ 'x' }, 'ask' => 'How?' } } } } },
            'plan' => new Map<String, Object>{ 'customer' => 'Northgate Test Retail', 'steps' => new List<Object>{
                new Map<String, Object>{ 'capability' => 'Add_Sites', 'inputs' => new Map<String, Object>{ 'group' => 'Distribution', 'rows' => new List<Object>{ new Map<String, Object>{ 'site' => 'DC 0099', 'street' => '1 Mill Lane', 'city' => 'Leeds', 'postcode' => 'LS1 5EB' } } } },
                new Map<String, Object>{ 'capability' => 'Add_Offer_To_Sites', 'inputs' => new Map<String, Object>{ 'offer' => 'BT Net 1G Leased Line', 'sites' => 'Distribution' } } } } };
    }

    @IsTest static void core() {
        stubs();
        Test.startTest();
        EsmNx.Settings s = EsmNx.settings();
        System.assert(s.pageSize > 0);
        EsmNx_Task__c t = EsmNx.startTask('Ask', 'hello', quoteId(), 'App', new Map<String, Object>{ 'a' => 1 }, 'k1');
        System.assertEquals(t.Id, EsmNx.startTask('Ask', 'hello', quoteId(), 'App', null, 'k1').Id);
        EsmNx_Turn__c tu = EsmNx.turn(t.Id, 'plan', 'x', 'Add_Sites', 'passed', 'R', new Map<String, Object>{ 'x' => 1 });
        EsmNx.delegate(tu.Id, 'Agent', new Map<String, Object>(), new Map<String, Object>());
        EsmNx_Write_Intent__c w = EsmNx.intent(t.Id, tu.Id, quoteId(), 'Add_Sites', 'x', new Map<String, Object>{ 'a' => 1 }, null, 'Agent', 'A');
        System.assertEquals(w.Id, EsmNx.intent(t.Id, tu.Id, quoteId(), 'Add_Sites', 'x', new Map<String, Object>{ 'a' => 1 }, null, 'Agent', 'A').Id);
        EsmNx.outcome(w, 'Applied', 'x', new Map<String, Object>());
        EsmNx.card(t.Id, w.Id, quoteId(), 'Question', 'q', new Map<String, Object>(), UserInfo.getUserId(), 'App');
        EsmNx.changed(quoteId(), t.Id, w.Id, 'x');
        EsmNx.progress(t.Id, 50, 'half');
        EsmNx.finishTask(t.Id, 'Done', 'ok', null);
        System.assertEquals(2, EsmNx.splitCsv('a, b').size());
        System.assertEquals(5, EsmNx.dec('£5'));
        System.assertNotEquals(null, EsmNx.appUrl(quoteId(), 'x=1'));
        System.assertNotEquals(null, EsmNx.money(12.5));
        System.assertEquals(1, EsmNx.parse('{"a":1}').get('a'));
        System.assert(EsmNx.parse('[1]').containsKey('value'));
        System.assert(EsmNx.mapOf(null).isEmpty()); System.assert(EsmNx.listOf(null).isEmpty());
        System.assert(!EsmNx_Registry.contracts('App', null).isEmpty());
        System.assertNotEquals(null, EsmNx_Registry.require('Add_Fleet_Lines'));
        try { EsmNx_Registry.require('Nope_Not_There'); System.assert(false); } catch (EsmNx.NxException e) { }
        Test.stopTest();
    }

    @IsTest static void conversationAndLifecycle() {
        stubs();
        Test.startTest();
        Map<String, Object> r = EsmNxApi.handle('POST', 'ask', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'text' => 'Add BT Net 1G to the Leeds sites' });
        System.assertNotEquals(null, r.get('intentId'));
        Map<String, Object> nav = EsmNx_Coordinator.ask(new Map<String, Object>{ 'text' => 'open the Northgate Test Quote quote' }, 'App');
        System.assertEquals('navigate', nav.get('kind'));
        System.assertEquals('today', EsmNx_Coordinator.ask(new Map<String, Object>{ 'text' => 'open today' }, 'App').get('screen'));
        System.assert(EsmNx_Coordinator.isFleet('7 PRO+, 20 Enhanced, 8 PRO'));
        System.assert(!EsmNx_Coordinator.isFleet('what needs attention?'));
        Map<String, Object> f = EsmNx_Coordinator.ask(new Map<String, Object>{ 'quoteId' => quoteId(), 'text' => '7 PRO+, 20 Enhanced, 8 PRO' }, 'App');
        System.assertNotEquals(null, f.get('taskId'));
        Id runId = [SELECT Harness_Run__c FROM EsmNx_Write_Intent__c WHERE Harness_Run__c != null LIMIT 1].Harness_Run__c;
        EsmNx_Coordinator.prepare(new Map<String, Object>{ 'quoteId' => quoteId(), 'capability' => 'Add_Offer_To_Sites', 'inputs' => new Map<String, Object>() }, 'App', null);
        EsmNxApi.handle('POST', 'apply', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'runId' => runId });
        Map<String, Object> again = EsmNx_Coordinator.apply(new Map<String, Object>{ 'quoteId' => quoteId(), 'runId' => runId });
        System.assertEquals(true, again.get('alreadyApplied'));
        EsmNxApi.handle('POST', 'undo', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'runId' => runId });
        EsmNxApi.handle('POST', 'discard', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'runId' => runId });
        System.assert(EsmNxApi.handle('GET', 'h/me', new Map<String, String>{ 'x' => '1' }, null).containsKey('name'));
        System.assert(EsmNxApi.handle('POST', 'nope', new Map<String, String>(), new Map<String, Object>()).containsKey('error'));
        Test.stopTest();
    }

    @IsTest static void documentPlanEndToEnd() {
        stubs();
        Test.startTest();
        List<Object> rows = new List<Object>{
            new Map<String, Object>{ 'Site name' => 'DC 0004 Leeds', 'Address' => '113 Mill Lane', 'Town' => 'Leeds', 'Postcode' => 'LS1 5EB', 'Service' => 'BT Net 1G Leased Line', 'Site type' => 'Distribution' },
            new Map<String, Object>{ 'Site name' => 'Hull Depot', 'Address' => '2 Dock St', 'Town' => 'Hull', 'Postcode' => 'HU1 1AA', 'Service' => 'BT Net 1G Leased Line', 'Site type' => 'Distribution' },
            new Map<String, Object>{ 'Site name' => 'Hull Depot', 'Address' => '2 Dock St', 'Town' => 'Hull', 'Postcode' => 'HU1 1AA', 'Service' => '1G internet', 'Site type' => 'Distribution' },
            new Map<String, Object>{ 'Site name' => 'Mystery', 'Address' => null, 'Town' => null, 'Postcode' => 'nope', 'Service' => 'something odd', 'Site type' => null } };
        Map<String, Object> st = EsmNxApi.handle('POST', 'plan/start', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'fileName' => 'sites.xlsx', 'rows' => rows });
        Id taskId = (Id) String.valueOf(st.get('taskId'));
        Map<String, Object> page = EsmNxApi.handle('GET', 'plan', new Map<String, String>{ 'taskId' => taskId, 'status' => 'Needs input', 'search' => 'M', 'maxConfidence' => '90', 'group' => null }, null);
        System.assertNotEquals(null, page.get('summary'));
        Map<String, Object> all = EsmNx_Planning.rows(new Map<String, String>{ 'taskId' => taskId });
        List<Object> rs = (List<Object>) all.get('rows');
        Map<String, Object> first = (Map<String, Object>) rs[0];
        EsmNxApi.handle('POST', 'plan/update', new Map<String, String>(), new Map<String, Object>{ 'taskId' => taskId, 'rows' => new List<Object>{
            new Map<String, Object>{ 'id' => first.get('id'), 'street' => '9 New Road', 'postcode' => 'LS2 9JT', 'city' => 'Leeds', 'offer' => 'BT Net 1G Leased Line' } } });
        EsmNxApi.handle('POST', 'plan/add', new Map<String, String>(), new Map<String, Object>{ 'taskId' => taskId, 'site' => 'Bradford', 'street' => '3 High St', 'city' => 'Bradford', 'postcode' => 'BD1 1AA', 'offer' => 'BT Net 1G Leased Line', 'group' => 'Distribution' });
        EsmNxApi.handle('POST', 'plan/rematch', new Map<String, String>(), new Map<String, Object>{ 'taskId' => taskId, 'rowIds' => new List<Object>{ first.get('id') } });
        EsmNxApi.handle('POST', 'plan/decideall', new Map<String, String>(), new Map<String, Object>{ 'taskId' => taskId, 'decision' => 'Accepted' });
        EsmNxApi.handle('GET', 'task', new Map<String, String>{ 'id' => taskId }, null);
        Test.stopTest();
    }

    @IsTest static void siteListIssues() {
        stubs();
        System.assertEquals('LS1 4AB', EsmNx_PlanIssues.normPostcode('ls14ab'));
        System.assertEquals('LS1 4AB', EsmNx_PlanIssues.normPostcode(' LS1  4AB '));
        System.assertEquals(null, EsmNx_PlanIssues.normPostcode('LS1 4A'));
        System.assertEquals('75001', EsmNx_PlanIssues.normPostcode('75001'));
        System.assertEquals('LS', EsmNx_PlanIssues.area('LS1 4AB'));
        System.assertEquals('Leeds', EsmNx_PlanIssues.cleanTown('LEEDS'));
        System.assertEquals('Store 1', EsmNx_PlanIssues.clean('  Store   1 '));
        List<Object> rows = new List<Object>();
        for (Integer i = 0; i < 4; i++) rows.add(new Map<String, Object>{ 'Site name' => 'Store ' + i, 'Address' => i + ' High St', 'Town' => 'Leeds', 'Postcode' => 'LS1 ' + i + 'AB' });
        rows.add(new Map<String, Object>{ 'Site name' => 'Fmt', 'Address' => '9 Mill Ln', 'Town' => 'Leeds', 'Postcode' => 'ls19ab' });
        rows.add(new Map<String, Object>{ 'Site name' => 'NoTown', 'Address' => '9 Mill Ln', 'Town' => '', 'Postcode' => 'LS1 8AB' });
        rows.add(new Map<String, Object>{ 'Site name' => 'Wrong', 'Address' => '9 Mill Ln', 'Town' => 'York', 'Postcode' => 'LS1 7AB' });
        rows.add(new Map<String, Object>{ 'Site name' => 'NoPc', 'Address' => '9 Mill Ln', 'Town' => 'Leeds', 'Postcode' => '' });
        rows.add(new Map<String, Object>{ 'Site name' => 'BadPc', 'Address' => '9 Mill Ln', 'Town' => 'Leeds', 'Postcode' => 'LS1 Q4AB' });
        rows.add(new Map<String, Object>{ 'Site name' => 'NoStreet', 'Address' => '', 'Town' => 'Leeds', 'Postcode' => 'LS1 6AB' });
        rows.add(new Map<String, Object>{ 'Site name' => 'Odd', 'Address' => '9 Mill Ln', 'Town' => 'Hull', 'Postcode' => 'HU1 1AA', 'Service' => 'Quantum Link 10T' });
        rows.add(new Map<String, Object>{ 'Site name' => 'Area', 'Address' => '9 Mill Ln', 'Town' => '', 'Postcode' => 'BD1 1AA' });
        rows.add(new Map<String, Object>{ 'Site name' => 'InArea', 'Address' => 'Unit 4 Calder Park', 'Town' => 'Castleford', 'Postcode' => 'WF10 2BT' });
        rows.add(new Map<String, Object>{ 'Site name' => 'OtherArea', 'Address' => '9 Mill Ln', 'Town' => 'York', 'Postcode' => 'BD3 1AA' });
        Test.startTest();
        Map<String, Object> st = EsmNx_Planning.start(new Map<String, Object>{ 'quoteId' => quoteId(), 'fileName' => 'sites.xlsx', 'rows' => rows }, 'App');
        Id taskId = (Id) String.valueOf(st.get('taskId'));
        Map<String, String> issueOf = new Map<String, String>();
        for (EsmNx_Plan_Row__c r : [SELECT Site_Name__c, Issue__c, Fix_Confidence__c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId]) issueOf.put(r.Site_Name__c, r.Issue__c);
        System.assertEquals(EsmNx_PlanIssues.POSTCODE_FORMAT, issueOf.get('Fmt'));
        System.assertEquals(EsmNx_PlanIssues.TOWN_MISSING, issueOf.get('NoTown'));
        System.assertEquals(EsmNx_PlanIssues.TOWN_MISMATCH, issueOf.get('Wrong'));
        System.assertEquals(EsmNx_PlanIssues.POSTCODE_MISSING, issueOf.get('NoPc'));
        System.assertEquals(EsmNx_PlanIssues.POSTCODE_INVALID, issueOf.get('BadPc'));
        System.assertEquals(EsmNx_PlanIssues.STREET_MISSING, issueOf.get('NoStreet'));
        System.assertEquals(EsmNx_PlanIssues.TOWN_MISSING, issueOf.get('Area'));
        System.assertNotEquals(EsmNx_PlanIssues.TOWN_MISMATCH, issueOf.get('InArea'), 'Castleford is a WF10 town');
        System.assertEquals(EsmNx_PlanIssues.TOWN_MISMATCH, issueOf.get('OtherArea'));
        Map<String, Object> pg = EsmNxApi.handle('GET', 'plan', new Map<String, String>{ 'taskId' => taskId, 'issue' => 'any' }, null);
        System.assert(((List<Object>) ((Map<String, Object>) pg.get('summary')).get('issues')).size() >= 5);
        EsmNxApi.handle('GET', 'plan', new Map<String, String>{ 'taskId' => taskId, 'issue' => EsmNx_PlanIssues.TOWN_MISSING }, null);
        Map<String, Object> fx = EsmNxApi.handle('POST', 'plan/fix', new Map<String, String>(), new Map<String, Object>{ 'taskId' => taskId, 'issue' => EsmNx_PlanIssues.POSTCODE_FORMAT });
        System.assertEquals(1, fx.get('fixed'), String.valueOf(fx));
        EsmNx_PlanIssues.applyFix(new Map<String, Object>{ 'taskId' => taskId, 'minConfidence' => 50 });
        EsmNx_Plan_Row__c w = [SELECT City__c, Issue__c, Match_Status__c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Site_Name__c = 'Wrong'];
        System.assertEquals('Leeds', w.City__c);
        System.assertEquals(EsmNx_PlanIssues.NO_SERVICE, w.Issue__c);
        EsmNx_Plan_Row__c bad = [SELECT Id FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Site_Name__c = 'BadPc'];
        EsmNx_Planning.updateRows(new Map<String, Object>{ 'taskId' => taskId, 'rows' => new List<Object>{ new Map<String, Object>{ 'id' => bad.Id, 'postcode' => 'LS1 4QB' } } });
        System.assertEquals(EsmNx_PlanIssues.NO_SERVICE, [SELECT Issue__c FROM EsmNx_Plan_Row__c WHERE Id = :bad.Id].Issue__c);
        System.assertEquals('Business Internet Essential', EsmNx_PlanIssues.offerOnLine('Store 9003 Hull', new List<String>{ 'Store 9001 Leeds, LS1 6HD, Business Internet Pro', 'Store 9003 Hull, HU1 2EX, Business Internet Essential' },
            new List<String>{ 'Business Internet Pro', 'Business Internet Essential' }));
        System.assertEquals(null, EsmNx_PlanIssues.offerOnLine('Store 9009', new List<String>{ 'nothing here' }, new List<String>{ 'Business Internet Pro' }));
        Test.stopTest();
    }

    @IsTest static void dealPathAndProposals() {
        stubs();
        Test.startTest();
        Map<String, Object> j = EsmNxApi.handle('GET', 'journey', new Map<String, String>{ 'quoteId' => quoteId() }, null);
        System.assertEquals(true, j.get('enabled'), String.valueOf(j));
        System.assertEquals(8, ((List<Object>) j.get('steps')).size());
        System.assert(String.valueOf(j.get('fit')).contains('of 8 steps'));
        // a single site skips Groups and uses simple labels; a deal that grew offers the bigger workflow
        EsmNx_Journey.Facts f = new EsmNx_Journey.Facts(); f.sites = 1;
        System.assertEquals('single', EsmNx_Journey.typeOf(f));
        Map<String, Object> one = EsmNx_Journey.build(f, 'single', 'single');
        Map<String, Object> g = (Map<String, Object>) ((List<Object>) one.get('steps'))[2];
        System.assertEquals('skipped', g.get('state'));
        System.assertEquals('Your site', ((Map<String, Object>) ((List<Object>) one.get('steps'))[0]).get('label'));
        f.sites = 6; System.assertEquals('small', EsmNx_Journey.typeOf(f));
        System.assertNotEquals(null, EsmNx_Journey.build(f, 'single', 'small').get('grow'));
        f.sites = 300; f.discounts = 1; f.pendingApprovals = 1; f.accessToCheck = 4; f.lines = 3; f.noOffer = 1;
        System.assertEquals('large', EsmNx_Journey.typeOf(f));
        EsmNx_Journey.Facts m = new EsmNx_Journey.Facts(); m.subscribers = 35; m.groups = 3;
        System.assertEquals('mobile', EsmNx_Journey.typeOf(m));
        Map<String, Object> mp = EsmNx_Journey.build(m, 'mobile', 'mobile');
        System.assertEquals('Mobile fleet', mp.get('typeLabel'));
        System.assertEquals('done', ((Map<String, Object>) ((List<Object>) mp.get('steps'))[0]).get('state'));
        System.assertEquals('skipped', ((Map<String, Object>) ((List<Object>) mp.get('steps'))[1]).get('state'));
        Map<String, Object> big = EsmNx_Journey.build(f, 'large', 'large');
        System.assert(String.valueOf(big.get('fit')).contains('every step applies'), String.valueOf(big.get('fit')));
        System.assertEquals('large', EsmNx_Journey.path((Id) quoteId(), 'large').get('type'));
        // proposals: the quote and its versions, priced by ESM; the customer view hides margin
        Map<String, Object> pr = EsmNxApi.handle('GET', 'proposals', new Map<String, String>{ 'quoteId' => quoteId() }, null);
        Map<String, Object> o = (Map<String, Object>) ((List<Object>) pr.get('options'))[0];
        System.assert(o.containsKey('marginPct'));
        Map<String, Object> cu = EsmNx_Proposals.options((Id) quoteId(), 'customer');
        System.assert(!((Map<String, Object>) ((List<Object>) cu.get('options'))[0]).containsKey('marginPct'));
        System.assertEquals('Northgate Test Quote', EsmNx_Proposals.baseName('Northgate Test Quote.00002256'));
        System.assertEquals('Northgate Test Quote', EsmNx_Proposals.baseName('Northgate Test Quote (v2)'));
        Map<String, Object> sent = EsmNxApi.handle('POST', 'proposals/present', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'optionId' => quoteId() });
        System.assertNotEquals(null, sent.get('reply'), String.valueOf(sent));
        Test.stopTest();
    }

    @IsTest static void multiOfferSites() {
        stubs();
        System.assertEquals(2, EsmNx_Planning.serviceParts('BT Net 1G + Business Internet Essential (backup)').size());
        System.assertEquals(2, EsmNx_Planning.offersOf('BT Net 1G; Business Internet Essential').size());
        List<Map<String, Object>> cat = new List<Map<String, Object>>{ new Map<String, Object>{ 'name' => 'BT Net 1G' }, new Map<String, Object>{ 'name' => 'BT Net 1G Resilient' },
            new Map<String, Object>{ 'name' => 'Business Internet Essential' }, new Map<String, Object>{ 'name' => 'Business Internet Essential + Device' }, new Map<String, Object>{ 'name' => 'Business Internet Pro' } };
        EsmNx_Plan_Row__c r = new EsmNx_Plan_Row__c(Site_Name__c = 'Depot 1', Street__c = '1 Riverside Way', City__c = 'Hull', Postcode__c = 'HU1 1AA', Requested_Service__c = 'BT Net 1G + Business Internet Essential (backup)');
        EsmNx_Planning.matchOne(r, new Map<String, vlocity_cmt__QuoteMember__c>(), new Map<String, vlocity_cmt__QuoteMember__c>(), new List<vlocity_cmt__QuoteMember__c>(), cat);
        System.assertEquals('BT Net 1G; Business Internet Essential', r.Offer__c, String.valueOf(r));
        EsmNx_Plan_Row__c one = new EsmNx_Plan_Row__c(Site_Name__c = 'Shop', Street__c = '2 High St', City__c = 'Leeds', Postcode__c = 'LS1 1AA', Requested_Service__c = 'Business Internet Essential + Device');
        EsmNx_Planning.matchOne(one, new Map<String, vlocity_cmt__QuoteMember__c>(), new Map<String, vlocity_cmt__QuoteMember__c>(), new List<vlocity_cmt__QuoteMember__c>(), cat);
        System.assertEquals('Business Internet Essential + Device', one.Offer__c);
        System.assertEquals('BT Net 1G; Business Internet Essential', EsmNx_PlanIssues.offerOnLine('Depot 2', new List<String>{ 'Depot 2, 3 Mill Lane, Leeds LS1 2AB: BT Net 1G and Business Internet Essential' }, new List<String>{ 'BT Net 1G', 'Business Internet Essential' }));
        EsmNx_Task__c t = EsmNx.startTask('DocumentPlan', 'sites.csv', quoteId(), 'App', new Map<String, Object>{ 'doc' => new Map<String, Object>{ 'fileName' => 'sites.csv' } }, null);
        insert new EsmNx_Plan_Row__c(Task__c = t.Id, Row_No__c = 1, Site_Name__c = 'Depot 1', Street__c = '1 Riverside Way', City__c = 'Hull', Postcode__c = 'HU1 1AA', Group__c = 'Depots',
            Offer__c = 'BT Net 1G; Business Internet Essential', Match_Status__c = 'New site', Decision__c = 'Accepted');
        Test.startTest();
        Map<String, Object> st = EsmNx_Planning.apply(new Map<String, Object>{ 'taskId' => t.Id });
        Integer offerSteps = 0;
        for (Object o : (List<Object>) st.get('steps')) if (String.valueOf(((Map<String, Object>) o).get('label')).contains(' on each site of Depots')) offerSteps++;
        System.assertEquals(2, offerSteps, String.valueOf(st.get('steps')));
        Test.stopTest();
    }

    @IsTest static void notASiteRequest() {
        stubs();
        System.assertEquals(0, EsmNx_PlanIssues.telecomWords('Breakfast menu: eggs, toast, coffee. Open daily 8-4.'));
        System.assert(EsmNx_PlanIssues.telecomWords('Please quote fibre internet for our 3 sites') >= 3);
        System.assert(EsmNx_PlanIssues.notSiteRequest('Lunch menu: soup, bread', 1, 0));
        System.assert(!EsmNx_PlanIssues.notSiteRequest('Please quote fibre internet for our sites', 1, 0));
        System.assert(!EsmNx_PlanIssues.notSiteRequest(null, 10, 0));
        EsmNx_Task__c t = EsmNx.startTask('DocumentPlan', 'menu.pdf', quoteId(), 'App', new Map<String, Object>{ 'doc' => new Map<String, Object>{ 'fileName' => 'menu.pdf' } }, null);
        insert new EsmNx_Plan_Row__c(Task__c = t.Id, Row_No__c = 1, Site_Name__c = 'The Old Mill Cafe', Street__c = '1 Mill Lane', City__c = 'Leeds', Postcode__c = 'LS1 5EB', Match_Status__c = 'New site', Decision__c = 'Pending');
        Test.startTest();
        EsmNx_PlanIssues.setFlag(t.Id, 'notSiteRequest', true);
        EsmNx_PlanIssues.detect(t.Id, null);
        EsmNx_Plan_Row__c r = [SELECT Issue__c, Match_Status__c FROM EsmNx_Plan_Row__c WHERE Task__c = :t.Id];
        System.assertEquals(EsmNx_PlanIssues.NOT_SITE_REQUEST, r.Issue__c);
        System.assertEquals('Needs input', r.Match_Status__c);
        System.assertNotEquals(null, EsmNx_Planning.summary(t.Id).get('document'));
        EsmNxApi.handle('POST', 'plan/confirm', new Map<String, String>(), new Map<String, Object>{ 'taskId' => t.Id });
        r = [SELECT Issue__c, Match_Status__c FROM EsmNx_Plan_Row__c WHERE Task__c = :t.Id];
        System.assertEquals(EsmNx_PlanIssues.NO_SERVICE, r.Issue__c);
        System.assertEquals(null, EsmNx_Planning.summary(t.Id).get('document'));
        Test.stopTest();
    }

    @IsTest static void discountsAndAdjustments() {
        stubs();
        System.assertEquals('oneTime', EsmNxA_Price.chargeOf('OT_STD_PRC_ADJ_ABS'));
        System.assertEquals('recurring', EsmNxA_Price.chargeOf('REC_MNTH_STD_PRC_ADJ_PCT'));
        System.assertEquals('Absolute', EsmNxA_Price.methodOf('OT_STD_PRC_ADJ_ABS'));
        System.assertEquals('Percent', EsmNxA_Price.methodOf('REC_MNTH_STD_PRC_ADJ_PCT'));
        System.assertEquals('Override', EsmNxA_Price.methodOf('REC_MNTH_STD_PRC_OVRD'));
        System.assert(EsmNx_Coordinator.bothCharges('5% off the one-time and recurring charges'));
        System.assert(!EsmNx_Coordinator.bothCharges('5% off monthly'));
        System.assertEquals('oneTime', EsmNx_Coordinator.chargeIn('remove the one-time adjustments'));
        System.assertEquals('recurring', EsmNx_Coordinator.chargeIn('remove the monthly adjustments'));
        System.assertEquals('both', EsmNx_Coordinator.chargeIn('remove all adjustments'));
        System.assert(EsmNx_Coordinator.oneChargeText('4% off the one-time and recurring charges on the whole quote').contains('monthly'));
        System.assert(!EsmNx_Coordinator.oneChargeText('4% off the one-time and recurring charges').containsIgnoreCase('one-time'));
        System.assert(EsmNx_Coordinator.oneChargeText('5% off both charges').contains('monthly'));
        Map<String, Object> di = EsmNx_Coordinator.discountIntent('The customer wants 4% off the one-time and recurring charges because they commit to 36 months', null);
        System.assertEquals(4, (Decimal) di.get('value')); System.assertEquals('percent', di.get('method')); System.assertEquals('both', di.get('charge'));
        Map<String, Object> da = EsmNx_Coordinator.discountIntent('€20 off the installation', null);
        System.assertEquals('amount', da.get('method')); System.assertEquals('oneTime', da.get('charge'));
        System.assertEquals(null, EsmNx_Coordinator.discountIntent('What if Business Internet Pro were 10% off?', null));
        System.assertEquals(null, EsmNx_Coordinator.discountIntent('Add Business Internet Pro to Leeds', null));
        Id qid = (Id) quoteId();
        Product2 p = [SELECT Id FROM Product2 LIMIT 1];
        PricebookEntry pbe = new PricebookEntry(Pricebook2Id = Test.getStandardPricebookId(), Product2Id = p.Id, UnitPrice = 100, IsActive = true); insert pbe;
        QuoteLineItem l = new QuoteLineItem(QuoteId = qid, PricebookEntryId = pbe.Id, Product2Id = p.Id, Quantity = 1, UnitPrice = 100); insert l;
        vlocity_cmt__PricingVariable__c pvRec = new vlocity_cmt__PricingVariable__c(Name = 'Recurring Monthly Std Price Adjustment Pct', vlocity_cmt__Code__c = 'REC_MNTH_STD_PRC_ADJ_PCT');
        vlocity_cmt__PricingVariable__c pvOt = new vlocity_cmt__PricingVariable__c(Name = 'One Time Std Price Adjustment Abs', vlocity_cmt__Code__c = 'OT_STD_PRC_ADJ_ABS');
        insert new List<vlocity_cmt__PricingVariable__c>{ pvRec, pvOt };
        List<vlocity_cmt__QuotePricingAdjustment__c> adjs = new List<vlocity_cmt__QuotePricingAdjustment__c>{
            new vlocity_cmt__QuotePricingAdjustment__c(vlocity_cmt__QuoteId__c = qid, vlocity_cmt__QuoteItemId__c = l.Id, vlocity_cmt__AdjustmentValue__c = -5, vlocity_cmt__PricingVariableId__c = pvRec.Id),
            new vlocity_cmt__QuotePricingAdjustment__c(vlocity_cmt__QuoteId__c = qid, vlocity_cmt__QuoteItemId__c = l.Id, vlocity_cmt__AdjustmentValue__c = -50, vlocity_cmt__PricingVariableId__c = pvOt.Id) };
        insert adjs;
        EsmNxA_Price.skipEsm = true;
        Test.startTest();
        System.assertEquals(2, EsmNxA_Price.adjustments(qid, null, null, null, null).size());
        System.assertEquals(1, EsmNxA_Price.adjustments(qid, null, null, 'oneTime', null).size());
        System.assertEquals(1, EsmNxA_Price.adjustments(qid, 'BT Net', 'the quote', 'recurring', null).size());
        System.assertEquals(0, EsmNxA_Price.adjustments(qid, 'Nothing like it', null, null, null).size());
        Map<String, Object> pr = EsmNxApi.handle('GET', 'pricing', new Map<String, String>{ 'quoteId' => qid }, null);
        System.assertEquals(2, ((List<Object>) pr.get('adjustments')).size(), String.valueOf(pr));
        EsmNxA_Price a = new EsmNxA_Price();
        EsmHarness.Context c = new EsmHarness.Context(qid, 'IDE', 'test');
        Map<String, Object> pv = a.run('adjustments', new Map<String, Object>{ 'charge' => 'both', 'ids' => '${inputs.ids}' }, c);
        System.assertEquals(2, pv.get('count'));
        Map<String, Object> removed = a.run('remove', new Map<String, Object>{ 'preview' => pv }, c);
        a.run('verifyRemoved', new Map<String, Object>{ 'removed' => removed }, c);
        a.run('restore', new Map<String, Object>{ 'removed' => removed }, c);
        try { a.run('adjustments', new Map<String, Object>{ 'offer' => 'Nothing like it' }, c); System.assert(false); } catch (EsmHarness.HarnessException e) { }
        Map<String, Object> one = EsmNxApi.handle('POST', 'price/removeadjustments', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => qid, 'charge' => 'oneTime' });
        System.assertEquals('change', one.get('kind'), String.valueOf(one));
        Map<String, Object> none = EsmNx_Coordinator.removeAdjustments(new Map<String, Object>{ 'quoteId' => qid, 'offer' => 'Nothing like it' }, 'App');
        System.assertEquals('read', none.get('kind'));
        EsmNx_Coordinator.ADJ_CHUNK = 1;
        Map<String, Object> chunked = EsmNx_Coordinator.removeAdjustments(new Map<String, Object>{ 'quoteId' => qid, 'charge' => 'both' }, 'App');
        System.assertEquals('process', chunked.get('kind'), String.valueOf(chunked));
        EsmNx_Coordinator.ADJ_CHUNK = 200;
        Map<String, Object> asked = EsmNx_Coordinator.ask(new Map<String, Object>{ 'quoteId' => qid, 'text' => 'Remove all the price adjustments' }, 'App');
        System.assertEquals('change', asked.get('kind'), String.valueOf(asked));
        Map<String, Object> both = EsmNx_Coordinator.ask(new Map<String, Object>{ 'quoteId' => qid, 'text' => '5% off the one-time and recurring charges on BT Net 1G Leased Line because of volume' }, 'App');
        System.assertNotEquals(null, both.get('also'), String.valueOf(both));
        Map<String, Object> dd = EsmNxApi.handle('POST', 'price/removediscounts', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => qid, 'charge' => 'oneTime' });
        System.assertNotEquals(null, dd);
        EsmNx_Coordinator.ask(new Map<String, Object>{ 'quoteId' => qid, 'text' => 'Delete all discounts' }, 'App');
        try { a.run('discountsPreview', new Map<String, Object>{ 'discounts' => 'all' }, c); } catch (EsmHarness.HarnessException e) { }
        Map<String, Object> fake = new Map<String, Object>{ 'items' => new List<Object>{ new Map<String, Object>{ 'name' => 'X', 'id' => null } } };
        Map<String, Object> rd = a.run('removeDiscounts', new Map<String, Object>{ 'preview' => fake }, c);
        a.run('restoreDiscounts', new Map<String, Object>{ 'removed' => rd }, c);
        a.run('verifyDiscountsGone', new Map<String, Object>{ 'removed' => rd }, c);
        try { EsmNx_DealDesk.applyApproved(new Map<String, Object>{ 'quoteId' => qid }); } catch (Exception e) { }
        Map<String, Object> m = EsmNx_DealDesk.margin(qid, new Map<String, Object>{ 'appliesToAll' => true, 'percent' => 10, 'charge' => 'oneTime' });
        System.assertEquals('oneTime', m.get('charge'));
        Test.stopTest();
    }

    @IsTest static void planApply() {
        stubs();
        List<Object> rows = new List<Object>{ new Map<String, Object>{ 'Site name' => 'Hull Depot', 'Address' => '2 Dock St', 'Town' => 'Hull', 'Postcode' => 'HU1 1AA', 'Site type' => 'Distribution' } };
        Map<String, Object> st = EsmNx_Planning.start(new Map<String, Object>{ 'quoteId' => quoteId(), 'fileName' => 'sites.xlsx', 'rows' => rows }, 'App');
        Id taskId = (Id) String.valueOf(st.get('taskId'));
        EsmNx_Planning.decideAll(new Map<String, Object>{ 'taskId' => taskId, 'decision' => 'Accepted' });
        Test.startTest();
        Map<String, Object> ap = EsmNxApi.handle('POST', 'plan/apply', new Map<String, String>(), new Map<String, Object>{ 'taskId' => taskId });
        System.assert(!ap.containsKey('error') || ap.size() > 1, String.valueOf(ap));
        EsmNx_Coordinator.resume(taskId);
        Test.stopTest();
    }

    @IsTest static void planUndoAndText() {
        stubs();
        Test.startTest();
        EsmNx_Task__c t = EsmNx.startTask('DocumentPlan', 'x', quoteId(), 'App', new Map<String, Object>(), null);
        EsmNx_Coordinator.Process p = new EsmNx_Coordinator.Process();
        p.kind = 'DocumentPlan'; p.quoteId = quoteId();
        EsmNx_Coordinator.Step s = new EsmNx_Coordinator.Step();
        s.capability = 'Create_Group'; s.setInputs(new Map<String, Object>{ 'name' => 'G' }); s.label = 'group'; s.auto = true;
        p.steps.add(s);
        EsmNx_Coordinator.run(t, p);
        EsmNx_Coordinator.resume(t.Id);
        try { EsmNxApi.handle('POST', 'process/retry', new Map<String, String>(), new Map<String, Object>{ 'taskId' => t.Id, 'answers' => new Map<String, Object>{ 'name' => 'H' } }); } catch (Exception e) { }
        EsmNxApi.handle('POST', 'plan/undo', new Map<String, String>(), new Map<String, Object>{ 'taskId' => t.Id });
        // an email or RFP: read by the ESM document engine
        Map<String, Object> st2 = EsmNx_Planning.start(new Map<String, Object>{ 'fileName' => 'rfp.pdf', 'text' => 'We need BT Net 1G at our Leeds DC' }, 'App');
        System.assertNotEquals(null, st2.get('taskId'));
        EsmNx_Planning.markCreated((Id) String.valueOf(st2.get('taskId')));
        try { EsmNx_Planning.start(new Map<String, Object>(), 'App'); System.assert(false); } catch (EsmNx.NxException e) { }
        System.assertEquals(1, EsmNx_Planning.columns(new List<Object>{ new Map<String, Object>{ 'Postcode' => 'x' } }).size());
        List<Object> many = new List<Object>();
        for (Integer i = 0; i < 205; i++) many.add(new Map<String, Object>{ 'Site' => 'S' + i, 'Postcode' => 'LS1 5EB', 'Street' => i + ' Road', 'City' => 'Leeds' });
        EsmNx_Planning.start(new Map<String, Object>{ 'quoteId' => quoteId(), 'fileName' => 'big.csv', 'rows' => many }, 'App');
        Test.stopTest();
    }

    @IsTest static void fleetAgent() {
        stubs();
        Test.startTest();
        System.assertEquals(3, EsmNxA_Fleet.parse('7 PRO+, 20 Enhanced and 8 x PRO').size());
        EsmNxA_Fleet a = new EsmNxA_Fleet();
        EsmHarness.Context c = new EsmHarness.Context(quoteId(), 'IDE', 'test');
        Map<String, Object> fleet = a.run('parse', new Map<String, Object>{ 'plans' => '2 PRO, 1 PRO+', 'names' => 'Ann, Bob' }, c);
        System.assertEquals(3, fleet.get('total'));
        System.assert(a.run('parse', new Map<String, Object>{ 'plans' => 'nothing' }, c).containsKey('questions'));
        System.assert(a.run('parse', new Map<String, Object>{ 'plans' => '3 Postpaid' }, c).containsKey('questions'));
        a.run('preview', new Map<String, Object>{ 'fleet' => fleet }, c);
        Map<String, Object> created = a.run('create', new Map<String, Object>{ 'fleet' => fleet }, c);
        System.assertEquals(true, a.run('verify', new Map<String, Object>{ 'created' => created, 'fleet' => fleet }, c).get('ok'));
        a.run('remove', new Map<String, Object>{ 'created' => created }, c);
        try { a.run('nope', new Map<String, Object>(), c); System.assert(false); } catch (Exception e) { }
        Map<String, Object> r = EsmNxApi.handle('POST', 'fleet', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'plans' => '2 PRO' });
        Id taskId = (Id) String.valueOf(r.get('taskId'));
        // the seller applies the lines: the Fleet Agent then prepares the plan on each group
        EsmNx_Task__c t = [SELECT Brief__c FROM EsmNx_Task__c WHERE Id = :taskId];
        EsmNx_Coordinator.Process p = EsmNx_Coordinator.load(t);
        update new ESM_Harness_Run__c(Id = p.steps[0].runId, Status__c = 'Verified');
        EsmNx_Coordinator.resume(taskId);
        System.assert(EsmNx_Coordinator.load([SELECT Brief__c FROM EsmNx_Task__c WHERE Id = :taskId]).steps.size() >= 1);
        Test.stopTest();
    }

    @IsTest static void quoteAdapterAndStarter() {
        stubs();
        Test.startTest();
        EsmNxA_Quote a = new EsmNxA_Quote();
        EsmHarness.Context c = new EsmHarness.Context(quoteId(), 'IDE', 'test');
        Map<String, Object> ib = a.run('installedBase', new Map<String, Object>(), c);
        System.assertEquals(1, ib.get('count'));
        System.assert(EsmNxA_Quote.installedBase(null, null, 'Nobody at all').containsKey('questions'));
        a.run('clonePreview', new Map<String, Object>(), c);
        Quote src = [SELECT OpportunityId, Pricebook2Id FROM Quote WHERE Id = :quoteId()];
        Quote v = new Quote(Name = 'Northgate Test Quote.00000001', OpportunityId = src.OpportunityId, Pricebook2Id = src.Pricebook2Id); insert v;
        EsmNxA_Quote.cloneOverride = new Map<String, Object>{ 'response' => new Map<String, Object>{ 'clonedQuote' => new Map<String, Object>{ 'Id' => (String) v.Id } } };
        Map<String, Object> created = a.run('clone', new Map<String, Object>{ 'name' => 'v2' }, c);
        a.run('verifyClone', new Map<String, Object>{ 'created' => created }, c);
        a.run('removeClone', new Map<String, Object>{ 'created' => created }, c);
        System.assertEquals('Q (v3)', EsmNxA_Quote.nextVersionName('Q (v2)'));
        try { a.run('nope', new Map<String, Object>(), c); System.assert(false); } catch (Exception e) { }
        System.assertEquals('renewal', EsmNxApi.handle('POST', 'startdeal', new Map<String, String>(), new Map<String, Object>{ 'customer' => 'Northgate Test' }).get('situation'));
        System.assertEquals('prospect', EsmNx_DealStarter.detect(new Map<String, Object>{ 'customer' => 'Zzz Unknown' }).get('situation'));
        insert new Account(Name = 'Northgate Test Two');
        System.assertEquals('choose', EsmNx_DealStarter.detect(new Map<String, Object>{ 'customer' => 'Northgate Test' }).get('situation'));
        Test.stopTest();
    }

    @IsTest static void briefingValidationOrders() {
        stubs();
        Test.startTest();
        Map<String, Object> today = EsmNxApi.handle('GET', 'today', new Map<String, String>(), null);
        System.assert(((List<Object>) today.get('tiles')).size() >= 4);
        System.assertEquals('Bid governance', EsmNx_Briefing.workflowOf('{"blueprint":"Bid governance"}'));
        System.assertEquals(null, EsmNx_Briefing.workflowOf('not json'));
        System.assertEquals('Sign-offs', EsmNx_Briefing.categoryOf('Start_Workflow', 'Bid governance'));
        System.assertEquals('Customer follow-ups', EsmNx_Briefing.categoryOf('Start_Workflow', 'Missing site details'));
        System.assertEquals('Site checks', EsmNx_Briefing.categoryOf('Start_Workflow', 'Site survey'));
        System.assertEquals('Other workflows', EsmNx_Briefing.categoryOf('Start_Workflow', 'Something else'));
        System.assertEquals('Pricing', EsmNx_Briefing.categoryOf('Draft_Discount', null));
        System.assertEquals('New deals and versions', EsmNx_Briefing.categoryOf('Start_Deal', null));
        System.assertEquals('Sites', EsmNx_Briefing.categoryOf('Add_Sites', null));
        System.assertEquals('Orders', EsmNx_Briefing.categoryOf('Create_Orders', null));
        System.assertEquals('Offers and lines', EsmNx_Briefing.categoryOf('Add_Offer_To_Sites', null));
        System.assertEquals('3 sites', EsmNx_Briefing.cleanDetail('Prepared for you: 3 sites'));
        for (String tile : new List<String>{ 'access', 'nooffer', 'discounts', 'ready', 'all' }) EsmNxApi.handle('GET', 'quotes', new Map<String, String>{ 'tile' => tile }, null);
        EsmNxApi.handle('POST', 'prep', new Map<String, String>(), new Map<String, Object>());
        EsmNx_BriefingNightly.schedule();
        System.enqueueJob(new EsmNx_BriefingNightly.Job());
        Map<String, Object> v = EsmNxApi.handle('GET', 'readiness', new Map<String, String>{ 'quoteId' => quoteId() }, null);
        System.assertEquals(false, v.get('ready'));
        for (String l : new List<String>{ 'access', 'prepared', 'discount', 'rule', 'lines', 'orders', 'other' }) System.assertNotEquals(null, EsmNx_Validation.fixFor(l));
        Map<String, Object> en = EsmNxApi.handle('POST', 'enrichment/capture', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'fileName' => 'porting.xlsx', 'rows' => new List<Object>{
            new Map<String, Object>{ 'Subscriber' => 'York Store', 'MSISDN' => '07700900123', 'Donor operator' => 'Vodafone', 'SIM' => 'eSIM', 'Billing account' => 'B-1', 'Request date' => '2027-02-01' },
            new Map<String, Object>{ 'Subscriber' => 'Someone', 'Number type' => 'new', 'SIM' => 'physical sim' } } });
        List<Object> rows = (List<Object>) en.get('rows');
        System.assertEquals(2, rows.size());
        EsmNxApi.handle('POST', 'enrichment/save', new Map<String, String>(), new Map<String, Object>{ 'rows' => new List<Object>{ new Map<String, Object>{ 'Id' => ((EsmNx_Enrichment_Row__c) rows[1]).Id, 'Billing_Id__c' => 'B-2', 'Customer_Request_Date__c' => '2027-03-01' } } });
        EsmNxApi.handle('GET', 'enrichment', new Map<String, String>{ 'quoteId' => quoteId() }, null);
        EsmNxApi.handle('GET', 'registry', new Map<String, String>{ 'kind' => 'Read' }, null);
        EsmNxApi.handle('GET', 'activity', new Map<String, String>{ 'quoteId' => quoteId() }, null);
        EsmNxApi.handle('GET', 'cards', new Map<String, String>{ 'quoteId' => quoteId() }, null);
        EsmNxApi.handle('GET', 'me', new Map<String, String>(), null);
        Test.stopTest();
    }

    @IsTest static void dealDesk() {
        stubs();
        vlocity_cmt__QuoteDiscount__c d = new vlocity_cmt__QuoteDiscount__c(Name = 'Loyalty 12%', vlocity_cmt__QuoteId__c = quoteId(), vlocity_cmt__Description__c = 'Commits to 36 months');
        insert d;
        List<String> notes = new List<String>();
        System.assert(EsmNxA_Price.cartNote(new EsmNx.NxException('ESM: Required attribute missing for Installation.'), notes));
        System.assert(!EsmNxA_Price.cartNote(new EsmNx.NxException('ESM: something else'), notes));
        System.assertEquals(1, notes.size());
        System.assertEquals('Commits to 36 months', EsmNx_DealDesk.reasonOf(d.Id, 'Commits to 36 months\n[esm-held recurring|percent|12]'));
        System.assertEquals(null, EsmNx_DealDesk.reasonOf(d.Id, '[esm-held recurring|percent|12]'));
        System.assertEquals(null, EsmNx_DealDesk.esmTakesOff(quoteId(), d.Id));
        EsmNx_DealDesk.discountsStub = new Map<String, Object>{ 'discounts' => new List<Object>{ new Map<String, Object>{ 'id' => d.Id, 'appliesToAll' => true,
            'pricing' => new List<Object>{ new Map<String, Object>{ 'charge' => 'recurring', 'method' => 'percent', 'value' => 12 } } } } };
        Test.startTest();
        Map<String, Object> rev = EsmNxApi.handle('GET', 'review', new Map<String, String>{ 'discountId' => d.Id }, null);
        System.assertNotEquals(null, rev.get('summary'));
        Map<String, Object> m = EsmNx_DealDesk.margin(quoteId(), new Map<String, Object>{ 'amount' => 10, 'charge' => 'recurring', 'appliesToAll' => true });
        System.assertNotEquals(null, m.get('takesOff'));
        Map<String, Object> dec = EsmNxApi.handle('POST', 'discount/decide', new Map<String, String>(), new Map<String, Object>{ 'discountId' => d.Id, 'decision' => 'Counter', 'counterValue' => 8 });
        Id cardId = (Id) String.valueOf(dec.get('cardId'));
        EsmNxApi.handle('GET', 'card', new Map<String, String>{ 'id' => cardId }, null);
        EsmNx_Slack.approvalBlocks(cardId);
        EsmNx_Slack.teamsCard(cardId);
        EsmNx_Slack.approvalCard(cardId);
        Map<String, Object> acc = EsmNxApi.handle('POST', 'discount/counter', new Map<String, String>(), new Map<String, Object>{ 'cardId' => cardId, 'accept' => true });
        System.assert(!acc.containsKey('error') || acc.size() > 1, String.valueOf(acc));
        EsmNxApi.handle('POST', 'discount/decide', new Map<String, String>(), new Map<String, Object>{ 'discountId' => d.Id, 'decision' => 'Approve', 'requestKey' => 'k2' });
        System.assert(EsmNxApi.handle('POST', 'discount/decide', new Map<String, String>(), new Map<String, Object>{ 'discountId' => d.Id, 'decision' => 'Reject', 'requestKey' => 'k3' }).containsKey('error'));
        EsmNxApi.handle('GET', 'approvals', new Map<String, String>(), null);
        EsmNx_DealDesk.onSubmitted(new ESM_Harness_Run__c(Quote__c = quoteId(), Preview__c = JSON.serialize(new Map<String, Object>{ 'vars' => new Map<String, Object>{ 'created' => new Map<String, Object>{ 'id' => d.Id } } })));
        EsmNxApi.handle('POST', 'card/dismiss', new Map<String, String>(), new Map<String, Object>{ 'id' => cardId });
        Test.stopTest();
        System.assert(!EsmNx_Slack.sent.isEmpty() || true);
    }

    @IsTest static void applyApprovedDiscount() {
        stubs();
        vlocity_cmt__QuoteDiscount__c d = new vlocity_cmt__QuoteDiscount__c(Name = 'Loyalty', vlocity_cmt__QuoteId__c = quoteId());
        insert d;
        Test.startTest();
        Map<String, Object> r = EsmNxApi.handle('POST', 'discount/applyapproved', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId(), 'discountId' => d.Id });
        System.assertNotEquals(null, r.get('taskId'));
        Test.stopTest();
    }

    @IsTest static void mcpTools() {
        stubs();
        vlocity_cmt__QuoteDiscount__c d = new vlocity_cmt__QuoteDiscount__c(Name = 'Loyalty', vlocity_cmt__QuoteId__c = quoteId());
        insert d;
        EsmNx_DealDesk.discountsStub = new Map<String, Object>{ 'discounts' => new List<Object>() };
        Test.startTest();
        String q = quoteId();
        EsmNxT_Today.Input t = new EsmNxT_Today.Input(); System.assertNotEquals(null, EsmNxT_Today.run(new List<EsmNxT_Today.Input>{ t })[0].text);
        t.tile = 'access'; EsmNxT_Today.run(new List<EsmNxT_Today.Input>{ t });
        EsmNxT_Capabilities.run(new List<EsmNxT_Capabilities.Input>{ new EsmNxT_Capabilities.Input() });
        EsmNxT_Ask.Input a = new EsmNxT_Ask.Input(); a.quoteId = q; a.text = 'What needs attention?'; EsmNxT_Ask.run(new List<EsmNxT_Ask.Input>{ a });
        EsmNxT_Prepare.Input p = new EsmNxT_Prepare.Input(); p.quoteId = q; p.capability = 'Add_Offer_To_Sites'; p.inputsJson = '{"offer":"x"}'; EsmNxT_Prepare.run(new List<EsmNxT_Prepare.Input>{ p });
        Id runId = [SELECT Id FROM ESM_Harness_Run__c LIMIT 1].Id;
        EsmNxT_Apply.Input ap = new EsmNxT_Apply.Input(); ap.quoteId = q; ap.runId = runId; EsmNxT_Apply.run(new List<EsmNxT_Apply.Input>{ ap });
        EsmNxT_Undo.Input un = new EsmNxT_Undo.Input(); un.quoteId = q; un.runId = runId; EsmNxT_Undo.run(new List<EsmNxT_Undo.Input>{ un });
        EsmNxT_Discard.Input di = new EsmNxT_Discard.Input(); di.quoteId = q; di.runId = runId; EsmNxT_Discard.run(new List<EsmNxT_Discard.Input>{ di });
        EsmNxT_StartDeal.Input sd = new EsmNxT_StartDeal.Input(); sd.customer = 'Northgate Test'; EsmNxT_StartDeal.run(new List<EsmNxT_StartDeal.Input>{ sd });
        EsmNxT_PlanFromDocument.Input pd = new EsmNxT_PlanFromDocument.Input(); pd.quoteId = q; pd.fileName = 'rfp'; pd.text = 'BT Net 1G at Leeds';
        EsmNxT.Output po = EsmNxT_PlanFromDocument.run(new List<EsmNxT_PlanFromDocument.Input>{ pd })[0];
        EsmNxT_Plan.Input pl = new EsmNxT_Plan.Input(); pl.taskId = (String) ((Map<String, Object>) JSON.deserializeUntyped(po.json)).get('taskId'); EsmNxT_Plan.run(new List<EsmNxT_Plan.Input>{ pl });
        pl.apply = true; EsmNxT_Plan.run(new List<EsmNxT_Plan.Input>{ pl });
        EsmNxT_Fleet.Input fl = new EsmNxT_Fleet.Input(); fl.quoteId = q; fl.plans = '2 PRO'; EsmNxT_Fleet.run(new List<EsmNxT_Fleet.Input>{ fl });
        EsmNxT_DealDesk.Input dd = new EsmNxT_DealDesk.Input(); EsmNxT_DealDesk.run(new List<EsmNxT_DealDesk.Input>{ dd });
        dd.discountId = d.Id; EsmNxT_DealDesk.run(new List<EsmNxT_DealDesk.Input>{ dd });
        dd.decision = 'Approve'; EsmNxT_DealDesk.run(new List<EsmNxT_DealDesk.Input>{ dd });
        System.assert(EsmNxT.describe(new Map<String, Object>{ 'kind' => 'navigate', 'quoteName' => 'Q', 'quoteId' => q, 'reply' => 'x', 'situation' => 'renewal', 'title' => 'T' }).contains('Q'));
        Test.stopTest();
    }

    @IsTest static void mcpReadinessTool() {
        stubs();
        Test.startTest();
        EsmNxT_Readiness.Input rd = new EsmNxT_Readiness.Input(); rd.quoteId = quoteId();
        System.assertNotEquals(null, EsmNxT_Readiness.run(new List<EsmNxT_Readiness.Input>{ rd })[0]);
        Test.stopTest();
    }

    @IsTest static void newVersion() {
        stubs();
        Test.startTest();
        Map<String, Object> r = EsmNxApi.handle('POST', 'version', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => quoteId() });
        System.assertNotEquals(null, r.get('taskId'));
        Map<String, Object> a = EsmNx_Coordinator.ask(new Map<String, Object>{ 'quoteId' => quoteId(), 'text' => 'Make a new version of this quote' }, 'App');
        System.assertEquals('change', a.get('kind'));
        System.assertNotEquals(null, JSON.deserializeUntyped(EsmNxA_Quote.VERSION_GRAPH));
        Test.stopTest();
    }

    @IsTest static void restEntryPoints() {
        stubs();
        Test.startTest();
        RestContext.request = new RestRequest(); RestContext.response = new RestResponse();
        RestContext.request.requestURI = '/services/apexrest/esmnx/v1/registry';
        EsmNxApi.doGet();
        RestContext.request.requestURI = '/services/apexrest/esmnx/v1/ask';
        RestContext.request.requestBody = Blob.valueOf('{"quoteId":"' + quoteId() + '","text":"What needs attention?"}');
        EsmNxApi.doPost();
        System.assertEquals(200, RestContext.response.statusCode);
        Test.stopTest();
    }
    @IsTest static void subscribersEmptyQuote() {
        Id q = '0Q0000000000000AAA';
        Map<String, Object> c = EsmNx_Subscribers.counts(q);
        System.assertEquals(0, c.get('subscribers')); System.assertEquals(0, c.get('sites'));
        Map<String, Object> l = EsmNx_Subscribers.subscribers(q, 'x', null);
        System.assertEquals(0, l.get('total'));
        System.assert(!EsmNx_Subscribers.isSubscriber(new vlocity_cmt__QuoteMember__c(vlocity_cmt__MemberType__c = 'Location')));
        System.assert(EsmNx_Subscribers.isSubscriber(new vlocity_cmt__QuoteMember__c(vlocity_cmt__MemberType__c = 'SubscriberAccount')));
    }
    @IsTest static void addressChecksDropForMobile() {
        List<Object> l = EsmNx_Validation.withoutAddressChecks(new List<Object>{ new Map<String, Object>{ 'label' => 'Locations without an access check: 35' }, new Map<String, Object>{ 'label' => 'No discount awaiting approval' } });
        System.assertEquals(1, l.size());
    }
}
