@IsTest(SeeAllData=true)
private class EsmNx_SubscribersTest {
    @IsTest static void listsSubscribersWithPlans() {
        List<AggregateResult> ar = [SELECT vlocity_cmt__QuoteId__c q FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__MemberType__c = 'SubscriberAccount' GROUP BY vlocity_cmt__QuoteId__c LIMIT 1];
        if (ar.isEmpty()) return;
        Id q = (Id) ar[0].get('q');
        Map<String, Object> all = EsmNx_Subscribers.subscribers(q, null, null);
        System.assert((Integer) all.get('subscribers') > 0);
        List<Object> plans = (List<Object>) all.get('plans');
        String g = plans.isEmpty() ? 'none' : String.valueOf(((Map<String, Object>) plans[0]).get('groupId'));
        Map<String, Object> one = EsmNx_Subscribers.subscribers(q, 'zzz-no-match', g);
        System.assertEquals(0, ((List<Object>) one.get('rows')).size());
    }
}
