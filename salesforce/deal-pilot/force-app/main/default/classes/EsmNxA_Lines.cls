/**
 * Check_Site_Lines (spec MS journey stage 5, MP-SA per site): the BT line checker for each chosen site (simulated in this phase):
 * technology, maximum speed, gold address and any working line. Applying it records the result on each site and sets the site's
 * broadband connection type (Fiber or Copper), which ESM's eligibility reads when broadband offers are added. Undo restores both.
 */
public with sharing class EsmNxA_Lines implements EsmHarness.Adapter {
    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = (Id) (input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId);
        switch on op {
            when 'linesTry' { return linesTry(q, EsmNx.mapOf(input.get('sites'))); }
            when 'linesApply' { return linesApply(q, EsmNx.mapOf(input.get('preview'))); }
            when 'linesUndo' { return linesUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'linesVerify' { return linesVerify(q, EsmNx.mapOf(input.get('preview'))); }
        }
        throw new EsmHarness.HarnessException('Unknown line check request ' + op);
    }

    @TestVisible static Map<String, Object> linesTry(Id q, Map<String, Object> sites) {
        List<String> ids = EsmNxA_SiteGroups.memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        Map<String, Object> results = new Map<String, Object>(); Map<String, Integer> byTech = new Map<String, Integer>(); Integer working = 0;
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__PostalCode__c, vlocity_cmt__StreetAddress__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE]) {
            Map<String, Object> r = EsmNx_BtServices.get().lineCheck(m.vlocity_cmt__PostalCode__c, m.vlocity_cmt__StreetAddress__c);
            r.put('checkedAt', System.now());
            results.put(m.Id, r);
            String t = r.get('fttp') == true ? (r.get('gold') == true ? 'Full Fibre (gold address)' : 'Full Fibre (not gold)') : 'Standard Fibre (SoGEA) only';
            byTech.put(t, (byTech.containsKey(t) ? byTech.get(t) : 0) + 1);
            if (r.get('workingLine') != null) working++;
        }
        List<Object> facts = new List<Object>();
        for (String t : byTech.keySet()) facts.add(t + ': ' + byTech.get(t) + ' site' + (byTech.get(t) == 1 ? '' : 's'));
        if (working > 0) facts.add(working + ' with a working line at the address (can be taken over)');
        facts.add('Each site\'s connection type is set from it (Fiber or Copper), so ESM offers only what the line can take' + (EsmNx_BtServices.simulated() ? ' (line checker simulated in this phase)' : ''));
        return new Map<String, Object>{ 'kind' => 'siteLines', 'title' => 'Line check for ' + results.size() + ' site' + (results.size() == 1 ? '' : 's'), 'facts' => facts, 'results' => results };
    }
    static Map<String, Object> linesApply(Id q, Map<String, Object> pv) {
        Map<String, Object> results = EsmNx.mapOf(pv.get('results'));
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> qual = EsmNx.mapOf(s.get('qual')), prevQual = new Map<String, Object>(), prevType = new Map<String, Object>();
        Set<Id> ids = new Set<Id>(); for (String k : results.keySet()) ids.add((Id) k);
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, vlocity_cmt__BroadbandConnectionType__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE];
        for (vlocity_cmt__QuoteMember__c m : ms) {
            Map<String, Object> res = EsmNx.mapOf(results.get(m.Id));
            prevQual.put(m.Id, qual.get(m.Id)); prevType.put(m.Id, m.vlocity_cmt__BroadbandConnectionType__c);
            qual.put(m.Id, res);
            m.vlocity_cmt__BroadbandConnectionType__c = res.get('fttp') == true ? 'Fiber' : 'Copper';
        }
        update as user ms;
        s.put('qual', qual); EsmNx_Desk.save(r, s);
        return new Map<String, Object>{ 'previousQual' => prevQual, 'previousType' => prevType };
    }
    static Map<String, Object> linesUndo(Id q, Map<String, Object> done) {
        Map<String, Object> pq = EsmNx.mapOf(done.get('previousQual')), pt = EsmNx.mapOf(done.get('previousType'));
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> qual = EsmNx.mapOf(s.get('qual'));
        List<vlocity_cmt__QuoteMember__c> ms = new List<vlocity_cmt__QuoteMember__c>();
        for (String k : pt.keySet()) { ms.add(new vlocity_cmt__QuoteMember__c(Id = k, vlocity_cmt__BroadbandConnectionType__c = EsmNx.str(pt.get(k)))); if (pq.get(k) == null) qual.remove(k); else qual.put(k, pq.get(k)); }
        if (!ms.isEmpty()) update as user ms;
        s.put('qual', qual); EsmNx_Desk.save(r, s);
        return new Map<String, Object>{ 'restored' => ms.size() };
    }
    static Map<String, Object> linesVerify(Id q, Map<String, Object> pv) {
        Map<String, Object> results = EsmNx.mapOf(pv.get('results'));
        Set<Id> ids = new Set<Id>(); for (String k : results.keySet()) ids.add((Id) k);
        Integer typed = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids AND vlocity_cmt__BroadbandConnectionType__c != null WITH USER_MODE];
        return new Map<String, Object>{ 'ok' => typed == ids.size(), 'details' => typed + ' of ' + ids.size() + ' sites have their connection type' };
    }
}
