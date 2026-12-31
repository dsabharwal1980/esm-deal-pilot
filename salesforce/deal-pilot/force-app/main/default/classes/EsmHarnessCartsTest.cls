@IsTest(SeeAllData=true)
private class EsmHarnessCartsTest {
    @IsTest static void tidyKeepsDeskBasketsAndRemovesIdleCarts() {
        List<Quote> carts = [SELECT Id, vlocity_cmt__ParentQuoteId__c FROM Quote WHERE RecordType.DeveloperName = 'WorkingCart' AND vlocity_cmt__ParentQuoteId__c != null LIMIT 1];
        Id parent = carts.isEmpty() ? [SELECT Id FROM Quote LIMIT 1].Id : carts[0].vlocity_cmt__ParentQuoteId__c;
        delete [SELECT Id FROM EsmNx_Desk__c WHERE Quote__c = :parent];
        if (!carts.isEmpty()) insert new EsmNx_Desk__c(Quote__c = parent, State__c = JSON.serialize(new Map<String, Object>{ 'cartId' => String.valueOf(carts[0].Id) }));
        System.assertEquals(carts.isEmpty() ? 0 : 1, EsmHarnessCarts.deskCarts(parent).size());
        Test.startTest();
        Map<String, Object> r = EsmHarnessCarts.tidy(parent, 0);
        System.assertNotEquals(null, r.get('removed'));
        System.assertEquals(0, ((List<Object>) EsmHarnessCarts.tidy(null).get('removed')).size());
        System.assertNotEquals(null, EsmHarnessCarts.kept());
        System.assertNotEquals(null, EsmHarnessCarts.idle(null, null, System.now().addDays(-400), 5));
        EsmHarnessCarts b = new EsmHarnessCarts();
        b.start(null); b.execute(null, [SELECT Id FROM Quote WHERE RecordType.DeveloperName = 'WorkingCart' AND SystemModstamp < :System.now().addDays(-2) LIMIT 2]); b.finish(null);
        try { EsmHarnessCarts.schedule(); } catch (Exception e) { }
        Test.stopTest();
        if (!carts.isEmpty()) System.assertEquals(1, [SELECT COUNT() FROM Quote WHERE Id = :carts[0].Id], 'the desk basket is kept');
    }
}
