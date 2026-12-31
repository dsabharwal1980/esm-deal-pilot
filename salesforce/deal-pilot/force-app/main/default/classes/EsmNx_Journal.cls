/**
 * The record of what the desk sale and site group pages change (ESM Deal Pilot principles 3 and 8: every write recorded, applied
 * once, undoable where ESM allows). Every POST to /desk/* and /sites/* that changes the quote goes through run():
 *   - a request key (sent by the app with each click) makes a repeated request a no-op: the second one returns the current view;
 *   - each change is recorded as a write intent (Applied or Failed) on the quote, so it shows in the quote's Activity;
 *   - site group changes keep what is needed to reverse them: membership (move, new group, split) is put back and a group the
 *     change created is removed when it is empty; a product added to sites is removed again. Undo runs through ESM like the change.
 * Feature switches (EsmNx_Setting__mdt Desk_Sale__c, Site_Groups__c) turn the two pages off without a deployment.
 */
public with sharing class EsmNx_Journal {
    public class JournalException extends Exception {}
    // steps ESM runs in small pieces after a recorded change: not recorded on their own
    static final Set<String> STEPS = new Set<String>{ 'mealdeal', 'distancestep' };
    static final Map<String, String> TITLES = new Map<String, String>{
        'desk/setup' => 'Desk sale: company size and activation date', 'desk/qualify' => 'Desk sale: address checked', 'desk/add' => 'Desk sale: product added to the basket',
        'desk/addon' => 'Desk sale: add-on added', 'desk/qty' => 'Desk sale: quantity changed', 'desk/attr' => 'Desk sale: setting changed', 'desk/remove' => 'Desk sale: product removed',
        'desk/variant' => 'Desk sale: meal deal rule changed', 'desk/confirm' => 'Desk sale: basket confirmed on the site', 'desk/reopen' => 'Desk sale: basket reopened',
        'desk/contract' => 'Desk sale: contract sent', 'desk/sign' => 'Desk sale: contract signed', 'desk/config' => 'Desk sale: product details saved', 'desk/reset' => 'Desk sale: basket cleared',
        'desk/checkout' => 'Desk sale: checkout details saved', 'desk/book' => 'Desk sale: appointment booked', 'desk/credit' => 'Desk sale: credit check run',
        'sites/group' => 'Site groups: new group', 'sites/move' => 'Site groups: sites moved', 'sites/split' => 'Site groups: group split', 'sites/removegroup' => 'Site groups: empty group removed',
        'sites/addproduct' => 'Sites: product added', 'sites/removeproduct' => 'Sites: product removed', 'sites/distance' => 'Sites: distance checked and priced',
        'sites/install' => 'Sites: installation details saved', 'sites/date' => 'Sites: dates booked', 'sites/approval' => 'Quote approval', 'sites/undo' => 'Undo' };

    public static Map<String, Object> run(String area, String sub, Map<String, String> params, Map<String, Object> body) {
        Map<String, Boolean> f = features();
        if (area == 'desk' && !f.get('deskSale')) throw new JournalException('The desk sale is switched off in ESM Deal Pilot settings.');
        if (area == 'sites' && !f.get('siteGroups')) throw new JournalException('Site groups are switched off in ESM Deal Pilot settings.');
        if (STEPS.contains(sub)) return call(area, sub, params, body);
        if (area == 'sites' && sub == 'undo') return undo(EsmNx.str(body.get('quoteId')), EsmNx.str(body.get('intentId')));
        Id quoteId = (Id) EsmNx.str(body.get('quoteId'));
        String key = EsmNx.str(body.get('requestKey'));
        if (key != null && ![SELECT Id FROM EsmNx_Write_Intent__c WHERE Operation_Key__c = :key AND Status__c = 'Applied' WITH USER_MODE LIMIT 1].isEmpty()) {
            Map<String, Object> v = call(area, null, new Map<String, String>{ 'quoteId' => quoteId }, null);
            v.put('duplicate', true); return v;
        }
        Map<String, Object> before = area == 'sites' ? snapshot(quoteId, sub, body) : null;
        EsmNx_Write_Intent__c w = new EsmNx_Write_Intent__c(Title__c = describe(area, sub, body), Capability__c = (area == 'desk' ? 'Desk_' : 'Sites_') + sub, Prepared_By__c = 'Seller', Quote__c = quoteId, Operation_Key__c = key);
        try {
            Map<String, Object> out = call(area, sub, params, body);
            Map<String, Object> undoInfo = before == null ? null : undoOf(quoteId, sub, before);
            w.Status__c = 'Applied';
            w.Payload__c = JSON.serialize(new Map<String, Object>{ 'request' => body, 'undo' => undoInfo }).left(131000);
            insert as user w;
            if (out != null && out.containsKey('changes')) out.put('changes', recent(quoteId));
            return out;
        } catch (Exception e) {
            w.Status__c = 'Failed'; w.Payload__c = JSON.serialize(new Map<String, Object>{ 'request' => body, 'error' => e.getMessage() }).left(131000); w.Operation_Key__c = null;
            try { insert as user w; } catch (Exception e2) { }
            throw e;
        }
    }
    static Map<String, Object> call(String area, String sub, Map<String, String> params, Map<String, Object> body) {
        if (sub == null) return area == 'desk' ? EsmNx_Desk.handle('GET', null, params, null) : EsmNx_Sites.handle('GET', null, params, null);
        return area == 'desk' ? EsmNx_Desk.handle('POST', sub, params, body) : EsmNx_Sites.handle('POST', sub, params, body);
    }
    @TestVisible static String describe(String area, String sub, Map<String, Object> b) {
        String t = TITLES.containsKey(area + '/' + sub) ? TITLES.get(area + '/' + sub) : area + ' ' + sub;
        Integer n = EsmNx.listOf(b.get('memberIds')).size();
        if (n > 0) t += ' (' + n + ' site' + (n == 1 ? '' : 's') + ')';
        if (b.get('name') != null && String.isNotBlank(String.valueOf(b.get('name')))) t += ': ' + b.get('name');
        if (sub == 'approval' && b.get('action') != null) t += ': ' + b.get('action');
        return t.left(255);
    }

    /* ------------------------------------------------------------ undo for site group changes */
    static List<String> members(Id quoteId, Map<String, Object> b) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(b.get('memberIds'))) ids.add(String.valueOf(o));
        String g = EsmNx.str(b.get('groupId'));
        if (ids.isEmpty() && g != null) for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c = :g WITH USER_MODE]) ids.add(m.Id);
        return ids;
    }
    static Map<String, Object> snapshot(Id quoteId, String sub, Map<String, Object> b) {
        if (sub != 'move' && sub != 'group' && sub != 'split' && sub != 'addproduct') return null;
        List<String> ids = members(quoteId, b);
        Map<String, Object> prev = new Map<String, Object>(); Set<String> lines = new Set<String>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, vlocity_cmt__QuoteGroupId__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE]) prev.put(m.Id, m.vlocity_cmt__QuoteGroupId__c == null ? '' : String.valueOf(m.vlocity_cmt__QuoteGroupId__c));
        if (sub == 'addproduct') for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__QuoteMemberId__c IN :ids AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) lines.add(l.Id);
        return new Map<String, Object>{ 'members' => ids, 'prev' => prev, 'lines' => new List<String>(lines), 'productId' => b.get('productId') };
    }
    static Map<String, Object> undoOf(Id quoteId, String sub, Map<String, Object> before) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(before.get('members'))) ids.add(String.valueOf(o));
        if (sub == 'addproduct') {
            Set<Object> had = new Set<Object>(EsmNx.listOf(before.get('lines'))); List<String> added = new List<String>();
            for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__QuoteMemberId__c IN :ids AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) if (!had.contains(String.valueOf(l.Id))) added.add(l.Id);
            return added.isEmpty() ? null : new Map<String, Object>{ 'op' => 'removelines', 'lineIds' => added, 'text' => 'Remove the ' + added.size() + ' line(s) added' };
        }
        String created = null;
        if ((sub == 'group' || sub == 'split') && !ids.isEmpty()) { vlocity_cmt__QuoteMember__c m = [SELECT vlocity_cmt__QuoteGroupId__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :ids[0] WITH USER_MODE]; created = m.vlocity_cmt__QuoteGroupId__c; }
        return new Map<String, Object>{ 'op' => 'membership', 'prev' => before.get('prev'), 'createdGroup' => created, 'text' => 'Put the sites back in their previous groups' + (created == null ? '' : ' and remove the new group') };
    }
    public static Map<String, Object> undo(String quoteId, String intentId) {
        EsmNx_Write_Intent__c w = [SELECT Id, Status__c, Payload__c, Title__c, Quote__c FROM EsmNx_Write_Intent__c WHERE Id = :intentId AND Quote__c = :quoteId WITH USER_MODE];
        if (w.Status__c != 'Applied') throw new JournalException('This change is ' + w.Status__c.toLowerCase() + '; there is nothing to undo.');
        Map<String, Object> p = (Map<String, Object>) JSON.deserializeUntyped(w.Payload__c);
        Map<String, Object> u = p.get('undo') instanceof Map<String, Object> ? (Map<String, Object>) p.get('undo') : null;
        if (u == null) throw new JournalException('This change cannot be undone here.');
        if (u.get('op') == 'removelines') {
            List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(u.get('lineIds'))) ids.add(String.valueOf(o));
            List<String> still = new List<String>(); for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE Id IN :ids WITH USER_MODE]) still.add(l.Id);
            if (!still.isEmpty()) EsmCwEsm.deleteLines(quoteId, still);
        } else {
            Map<String, Object> prev = (Map<String, Object>) u.get('prev');
            Map<String, List<String>> byTarget = new Map<String, List<String>>();
            for (String m : prev.keySet()) { String g = String.valueOf(prev.get(m)); if (!byTarget.containsKey(g)) byTarget.put(g, new List<String>()); byTarget.get(g).add(m); }
            for (String g : byTarget.keySet()) EsmNx_Sites.move((Id) quoteId, byTarget.get(g), g, false);
            String created = EsmNx.str(u.get('createdGroup'));
            if (created != null && !byTarget.containsKey(created) && [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c = :created WITH USER_MODE] == 0) EsmCwEsm.removeGroup(quoteId, created);
        }
        w.Status__c = 'Undone'; update as user w;
        insert as user new EsmNx_Write_Intent__c(Title__c = ('Undo: ' + w.Title__c).left(255), Capability__c = 'Sites_undo', Prepared_By__c = 'Seller', Quote__c = quoteId, Status__c = 'Applied');
        return EsmNx_Sites.view((Id) quoteId);
    }
    /** The last site group changes on the quote, newest first, with whether each can be undone. */
    public static List<Object> recent(Id quoteId) {
        List<Object> out = new List<Object>();
        for (EsmNx_Write_Intent__c w : [SELECT Id, Title__c, Status__c, Payload__c, CreatedDate, CreatedBy.Name FROM EsmNx_Write_Intent__c WHERE Quote__c = :quoteId AND Capability__c LIKE 'Sites_%' WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 8]) {
            String undoText = null;
            if (w.Status__c == 'Applied' && w.Payload__c != null && w.Payload__c.contains('"op"')) { try { Map<String, Object> u = (Map<String, Object>) ((Map<String, Object>) JSON.deserializeUntyped(w.Payload__c)).get('undo'); if (u != null) undoText = EsmNx.str(u.get('text')); } catch (Exception e) { } }
            out.add(new Map<String, Object>{ 'id' => w.Id, 'title' => w.Title__c, 'status' => w.Status__c, 'when' => w.CreatedDate, 'by' => w.CreatedBy.Name, 'undo' => undoText });
        }
        return out;
    }

    /* ------------------------------------------------------------ switches */
    @TestVisible static Map<String, Boolean> forced;
    public static Map<String, Boolean> features() {
        if (forced != null) return forced;
        Map<String, Boolean> out = new Map<String, Boolean>{ 'deskSale' => true, 'siteGroups' => true };
        for (EsmNx_Setting__mdt r : [SELECT Desk_Sale__c, Site_Groups__c FROM EsmNx_Setting__mdt WHERE DeveloperName = 'Default' LIMIT 1]) { out.put('deskSale', r.Desk_Sale__c == true); out.put('siteGroups', r.Site_Groups__c == true); }
        return out;
    }
}
