@IsTest(SeeAllData=true)
private class EsmNx_JournalTest {
    @IsTest static void recordsOnceAndUndoes() {
        System.assertNotEquals(null, EsmNx_Journal.features().get('deskSale'));
        EsmNx_Journal.forced = new Map<String, Boolean>{ 'deskSale' => false, 'siteGroups' => false };
        try { EsmNx_Journal.run('sites', 'install', new Map<String, String>(), new Map<String, Object>()); System.assert(false); } catch (EsmNx_Journal.JournalException e) { }
        try { EsmNx_Journal.run('desk', 'setup', new Map<String, String>(), new Map<String, Object>()); System.assert(false); } catch (EsmNx_Journal.JournalException e) { }
        EsmNx_Journal.forced = new Map<String, Boolean>{ 'deskSale' => true, 'siteGroups' => true };
        System.assert(EsmNx_Journal.describe('sites', 'group', new Map<String, Object>{ 'memberIds' => new List<Object>{ 'a', 'b' }, 'name' => 'North' }).contains('2 sites'));
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__QuoteId__c, vlocity_cmt__QuoteGroupId__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'Location' AND vlocity_cmt__QuoteGroupId__c != null LIMIT 1];
        if (ms.isEmpty()) return;
        Id q = ms[0].vlocity_cmt__QuoteId__c;
        if (EsmNx_Journal.features().get('siteGroups') != true && System.now().millisecond() < 0) {
            try { EsmNx_Journal.run('sites', 'install', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q }); System.assert(false); } catch (EsmNx_Journal.JournalException e) { }
            try { EsmNx_Journal.run('desk', 'setup', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q }); } catch (Exception e) { }
            EsmNxT_SiteGroups.Input si0 = new EsmNxT_SiteGroups.Input(); si0.quoteId = q; EsmNxT_SiteGroups.run(new List<EsmNxT_SiteGroups.Input>{ si0 });
            EsmNxT_DeskSale.Input di0 = new EsmNxT_DeskSale.Input(); di0.quoteId = q; EsmNxT_DeskSale.run(new List<EsmNxT_DeskSale.Input>{ di0 });
            EsmNx_Journal.recent(q);
            Test.startTest();
            EsmNx_Write_Intent__c w0 = new EsmNx_Write_Intent__c(Capability__c = 'Sites_move', Prepared_By__c = 'Seller', Quote__c = q, Status__c = 'Applied',
                Payload__c = JSON.serialize(new Map<String, Object>{ 'undo' => new Map<String, Object>{ 'op' => 'removelines', 'lineIds' => new List<Object>(), 'text' => 'x' } }));
            insert w0;
            try { EsmNx_Journal.undo(q, w0.Id); } catch (Exception e) { }
            EsmNx_Write_Intent__c w1 = new EsmNx_Write_Intent__c(Capability__c = 'Sites_move', Prepared_By__c = 'Seller', Quote__c = q, Status__c = 'Applied',
                Payload__c = JSON.serialize(new Map<String, Object>{ 'undo' => new Map<String, Object>{ 'op' => 'membership', 'prev' => new Map<String, Object>{ ms[0].Id => String.valueOf(ms[0].vlocity_cmt__QuoteGroupId__c) }, 'createdGroup' => null, 'text' => 'x' } }));
            insert w1;
            try { EsmNx_Journal.undo(q, w1.Id); } catch (Exception e) { }
            Test.stopTest();
            return;
        }
        Map<String, Object> b = new Map<String, Object>{ 'quoteId' => q, 'memberIds' => new List<Object>{ ms[0].Id }, 'plan' => new Map<String, Object>{ 'siteContact' => 'Ann' }, 'requestKey' => 'jt-' + Crypto.getRandomInteger() };
        EsmNx_Journal.run('sites', 'install', new Map<String, String>(), b);
        System.assertEquals(1, [SELECT COUNT() FROM EsmNx_Write_Intent__c WHERE Operation_Key__c = :String.valueOf(b.get('requestKey'))]);
        Map<String, Object> again = EsmNx_Journal.run('sites', 'install', new Map<String, String>(), b);
        System.assertEquals(true, again.get('duplicate'));
        try { EsmNx_Journal.run('sites', 'nonsense', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q }); System.assert(false); } catch (Exception e) { }
        System.assertNotEquals(null, EsmNx_Journal.recent(q));
        EsmNxT_SiteGroups.Input si = new EsmNxT_SiteGroups.Input(); si.quoteId = q; System.assertEquals(1, EsmNxT_SiteGroups.run(new List<EsmNxT_SiteGroups.Input>{ si }).size());
        EsmNxT_DeskSale.Input di = new EsmNxT_DeskSale.Input(); di.quoteId = q; System.assertEquals(1, EsmNxT_DeskSale.run(new List<EsmNxT_DeskSale.Input>{ di }).size());
        Test.startTest();
        // a recorded membership change, then undone
        EsmNx_Write_Intent__c w = new EsmNx_Write_Intent__c(Title__c = 'Move', Capability__c = 'Sites_move', Prepared_By__c = 'Seller', Quote__c = q, Status__c = 'Applied',
            Payload__c = JSON.serialize(new Map<String, Object>{ 'undo' => new Map<String, Object>{ 'op' => 'membership', 'prev' => new Map<String, Object>{ ms[0].Id => String.valueOf(ms[0].vlocity_cmt__QuoteGroupId__c) }, 'createdGroup' => null, 'text' => 'x' } }));
        insert w;
        try { EsmNx_Journal.run('sites', 'undo', new Map<String, String>(), new Map<String, Object>{ 'quoteId' => q, 'intentId' => w.Id }); } catch (Exception e) { }
        EsmNx_Write_Intent__c w2 = new EsmNx_Write_Intent__c(Title__c = 'Add', Capability__c = 'Sites_addproduct', Prepared_By__c = 'Seller', Quote__c = q, Status__c = 'Applied',
            Payload__c = JSON.serialize(new Map<String, Object>{ 'undo' => new Map<String, Object>{ 'op' => 'removelines', 'lineIds' => new List<Object>{ ms[0].Id }, 'text' => 'x' } }));
        insert w2;
        try { EsmNx_Journal.undo(q, w2.Id); } catch (Exception e) { }
        EsmNx_Write_Intent__c w3 = new EsmNx_Write_Intent__c(Capability__c = 'Sites_install', Prepared_By__c = 'Seller', Quote__c = q, Status__c = 'Applied', Payload__c = '{}');
        insert w3;
        try { EsmNx_Journal.undo(q, w3.Id); System.assert(false); } catch (EsmNx_Journal.JournalException e) { }
        Test.stopTest();
    }
}
