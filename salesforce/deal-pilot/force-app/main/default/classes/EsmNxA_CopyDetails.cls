/**
 * Harness adapter: copy a root line's technical (non-priced) order attributes to other roots with the same children.
 *   Copy_Order_Details  copyTry (which roots qualify: same product, same child products; what changes, line by line, child to child)
 *                       · apply copy (through ESM, no repricing) · undo (previous values back) · verify (read back)
 * Values meant to differ per site (LAN range, NTE, router and access point locations) are copied only when the seller names them.
 */
public with sharing class EsmNxA_CopyDetails implements EsmHarness.Adapter {
    /** copied by default: the details that are usually the same across sites */
    public static final Set<String> SHARED = new Set<String>{ 'custInterface', 'vlanId', 'alertContact', 'directory' };

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = (Id) (input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId);
        switch on op {
            when 'copyTry' { return copyTry(q, EsmNx.str(input.get('source')), EsmNx.str(input.get('attributes')), EsmNx.str(input.get('target'))); }
            when 'copy' { return copy(q, EsmNx.mapOf(input.get('preview'))); }
            when 'copyUndo' { return copyUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'copyVerify' { return copyVerify(q, EsmNx.mapOf(input.get('preview'))); }
        }
        throw new EsmHarness.HarnessException('Unknown copy operation: ' + op);
    }

    class Ln { QuoteLineItem li; String code; Map<String, Object> sel; }
    /** a root line and its children, by product code (a repeated child keeps its order) */
    static Map<Id, List<Ln>> family(Id q) {
        Map<String, Id> rootOfRef = new Map<String, Id>(); Map<Id, List<Ln>> out = new Map<Id, List<Ln>>();
        List<QuoteLineItem> all = [SELECT Id, Product2Id, Product2.Name, Product2.ProductCode, vlocity_cmt__ParentItemId__c, vlocity_cmt__RootItemId__c, vlocity_cmt__AssetReferenceId__c, vlocity_cmt__QuoteMemberId__c,
            vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c, vlocity_cmt__QuoteMemberId__r.Site_Group__c, vlocity_cmt__AttributeSelectedValues__c FROM QuoteLineItem WHERE QuoteId = :q WITH USER_MODE ORDER BY vlocity_cmt__LineNumber__c LIMIT 10000];
        for (QuoteLineItem li : all) if (li.vlocity_cmt__ParentItemId__c == null) { out.put(li.Id, new List<Ln>()); if (li.vlocity_cmt__AssetReferenceId__c != null) rootOfRef.put(li.vlocity_cmt__AssetReferenceId__c, li.Id); }
        for (QuoteLineItem li : all) {
            Id root = li.vlocity_cmt__ParentItemId__c == null ? li.Id : rootOfRef.get(li.vlocity_cmt__RootItemId__c);
            if (root == null || !out.containsKey(root)) continue;
            Ln l = new Ln(); l.li = li; l.code = li.Product2.ProductCode;
            l.sel = String.isBlank(li.vlocity_cmt__AttributeSelectedValues__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(li.vlocity_cmt__AttributeSelectedValues__c);
            out.get(root).add(l);
        }
        return out;
    }
    static String shape(List<Ln> f) { List<String> c = new List<String>(); for (Ln l : f) c.add(l.code); c.sort(); return String.join(c, ','); }
    static String siteOf(Map<Id, List<Ln>> fam, Id root) { for (Ln l : fam.get(root)) if (l.li.vlocity_cmt__QuoteMemberId__c != null) return String.valueOf(l.li.vlocity_cmt__QuoteMemberId__c); return null; }
    static String siteName(Map<Id, List<Ln>> fam, Id root) { for (Ln l : fam.get(root)) if (l.li.vlocity_cmt__QuoteMemberId__r != null) return l.li.vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c; return null; }
    static String groupOf(Map<Id, List<Ln>> fam, Id root) { for (Ln l : fam.get(root)) if (l.li.vlocity_cmt__QuoteMemberId__r != null) return l.li.vlocity_cmt__QuoteMemberId__r.Site_Group__c; return null; }

    @TestVisible static Map<String, Object> copyTry(Id q, String source, String attributes, String target) {
        Map<Id, List<Ln>> fam = family(q);
        Id src = null;
        if (source != null) for (Id r : fam.keySet()) if (String.valueOf(r) == source || String.valueOf(r).left(15) == source.left(15) || (siteName(fam, r) != null && siteName(fam, r).equalsIgnoreCase(source.trim()))) { src = r; break; }
        if (src == null) throw new EsmHarness.HarnessException('Which line should the order details be copied from? Name its site, for example Leeds Head Office.');
        // the attributes: those named, else the ones usually shared across sites
        Set<String> chosen = new Set<String>();
        if (String.isNotBlank(attributes) && !attributes.equalsIgnoreCase('shared')) {
            for (String part : attributes.split('[,;]')) { String p = part.trim().toLowerCase(); if (p == '') continue;
                for (String a : EsmNxA_Enrich.LINE_ATTR.keySet()) if (a.toLowerCase() == p || EsmNxA_Enrich.LABEL.get(a).toLowerCase().contains(p)) chosen.add(a); }
            if (attributes.equalsIgnoreCase('all')) chosen.addAll(EsmNxA_Enrich.LINE_ATTR.keySet());
        }
        if (chosen.isEmpty()) chosen.addAll(SHARED);
        // the source values, per child product (the Nth repeated child to the Nth)
        Map<String, List<Map<String, Object>>> values = new Map<String, List<Map<String, Object>>>();
        Integer nVals = 0;
        for (Ln l : fam.get(src)) {
            Map<String, Object> v = new Map<String, Object>();
            for (String a : chosen) if (EsmNxA_Enrich.LINE_PRODUCTS.get(a).contains(l.code)) { Object x = l.sel.get(EsmNxA_Enrich.LINE_ATTR.get(a)); if (x != null && String.isNotBlank(String.valueOf(x))) { v.put(a, String.valueOf(x)); nVals++; } }
            if (!values.containsKey(l.code)) values.put(l.code, new List<Map<String, Object>>());
            values.get(l.code).add(v);
        }
        if (nVals == 0) throw new EsmHarness.HarnessException('The ' + siteName(fam, src) + ' line has none of those order details to copy yet.');
        // the targets: same product, same children; a site group, named sites or all
        Id srcProduct = fam.get(src)[0].li.Product2Id;
        String t = target == null ? 'all' : target.trim();
        List<Object> changes = new List<Object>(), skipped = new List<Object>(); Set<String> sitesDone = new Set<String>(); Integer roots = 0;
        for (Id r : fam.keySet()) {
            if (r == src || fam.get(r).isEmpty() || fam.get(r)[0].li.Product2Id != srcProduct) continue;
            String sName = siteName(fam, r), g = groupOf(fam, r);
            if (!t.equalsIgnoreCase('all')) {
                Boolean inTarget = false;
                for (String part : t.split('[,;]')) { String p = part.trim(); if (p == '') continue; if ((g != null && g.equalsIgnoreCase(p)) || (sName != null && sName.equalsIgnoreCase(p))) inTarget = true; }
                if (!inTarget) continue;
            }
            // similar enough: it has every child that carries a copied value, as many times as the source (charges and other add-ons do not matter)
            Map<String, Integer> have = new Map<String, Integer>(); for (Ln l : fam.get(r)) have.put(l.code, have.containsKey(l.code) ? have.get(l.code) + 1 : 1);
            String missing = null;
            for (String code : values.keySet()) { Integer need = 0; for (Map<String, Object> m : values.get(code)) if (!m.isEmpty()) need++; if (need > 0 && (!have.containsKey(code) || have.get(code) < need)) { missing = code; break; } }
            if (missing != null) { String pn = missing; for (Ln l : fam.get(src)) if (l.code == missing) pn = l.li.Product2.Name; skipped.add(new Map<String, Object>{ 'site' => sName, 'reason' => 'has no ' + pn + ' line to copy to' }); continue; }
            roots++;
            Map<String, Integer> seen = new Map<String, Integer>();
            for (Ln l : fam.get(r)) {
                Integer i = seen.containsKey(l.code) ? seen.get(l.code) : 0; seen.put(l.code, i + 1);
                List<Map<String, Object>> sv = values.get(l.code); if (sv == null || i >= sv.size()) continue;
                for (String a : sv[i].keySet()) {
                    Object cur = l.sel.get(EsmNxA_Enrich.LINE_ATTR.get(a)); String v = String.valueOf(sv[i].get(a));
                    if (cur != null && String.valueOf(cur) == v) continue;
                    changes.add(new Map<String, Object>{ 'lineId' => String.valueOf(l.li.Id), 'rootId' => String.valueOf(r), 'siteId' => siteOf(fam, r), 'site' => sName, 'product' => l.li.Product2.Name, 'attr' => a,
                        'label' => EsmNxA_Enrich.LABEL.get(a), 'code' => EsmNxA_Enrich.LINE_ATTR.get(a), 'current' => cur == null ? null : String.valueOf(cur), 'proposed' => v });
                    sitesDone.add(sName);
                }
            }
        }
        List<String> labels = new List<String>(); for (String a : chosen) labels.add(EsmNxA_Enrich.LABEL.get(a));
        List<Object> facts = new List<Object>{ 'From ' + siteName(fam, src) + ' (' + fam.get(src)[0].li.Product2.Name + '): ' + String.join(labels, ', '),
            roots + ' root' + (roots == 1 ? '' : 's') + ' with the children that carry them; ' + changes.size() + ' value' + (changes.size() == 1 ? '' : 's') + ' to set on ' + sitesDone.size() + ' site' + (sitesDone.size() == 1 ? '' : 's'),
            'Child to child (Access to Access, Port to Port); each site\'s own LAN range, NTE, router and access point locations stay unless named',
            'Set on the quote lines\' order attributes: not priced, the contract stays valid; undo puts the previous values back' };
        if (!skipped.isEmpty()) facts.add(skipped.size() + ' root' + (skipped.size() == 1 ? '' : 's') + ' not copied to: missing a line that carries these details');
        if (changes.isEmpty()) facts.add('Nothing to change: those roots already have these values');
        return new Map<String, Object>{ 'kind' => 'copyOrderDetails', 'title' => 'Copy order details from ' + siteName(fam, src) + ': ' + changes.size() + ' value' + (changes.size() == 1 ? '' : 's') + ' on ' + sitesDone.size() + ' site' + (sitesDone.size() == 1 ? '' : 's'),
            'facts' => facts, 'changes' => changes, 'skipped' => skipped };
    }
    /** the values on ESM's selected values of each line, in one save (non-priced attributes; see EsmNxA_Enrich) */
    static void setValues(List<Object> changes, Boolean undo) {
        Set<Id> ids = new Set<Id>(); for (Object o : changes) ids.add((Id) String.valueOf(((Map<String, Object>) o).get('lineId')));
        Map<Id, Map<String, Object>> sel = new Map<Id, Map<String, Object>>();
        for (QuoteLineItem li : [SELECT Id, vlocity_cmt__AttributeSelectedValues__c FROM QuoteLineItem WHERE Id IN :ids WITH USER_MODE])
            sel.put(li.Id, String.isBlank(li.vlocity_cmt__AttributeSelectedValues__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(li.vlocity_cmt__AttributeSelectedValues__c));
        for (Object o : changes) { Map<String, Object> c = (Map<String, Object>) o; Map<String, Object> m = sel.get((Id) String.valueOf(c.get('lineId'))); if (m != null) m.put(String.valueOf(c.get('code')), undo ? c.get('current') : c.get('proposed')); }
        List<QuoteLineItem> ups = new List<QuoteLineItem>(); for (Id i : sel.keySet()) ups.add(new QuoteLineItem(Id = i, vlocity_cmt__AttributeSelectedValues__c = JSON.serialize(sel.get(i))));
        // ESM-DEVIATION N-06: non-priced order attributes on ESM's own selected values, in one save
        update as user ups;
    }
    /** the screens' working copy of the site follows, so a later planning or checkout does not put the old value back */
    static void working(Id q, List<Object> changes, Boolean undo) {
        if (!EsmNx_Desk.isMulti(q)) return;
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r); Map<String, Object> install = EsmNx.mapOf(s.get('install'));
        for (Object o : changes) { Map<String, Object> c = (Map<String, Object>) o; String site = EsmNx.str(c.get('siteId')); if (site == null) continue;
            Map<String, Object> h = EsmNx.mapOf(install.get(site)); Object v = undo ? c.get('current') : c.get('proposed'); if (v == null) h.remove(String.valueOf(c.get('attr'))); else h.put(String.valueOf(c.get('attr')), v); install.put(site, h); }
        s.put('install', install); EsmNx_Desk.save(r, s);
    }
    static Map<String, Object> copy(Id q, Map<String, Object> pv) {
        List<Object> changes = EsmNx.listOf(pv.get('changes'));
        if (changes.isEmpty()) throw new EsmHarness.HarnessException('Nothing to copy: those roots already have these values.');
        Savepoint sp = Database.setSavepoint();
        try { setValues(changes, false); working(q, changes, false); }
        catch (Exception e) { Database.rollback(sp); throw new EsmHarness.HarnessException('ESM did not take the copy, so nothing was changed: ' + e.getMessage()); }
        return new Map<String, Object>{ 'changes' => changes };
    }
    static Map<String, Object> copyUndo(Id q, Map<String, Object> done) {
        List<Object> changes = EsmNx.listOf(done.get('changes'));
        setValues(changes, true);
        working(q, changes, true);
        return new Map<String, Object>{ 'restored' => changes.size() };
    }
    static Map<String, Object> copyVerify(Id q, Map<String, Object> pv) {
        List<Object> changes = EsmNx.listOf(pv.get('changes')); Set<Id> ids = new Set<Id>();
        for (Object o : changes) ids.add((Id) String.valueOf(((Map<String, Object>) o).get('lineId')));
        Map<Id, QuoteLineItem> lines = new Map<Id, QuoteLineItem>([SELECT Id, vlocity_cmt__AttributeSelectedValues__c FROM QuoteLineItem WHERE Id IN :ids WITH USER_MODE]);
        Integer ok = 0;
        for (Object o : changes) { Map<String, Object> c = (Map<String, Object>) o; QuoteLineItem li = lines.get((Id) String.valueOf(c.get('lineId')));
            Map<String, Object> sel = li == null || String.isBlank(li.vlocity_cmt__AttributeSelectedValues__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(li.vlocity_cmt__AttributeSelectedValues__c);
            if (String.valueOf(sel.get(String.valueOf(c.get('code')))) == String.valueOf(c.get('proposed'))) ok++; }
        return new Map<String, Object>{ 'ok' => ok == changes.size(), 'details' => ok + ' of ' + changes.size() + ' values read back from the quote lines' };
    }
}
