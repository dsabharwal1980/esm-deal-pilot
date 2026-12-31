/**
 * Harness adapter, order enrichment for desk and multi-site quotes: the order details each site needs (site contact and phone,
 * installation location, hazards and access, AiR, hub delivery, number to keep and current provider, directory) read from one or more
 * customer documents, matched to the quote's sites, and prepared as a change per site and attribute for the seller to review.
 *   Enrich_Order  try enrichTry (documents read, sites matched, current → proposed per attribute; the seller's changes and exclusions
 *                 are inputs, so the change is prepared again with them) · apply enrich (the same store the checkout and the planning
 *                 use) · undo (previous values) · verify (read back)
 * Nothing is guessed: a row whose site cannot be matched is listed, not applied; when two documents disagree the later one is proposed
 * and the other value is shown.
 */
public with sharing class EsmNxA_Enrich implements EsmHarness.Adapter {

    /** The attributes, their labels and the column words that name them (the longest matching word wins). */
    public static final List<String> ATTRS = new List<String>{ 'siteContact', 'sitePhone', 'installLocation', 'hazards', 'airAccessHours', 'airConsent', 'airParking', 'airPower', 'hubDelivery', 'numberChoice', 'portNumber', 'donor', 'directory', 'nteLocation', 'custInterface', 'lanRange', 'vlanId', 'alertContact', 'routerLocation', 'apLocation' };
    public static final Map<String, String> LABEL = new Map<String, String>{ 'siteContact' => 'Site contact', 'sitePhone' => 'Site contact phone', 'installLocation' => 'Installation location (floor, room)',
        'hazards' => 'Hazards and access', 'airAccessHours' => 'Access hours', 'airConsent' => 'Landlord consent', 'airParking' => 'Parking', 'airPower' => 'Power near the hub',
        'hubDelivery' => 'Hub delivery address', 'numberChoice' => 'Keep or new number', 'portNumber' => 'Number to keep', 'donor' => 'Current provider', 'directory' => 'Directory listing',
        'nteLocation' => 'NTE location (room, rack)', 'custInterface' => 'Customer handoff', 'lanRange' => 'Customer LAN range', 'vlanId' => 'VLAN ID',
        'alertContact' => 'Monitoring alert contact', 'routerLocation' => 'Router location', 'apLocation' => 'Access point location (floor, area)' };
    static final Map<String, List<String>> WORDS = new Map<String, List<String>>{
        'siteContact' => new List<String>{ 'site contact', 'contact name', 'installation contact', 'contact', 'on-site contact' },
        'sitePhone' => new List<String>{ 'contact phone', 'site phone', 'contact number', 'phone', 'mobile', 'telephone', 'tel' },
        'installLocation' => new List<String>{ 'installation location', 'install location', 'hub location', 'floor', 'room' },
        'hazards' => new List<String>{ 'hazards and access', 'hazard', 'access notes', 'access info', 'site access', 'access details' },
        'airAccessHours' => new List<String>{ 'access hours', 'opening hours', 'hours' },
        'airConsent' => new List<String>{ 'landlord consent', 'landlord', 'consent', 'wayleave' },
        'airParking' => new List<String>{ 'parking' },
        'airPower' => new List<String>{ 'power near', 'power', 'socket' },
        'hubDelivery' => new List<String>{ 'hub delivery', 'delivery address', 'deliver to', 'delivery' },
        'numberChoice' => new List<String>{ 'keep or new', 'number choice', 'keep number', 'keep my number' },
        'portNumber' => new List<String>{ 'number to keep', 'number to port', 'existing number', 'current number', 'port number', 'porting number' },
        'donor' => new List<String>{ 'current provider', 'losing provider', 'donor', 'provider', 'current supplier' },
        'directory' => new List<String>{ 'directory', 'listing' },
        'nteLocation' => new List<String>{ 'nte location', 'nte', 'rack location', 'rack', 'cabinet', 'demarcation' },
        'custInterface' => new List<String>{ 'customer handoff', 'customer interface', 'handoff', 'interface', 'port type' },
        'alertContact' => new List<String>{ 'monitoring alert contact', 'alert contact', 'monitoring contact', 'noc contact' },
        'routerLocation' => new List<String>{ 'router location', 'router' },
        'apLocation' => new List<String>{ 'access point location', 'access point', 'wi-fi location', 'wifi location' },
        'lanRange' => new List<String>{ 'lan range', 'lan ip', 'ip range', 'subnet', 'lan' },
        'vlanId' => new List<String>{ 'vlan id', 'vlan' },
        '_group' => new List<String>{ 'site group', 'group', 'set-up', 'setup' },
        '_site' => new List<String>{ 'site name', 'site', 'store', 'branch', 'premises', 'shop' },
        '_postcode' => new List<String>{ 'postcode', 'post code', 'zip' },
        '_street' => new List<String>{ 'street', 'address line', 'address' } };
    /** On a desk sale the checkout keeps two of them under its own names. */
    static final Map<String, String> DESK_KEY = new Map<String, String>{ 'installLocation' => 'airFloor', 'hazards' => 'accessInfo' };

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = (Id) (input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId);
        switch on op {
            when 'enrichTry' { return enrichTry(q, EsmNx.listOf(input.get('documents')), EsmNx.mapOf(input.get('edits'))); }
            when 'enrich' { return enrich(q, EsmNx.mapOf(input.get('preview'))); }
            when 'enrichUndo' { return enrichUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'enrichVerify' { return enrichVerify(q, EsmNx.mapOf(input.get('preview'))); }
            // the line attributes, a few sites per background job (ESM's attribute action is heavy): values from the saved details, or the previous ones on undo
            when 'enrichLines' { return enrichLines(q, EsmNx.mapOf(input.get('item')), null); }
            when 'enrichLinesUndo' { return enrichLines(q, EsmNx.mapOf(input.get('item')), EsmNx.mapOf(input.get('preview'))); }
            // a step of the checkout and the installation planning: their details onto the ESM records (first step: on undo; last step: on apply)
            when 'syncEsm' { syncToEsm(q); return new Map<String, Object>{ 'synced' => true }; }
            when 'none' { return new Map<String, Object>{ 'nothing' => true }; }
        }
        throw new EsmHarness.HarnessException('Unknown enrichment operation: ' + op);
    }

    /* ------------------------------------------------------------ prepare */
    @TestVisible static Map<String, Object> enrichTry(Id q, List<Object> documents, Map<String, Object> edits) {
        if (documents.isEmpty() && edits.isEmpty()) throw new EsmHarness.HarnessException('Read a customer document first.');
        Boolean multi = EsmNx_Desk.isMulti(q);
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        List<vlocity_cmt__QuoteMember__c> sites = [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__City__c, vlocity_cmt__PostalCode__c, Site_Group__c FROM vlocity_cmt__QuoteMember__c
                                                   WHERE vlocity_cmt__QuoteId__c = :q AND vlocity_cmt__MemberType__c = 'Location' WITH USER_MODE ORDER BY Name LIMIT 2000];
        if (!multi && EsmNx.str(s.get('siteId')) != null) {   // a desk sale: its one site
            List<vlocity_cmt__QuoteMember__c> one = new List<vlocity_cmt__QuoteMember__c>();
            for (vlocity_cmt__QuoteMember__c m : sites) if (String.valueOf(m.Id) == EsmNx.str(s.get('siteId'))) one.add(m);
            if (!one.isEmpty()) sites = one;
        }
        if (sites.isEmpty()) throw new EsmHarness.HarnessException('The quote has no sites to enrich yet.');
        Map<String, vlocity_cmt__QuoteMember__c> byId = new Map<String, vlocity_cmt__QuoteMember__c>();
        for (vlocity_cmt__QuoteMember__c m : sites) byId.put(String.valueOf(m.Id), m);
        // the site groups, so a row may name a whole group (each site's own row wins over its group's)
        Map<String, List<vlocity_cmt__QuoteMember__c>> groups = new Map<String, List<vlocity_cmt__QuoteMember__c>>();
        for (vlocity_cmt__QuoteMember__c m : sites) if (String.isNotBlank(m.Site_Group__c)) { String gk = m.Site_Group__c.toLowerCase().trim(); if (!groups.containsKey(gk)) groups.put(gk, new List<vlocity_cmt__QuoteMember__c>()); groups.get(gk).add(m); }

        // a site group made on the quote after the customer's list (a split, a move) is not in their documents: its sites take the rows of the
        // group they had in the customer's list, for the groups the documents do not name (Retail Parks and Flagships came from Store)
        Set<String> named = new Set<String>();
        for (Object d : documents) {
            List<Object> rows0 = EsmNx.listOf(EsmNx.mapOf(d).get('rows'));
            Set<String> keys0 = new Set<String>(); for (Object r : rows0) keys0.addAll(EsmNx.mapOf(r).keySet());
            String gc = columns(keys0).get('_group');
            if (gc != null) for (Object r : rows0) { String g0 = val(EsmNx.mapOf(r), gc); if (g0 != null) named.add(g0.toLowerCase().trim()); }
        }
        Map<String, String> cameFrom = new Map<String, String>();   // site id -> the group it had in the customer's list
        if (multi && !named.isEmpty()) {
            Map<String, vlocity_cmt__QuoteMember__c> byTitle = new Map<String, vlocity_cmt__QuoteMember__c>();
            for (vlocity_cmt__QuoteMember__c m : sites) if (m.vlocity_cmt__Title__c != null && (m.Site_Group__c == null || !named.contains(m.Site_Group__c.toLowerCase().trim()))) byTitle.put(m.vlocity_cmt__Title__c.toLowerCase().trim(), m);
            if (!byTitle.isEmpty())
                for (EsmNx_Plan_Row__c pr : [SELECT Site_Name__c, Group__c FROM EsmNx_Plan_Row__c WHERE Task__r.Quote__c = :q AND Group__c != null AND Site_Name__c != null WITH USER_MODE ORDER BY CreatedDate LIMIT 5000]) {
                    vlocity_cmt__QuoteMember__c m = byTitle.get(pr.Site_Name__c.toLowerCase().trim());
                    String og = pr.Group__c.toLowerCase().trim();
                    if (m == null || !named.contains(og) || cameFrom.containsKey(String.valueOf(m.Id))) continue;
                    cameFrom.put(String.valueOf(m.Id), pr.Group__c);
                    if (!groups.containsKey(og)) groups.put(og, new List<vlocity_cmt__QuoteMember__c>());
                    groups.get(og).add(m);
                }
        }

        // proposed[siteId|attr] = {value, source, others}
        Map<String, Map<String, Object>> proposed = new Map<String, Map<String, Object>>();
        List<Object> unmatched = new List<Object>(), docNames = new List<Object>(), ignoredCols = new List<Object>();
        Integer rowsRead = 0;
        for (Object d : documents) {
            Map<String, Object> doc = EsmNx.mapOf(d);
            String name = EsmNx.str(doc.get('fileName')) == null ? 'document' : EsmNx.str(doc.get('fileName'));
            docNames.add(name);
            List<Object> rows = EsmNx.listOf(doc.get('rows'));
            if (rows.isEmpty()) continue;
            Set<String> keys = new Set<String>();
            for (Object r : rows) keys.addAll(EsmNx.mapOf(r).keySet());
            Map<String, String> cols = columns(keys);
            for (String k : keys) if (!cols.values().contains(k)) ignoredCols.add(name + ': ' + k);
            Integer rowNo = 1;
            for (Object o : rows) {
                rowNo++; Map<String, Object> r = EsmNx.mapOf(o);
                Boolean hasAny = false; for (String a : ATTRS) if (val(r, cols.get(a)) != null) hasAny = true;
                if (!hasAny) continue;
                rowsRead++;
                // a row for a site group (a site group column, or the site column naming a group): every site of the group, below the sites' own rows
                String gName = val(r, cols.get('_group')), sName = val(r, cols.get('_site'));
                List<vlocity_cmt__QuoteMember__c> targets = new List<vlocity_cmt__QuoteMember__c>(); Integer level = 2; String src = name;
                vlocity_cmt__QuoteMember__c m = null;
                if (gName == null || sName != null || val(r, cols.get('_postcode')) != null || val(r, cols.get('_street')) != null) m = matchSite(sites, sName, val(r, cols.get('_postcode')), val(r, cols.get('_street')));   // no site column: a desk sale's one site
                if (m == null && multi) {
                    String g = gName != null && groups.containsKey(gName.toLowerCase().trim()) ? gName : (sName != null && groups.containsKey(sName.toLowerCase().trim()) ? sName : null);
                    if (g != null && sName != null && !groups.containsKey(sName.toLowerCase().trim()) && gName != null) g = null;   // a named site that is not on the quote is not its group
                    if (g != null) { targets.addAll(groups.get(g.toLowerCase().trim())); level = 1; src = name + ' (site group ' + g.trim() + ')'; }
                }
                if (m != null) targets.add(m);
                if (targets.isEmpty()) { unmatched.add(new Map<String, Object>{ 'document' => name, 'row' => rowNo, 'site' => firstNonNull(firstNonNull(sName, gName, null), val(r, cols.get('_postcode')), val(r, cols.get('_street'))),
                    'reason' => sites.size() <= 1 ? 'the row names a different site' : (gName != null && sName == null ? 'no site group with this name on this quote (for example a group made only when the groups are split)' : 'no site or site group on the quote matches this row') }); continue; }
                for (vlocity_cmt__QuoteMember__c t : targets) for (String a : ATTRS) {
                    String v = val(r, cols.get(a));
                    if (v == null) continue;
                    v = normalise(a, v);
                    String key = t.Id + '|' + a;
                    Map<String, Object> p = proposed.get(key);
                    if (p == null) p = new Map<String, Object>{ 'others' => new List<Object>(), 'level' => 0 };
                    Integer had = p.get('level') == null ? 0 : (Integer) p.get('level');
                    if (had > level) { if (EsmNx.str(p.get('value')) != v) ((List<Object>) p.get('others')).add(v + ' (' + src + ')'); continue; }   // the site's own value stays
                    if (p.get('value') != null && EsmNx.str(p.get('value')) != v) ((List<Object>) p.get('others')).add(p.get('value') + ' (' + p.get('source') + ')');
                    p.put('value', v); p.put('level', level);
                    p.put('source', level == 1 && cameFrom.containsKey(String.valueOf(t.Id)) ? name + ' (site group ' + cameFrom.get(String.valueOf(t.Id)) + ', which ' + t.Site_Group__c + ' came from)' : src);
                    proposed.put(key, p);
                }
            }
        }
        // the seller's changes: a new value, or empty to leave the attribute out
        for (String key : edits.keySet()) {
            List<String> parts = key.split('\\|');
            if (parts.size() != 2 || !byId.containsKey(parts[0]) || !LABEL.containsKey(parts[1])) continue;
            String v = edits.get(key) == null ? '' : String.valueOf(edits.get(key)).trim();
            Map<String, Object> p = proposed.containsKey(key) ? proposed.get(key) : new Map<String, Object>{ 'others' => new List<Object>() };
            if (v == '') { p.put('excluded', true); }
            else { if (p.get('value') != null && EsmNx.str(p.get('value')) != v) p.put('fromDocument', p.get('value')); p.put('value', v); p.put('source', 'changed by the seller'); p.remove('excluded'); }
            proposed.put(key, p);
        }

        // what is on the quote now: read from the ESM records each detail lives on (not the screens' copy)
        Map<String, Object> current = currentFromEsm(q, byId.keySet(), multi);
        // details only the checkout or the planning has given so far (not yet on an ESM object) still count as on the quote
        Map<String, Object> working = multi ? EsmNx.mapOf(s.get('install')) : new Map<String, Object>{ String.valueOf(sites[0].Id) => EsmNx.mapOf(s.get('config')) };
        for (String sid : byId.keySet()) {
            Map<String, Object> esm = current.containsKey(sid) ? (Map<String, Object>) current.get(sid) : new Map<String, Object>(), w = EsmNx.mapOf(working.get(sid));
            for (String a : ATTRS) if (!esm.containsKey(a) && EsmNx.str(w.get(storeKey(a, multi))) != null) esm.put(a, w.get(storeKey(a, multi)));
            current.put(sid, esm);
        }
        List<Object> changes = new List<Object>(), same = new List<Object>(), excluded = new List<Object>();
        Map<String, Object> previous = new Map<String, Object>();
        Set<String> touched = new Set<String>();
        for (vlocity_cmt__QuoteMember__c m : sites) for (String a : ATTRS) {
            String key = m.Id + '|' + a;
            if (!proposed.containsKey(key)) continue;
            Map<String, Object> p = proposed.get(key);
            String cur = EsmNx.str(EsmNx.mapOf(current.get(String.valueOf(m.Id))).get(a));
            Map<String, Object> c = new Map<String, Object>{ 'key' => key, 'siteId' => String.valueOf(m.Id), 'site' => String.isBlank(m.vlocity_cmt__Title__c) ? m.Name : m.vlocity_cmt__Title__c, 'attr' => a, 'label' => LABEL.get(a),
                'current' => cur, 'proposed' => p.get('value'), 'source' => p.get('source'), 'others' => p.get('others'), 'fromDocument' => p.get('fromDocument') };
            if (p.get('excluded') == true) { c.put('excluded', true); excluded.add(c); continue; }
            if (cur == EsmNx.str(p.get('value'))) { same.add(c); continue; }
            changes.add(c); touched.add(String.valueOf(m.Id));
            previous.put(key, cur);
        }
        List<Object> facts = new List<Object>{ (docNames.isEmpty() ? 'Changed by the seller' : 'Read from ' + String.join(docNames, ', ')) + ': ' + rowsRead + ' row' + (rowsRead == 1 ? '' : 's') + ' with order details' };
        facts.add(changes.size() + ' change' + (changes.size() == 1 ? '' : 's') + ' on ' + touched.size() + ' site' + (touched.size() == 1 ? '' : 's') + (same.isEmpty() ? '' : '; ' + same.size() + ' already as on the quote'));
        Integer conflicts = 0; for (Object o : changes) if (!EsmNx.listOf(((Map<String, Object>) o).get('others')).isEmpty()) conflicts++;
        if (!cameFrom.isEmpty()) {
            Map<String, Integer> moved = new Map<String, Integer>(); String origin = null;
            for (vlocity_cmt__QuoteMember__c m : sites) if (cameFrom.containsKey(String.valueOf(m.Id))) { String k = m.Site_Group__c == null ? 'no site group' : m.Site_Group__c; moved.put(k, (moved.containsKey(k) ? moved.get(k) : 0) + 1); origin = cameFrom.get(String.valueOf(m.Id)); }
            List<String> parts = new List<String>(); for (String k : moved.keySet()) parts.add(k + ' (' + moved.get(k) + ')');
            facts.add(String.join(parts, ', ') + ': not in the documents, so ' + (cameFrom.size() == 1 ? 'the site takes' : 'the sites take') + ' the rows of the site group ' + (moved.size() == 1 && origin != null ? origin : 'each') + ' had in the customer\'s list');
        }
        if (conflicts > 0) facts.add(conflicts + ' value' + (conflicts == 1 ? '' : 's') + ' differ between documents: the later document is proposed, the other value is shown');
        // a row for a site (or a whole site group) that was in the customer's list but has since been removed from the quote says so
        if (!unmatched.isEmpty() && multi) {
            Set<String> listed = new Set<String>();
            for (EsmNx_Plan_Row__c pr : [SELECT Site_Name__c, Group__c FROM EsmNx_Plan_Row__c WHERE Task__r.Quote__c = :q WITH USER_MODE LIMIT 5000]) {
                if (pr.Site_Name__c != null) listed.add(pr.Site_Name__c.toLowerCase().trim());
                if (pr.Group__c != null) listed.add(pr.Group__c.toLowerCase().trim());
            }
            for (Object o : unmatched) {
                Map<String, Object> u = (Map<String, Object>) o; String who = EsmNx.str(u.get('site'));
                if (who != null && listed.contains(who.toLowerCase().trim())) u.put('reason', 'in the customer\'s list, but removed from this quote');
            }
        }
        if (!unmatched.isEmpty()) facts.add(unmatched.size() + ' row' + (unmatched.size() == 1 ? '' : 's') + ' not matched to a site: not applied');
        if (!excluded.isEmpty()) facts.add(excluded.size() + ' left out by the seller');
        facts.add('Saved where the checkout and the installation planning keep them; undo puts the previous values back');
        if (changes.isEmpty()) facts.add('Nothing to change: the quote already has these details');
        // stored compactly (a 50-site quote has hundreds of changes, mostly the same group values): each site and each distinct value listed once,
        // one row of numbers per change: [site, attribute, current, proposed, source, others, from document, left out] (-1 = none)
        List<Object> siteIds = new List<Object>(), siteNames = new List<Object>(), vals = new List<Object>(); List<String> sources = new List<String>(); List<Object> rowsOut = new List<Object>();
        Map<String, Integer> vIdx = new Map<String, Integer>(), sIdx = new Map<String, Integer>();
        for (List<Object> grp : new List<List<Object>>{ changes, excluded }) for (Object o : grp) {
            Map<String, Object> c = (Map<String, Object>) o;
            String sid = String.valueOf(c.get('siteId'));
            if (!sIdx.containsKey(sid)) { sIdx.put(sid, siteIds.size()); siteIds.add(sid); siteNames.add(c.get('site')); }
            String src = EsmNx.str(c.get('source')); Integer si = src == null ? -1 : sources.indexOf(src); if (src != null && si < 0) { sources.add(src); si = sources.size() - 1; }
            List<String> os = new List<String>(); for (Object x : EsmNx.listOf(c.get('others'))) os.add(String.valueOf(x));
            List<Object> row = new List<Object>{ sIdx.get(sid), ATTRS.indexOf(String.valueOf(c.get('attr'))) };
            for (Object v : new List<Object>{ c.get('current'), c.get('proposed') }) row.add(valueIndex(v, vals, vIdx));
            row.add(si); row.add(valueIndex(os.isEmpty() ? null : String.join(os, '; '), vals, vIdx)); row.add(valueIndex(c.get('fromDocument'), vals, vIdx)); row.add(c.get('excluded') == true ? 1 : 0);
            rowsOut.add(row);
        }
        // the line attributes are set a few sites per background job
        Map<String, Set<String>> lineAttrsBySite = new Map<String, Set<String>>();
        for (Object o : changes) { Map<String, Object> c = (Map<String, Object>) o; String a = String.valueOf(c.get('attr'));
            if (!LINE_ATTR.containsKey(a)) continue; String sid = String.valueOf(c.get('siteId')); if (!lineAttrsBySite.containsKey(sid)) lineAttrsBySite.put(sid, new Set<String>()); lineAttrsBySite.get(sid).add(a); }
        List<Object> lineBatches = new List<Object>(); List<Object> cur = new List<Object>(); Set<String> curAttrs = new Set<String>();
        for (String sid : lineAttrsBySite.keySet()) { cur.add(sid); curAttrs.addAll(lineAttrsBySite.get(sid));
            if (cur.size() == LINE_SITES_PER_JOB) { lineBatches.add(new Map<String, Object>{ 'sites' => cur, 'attrs' => new List<String>(curAttrs), 'multi' => multi }); cur = new List<Object>(); curAttrs = new Set<String>(); } }
        if (!cur.isEmpty()) lineBatches.add(new Map<String, Object>{ 'sites' => cur, 'attrs' => new List<String>(curAttrs), 'multi' => multi });
        Map<String, Object> labels = new Map<String, Object>(); for (String a : ATTRS) labels.put(a, LABEL.get(a));
        return new Map<String, Object>{ 'kind' => 'orderEnrichment', 'title' => 'Order enrichment: ' + changes.size() + ' change' + (changes.size() == 1 ? '' : 's') + ' on ' + touched.size() + ' site' + (touched.size() == 1 ? '' : 's'),
            'facts' => facts, 'multi' => multi, 'rows' => rowsOut, 'siteIds' => siteIds, 'siteNames' => siteNames, 'values' => vals, 'attrs' => ATTRS, 'labels' => labels, 'sources' => sources, 'sameCount' => same.size(), 'lineBatches' => lineBatches,
            'unmatched' => unmatched, 'documents' => docNames, 'ignoredColumns' => ignoredCols };
    }

    /* ------------------------------------------------------------ apply, undo, verify */
    /** the compact rows back as changes (and left-out ones): key, siteId, site, attr, label, current, proposed, source, others, fromDocument */
    static Integer valueIndex(Object v, List<Object> vals, Map<String, Integer> idx) {
        if (v == null) return -1; String k = String.valueOf(v);
        if (!idx.containsKey(k)) { idx.put(k, vals.size()); vals.add(k); }
        return idx.get(k);
    }
    /** the compact rows back as changes (and left-out ones): key, siteId, site, attr, label, current, proposed, source, others, fromDocument */
    @TestVisible static Map<String, Object> expand(Map<String, Object> pv) {
        if (pv.containsKey('changes')) return pv;
        List<Object> changes = new List<Object>(), excluded = new List<Object>();
        List<Object> ids = EsmNx.listOf(pv.get('siteIds')), names = EsmNx.listOf(pv.get('siteNames')), vals = EsmNx.listOf(pv.get('values')), sources = EsmNx.listOf(pv.get('sources')), attrs = EsmNx.listOf(pv.get('attrs'));
        for (Object o : EsmNx.listOf(pv.get('rows'))) {
            List<Object> r = (List<Object>) o; List<Integer> n = new List<Integer>(); for (Object x : r) n.add(Integer.valueOf(String.valueOf(x)));
            String sid = String.valueOf(ids[n[0]]), attr = String.valueOf(attrs[n[1]]);
            Object others = n[5] < 0 ? null : vals[n[5]];
            Map<String, Object> c = new Map<String, Object>{ 'key' => sid + '|' + attr, 'siteId' => sid, 'site' => names[n[0]], 'attr' => attr, 'label' => LABEL.get(attr),
                'current' => n[2] < 0 ? null : vals[n[2]], 'proposed' => n[3] < 0 ? null : vals[n[3]], 'source' => n[4] < 0 ? null : sources[n[4]],
                'others' => others == null ? new List<Object>() : (List<Object>) String.valueOf(others).split('; '), 'fromDocument' => n[6] < 0 ? null : vals[n[6]] };
            if (n.size() > 7 && n[7] == 1) { c.put('excluded', true); excluded.add(c); } else changes.add(c);
        }
        Map<String, Object> out = new Map<String, Object>(pv); out.put('changes', changes); out.put('excluded', excluded);
        return out;
    }
    public static final Integer LINE_SITES_PER_JOB = 25;
    /** one batch of sites: their line attributes set through ESM, from the saved details (apply) or the previous values (undo, with the preview) */
    static Map<String, Object> enrichLines(Id q, Map<String, Object> item, Map<String, Object> undoPreview) {
        Set<String> sites = new Set<String>(); for (Object o : EsmNx.listOf(item.get('sites'))) sites.add(String.valueOf(o));
        Set<String> attrs = new Set<String>(); for (Object o : EsmNx.listOf(item.get('attrs'))) attrs.add(String.valueOf(o));
        if (sites.isEmpty() || attrs.isEmpty()) return new Map<String, Object>{ 'sites' => 0 };
        Boolean multi = item.get('multi') == true;
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        Map<String, Object> install = multi ? EsmNx.mapOf(s.get('install')) : null, cfg = EsmNx.mapOf(s.get('config'));
        if (undoPreview != null) {   // the values before the change, per site
            install = new Map<String, Object>(); cfg = new Map<String, Object>();
            for (Object o : EsmNx.listOf(expand(undoPreview).get('changes'))) { Map<String, Object> c = (Map<String, Object>) o; String sid = String.valueOf(c.get('siteId'));
                if (!sites.contains(sid)) continue; Map<String, Object> h = multi ? EsmNx.mapOf(install.get(sid)) : cfg; h.put(storeKey(String.valueOf(c.get('attr')), multi), c.get('current')); if (multi) install.put(sid, h); }
        }
        storeAll(q, sites, attrs, install, cfg, true);
        return new Map<String, Object>{ 'sites' => sites.size() };
    }
    static Map<String, Object> enrich(Id q, Map<String, Object> pv) {
        pv = expand(pv);
        List<Object> changes = EsmNx.listOf(pv.get('changes'));
        if (changes.isEmpty()) throw new EsmHarness.HarnessException('Nothing to apply: the quote already has these details.');
        Map<String, Object> values = new Map<String, Object>();
        for (Object o : changes) { Map<String, Object> c = EsmNx.mapOf(o); values.put(EsmNx.str(c.get('key')), c.get('proposed')); }
        Map<String, Object> previous = new Map<String, Object>();
        for (Object o : changes) { Map<String, Object> c = EsmNx.mapOf(o); previous.put(EsmNx.str(c.get('key')), c.get('current')); }
        write(q, values, pv.get('multi') == true);
        return new Map<String, Object>{ 'multi' => pv.get('multi'), 'previous' => previous };
    }
    static Map<String, Object> enrichUndo(Id q, Map<String, Object> done) {
        write(q, EsmNx.mapOf(done.get('previous')), done.get('multi') == true);
        return new Map<String, Object>{ 'restored' => EsmNx.mapOf(done.get('previous')).size() };
    }
    static Map<String, Object> enrichVerify(Id q, Map<String, Object> pv) {
        pv = expand(pv);
        Boolean multi = pv.get('multi') == true;
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        Integer ok = 0, n = 0;
        for (Object o : EsmNx.listOf(pv.get('changes'))) {
            Map<String, Object> c = EsmNx.mapOf(o); n++;
            Map<String, Object> holder = multi ? EsmNx.mapOf(EsmNx.mapOf(s.get('install')).get(EsmNx.str(c.get('siteId')))) : EsmNx.mapOf(s.get('config'));
            if (EsmNx.str(holder.get(storeKey(EsmNx.str(c.get('attr')), multi))) == EsmNx.str(c.get('proposed'))) ok++;
        }
        return new Map<String, Object>{ 'ok' => ok == n, 'details' => ok + ' of ' + n + ' details read back from the quote' };
    }
    /** values: siteId|attr → value (null removes it) */
    @TestVisible static void write(Id q, Map<String, Object> values, Boolean multi) {
        Savepoint all = Database.setSavepoint();
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> install = EsmNx.mapOf(s.get('install')), cfg = EsmNx.mapOf(s.get('config'));
        for (String key : values.keySet()) {
            List<String> parts = key.split('\\|');
            if (parts.size() != 2) continue;
            Map<String, Object> holder = multi ? EsmNx.mapOf(install.get(parts[0])) : cfg;
            String k = storeKey(parts[1], multi);
            if (values.get(key) == null) holder.remove(k); else holder.put(k, values.get(key));
            // a number to keep means the customer keeps their number, whatever the checkout's default was (unless the same change sets the choice itself)
            if (parts[1] == 'portNumber' && values.get(key) != null && !values.containsKey(parts[0] + '|numberChoice')) holder.put(storeKey('numberChoice', multi), 'Keep my number');
            if (multi) install.put(parts[0], holder);
        }
        if (multi) s.put('install', install); else s.put('config', cfg);
        EsmNx_Desk.save(r, s);
        // each detail on the ESM object it belongs to (the deal record above is the screens' working copy)
        Set<String> sitesTouched = new Set<String>(); Set<String> attrsTouched = new Set<String>();
        for (String key : values.keySet()) { List<String> parts = key.split('\\|'); if (parts.size() == 2) { sitesTouched.add(parts[0]); attrsTouched.add(parts[1]); } }
        if (!sitesTouched.isEmpty()) { try { store(q, sitesTouched, attrsTouched, multi ? install : null, cfg, false); } catch (Exception e) { Database.rollback(all); throw e; } }
    }

    /* ------------------------------------------------------------ where each detail lives in ESM
       the site's physical facts  -> its Premises (installation location, hazards and access, access hours, landlord consent, parking, power)
       the site contact           -> the quote member's first and last name (ESM copies it to the order member) and a Contact on the account
       hub delivery               -> desk: the quote's shipping address; multi-site: the site Premises' alternate (delivery) address
       the number                 -> the Digital Voice line's non-commercial attributes (BT Number Porting), copied by ESM to the order line */
    public static final Map<String, String> PREMISES_FIELD = new Map<String, String>{ 'installLocation' => 'ESM_Install_Location__c', 'hazards' => 'ESM_Hazards_Access__c',
        'airAccessHours' => 'ESM_Access_Hours__c', 'airConsent' => 'ESM_Landlord_Consent__c', 'airParking' => 'ESM_Parking__c', 'airPower' => 'ESM_Power_Near_Hub__c' };
    /** the technical (non-priced) attributes: their code, and the products whose line carries them (a bundle's root, or the child the engineer installs) */
    public static final Map<String, String> LINE_ATTR = new Map<String, String>{ 'numberChoice' => 'BT_ATTR_NUMBER_CHOICE', 'portNumber' => 'BT_ATTR_PORT_NUMBER', 'donor' => 'BT_ATTR_DONOR', 'directory' => 'BT_ATTR_DIRECTORY',
        'nteLocation' => 'BT_ATTR_NTE_LOCATION', 'custInterface' => 'BT_ATTR_CUST_INTERFACE', 'lanRange' => 'BT_ATTR_LAN_RANGE', 'vlanId' => 'BT_ATTR_VLAN_ID',
        'alertContact' => 'BT_ATTR_ALERT_CONTACT', 'routerLocation' => 'BT_ATTR_ROUTER_LOCATION', 'apLocation' => 'BT_ATTR_AP_LOCATION' };
    static final Set<String> NET_SINGLE = new Set<String>{ 'BT_NET_100M', 'BT_NET_1G', 'BT_NET_1G_RES', 'BT_NET_10G' };
    public static final Map<String, Set<String>> LINE_PRODUCTS = new Map<String, Set<String>>{
        'numberChoice' => new Set<String>{ 'BT_DV_STANDARD' }, 'portNumber' => new Set<String>{ 'BT_DV_STANDARD' }, 'donor' => new Set<String>{ 'BT_DV_STANDARD' }, 'directory' => new Set<String>{ 'BT_DV_STANDARD' },
        'nteLocation' => withSingles('BT_NET_MN_ACCESS'), 'custInterface' => withSingles('BT_NET_MN_ACCESS'), 'lanRange' => withSingles('BT_NET_MN_PORT'), 'vlanId' => withSingles('BT_NET_MN_PORT'),
        'alertContact' => new Set<String>{ 'BT_NET_MANAGED' }, 'routerLocation' => new Set<String>{ 'BT_NET_MN_ROUTER' }, 'apLocation' => new Set<String>{ 'BT_NET_MN_WIFI' } };
    static Set<String> withSingles(String child) { Set<String> s = new Set<String>(NET_SINGLE); s.add(child); return s; }
    static Set<String> lineProducts() { Set<String> all = new Set<String>(); for (Set<String> x : LINE_PRODUCTS.values()) all.addAll(x); return all; }
    public static final String VOICE_CODE = 'BT_DV_STANDARD';

    /** all or nothing: when one ESM object refuses a detail, none of the others keeps it (the screens' copy is rolled back too) */
    @TestVisible static void store(Id q, Set<String> siteIds, Set<String> attrs, Map<String, Object> install, Map<String, Object> cfg) { store(q, siteIds, attrs, install, cfg, true); }
    @TestVisible static void store(Id q, Set<String> siteIds, Set<String> attrs, Map<String, Object> install, Map<String, Object> cfg, Boolean withLines) {
        Savepoint sp = Database.setSavepoint();
        try { storeAll(q, siteIds, attrs, install, cfg, withLines); }
        catch (Exception e) { Database.rollback(sp); throw new EsmHarness.HarnessException('ESM did not take the order details, so nothing was saved: ' + e.getMessage()); }
    }
    static void storeAll(Id q, Set<String> siteIds, Set<String> attrs, Map<String, Object> install, Map<String, Object> cfg, Boolean withLines) {
        Boolean multi = install != null;
        Map<Id, vlocity_cmt__QuoteMember__c> ms = new Map<Id, vlocity_cmt__QuoteMember__c>([SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__City__c, vlocity_cmt__PostalCode__c, vlocity_cmt__Country__c, vlocity_cmt__PremisesId__c
            FROM vlocity_cmt__QuoteMember__c WHERE Id IN :siteIds WITH USER_MODE]);
        Boolean premisesTouched = false, contactTouched = attrs.contains('siteContact') || attrs.contains('sitePhone'), lineTouched = false;
        for (String a : attrs) { if (PREMISES_FIELD.containsKey(a) || (multi && a == 'hubDelivery')) premisesTouched = true; if (LINE_ATTR.containsKey(a)) lineTouched = true; }
        // the site's Premises: found on the member, or made from its address and linked to it
        if (premisesTouched) {
            List<vlocity_cmt__Premises__c> newP = new List<vlocity_cmt__Premises__c>(); Map<Id, vlocity_cmt__Premises__c> forMember = new Map<Id, vlocity_cmt__Premises__c>();
            for (vlocity_cmt__QuoteMember__c m : ms.values()) if (m.vlocity_cmt__PremisesId__c == null) {
                vlocity_cmt__Premises__c pr = new vlocity_cmt__Premises__c(Name = (String.isBlank(m.vlocity_cmt__Title__c) ? m.Name : m.vlocity_cmt__Title__c).left(80), vlocity_cmt__StreetAddress__c = m.vlocity_cmt__StreetAddress__c,
                    vlocity_cmt__City__c = m.vlocity_cmt__City__c, vlocity_cmt__PostalCode__c = m.vlocity_cmt__PostalCode__c, vlocity_cmt__Country__c = m.vlocity_cmt__Country__c);
                newP.add(pr); forMember.put(m.Id, pr);
            }
            // ESM-DEVIATION N-06: the site's Premises, ESM's own record of the place
            if (!newP.isEmpty()) { insert as user newP; List<vlocity_cmt__QuoteMember__c> link = new List<vlocity_cmt__QuoteMember__c>();
                for (Id mid : forMember.keySet()) { ms.get(mid).vlocity_cmt__PremisesId__c = forMember.get(mid).Id; link.add(new vlocity_cmt__QuoteMember__c(Id = mid, vlocity_cmt__PremisesId__c = forMember.get(mid).Id)); }
                update as user link; }
            List<vlocity_cmt__Premises__c> ups = new List<vlocity_cmt__Premises__c>();
            for (vlocity_cmt__QuoteMember__c m : ms.values()) {
                Map<String, Object> h = holder(m.Id, install, cfg);
                vlocity_cmt__Premises__c pr = new vlocity_cmt__Premises__c(Id = m.vlocity_cmt__PremisesId__c);
                for (String a : PREMISES_FIELD.keySet()) pr.put(PREMISES_FIELD.get(a), given(h, storeKey(a, multi)));
                if (multi) pr.vlocity_cmt__AlternateStreetAddress__c = given(h, 'hubDelivery');
                ups.add(pr);
            }
            update as user ups;
        }
        // the site contact: on the quote member (ESM carries it to the order member) and as a Contact on the customer's account
        if (contactTouched) {
            Id acct = [SELECT AccountId FROM Quote WHERE Id = :q WITH USER_MODE].AccountId;
            List<vlocity_cmt__QuoteMember__c> mUps = new List<vlocity_cmt__QuoteMember__c>(); List<Contact> cUps = new List<Contact>();
            for (vlocity_cmt__QuoteMember__c m : ms.values()) {
                Map<String, Object> h = holder(m.Id, install, cfg);
                String name = given(h, 'siteContact'), phone = given(h, 'sitePhone');
                String first = null, last = null;
                if (name != null) { Integer sp = name.trim().indexOf(' '); first = sp < 0 ? null : name.trim().left(sp); last = sp < 0 ? name.trim() : name.trim().substring(sp + 1).trim(); }
                mUps.add(new vlocity_cmt__QuoteMember__c(Id = m.Id, vlocity_cmt__FirstName__c = first, vlocity_cmt__LastName__c = last));
                if (name != null && acct != null) {
                    List<Contact> found = [SELECT Id, Phone FROM Contact WHERE AccountId = :acct AND LastName = :last AND FirstName = :first WITH USER_MODE LIMIT 1];
                    String role = 'Site contact: ' + (String.isBlank(m.vlocity_cmt__Title__c) ? m.Name : m.vlocity_cmt__Title__c);
                    if (found.isEmpty()) cUps.add(new Contact(AccountId = acct, FirstName = first, LastName = last, Phone = phone, Title = role.left(128)));
                    else if (phone != null && found[0].Phone != phone) cUps.add(new Contact(Id = found[0].Id, Phone = phone));
                }
            }
            update as user mUps;
            if (!cUps.isEmpty()) upsert as user cUps;
        }
        // hub delivery on a desk sale: the quote's shipping address (copied to the order)
        if (!multi && attrs.contains('hubDelivery')) {
            String addr = EsmNx.str(cfg.get('hubDelivery'));
            Matcher pcm = addr == null ? null : Pattern.compile('(?i)([A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2})\\s*$').matcher(addr.trim());
            Quote qu = new Quote(Id = q, ShippingStreet = addr, ShippingPostalCode = null);
            if (pcm != null && pcm.find()) { qu.ShippingPostalCode = pcm.group(1).toUpperCase(); qu.ShippingStreet = addr.trim().left(pcm.start()).trim().removeEnd(',').trim(); }
            update as user qu;
        }
        // the technical attributes: on the line that carries each (a bundle's root or one of its children), set through ESM on the quote (not priced, the contract stays valid)
        if (lineTouched && withLines) {
            Set<String> codes = lineProducts();
            List<QuoteLineItem> lines = [SELECT Id, Product2.ProductCode, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__RootItemId__c, vlocity_cmt__AssetReferenceId__c, vlocity_cmt__AttributeSelectedValues__c
                FROM QuoteLineItem WHERE QuoteId = :q AND Product2.ProductCode IN :codes WITH USER_MODE ORDER BY vlocity_cmt__LineNumber__c LIMIT 5000];
            // a child line's site and root: its root's
            Map<String, QuoteLineItem> byRef = new Map<String, QuoteLineItem>();
            for (QuoteLineItem r : [SELECT Id, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__AssetReferenceId__c FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE LIMIT 5000]) if (r.vlocity_cmt__AssetReferenceId__c != null) byRef.put(r.vlocity_cmt__AssetReferenceId__c, r);
            List<QuoteLineItem> ups = new List<QuoteLineItem>();
            for (QuoteLineItem li : lines) {
                QuoteLineItem root = li.vlocity_cmt__RootItemId__c == null ? null : byRef.get(li.vlocity_cmt__RootItemId__c);
                Id site = li.vlocity_cmt__QuoteMemberId__c != null ? li.vlocity_cmt__QuoteMemberId__c : (root != null ? root.vlocity_cmt__QuoteMemberId__c : null);
                if (multi && (site == null || !siteIds.contains(String.valueOf(site)))) continue;
                // a line added before the attributes existed has no place for them (its selected values do not list them)
                if (String.isBlank(li.vlocity_cmt__AttributeSelectedValues__c)) continue;
                Map<String, Object> sel = (Map<String, Object>) JSON.deserializeUntyped(li.vlocity_cmt__AttributeSelectedValues__c);
                Map<String, Object> h = holder(site == null ? new List<Id>(ms.keySet())[0] : site, install, cfg);
                Boolean changed = false;
                for (String a : LINE_ATTR.keySet()) {
                    if (!LINE_PRODUCTS.get(a).contains(li.Product2.ProductCode) || !sel.containsKey(LINE_ATTR.get(a))) continue;
                    if (!(attrs.contains(a) || (a == 'numberChoice' && attrs.contains('portNumber')))) continue;
                    String v = given(h, storeKey(a, multi));
                    if (EsmNx.str(sel.get(LINE_ATTR.get(a))) != v) { sel.put(LINE_ATTR.get(a), v); changed = true; }
                }
                if (changed) ups.add(new QuoteLineItem(Id = li.Id, vlocity_cmt__AttributeSelectedValues__c = JSON.serialize(sel)));
            }
            // ESM-DEVIATION N-06: the non-priced order attributes written on ESM's own selected values in one save (ESM's attribute action reprices nothing for them
            // but costs about 20 queries per value, too many for a multi-site quote); ESM copies these values to the order lines
            if (!ups.isEmpty()) update as user ups;
        }
    }
    /** per site, attribute -> value as ESM holds it: Premises, quote member + Contact, quote shipping (desk) or Premises delivery address, the voice line's attributes */
    @TestVisible static Map<String, Object> currentFromEsm(Id q, Set<String> siteIds, Boolean multi) {
        Map<String, Object> out = new Map<String, Object>();
        Map<String, Object> det = details(q);
        Map<String, String> byLabel = new Map<String, String>();
        for (String a : LABEL.keySet()) byLabel.put(LABEL.get(a), a);
        byLabel.put('Site contact phone', 'sitePhone'); byLabel.put('Hub delivery', 'hubDelivery');
        for (Object o : EsmNx.listOf(det.get('sites'))) {
            Map<String, Object> st = (Map<String, Object>) o; String id = EsmNx.str(st.get('id'));
            if (!siteIds.contains(id)) continue;
            Map<String, Object> vals = new Map<String, Object>();
            for (Object f : EsmNx.listOf(st.get('fields'))) { Map<String, Object> fm = (Map<String, Object>) f; String a = byLabel.get(EsmNx.str(fm.get('label'))); if (a != null && fm.get('value') != null) vals.put(a, fm.get('value')); }
            if (!multi && det.get('shipping') != null) vals.put('hubDelivery', det.get('shipping'));
            out.put(id, vals);
        }
        for (Object o : EsmNx.listOf(det.get('lines'))) {
            Map<String, Object> ln = (Map<String, Object>) o;
            String site = EsmNx.str(ln.get('siteId'));
            if (site == null && !multi && !siteIds.isEmpty()) site = new List<String>(siteIds)[0];
            if (site == null || !out.containsKey(site)) continue;
            Map<String, Object> vals = (Map<String, Object>) out.get(site);
            for (Object f : EsmNx.listOf(ln.get('attributes'))) { Map<String, Object> fm = (Map<String, Object>) f; String a = EsmNx.str(fm.get('attr')); if (a != null && fm.get('value') != null && !vals.containsKey(a)) vals.put(a, fm.get('value')); }
        }
        return out;
    }
    /* ------------------------------------------------------------ reading them back, from the ESM records (what the order gets) */
    public static Map<String, Object> details(Id q) {
        Quote qu = [SELECT Id, AccountId, ShippingStreet, ShippingPostalCode, ShippingCity FROM Quote WHERE Id = :q WITH USER_MODE];
        List<Object> sites = new List<Object>(); Set<Id> premIds = new Set<Id>();
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__PostalCode__c, vlocity_cmt__FirstName__c, vlocity_cmt__LastName__c, vlocity_cmt__PremisesId__c, Site_Group__c
            FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND vlocity_cmt__MemberType__c = 'Location' WITH USER_MODE ORDER BY Name LIMIT 2000];
        for (vlocity_cmt__QuoteMember__c m : ms) if (m.vlocity_cmt__PremisesId__c != null) premIds.add(m.vlocity_cmt__PremisesId__c);
        Map<Id, vlocity_cmt__Premises__c> prem = new Map<Id, vlocity_cmt__Premises__c>([SELECT Id, Name, ESM_Install_Location__c, ESM_Hazards_Access__c, ESM_Access_Hours__c, ESM_Landlord_Consent__c, ESM_Parking__c, ESM_Power_Near_Hub__c, vlocity_cmt__AlternateStreetAddress__c
            FROM vlocity_cmt__Premises__c WHERE Id IN :premIds WITH USER_MODE]);
        Map<String, String> phones = new Map<String, String>();
        if (qu.AccountId != null) for (Contact c : [SELECT FirstName, LastName, Phone FROM Contact WHERE AccountId = :qu.AccountId WITH USER_MODE LIMIT 2000]) phones.put(((c.FirstName == null ? '' : c.FirstName + ' ') + c.LastName).trim().toLowerCase(), c.Phone);
        Map<String, String> premLabel = new Map<String, String>{ 'ESM_Install_Location__c' => LABEL.get('installLocation'), 'ESM_Hazards_Access__c' => LABEL.get('hazards'), 'ESM_Access_Hours__c' => LABEL.get('airAccessHours'),
            'ESM_Landlord_Consent__c' => LABEL.get('airConsent'), 'ESM_Parking__c' => LABEL.get('airParking'), 'ESM_Power_Near_Hub__c' => LABEL.get('airPower') };
        for (vlocity_cmt__QuoteMember__c m : ms) {
            String contact = ((m.vlocity_cmt__FirstName__c == null ? '' : m.vlocity_cmt__FirstName__c + ' ') + (m.vlocity_cmt__LastName__c == null ? '' : m.vlocity_cmt__LastName__c)).trim();
            List<Object> fields = new List<Object>(); List<String> missing = new List<String>();
            fields.add(new Map<String, Object>{ 'label' => 'Site contact', 'value' => contact == '' ? null : contact, 'where' => 'Quote member' });
            fields.add(new Map<String, Object>{ 'label' => 'Site contact phone', 'value' => contact == '' ? null : phones.get(contact.toLowerCase()), 'where' => 'Contact' });
            vlocity_cmt__Premises__c p = m.vlocity_cmt__PremisesId__c == null ? null : prem.get(m.vlocity_cmt__PremisesId__c);
            for (String f : premLabel.keySet()) fields.add(new Map<String, Object>{ 'label' => premLabel.get(f), 'value' => p == null ? null : p.get(f), 'where' => 'Premises' });
            if (p != null && p.vlocity_cmt__AlternateStreetAddress__c != null) fields.add(new Map<String, Object>{ 'label' => 'Hub delivery', 'value' => p.vlocity_cmt__AlternateStreetAddress__c, 'where' => 'Premises (delivery address)' });
            for (Object o : fields) { Map<String, Object> f = (Map<String, Object>) o; if (f.get('value') == null && (f.get('label') == 'Site contact' || f.get('label') == LABEL.get('installLocation') || f.get('label') == LABEL.get('hazards'))) missing.add(String.valueOf(f.get('label'))); }
            sites.add(new Map<String, Object>{ 'id' => m.Id, 'name' => String.isBlank(m.vlocity_cmt__Title__c) ? m.Name : m.vlocity_cmt__Title__c, 'address' => m.vlocity_cmt__StreetAddress__c + (m.vlocity_cmt__PostalCode__c == null ? '' : ', ' + m.vlocity_cmt__PostalCode__c),
                'premises' => p == null ? null : p.Name, 'group' => m.Site_Group__c, 'fields' => fields, 'missing' => missing });
        }
        // the technical attributes on each root and child line (from ESM's selected values); after ordering, from the order lines
        List<Object> lines = new List<Object>();
        Set<String> codes = lineProducts();
        Map<String, QuoteLineItem> roots = new Map<String, QuoteLineItem>();
        for (QuoteLineItem r : [SELECT Id, Product2.Name, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c, vlocity_cmt__AssetReferenceId__c FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE LIMIT 5000])
            if (r.vlocity_cmt__AssetReferenceId__c != null) roots.put(r.vlocity_cmt__AssetReferenceId__c, r);
        for (QuoteLineItem li : [SELECT Id, Product2.Name, Product2.ProductCode, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c, vlocity_cmt__RootItemId__c, vlocity_cmt__ParentItemId__c, vlocity_cmt__AttributeSelectedValues__c
                                 FROM QuoteLineItem WHERE QuoteId = :q AND Product2.ProductCode IN :codes WITH USER_MODE ORDER BY vlocity_cmt__LineNumber__c LIMIT 2000]) {
            QuoteLineItem root = li.vlocity_cmt__RootItemId__c == null ? null : roots.get(li.vlocity_cmt__RootItemId__c);
            Boolean isRoot = li.vlocity_cmt__ParentItemId__c == null;
            String siteId = li.vlocity_cmt__QuoteMemberId__c != null ? String.valueOf(li.vlocity_cmt__QuoteMemberId__c) : (root != null && root.vlocity_cmt__QuoteMemberId__c != null ? String.valueOf(root.vlocity_cmt__QuoteMemberId__c) : null);
            String siteName = li.vlocity_cmt__QuoteMemberId__r != null ? li.vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c : (root != null && root.vlocity_cmt__QuoteMemberId__r != null ? root.vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c : null);
            lines.add(new Map<String, Object>{ 'id' => li.Id, 'product' => li.Product2.Name, 'code' => li.Product2.ProductCode, 'root' => isRoot || root == null ? null : root.Product2.Name, 'rootId' => root == null ? li.Id : root.Id,
                'siteId' => siteId, 'site' => siteName, 'attributes' => attrValues(li.vlocity_cmt__AttributeSelectedValues__c, li.Product2.ProductCode), 'where' => isRoot ? 'Quote line' : 'Quote line (under ' + (root == null ? 'its root' : root.Product2.Name) + ')' });
        }
        List<Object> orderLines = new List<Object>(); List<Object> orders = new List<Object>();
        for (Order o : [SELECT Id, OrderNumber, vlocity_cmt__OrderStatus__c, ShippingStreet, ShippingPostalCode FROM Order WHERE vlocity_cmt__QuoteId__c = :q WITH USER_MODE ORDER BY CreatedDate LIMIT 50])
            orders.add(new Map<String, Object>{ 'number' => o.OrderNumber, 'status' => o.vlocity_cmt__OrderStatus__c, 'shipping' => o.ShippingStreet == null ? null : o.ShippingStreet + (o.ShippingPostalCode == null ? '' : ', ' + o.ShippingPostalCode) });
        for (OrderItem oi : [SELECT Id, Product2.Name, Product2.ProductCode, Order.OrderNumber, vlocity_cmt__AttributeSelectedValues__c FROM OrderItem WHERE (Order.vlocity_cmt__QuoteId__c = :q OR Order.vlocity_cmt__ParentOrderId__r.vlocity_cmt__QuoteId__c = :q) AND Product2.ProductCode IN :codes WITH USER_MODE LIMIT 2000])
            orderLines.add(new Map<String, Object>{ 'id' => oi.Id, 'product' => oi.Product2.Name, 'order' => oi.Order.OrderNumber, 'attributes' => attrValues(oi.vlocity_cmt__AttributeSelectedValues__c, oi.Product2.ProductCode), 'where' => 'Order line' });
        return new Map<String, Object>{ 'sites' => sites, 'lines' => lines, 'orderLines' => orderLines, 'orders' => orders,
            'shipping' => qu.ShippingStreet == null ? null : qu.ShippingStreet + (qu.ShippingPostalCode == null ? '' : ', ' + qu.ShippingPostalCode) };
    }
    /** the technical attributes a product's line carries, with their values from ESM's selected values ({code: value}); the older attribute JSON is read too */
    @TestVisible static List<Object> attrValues(String body) { return attrValues(body, VOICE_CODE); }
    @TestVisible static List<Object> attrValues(String body, String productCode) {
        List<Object> out = new List<Object>();
        List<String> mine = new List<String>(); for (String a : ATTRS) if (LINE_ATTR.containsKey(a) && LINE_PRODUCTS.get(a).contains(productCode)) mine.add(a);
        Map<String, Object> found = new Map<String, Object>();
        if (String.isNotBlank(body)) try {
            Map<String, Object> m = (Map<String, Object>) JSON.deserializeUntyped(body);
            for (String k : m.keySet()) {
                Object v = m.get(k);
                if (v instanceof List<Object>) { for (Object o : (List<Object>) v) {   // the older attribute JSON: categories of attribute entries
                    if (!(o instanceof Map<String, Object>)) continue;
                    Map<String, Object> e = (Map<String, Object>) o; String code = EsmNx.str(e.get('attributeuniquecode__c'));
                    Object x = EsmNx.mapOf(e.get('attributeRunTimeInfo')).get('value'); if (x == null) x = e.get('value__c');
                    if (code != null) found.put(code, x == null || String.isBlank(String.valueOf(x)) ? null : String.valueOf(x));
                } } else found.put(k, v == null || String.isBlank(String.valueOf(v)) ? null : String.valueOf(v));
            }
        } catch (Exception e) { return out; }
        for (String a : mine) out.add(new Map<String, Object>{ 'label' => LABEL.get(a), 'attr' => a, 'value' => found.get(LINE_ATTR.get(a)) });
        return out;
    }
    /** a value given for the order: a placeholder still 'to confirm' with the site is not one */
    static String given(Map<String, Object> h, String k) { String x = EsmNx.str(h.get(k)); return x != null && x.containsIgnoreCase('to confirm') ? null : x; }
    /** the checkout and the installation planning keep their details on the deal record; this puts them on the same ESM records as enrichment.
        Not fatal: when ESM refuses one, the step itself still stands and the details are put there the next time. */
    public static void syncToEsm(Id q) {
        try {
            Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
            Set<String> all = new Set<String>(ATTRS);
            if (EsmNx_Desk.isMulti(q)) {
                Map<String, Object> install = EsmNx.mapOf(s.get('install'));
                Set<String> ids = new Set<String>(); for (String k : install.keySet()) if (k != null && k.length() >= 15) ids.add(k);
                if (!ids.isEmpty()) store(q, ids, all, install, new Map<String, Object>(), false);   // line attributes: set by enrichment and copy, in batches
            } else {
                String site = EsmNx.str(s.get('siteId'));
                if (site != null) store(q, new Set<String>{ site }, all, null, EsmNx.mapOf(s.get('config')));
            }
        } catch (Exception e) { System.debug(LoggingLevel.WARN, 'Order details not yet on the ESM records: ' + e.getMessage()); }
    }
    static Map<String, Object> holder(Id siteId, Map<String, Object> install, Map<String, Object> cfg) { return install == null ? cfg : EsmNx.mapOf(install.get(String.valueOf(siteId))); }

    /* ------------------------------------------------------------ reading the documents */
    static String storeKey(String attr, Boolean multi) { return !multi && DESK_KEY.containsKey(attr) ? DESK_KEY.get(attr) : attr; }
    /** each column to one role, by the longest word it contains */
    @TestVisible static Map<String, String> columns(Set<String> keys) {
        Map<String, String> out = new Map<String, String>(); Map<String, Integer> best = new Map<String, Integer>();
        for (String k : keys) {
            String h = ' ' + k.toLowerCase().replaceAll('[_\\-/]+', ' ').replaceAll('\\s+', ' ').trim() + ' ';
            String role = null; Integer len = 0;
            for (String rl : WORDS.keySet()) for (String w : WORDS.get(rl)) if (w.length() > len && (h.contains(' ' + w + ' ') || (w.length() > 4 && h.contains(w)))) { role = rl; len = w.length(); }
            if (role != null && (!best.containsKey(role) || len > best.get(role))) { out.put(role, k); best.put(role, len); }
        }
        return out;
    }
    @TestVisible static vlocity_cmt__QuoteMember__c matchSite(List<vlocity_cmt__QuoteMember__c> sites, String site, String postcode, String street) {
        if (site == null && postcode == null && street == null) return sites.size() == 1 ? sites[0] : null;
        List<vlocity_cmt__QuoteMember__c> hits = new List<vlocity_cmt__QuoteMember__c>();
        if (postcode != null) { String pc = pc(postcode); for (vlocity_cmt__QuoteMember__c m : sites) if (pc(m.vlocity_cmt__PostalCode__c) == pc) hits.add(m); }
        if (hits.size() == 1) return hits[0];
        List<vlocity_cmt__QuoteMember__c> pool = hits.isEmpty() ? sites : hits;
        if (site != null) {
            String n = site.toLowerCase().trim();
            // ESM names a site after its street and keeps the site's own name in its title: both are matched
            for (vlocity_cmt__QuoteMember__c m : pool) if (label(m) == n || (m.Name != null && m.Name.toLowerCase() == n)) return m;
            List<vlocity_cmt__QuoteMember__c> part = new List<vlocity_cmt__QuoteMember__c>();
            for (vlocity_cmt__QuoteMember__c m : pool) { String t = label(m); if (t != '' && (t.contains(n) || n.contains(t))) part.add(m); }
            if (part.size() == 1) return part[0];
            part.clear();
            for (vlocity_cmt__QuoteMember__c m : pool) if (m.Name != null && (m.Name.toLowerCase().contains(n) || n.contains(m.Name.toLowerCase()))) part.add(m);
            if (part.size() == 1) return part[0];
        }
        if (street != null) {
            String st = street.toLowerCase();
            List<vlocity_cmt__QuoteMember__c> part = new List<vlocity_cmt__QuoteMember__c>();
            for (vlocity_cmt__QuoteMember__c m : pool) if (m.vlocity_cmt__StreetAddress__c != null && (st.contains(m.vlocity_cmt__StreetAddress__c.toLowerCase()) || m.vlocity_cmt__StreetAddress__c.toLowerCase().contains(st))) part.add(m);
            if (part.size() == 1) return part[0];
        }
        return null;
    }
    static String label(vlocity_cmt__QuoteMember__c m) { return m.vlocity_cmt__Title__c == null ? '' : m.vlocity_cmt__Title__c.toLowerCase().trim(); }
    static String pc(String s) { return s == null ? '' : s.toUpperCase().replaceAll('\\s', ''); }
    static String val(Map<String, Object> r, String k) { return k == null || r.get(k) == null || String.isBlank(String.valueOf(r.get(k))) ? null : String.valueOf(r.get(k)).trim(); }
    static String firstNonNull(String a, String b, String c) { return a != null ? a : (b != null ? b : c); }
    @TestVisible static String normalise(String attr, String v) {
        String l = v.toLowerCase();
        if (attr == 'numberChoice') return l.contains('keep') || l.contains('port') || l == 'yes' ? 'Keep my number' : (l.contains('new') || l == 'no' ? 'New number' : v);
        if (attr == 'directory') return l.contains('ex') || l.contains('unlisted') || l == 'no' ? 'Ex-directory' : (l.contains('list') || l == 'yes' ? 'Listed' : v);
        return v;
    }
}
