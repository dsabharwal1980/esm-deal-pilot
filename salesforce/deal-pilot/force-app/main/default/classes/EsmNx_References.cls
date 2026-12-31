/**
 * BT order references and the messages that carry them (spec CM-03..CM-06):
 *  - the Customer Order Reference (BT + Contract ID) is set on the quote when the contract is sent, and is searchable;
 *  - when the contract is signed, each site (multi-site) or each product (desk sale) gets a Customer Sub Order Reference
 *    (order reference + "-" + a number); sites keep theirs in the searchable Sub-order Reference field;
 *  - one order confirmation message at master level when signed; then per-site messages (sub-order created, date booked,
 *    installation planned), each "sub-order reference, part of order reference".
 * Messages are simulated in this phase (recorded on the quote); the KCI service connects later.
 */
public with sharing class EsmNx_References {

    /** When the contract is sent: the order reference on the quote (searchable). */
    public static void onSent(Id quoteId, String masterRef) {
        try { update as user new Quote(Id = quoteId, Customer_Order_Reference__c = masterRef); } catch (Exception e) { System.debug(LoggingLevel.WARN, 'order reference: ' + e.getMessage()); }
    }

    /** When the contract is signed: sub-order references and the first messages. `s` is the quote's state (saved by the caller). */
    public static void onSigned(Id quoteId, Map<String, Object> s) {
        String master = EsmNx.str(s.get('masterRef'));
        if (master == null) return;
        Map<String, Object> c = EsmNx_DeskCheckout.co(s);
        if (EsmNx_Desk.isMulti(quoteId)) {
            List<vlocity_cmt__QuoteMember__c> ms = sitesWithLines(quoteId);
            Map<String, Object> refs = new Map<String, Object>(); Integer i = 1;
            for (vlocity_cmt__QuoteMember__c m : ms) { String ref = subRef(master, i++, ms.size()); refs.put(m.Id, ref); m.Sub_Order_Reference__c = ref; }
            try { update as user ms; } catch (Exception e) { System.debug(LoggingLevel.WARN, 'sub-order references: ' + e.getMessage()); }
            s.put('subRefs', refs);
            addKci(c, 'Order confirmation', 'Order ' + master + ' confirmed (contract signed): ' + ms.size() + ' sub-orders, one per site', 'email');
            Map<String, Object> sk = new Map<String, Object>();
            for (vlocity_cmt__QuoteMember__c m : ms) sk.put(m.Id, new List<Object>{ msg('Sub-order created', 'Sub-order ' + refs.get(m.Id) + ' (part of ' + master + ') for ' + label(m) + ' created', 'email') });
            s.put('siteKcis', sk);
        } else {
            List<Object> refs = new List<Object>(); Integer i = 1;
            List<Object> roots = EsmNx.listOf(EsmNx_Desk.lines(quoteId, EsmNx.str(s.get('siteId'))).get('roots'));
            for (Object o : roots) refs.add(new Map<String, Object>{ 'product' => ((Map<String, Object>) o).get('name'), 'ref' => subRef(master, i++, roots.size()) });
            s.put('productRefs', refs);
            addKci(c, 'Order confirmation', 'Order ' + master + ' confirmed (contract signed): ' + refs.size() + ' product sub-orders', 'email');
        }
    }
    public static String subRef(String master, Integer i, Integer n) { return master + '-' + String.valueOf(i).leftPad(n > 99 ? 3 : 2, '0'); }

    public static final Integer KEEP_PER_SITE = 5;
    /** A message for each of these sites (after signing, when they have sub-orders). Saves the state itself. */
    public static void siteMessage(Id quoteId, List<String> memberIds, String type, String textForSite) {
        List<EsmNx_Desk__c> rs = [SELECT Id, State__c FROM EsmNx_Desk__c WHERE Quote__c = :quoteId WITH USER_MODE ORDER BY CreatedDate LIMIT 1];
        if (rs.isEmpty() || String.isBlank(rs[0].State__c)) return;
        Map<String, Object> s = (Map<String, Object>) JSON.deserializeUntyped(rs[0].State__c);
        Map<String, Object> refs = EsmNx.mapOf(s.get('subRefs'));
        if (refs.isEmpty()) return;
        String master = EsmNx.str(s.get('masterRef'));
        Map<String, Object> sk = EsmNx.mapOf(s.get('siteKcis'));
        for (String id : memberIds) {
            if (!refs.containsKey(id)) continue;
            List<Object> l = EsmNx.listOf(sk.get(id));
            l.add(msg(type, 'Sub-order ' + refs.get(id) + ': ' + textForSite, 'email'));
            // the latest messages per site only: 50+ sites share the quote's state record, which has a size limit
            while (l.size() > KEEP_PER_SITE) l.remove(0);
            sk.put(id, l);
        }
        s.put('siteKcis', sk); rs[0].State__c = JSON.serialize(s); update as user rs[0];
    }

    /** Find a quote by its order reference, a site's sub-order reference, or a product sub-order reference. */
    public static List<Object> find(String term) {
        List<Object> out = new List<Object>();
        String t = term == null ? '' : term.trim().toUpperCase().replaceAll('\\s', '');
        if (t.length() < 6) return out;
        if (t.startsWith('AGT')) t = 'BT-' + t;
        if (t.startsWith('BTAGT')) t = 'BT-' + t.substring(2);
        Set<Id> seen = new Set<Id>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c, Site_Group__c, Sub_Order_Reference__c, vlocity_cmt__QuoteId__c, vlocity_cmt__QuoteId__r.Name, vlocity_cmt__QuoteId__r.Account.Name, vlocity_cmt__QuoteId__r.Customer_Order_Reference__c
                                              FROM vlocity_cmt__QuoteMember__c WHERE Sub_Order_Reference__c = :t WITH USER_MODE LIMIT 5]) {
            out.add(new Map<String, Object>{ 'id' => m.vlocity_cmt__QuoteId__c, 'name' => m.vlocity_cmt__QuoteId__r.Name, 'account' => m.vlocity_cmt__QuoteId__r.Account?.Name, 'kind' => 'Sub-order',
                'ref' => m.Sub_Order_Reference__c, 'site' => label(m), 'siteId' => m.Id, 'master' => m.vlocity_cmt__QuoteId__r.Customer_Order_Reference__c });
            seen.add(m.vlocity_cmt__QuoteId__c);
        }
        // the order reference itself, or a product sub-order of it (reference + "-NN")
        List<String> keys = new List<String>{ t };
        if (Pattern.matches('.*-\\d{2,3}$', t)) keys.add(t.substringBeforeLast('-'));
        for (Quote q : [SELECT Id, Name, Account.Name, Customer_Order_Reference__c FROM Quote WHERE Customer_Order_Reference__c IN :keys WITH USER_MODE LIMIT 5]) {
            if (seen.contains(q.Id)) continue;
            out.add(new Map<String, Object>{ 'id' => q.Id, 'name' => q.Name, 'account' => q.Account?.Name, 'kind' => q.Customer_Order_Reference__c == t ? 'Order' : 'Product sub-order', 'ref' => t, 'master' => q.Customer_Order_Reference__c });
        }
        return out;
    }

    /* ------------------------------------------------------------ helpers */
    static List<vlocity_cmt__QuoteMember__c> sitesWithLines(Id quoteId) {
        Set<Id> withLines = new Set<Id>();
        for (AggregateResult a : [SELECT vlocity_cmt__QuoteMemberId__c m FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c != null WITH USER_MODE GROUP BY vlocity_cmt__QuoteMemberId__c]) withLines.add((Id) a.get('m'));
        return [SELECT Id, Name, vlocity_cmt__Title__c, Site_Group__c, Sub_Order_Reference__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :withLines WITH USER_MODE ORDER BY Site_Group__c NULLS LAST, vlocity_cmt__Title__c, Name LIMIT 2000];
    }
    static String label(vlocity_cmt__QuoteMember__c m) { return String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name; }
    static Map<String, Object> msg(String type, String text, String channel) { return new Map<String, Object>{ 'at' => System.now(), 'type' => type, 'text' => text, 'channel' => channel }; }
    static void addKci(Map<String, Object> c, String type, String text, String channel) {
        List<Object> k = EsmNx.listOf(c.get('kcis')); k.add(msg(type, text, channel)); c.put('kcis', k);
    }
}
