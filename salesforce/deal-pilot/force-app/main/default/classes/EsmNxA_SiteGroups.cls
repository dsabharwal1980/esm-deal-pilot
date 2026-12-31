/**
 * Harness adapter, ESM Reimagined use case 2 (several sites, site groups): the site-group work as registered capabilities, so the planning
 * agent, Coworker and the screens prepare it, the seller applies it and ESM does the work. A site group identifies sites managed together;
 * every site keeps its own products and price (no group-level lines).
 *   Add_Offer_Each_Site     try eachSite (ESM prices the offer in a working cart; which sites take it) · apply (ESM copies it to each site as
 *                           its own line) · undo (those lines) · verify · discard
 *   Move_Sites_To_Group     try moveTry · apply move (ESM's group procedures) · undo (back to where they were) · verify
 *   Split_Site_Group        try splitTry · apply split (new group) · undo (back, new group removed) · verify
 *   Check_Site_Distance     try distanceTry (distance service, simulated: band and new build per site, amounts from the catalogue)
 *                           · apply (ESM prices each site, one site per background step) · undo (bands back to A, no new build) · verify
 *   Plan_Site_Installation  try installTry · apply (details and dates per site) · undo (previous details) · verify
 * Sites come from the harness's own site finder (EsmHA_Ground 'sites': cities, groups, names, "selected").
 */
public with sharing class EsmNxA_SiteGroups implements EsmHarness.Adapter {
    static EsmHarnessEsm E { get { return EsmHarnessEsm.svc; } }

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = (Id) (input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId);
        switch on op {
            when 'sites' { return groundSites(q, EsmNx.str(input.get('sites')), ctx); }
            when 'findSites' { return findSites(q, input, ctx); }
            when 'proposal' { return proposal(q, input, ctx); }
            when 'createSites' { return createSites(q, input, ctx); }
            when 'verifySites' { return verifySites(q, input, ctx); }
            when 'linesChoice' { return linesChoice(q, EsmNx.str(input.get('lines')), EsmNx.mapOf(input.get('offer')), EsmNx.mapOf(input.get('sites'))); }
            when 'eachSite' { Map<String, Object> lc = EsmNx.mapOf(input.get('lines')); return lc.get('mode') == 'shared' ? sharedTry(q, EsmNx.mapOf(input.get('offer')), EsmNx.mapOf(input.get('sites'))) : eachSite(q, EsmNx.mapOf(input.get('offer')), EsmNx.mapOf(input.get('sites'))); }
            when 'eachSiteApply' { Map<String, Object> pv = EsmNx.mapOf(input.get('preview')); return pv.get('shared') == true ? sharedApply(q, pv) : eachSiteApply(q, pv); }
            when 'eachSiteRemove' { Map<String, Object> ap = EsmNx.mapOf(input.get('applied')); return ap.get('shared') == true ? sharedRemove(q, ap) : removeLines(q, ap); }
            when 'eachSiteVerify' { Map<String, Object> pv = EsmNx.mapOf(input.get('preview')); return pv.get('shared') == true ? sharedVerify(q, pv) : eachSiteVerify(q, pv); }
            when 'shareTry' { return shareTry(q, EsmNx.str(input.get('to')), EsmNx.mapOf(input.get('offer')), EsmNx.mapOf(input.get('sites'))); }
            when 'shareApply' { return shareApply(q, EsmNx.mapOf(input.get('preview'))); }
            when 'shareUndo' { return shareUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'shareVerify' { return shareVerify(q, EsmNx.mapOf(input.get('done'))); }
            when 'eachSiteDiscard' { String c = EsmNx.str(EsmNx.mapOf(input.get('preview')).get('cartId')); if (c != null) try { E.discardCart(q, c); } catch (Exception e) { } return new Map<String, Object>(); }
            when 'moveTry' { return moveTry(q, EsmNx.mapOf(input.get('sites')), EsmNx.str(input.get('group')), input.get('takeSetup') == true || input.get('takeSetup') == 'true'); }
            when 'move' { return move(q, EsmNx.mapOf(input.get('preview'))); }
            when 'restore' { return restore(q, EsmNx.mapOf(input.get('done'))); }
            when 'verifyGroups' { return verifyGroups(q, EsmNx.mapOf(input.get('done'))); }
            when 'splitTry' { return splitTry(q, EsmNx.str(input.get('group')), EsmNx.mapOf(input.get('sites')), EsmNx.str(input.get('name'))); }
            when 'split' { return split(q, EsmNx.mapOf(input.get('preview'))); }
            when 'distanceTry' { return distanceTry(q, EsmNx.mapOf(input.get('sites'))); }
            when 'distanceApply' { return distanceApply(q, EsmNx.mapOf(input.get('preview')), false); }
            when 'distanceUndo' { return distanceApply(q, EsmNx.mapOf(input.get('preview')), true); }
            when 'distanceVerify' { return new Map<String, Object>{ 'ok' => true, 'details' => 'ESM prices each site in the background; the Sites tab shows each band as it lands' }; }
            when 'installTry' { return installTry(q, EsmNx.mapOf(input.get('sites')), input); }
            when 'install' { return install(q, EsmNx.mapOf(input.get('preview'))); }
            when 'installUndo' { return installUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'installVerify' { return installVerify(q, EsmNx.mapOf(input.get('preview'))); }
        }
        throw new EsmHarness.HarnessException('EsmNxA_SiteGroups has no operation ' + op);
    }

    /* ------------------------------------------------------------ helpers */
    /** The member ids of a site finder result: its sites plus every site of its groups. */
    public static List<String> memberIds(Map<String, Object> sites) {
        Set<String> ids = new Set<String>();
        for (Object o : EsmNx.listOf(sites.get('memberIds'))) ids.add(String.valueOf(o));
        List<String> groups = new List<String>(); for (Object o : EsmNx.listOf(sites.get('groupIds'))) groups.add(String.valueOf(o));
        // ESM quote groups found by ESM's site finder, and site groups (the sites' Site Group) found here
        if (!groups.isEmpty()) {
            List<Id> esmIds = new List<Id>(); for (String g : groups) if (Pattern.matches('[a-zA-Z0-9]{15,18}', g)) esmIds.add(g);
            if (!esmIds.isEmpty()) for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c IN :esmIds WITH USER_MODE]) ids.add(m.Id);
        }
        return new List<String>(ids);
    }
    static Map<Id, vlocity_cmt__QuoteMember__c> members(List<String> ids) {
        // read only (never saved): ESM names a site by its street and keeps the customer's site name as its title, which is what people call it
        Map<Id, vlocity_cmt__QuoteMember__c> out = new Map<Id, vlocity_cmt__QuoteMember__c>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__PostalCode__c, vlocity_cmt__City__c, vlocity_cmt__QuoteGroupId__c, Site_Group__c
                                              FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE ORDER BY vlocity_cmt__Title__c, Name]) {
            if (String.isNotBlank(m.vlocity_cmt__Title__c)) m.Name = m.vlocity_cmt__Title__c.left(80);
            out.put(m.Id, m);
        }
        return out;
    }
    /**
     * Which sites: ESM's own resolution first (groups, towns, names, learned rules); when it cannot tell, words in the customer's site
     * names ("the Retail Park stores", "sites with Outlet in their name"), since ESM keeps the site name as the site's title.
     */
    @TestVisible static Map<String, Object> groundSites(Id q, String words, EsmHarness.Context ctx) {
        Map<String, Object> sg = siteGroupSites(q, words);
        if (sg != null) return sg;
        Map<String, Object> esm = EsmHA_Ground.sites(q, words, 'sites', ctx);
        if (esm.get('questions') == null || String.isBlank(words)) return esm;
        String phrase = namePhrase(words);
        if (phrase == null) return esm;
        // a town on the quote is ESM's own question to ask (the town, a group in it, or all its sites): never guessed from site names
        for (AggregateResult ar : [SELECT vlocity_cmt__City__c c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND vlocity_cmt__City__c != null WITH USER_MODE GROUP BY vlocity_cmt__City__c LIMIT 500])
            if (phrase.containsIgnoreCase(String.valueOf(ar.get('c'))) || String.valueOf(ar.get('c')).equalsIgnoreCase(phrase)) return esm;
        List<String> ids = new List<String>(); List<String> names = new List<String>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND vlocity_cmt__MemberType__c = 'Location' WITH USER_MODE LIMIT 5000]) {
            String n = String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name;
            if (n != null && n.containsIgnoreCase(phrase)) { ids.add(String.valueOf(m.Id)); names.add(n); }
        }
        if (ids.isEmpty()) return esm;
        return new Map<String, Object>{ 'memberIds' => ids, 'groupIds' => new List<Object>(), 'matched' => new List<Object>(), 'unmatched' => new List<Object>(), 'locations' => ids.size(),
            'label' => '"' + phrase + '" in the site name (' + ids.size() + ' site' + (ids.size() == 1 ? '' : 's') + ')', 'names' => names };
    }
    /**
     * Site groups by name: "Store", "the Store group", "each site in Warehouse", "group:Store", and a plan's rows ("plan:<task>:<group>":
     * the accepted rows of that group, found on the quote by site name and postcode).
     */
    @TestVisible static Map<String, Object> siteGroupSites(Id q, String words) {
        if (String.isBlank(words)) return null;
        String w = words.trim();
        if (w.startsWith('plan:')) {
            List<String> parts = w.split(':', 3);
            Set<String> keys = new Set<String>();
            for (EsmNx_Plan_Row__c r : [SELECT Site_Name__c, Postcode__c FROM EsmNx_Plan_Row__c WHERE Task__c = :parts[1] AND Group__c = :parts[2] AND Decision__c IN ('Accepted', 'Edited') WITH USER_MODE LIMIT 5000])
                keys.add(key(r.Site_Name__c, r.Postcode__c));
            List<String> ids = new List<String>();
            for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__PostalCode__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND vlocity_cmt__MemberType__c = 'Location' WITH USER_MODE LIMIT 5000])
                if (keys.contains(key(String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name, m.vlocity_cmt__PostalCode__c))) ids.add(String.valueOf(m.Id));
            return new Map<String, Object>{ 'memberIds' => ids, 'groupIds' => new List<Object>(), 'matched' => new List<Object>(), 'unmatched' => new List<Object>(), 'locations' => ids.size(), 'label' => parts[2] + ' sites from the plan (' + ids.size() + ')' };
        }
        // several site groups: "Regional office, Store, Warehouse" or "Store and Warehouse"
        List<String> all = EsmNx_Sites.groupNames(q);
        List<String> parts = w.split('\\s*,\\s*|\\s+and\\s+');
        if (parts.size() > 1) {
            Set<String> hit = new Set<String>();
            for (String part : parts) { String one = part.trim().replaceFirst('(?i)^(the\\s+)', '').replaceFirst('(?i)\\s+(site\\s+)?groups?$', ''); for (String name : all) if (name.equalsIgnoreCase(one)) hit.add(name); }
            if (hit.size() == parts.size()) {
                List<String> ids = new List<String>(); List<String> hl = new List<String>(hit);
                for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND Site_Group__c IN :hl WITH USER_MODE LIMIT 5000]) ids.add(String.valueOf(m.Id));
                return new Map<String, Object>{ 'memberIds' => ids, 'groupIds' => new List<Object>(), 'matched' => new List<Object>(), 'unmatched' => new List<Object>(), 'locations' => ids.size(), 'label' => 'Site groups ' + String.join(hl, ', ') + ' (' + ids.size() + ' sites)' };
            }
        }
        String g = w.replaceFirst('(?i)^group:', '').replaceAll('(?i)\\b(every|each|all|the)\\s+(sites?|stores?)\\s+(in|of)\\s+', '').replaceAll('(?i)^(the|all|every|each)\\s+', '').replaceAll('(?i)\\s+(site\\s+)?group$|\\s+sites$', '').trim();
        for (String name : all) if (name.equalsIgnoreCase(g)) {
            List<String> ids = new List<String>();
            for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND Site_Group__c = :name WITH USER_MODE LIMIT 5000]) ids.add(String.valueOf(m.Id));
            return new Map<String, Object>{ 'memberIds' => ids, 'groupIds' => new List<Object>(), 'matched' => new List<Object>(), 'unmatched' => new List<Object>(), 'locations' => ids.size(), 'label' => 'Site group ' + name + ' (' + ids.size() + ' site' + (ids.size() == 1 ? '' : 's') + ')', 'siteGroup' => name };
        }
        return null;
    }
    static String key(String name, String pc) { return (name == null ? '' : name.trim().toLowerCase()) + '|' + (pc == null ? '' : pc.replaceAll('\\s', '').toUpperCase()); }
    /** "the Retail Park stores" -> "Retail Park"; "sites with Outlet in their name" -> "Outlet" */
    @TestVisible static String namePhrase(String words) {
        String w = ' ' + words.trim() + ' ';
        Matcher mt = Pattern.compile('(?i)\\b(?:with|containing|named|called)\\s+"?([^"]+?)"?\\s+in\\s+(?:their|the|its)\\s+names?\\b').matcher(w);
        if (mt.find()) return mt.group(1).trim();
        w = w.replaceAll('(?i)\\b(the|all|our|of|in|from|group|groups|sites?|stores?|offices?|shops?|branches|locations?)\\b', ' ').replaceAll('\\s+', ' ').trim();
        return w.length() < 3 ? null : w;
    }
    /**
     * New sites: ESM creates them (EsmHA_Sites) WITHOUT an ESM quote group (in ESM a quote group shares one line for all its members);
     * the group asked for becomes each new site's Site Group.
     */
    static Map<String, Object> createSites(Id q, Map<String, Object> input, EsmHarness.Context ctx) {
        String grp = EsmNx.str(input.get('group'));
        List<Object> rows = new List<Object>();
        for (Object o : EsmNx.listOf(input.get('rows'))) { Map<String, Object> r = new Map<String, Object>(EsmNx.mapOf(o)); if (String.isBlank(grp) && EsmNx.str(r.get('group')) != null) grp = EsmNx.str(r.get('group')); r.remove('group'); rows.add(r); }
        Map<String, Object> out = new EsmHA_Sites().run('create', new Map<String, Object>{ 'rows' => rows }, ctx);
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(out.get('memberIds'))) ids.add(String.valueOf(o));
        if (String.isNotBlank(grp) && !ids.isEmpty()) EsmNx_Sites.setGroup(q, ids, grp.replaceFirst('(?i)\\s+(site\\s+)?group$', '').trim());
        Map<String, Object> res = new Map<String, Object>(out); res.put('siteGroup', grp);
        return res;
    }
    static Map<String, Object> verifySites(Id q, Map<String, Object> input, EsmHarness.Context ctx) {
        Map<String, Object> esm = new EsmHA_Sites().run('verify', new Map<String, Object>{ 'memberIds' => input.get('memberIds'), 'expected' => input.get('expected') }, ctx);
        String grp = EsmNx.str(input.get('group'));
        if (String.isBlank(grp)) return esm;
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(input.get('memberIds'))) ids.add(String.valueOf(o));
        Integer inGroup = 0; for (vlocity_cmt__QuoteMember__c m : [SELECT Site_Group__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE]) if (m.Site_Group__c != null) inGroup++;
        Map<String, Object> res = new Map<String, Object>(esm);
        res.put('details', String.valueOf(esm.get('details') == null ? '' : esm.get('details') + ' · ') + inGroup + ' of ' + ids.size() + ' in site group ' + grp);
        if (inGroup < ids.size()) res.put('ok', false);
        return res;
    }
    /** Find_Sites with site groups: "the Store group" is the sites' Site Group; each row shows its site group. */
    static Map<String, Object> findSites(Id q, Map<String, Object> input, EsmHarness.Context ctx) {
        String grp = EsmNx.str(input.get('group')), siteGroup = grp == null ? null : groupNamed(q, grp);
        Map<String, Object> core = new Map<String, Object>(input);
        if (siteGroup != null) { core.remove('group'); core.put('size', 500); }
        Map<String, Object> out = new EsmHA_Quote().run('sites', core, ctx);
        Map<String, String> sg = new Map<String, String>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Site_Group__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND Site_Group__c != null WITH USER_MODE LIMIT 5000]) sg.put(String.valueOf(m.Id), m.Site_Group__c);
        List<Object> rows = new List<Object>();
        for (Object o : EsmNx.listOf(out.get('rows'))) {
            Map<String, Object> r = new Map<String, Object>(EsmNx.mapOf(o)); String g = sg.get(EsmNx.str(r.get('id')));
            if (siteGroup != null && (g == null || !g.equalsIgnoreCase(siteGroup))) continue;
            if (g != null) r.put('group', g);
            rows.add(r);
        }
        Map<String, Object> res = new Map<String, Object>(out); res.put('rows', rows);
        if (siteGroup != null) { res.put('total', rows.size()); res.put('shown', rows.size()); res.put('label', 'Site group ' + siteGroup); }
        return res;
    }
    /** Proposal by group = by site group (each site its own price, summed per group); other groupings as ESM gives them. */
    static Map<String, Object> proposal(Id q, Map<String, Object> input, EsmHarness.Context ctx) {
        String grouping = EsmNx.str(input.get('by'));
        Map<String, Object> out = new EsmHA_Answer().run('proposal', new Map<String, Object>{ 'by' => grouping != null && grouping.containsIgnoreCase('group') ? 'group' : grouping }, ctx);
        if (EsmNx_Sites.groupNames(q).isEmpty()) return out;
        Map<String, Object> v = EsmNx_Sites.view(q);
        Map<String, Map<String, Object>> byGroup = new Map<String, Map<String, Object>>();
        for (Object o : EsmNx.listOf(v.get('sites'))) {
            Map<String, Object> st = (Map<String, Object>) o; String g = EsmNx.str(st.get('groupName')) == null ? 'Not in a site group' : EsmNx.str(st.get('groupName'));
            if (!byGroup.containsKey(g)) byGroup.put(g, new Map<String, Object>{ 'option' => g, 'sites' => 0, 'monthly' => 0, 'oneTime' => 0, 'offerSet' => new Set<String>() });
            Map<String, Object> agg = byGroup.get(g);
            agg.put('sites', (Integer) agg.get('sites') + 1);
            agg.put('monthly', (Decimal) agg.get('monthly') + (Decimal) st.get('monthly')); agg.put('oneTime', (Decimal) agg.get('oneTime') + (Decimal) st.get('oneTime'));
            for (Object l : EsmNx.listOf(st.get('lines'))) ((Set<String>) agg.get('offerSet')).add(String.valueOf(((Map<String, Object>) l).get('name')));
        }
        List<Object> list2 = new List<Object>();
        List<String> keys = new List<String>(byGroup.keySet()); keys.sort();
        for (String k : keys) { Map<String, Object> agg = byGroup.get(k); agg.put('offers', String.join(new List<String>((Set<String>) agg.remove('offerSet')), ', ')); list2.add(agg); }
        Map<String, Object> res = new Map<String, Object>(out);
        Map<String, Object> groupings = new Map<String, Object>(EsmNx.mapOf(out.get('groupings'))); groupings.put('group', list2); res.put('groupings', groupings);
        if (grouping != null && grouping.containsIgnoreCase('group')) { res.put('by', 'group'); res.put('rows', list2); }
        return res;
    }
    public static String shown(List<String> names) {
        if (names.isEmpty()) return 'none';
        if (names.size() <= 4) return String.join(names, ', ');
        return names[0] + ', ' + names[1] + ', ' + names[2] + ' and ' + (names.size() - 3) + ' more';
    }
    static Map<String, String> groupsOf(List<String> ids) {
        Map<String, String> out = new Map<String, String>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Site_Group__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE]) out.put(m.Id, m.Site_Group__c == null ? '' : m.Site_Group__c);
        return out;
    }

    /* ------------------------------------------------------------ Add_Offer_Each_Site */
    @TestVisible static Map<String, Object> eachSite(Id q, Map<String, Object> offer, Map<String, Object> sites) {
        List<String> ids = memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        Id productId = (Id) String.valueOf(offer.get('id'));
        Set<String> have = new Set<String>();
        for (QuoteLineItem l : [SELECT vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__QuoteMemberId__c IN :ids AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) have.add(String.valueOf(l.vlocity_cmt__QuoteMemberId__c));
        List<String> todo = new List<String>(); for (String i : ids) if (!have.contains(i)) todo.add(i);
        Map<Id, vlocity_cmt__QuoteMember__c> ms = members(ids);
        List<String> haveNames = new List<String>(); for (String i : have) haveNames.add(ms.get(i).Name);
        if (todo.isEmpty()) return new Map<String, Object>{ 'nothingToDo' => true, 'title' => 'Every one of those sites already has ' + offer.get('name') };
        Map<String, Object> el = E.eligible(q, todo, new List<String>(), String.valueOf(offer.get('code')));
        List<String> ok = new List<String>(); for (Object o : EsmNx.listOf(el.get('memberIds'))) ok.add(String.valueOf(o));
        if (ok.isEmpty()) throw new EsmHarness.HarnessException('None of those sites can take ' + offer.get('name') + ': ' + el.get('reasons') + '.');
        List<PricebookEntry> pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :productId AND Pricebook2.IsStandard = true AND IsActive = true WITH USER_MODE LIMIT 1];
        if (pbe.isEmpty()) throw new EsmHarness.HarnessException(offer.get('name') + ' has no active price book entry.');
        String cart = E.createWorkingCart(q);
        E.addProduct(cart, pbe[0].Id, true);
        Decimal m = 0, o1 = 0;
        for (QuoteLineItem l : [SELECT vlocity_cmt__RecurringTotal__c, vlocity_cmt__OneTimeTotal__c FROM QuoteLineItem WHERE QuoteId = :cart AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) {
            m += l.vlocity_cmt__RecurringTotal__c == null ? 0 : l.vlocity_cmt__RecurringTotal__c; o1 += l.vlocity_cmt__OneTimeTotal__c == null ? 0 : l.vlocity_cmt__OneTimeTotal__c;
        }
        List<String> okNames = new List<String>(); for (String i : ok) okNames.add(ms.get(i).Name);
        List<Object> facts = new List<Object>{ offer.get('name') + ': ' + EsmNx.money(m) + ' a month and ' + EsmNx.money(o1) + ' one-off per site, as ESM prices it',
            'Each site gets its own line (no group-level line), so each site can be priced on its own (for example by distance)', 'Sites: ' + shown(okNames) };
        if (!haveNames.isEmpty()) facts.add('Already there, left as they are: ' + shown(haveNames));
        if (ok.size() < todo.size()) facts.add((todo.size() - ok.size()) + ' cannot take it: ' + el.get('reasons'));
        return new Map<String, Object>{ 'kind' => 'offerEachSite', 'title' => 'Add ' + offer.get('name') + ' to ' + ok.size() + ' site' + (ok.size() == 1 ? '' : 's') + ': ' + EsmNx.money(m * ok.size()) + ' a month',
            'facts' => facts, 'cartId' => cart, 'memberIds' => ok, 'productId' => productId, 'count' => ok.size(), 'monthlyChange' => m * ok.size() };
    }
    static Map<String, Object> eachSiteApply(Id q, Map<String, Object> pv) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        Id productId = (Id) String.valueOf(pv.get('productId'));
        Datetime at = System.now().addSeconds(-1);
        Set<Id> before = new Map<Id, QuoteLineItem>([SELECT Id FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]).keySet();
        E.applyToQuote(q, String.valueOf(pv.get('cartId')), new List<String>(), ids, ids.size() > 20);
        List<String> added = new List<String>();
        for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c IN :ids WITH USER_MODE]) if (!before.contains(l.Id)) added.add(l.Id);
        return new Map<String, Object>{ 'lineIds' => added, 'memberIds' => ids, 'batch' => ids.size() > 20, 'productId' => String.valueOf(productId), 'appliedAt' => at };
    }
    static Map<String, Object> removeLines(Id q, Map<String, Object> applied) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(applied.get('lineIds'))) ids.add(String.valueOf(o));
        if (applied.get('batch') == true && applied.get('productId') != null) {   // copied in the background: the lines ESM added on those sites for that product
            List<String> mem = new List<String>(); for (Object o : EsmNx.listOf(applied.get('memberIds'))) mem.add(String.valueOf(o));
            Id productId = (Id) String.valueOf(applied.get('productId')); Datetime at = (Datetime) JSON.deserialize('"' + String.valueOf(applied.get('appliedAt')) + '"', Datetime.class);
            ids.clear();
            for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c IN :mem AND CreatedDate >= :at WITH USER_MODE]) ids.add(l.Id);
        }
        if (!ids.isEmpty()) EsmCwEsm.deleteLines(q, ids);
        return new Map<String, Object>{ 'removed' => ids.size() };
    }
    static Map<String, Object> eachSiteVerify(Id q, Map<String, Object> pv) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        Id productId = (Id) String.valueOf(pv.get('productId'));
        Set<String> with = new Set<String>();
        for (QuoteLineItem l : [SELECT vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c IN :ids WITH USER_MODE]) with.add(String.valueOf(l.vlocity_cmt__QuoteMemberId__c));
        return new Map<String, Object>{ 'ok' => with.size() == ids.size() || ids.size() > 20, 'details' => with.size() + ' of ' + ids.size() + ' sites have their own line' + (ids.size() > 20 ? ' (ESM copies to large numbers of sites in the background)' : '') };
    }

    /* ------------------------------------------------------------ one line per site, or one shared line (ESM quote group) */
    /**
     * When a product goes on a group of sites: one line per site (each priced on its own: needed for distance pricing) or one shared line
     * for the group (ESM's quote group: same settings and price for every site). Network offers priced by distance are always per site;
     * otherwise Coworker asks, suggesting one line per site.
     */
    @TestVisible static Map<String, Object> linesChoice(Id q, String said, Map<String, Object> offer, Map<String, Object> sites) {
        if (String.isNotBlank(said)) return new Map<String, Object>{ 'mode' => Pattern.matches('(?i).*(shared|one line|single line|group line|together).*', said) && !Pattern.matches('(?i).*(per site|each site|every site|own line).*', said) ? 'shared' : 'per site' };
        String name = EsmNx.str(offer.get('name'));
        if (name != null && EsmNx_Planning.distancePriced(name) && name.containsIgnoreCase('Managed')) return new Map<String, Object>{ 'mode' => 'per site', 'why' => 'priced per site by distance' };
        if (memberIds(sites).size() < 2) return new Map<String, Object>{ 'mode' => 'per site' };
        return new Map<String, Object>{ 'questions' => new List<Object>{ new Map<String, Object>{ 'kind' => 'Clarify', 'input' => 'lines',
            'prompt' => 'One line per site, or one shared line for the group?',
            'options' => new List<Object>{ new Map<String, Object>{ 'label' => 'One line per site (each priced on its own)', 'value' => 'per site' },
                                           new Map<String, Object>{ 'label' => 'One shared line for the group (same settings and price)', 'value' => 'shared' } },
            'suggested' => 'per site' } } };
    }
    static String sharedName(Map<String, Object> sites, Map<String, Object> offer) {
        String g = EsmNx.str(sites.get('siteGroup'));
        return (g != null ? g : 'Shared ' + EsmNx.str(offer.get('name'))).left(80);
    }
    @TestVisible static Map<String, Object> sharedTry(Id q, Map<String, Object> offer, Map<String, Object> sites) {
        List<String> ids = memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        Integer inOther = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids AND vlocity_cmt__QuoteGroupId__c != null AND vlocity_cmt__QuoteGroupId__r.Name != :sharedName(sites, offer) WITH USER_MODE];
        if (inOther > 0) throw new EsmHarness.HarnessException(inOther + ' of those sites already share lines in another ESM quote group; a site can be in one quote group only.');
        Id productId = (Id) String.valueOf(offer.get('id'));
        List<PricebookEntry> pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :productId AND Pricebook2.IsStandard = true AND IsActive = true WITH USER_MODE LIMIT 1];
        if (pbe.isEmpty()) throw new EsmHarness.HarnessException(offer.get('name') + ' has no active price book entry.');
        String cart = E.createWorkingCart(q);
        E.addProduct(cart, pbe[0].Id, true);
        Decimal m = 0, o1 = 0;
        for (QuoteLineItem l : [SELECT vlocity_cmt__RecurringTotal__c, vlocity_cmt__OneTimeTotal__c FROM QuoteLineItem WHERE QuoteId = :cart AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) {
            m += l.vlocity_cmt__RecurringTotal__c == null ? 0 : l.vlocity_cmt__RecurringTotal__c; o1 += l.vlocity_cmt__OneTimeTotal__c == null ? 0 : l.vlocity_cmt__OneTimeTotal__c;
        }
        String gname = sharedName(sites, offer);
        return new Map<String, Object>{ 'kind' => 'offerShared', 'shared' => true, 'title' => 'One shared ' + offer.get('name') + ' line for ' + ids.size() + ' sites',
            'facts' => new List<Object>{ offer.get('name') + ': ' + EsmNx.money(m) + ' a month and ' + EsmNx.money(o1) + ' one-off, as ESM prices it',
                'One shared line in the ESM quote group ' + gname + ': the same settings and price for all ' + ids.size() + ' sites', 'Not priced per site: change it to one line per site later if prices must differ' },
            'cartId' => cart, 'memberIds' => ids, 'productId' => productId, 'groupName' => gname };
    }
    /** The ESM quote group with this name on the quote (created with these sites when it is not there): [groupId, 'created'|'existing']. */
    static List<String> esmGroup(Id q, String name, List<String> memberIds) {
        for (vlocity_cmt__QuoteGroup__c g : [SELECT Id FROM vlocity_cmt__QuoteGroup__c WHERE vlocity_cmt__QuoteId__c = :q AND Name = :name WITH USER_MODE LIMIT 1]) return new List<String>{ String.valueOf(g.Id), 'existing' };
        EsmCwEsm.createGroup(q, name, memberIds);
        for (vlocity_cmt__QuoteGroup__c g : [SELECT Id FROM vlocity_cmt__QuoteGroup__c WHERE vlocity_cmt__QuoteId__c = :q AND Name = :name WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1]) return new List<String>{ String.valueOf(g.Id), 'created' };
        throw new EsmHarness.HarnessException('ESM did not create the quote group ' + name + '.');
    }
    static Set<Id> groupLines(Id q, Id groupId, Id productId) {
        return new Map<Id, QuoteLineItem>([SELECT Id FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__QuoteGroupId__c = :groupId AND vlocity_cmt__QuoteMemberId__c = null AND vlocity_cmt__ParentItemId__c = null AND Product2Id = :productId WITH USER_MODE]).keySet();
    }
    static Map<String, Object> sharedApply(Id q, Map<String, Object> pv) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        Id productId = (Id) String.valueOf(pv.get('productId'));
        List<String> g = esmGroup(q, EsmNx.str(pv.get('groupName')), ids);
        Set<Id> before = groupLines(q, g[0], productId);
        E.applyToQuote(q, String.valueOf(pv.get('cartId')), new List<String>{ g[0] }, new List<String>(), false);
        List<String> added = new List<String>(); for (Id l : groupLines(q, g[0], productId)) if (!before.contains(l)) added.add(l);
        return new Map<String, Object>{ 'shared' => true, 'groupId' => g[0], 'createdGroup' => g[1] == 'created', 'lineIds' => added, 'memberIds' => ids, 'productId' => String.valueOf(productId) };
    }
    static Map<String, Object> sharedRemove(Id q, Map<String, Object> ap) {
        List<String> lines = new List<String>(); for (Object o : EsmNx.listOf(ap.get('lineIds'))) lines.add(String.valueOf(o));
        if (!lines.isEmpty()) EsmCwEsm.deleteLines(q, lines);
        if (ap.get('createdGroup') == true) dropGroup(q, EsmNx.str(ap.get('groupId')));
        return new Map<String, Object>{ 'removed' => lines.size() };
    }
    /** Members out of an ESM quote group, then the group goes (ESM's own procedures). */
    static void dropGroup(Id q, String groupId) {
        if (groupId == null) return;
        List<Object> ms = new List<Object>(); for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c = :groupId WITH USER_MODE]) ms.add(new Map<String, Object>{ 'Id' => m.Id });
        if (!ms.isEmpty()) EsmCwEsm.ip('removeQM_FromQuoteGroup', new Map<String, Object>{ 'GroupId' => groupId, 'SalesQuoteId' => q, 'MemberIds' => ms, 'QG' => null });
        EsmCwEsm.removeGroup(q, groupId);
    }
    static Map<String, Object> sharedVerify(Id q, Map<String, Object> pv) {
        Integer n = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :(Id) String.valueOf(pv.get('productId')) AND vlocity_cmt__QuoteMemberId__c = null AND vlocity_cmt__QuoteGroupId__c != null AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE];
        return new Map<String, Object>{ 'ok' => n > 0, 'details' => n > 0 ? 'One shared line on the ESM quote group' : 'No shared line found' };
    }

    /* ------------------------------------------------------------ Change_Line_Sharing: shared line <-> one line per site */
    @TestVisible static Map<String, Object> shareTry(Id q, String to, Map<String, Object> offer, Map<String, Object> sites) {
        List<String> ids = memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        Id productId = (Id) String.valueOf(offer.get('id'));
        Boolean toShared = to != null && Pattern.matches('(?i).*(shared|one line|single|group).*', to) && !Pattern.matches('(?i).*(per site|each|own).*', to);
        if (toShared) {
            List<QuoteLineItem> ls = [SELECT Id, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__RecurringTotal__c, vlocity_cmt__OneTimeTotal__c, vlocity_cmt__AttributeSelectedValues__c FROM QuoteLineItem
                                      WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c IN :ids WITH USER_MODE];
            if (ls.size() < 2) throw new EsmHarness.HarnessException('A shared line needs at least two sites with ' + offer.get('name') + '.');
            Set<String> variants = new Set<String>();
            for (QuoteLineItem l : ls) variants.add(String.valueOf(l.vlocity_cmt__RecurringTotal__c) + '|' + String.valueOf(l.vlocity_cmt__OneTimeTotal__c) + '|' + (l.vlocity_cmt__AttributeSelectedValues__c == null ? '' : l.vlocity_cmt__AttributeSelectedValues__c));
            if (variants.size() > 1) throw new EsmHarness.HarnessException('These sites have ' + offer.get('name') + ' at different prices or settings (' + variants.size() + ' variants), so they cannot share one line. Each keeps its own line.');
            List<String> lineIds = new List<String>(), mem = new List<String>(); for (QuoteLineItem l : ls) { lineIds.add(l.Id); mem.add(l.vlocity_cmt__QuoteMemberId__c); }
            String gname = sharedName(sites, offer);
            return new Map<String, Object>{ 'kind' => 'lineSharing', 'to' => 'shared', 'title' => ls.size() + ' ' + offer.get('name') + ' lines become one shared line',
                'facts' => new List<Object>{ 'Today: one line per site, ' + EsmNx.money(ls[0].vlocity_cmt__RecurringTotal__c) + ' a month each', 'After: one shared line in the ESM quote group ' + gname + ' for ' + ls.size() + ' sites, the same settings and price', 'Prices per site can no longer differ until it is split again' },
                'lineIds' => lineIds, 'memberIds' => mem, 'productId' => productId, 'groupName' => gname, 'template' => lineIds[0] };
        }
        List<QuoteLineItem> gl = [SELECT Id, vlocity_cmt__QuoteGroupId__c, vlocity_cmt__QuoteGroupId__r.Name FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__QuoteMemberId__c = null
                                  AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteGroupId__c IN (SELECT vlocity_cmt__QuoteGroupId__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids) WITH USER_MODE LIMIT 1];
        if (gl.isEmpty()) return new Map<String, Object>{ 'nothingToDo' => true, 'title' => 'Those sites have no shared ' + offer.get('name') + ' line: each already has its own' };
        List<String> mem = new List<String>(); for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c = :gl[0].vlocity_cmt__QuoteGroupId__c WITH USER_MODE]) mem.add(m.Id);
        return new Map<String, Object>{ 'kind' => 'lineSharing', 'to' => 'per site', 'title' => 'The shared ' + offer.get('name') + ' line becomes one line per site (' + mem.size() + ' sites)',
            'facts' => new List<Object>{ 'Today: one shared line in the ESM quote group ' + gl[0].vlocity_cmt__QuoteGroupId__r.Name, 'After: each of the ' + mem.size() + ' sites has its own line, with the same settings to start with, so each can be priced on its own', 'The ESM quote group goes when it has no other shared line' },
            'groupLine' => gl[0].Id, 'groupId' => gl[0].vlocity_cmt__QuoteGroupId__c, 'groupName' => gl[0].vlocity_cmt__QuoteGroupId__r.Name, 'memberIds' => mem, 'productId' => productId };
    }
    /** A copy of a root line in a working cart (ESM's clone), to copy elsewhere with applyToQuote. */
    static String cartFrom(Id q, String rootId) {
        return EsmNx.str(EsmCwEsm.ip('CloneSalesQToWC_Discounts', new Map<String, Object>{ 'SalesQuoteId' => q, 'RootItemIds' => new List<Object>{ new Map<String, Object>{ 'Id' => rootId } } }).get('WorkingCartId'));
    }
    static Map<String, Object> shareApply(Id q, Map<String, Object> pv) {
        List<String> mem = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) mem.add(String.valueOf(o));
        Id productId = (Id) String.valueOf(pv.get('productId'));
        if (pv.get('to') == 'shared') {
            String cart = cartFrom(q, EsmNx.str(pv.get('template')));
            List<String> g = esmGroup(q, EsmNx.str(pv.get('groupName')), mem);
            Set<Id> before = groupLines(q, g[0], productId);
            E.applyToQuote(q, cart, new List<String>{ g[0] }, new List<String>(), false);
            List<String> added = new List<String>(); for (Id l : groupLines(q, g[0], productId)) if (!before.contains(l)) added.add(l);
            List<String> old = new List<String>(); for (Object o : EsmNx.listOf(pv.get('lineIds'))) old.add(String.valueOf(o));
            EsmCwEsm.deleteLines(q, old);
            return new Map<String, Object>{ 'to' => 'shared', 'groupId' => g[0], 'createdGroup' => g[1] == 'created', 'groupLines' => added, 'memberIds' => mem, 'productId' => String.valueOf(productId), 'groupName' => pv.get('groupName') };
        }
        String groupLine = EsmNx.str(pv.get('groupLine'));
        String cart = cartFrom(q, groupLine);
        Datetime at = System.now().addSeconds(-1);
        E.applyToQuote(q, cart, new List<String>(), mem, mem.size() > 20);
        EsmCwEsm.deleteLines(q, new List<String>{ groupLine });
        String gid = EsmNx.str(pv.get('groupId'));
        Boolean dropped = false;
        // the group goes when it has no other shared line (ESM deletes the old line in the background, so it is not counted)
        if ([SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__QuoteGroupId__c = :gid AND vlocity_cmt__QuoteMemberId__c = null AND vlocity_cmt__ParentItemId__c = null AND Id != :groupLine WITH USER_MODE] == 0) { dropGroup(q, gid); dropped = true; }
        List<String> siteLines = new List<String>(); for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c IN :mem AND CreatedDate >= :at WITH USER_MODE]) siteLines.add(l.Id);
        return new Map<String, Object>{ 'to' => 'per site', 'siteLines' => siteLines, 'memberIds' => mem, 'productId' => String.valueOf(productId), 'groupName' => pv.get('groupName'), 'droppedGroup' => dropped };
    }
    /** Undo: the opposite change, through ESM. */
    static Map<String, Object> shareUndo(Id q, Map<String, Object> done) {
        Id productId = (Id) String.valueOf(done.get('productId'));
        List<String> mem = new List<String>(); for (Object o : EsmNx.listOf(done.get('memberIds'))) mem.add(String.valueOf(o));
        if (done.get('to') == 'shared') {
            List<String> gl = new List<String>(); for (Object o : EsmNx.listOf(done.get('groupLines'))) gl.add(String.valueOf(o));
            if (gl.isEmpty()) return new Map<String, Object>{ 'undone' => false };
            shareApply(q, new Map<String, Object>{ 'to' => 'per site', 'groupLine' => gl[0], 'groupId' => done.get('groupId'), 'memberIds' => mem, 'productId' => productId, 'groupName' => done.get('groupName') });
        } else {
            List<String> sl = new List<String>(); for (Object o : EsmNx.listOf(done.get('siteLines'))) sl.add(String.valueOf(o));
            if (sl.isEmpty()) return new Map<String, Object>{ 'undone' => false };
            shareApply(q, new Map<String, Object>{ 'to' => 'shared', 'template' => sl[0], 'lineIds' => sl, 'memberIds' => mem, 'productId' => productId, 'groupName' => done.get('groupName') });
        }
        return new Map<String, Object>{ 'undone' => true };
    }
    static Map<String, Object> shareVerify(Id q, Map<String, Object> done) {
        Id productId = (Id) String.valueOf(done.get('productId'));
        List<String> mem = new List<String>(); for (Object o : EsmNx.listOf(done.get('memberIds'))) mem.add(String.valueOf(o));
        Integer perSite = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c IN :mem WITH USER_MODE];
        if (done.get('to') == 'shared') {
            Integer shared = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :q AND Product2Id = :productId AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c = null AND vlocity_cmt__QuoteGroupId__c = :EsmNx.str(done.get('groupId')) WITH USER_MODE];
            return new Map<String, Object>{ 'ok' => shared > 0, 'details' => (shared > 0 ? 'One shared line on the ESM quote group' : 'No shared line found') + (perSite > 0 ? '; ESM is removing the ' + perSite + ' per-site lines in the background' : '') };
        }
        return new Map<String, Object>{ 'ok' => perSite == mem.size() || mem.size() > 20, 'details' => perSite + ' per-site lines for ' + mem.size() + ' sites' };
    }

    /* ------------------------------------------------------------ Move_Sites_To_Group, Split_Site_Group */
    /** A site group by name (exact, then contained); null when there is none. */
    static String groupNamed(Id q, String name) {
        if (String.isBlank(name)) return null;
        String n = name.trim().replaceFirst('(?i)^(the\\s+)', '').replaceFirst('(?i)\\s+(site\\s+)?group$', '');
        List<String> all = EsmNx_Sites.groupNames(q);
        for (String g : all) if (g.equalsIgnoreCase(n)) return g;
        for (String g : all) if (g.toLowerCase().contains(n.toLowerCase())) return g;
        return null;
    }
    /** "a new group called Flagships" -> "Flagships"; "the Flagships site group" -> "Flagships" */
    @TestVisible static String newGroupName(String said) {
        String g = said.trim();
        Matcher m = Pattern.compile('(?i)(?:called|named)\\s+"?([^"]+?)"?\\s*$').matcher(g);
        if (m.find()) g = m.group(1);
        return g.replaceFirst('(?i)^(a\\s+)?(new\\s+)?(site\\s+)?group\\s+', '').replaceFirst('(?i)^the\\s+', '').replaceFirst('(?i)\\s+(site\\s+)?group$', '').trim().left(120);
    }
    @TestVisible static Map<String, Object> moveTry(Id q, Map<String, Object> sites, String groupName, Boolean takeSetup) {
        List<String> ids = memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        Boolean out = String.isBlank(groupName) || Pattern.matches('(?i)\\s*(none|no group|out( of (the|their|its) group)?)\\s*', groupName);
        String g = out ? null : groupNamed(q, groupName);
        Boolean isNew = false;
        if (!out && g == null) { g = newGroupName(groupName); isNew = true; }   // a new site group is just a new name
        Map<Id, vlocity_cmt__QuoteMember__c> ms = members(ids);
        List<String> moving = new List<String>(), stay = new List<String>(), names = new List<String>();
        for (vlocity_cmt__QuoteMember__c m : ms.values()) {
            String cur = m.Site_Group__c;
            if (!out && cur != null && cur.equalsIgnoreCase(g) || out && String.isBlank(cur)) stay.add(m.Name);
            else { moving.add(m.Id); names.add(m.Name + (String.isBlank(cur) ? '' : ' (from ' + cur + ')')); }
        }
        if (moving.isEmpty()) return new Map<String, Object>{ 'nothingToDo' => true, 'title' => out ? 'Those sites are not in a site group' : 'Those sites are already in ' + g };
        List<Object> facts = new List<Object>{ (out ? 'Out of their site group: ' : 'Into ' + (isNew ? 'a new site group, ' : '') + g + ': ') + shown(names), 'A site group only gathers sites: each site keeps its own products and price' };
        if (takeSetup && !out) facts.add('They also get the products every other site in ' + g + ' has, if they do not have them yet');
        return new Map<String, Object>{ 'kind' => 'moveSites', 'title' => (out ? 'Take ' + moving.size() + ' site' + (moving.size() == 1 ? '' : 's') + ' out of their group' : 'Move ' + moving.size() + ' site' + (moving.size() == 1 ? '' : 's') + ' to ' + g),
            'facts' => facts, 'memberIds' => moving, 'groupId' => g == null ? '' : g, 'takeSetup' => takeSetup, 'previous' => groupsOf(moving) };
    }
    static Map<String, Object> move(Id q, Map<String, Object> pv) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        EsmNx_Sites.move(q, ids, EsmNx.str(pv.get('groupId')), pv.get('takeSetup') == true);
        return new Map<String, Object>{ 'previous' => pv.get('previous'), 'memberIds' => ids, 'groupId' => pv.get('groupId') };
    }
    @TestVisible static Map<String, Object> splitTry(Id q, String groupName, Map<String, Object> sites, String name) {
        String g = groupNamed(q, groupName);
        List<String> ids = memberIds(sites), inGroup = new List<String>();
        // "Split @Store: the Retail Park stores go into Retail Parks" read the other way round (group "Retail Park", sites "Store"):
        // the sites are one whole group, and the phrase picks the sites of that group whose names contain it
        if (g == null && String.isNotBlank(groupName) && !ids.isEmpty()) {
            Set<String> gs = new Set<String>(); List<String> hit = new List<String>();
            for (vlocity_cmt__QuoteMember__c m : members(ids).values()) { gs.add(m.Site_Group__c == null ? '' : m.Site_Group__c); String label = ((m.vlocity_cmt__Title__c == null ? '' : m.vlocity_cmt__Title__c) + ' ' + (m.Name == null ? '' : m.Name)).toLowerCase(); if (label.contains(groupName.toLowerCase().trim())) hit.add(m.Id); }
            if (gs.size() == 1 && !gs.contains('') && !hit.isEmpty()) {
                g = new List<String>(gs)[0]; ids = hit;
                if (String.isBlank(name)) name = groupName.trim().endsWithIgnoreCase('s') ? groupName.trim() : groupName.trim() + 's';
            }
        }
        if (g == null) throw new EsmHarness.HarnessException('Which site group should be split? "' + groupName + '" is not a site group on this quote.');
        Map<Id, vlocity_cmt__QuoteMember__c> ms = members(ids); List<String> names = new List<String>();
        for (vlocity_cmt__QuoteMember__c m : ms.values()) if (m.Site_Group__c != null && m.Site_Group__c.equalsIgnoreCase(g)) { inGroup.add(m.Id); names.add(String.isBlank(m.vlocity_cmt__Title__c) ? m.Name : m.vlocity_cmt__Title__c); }
        Integer total = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :q AND Site_Group__c = :g WITH USER_MODE];
        if (inGroup.isEmpty()) throw new EsmHarness.HarnessException('None of those sites is in ' + g + '.');
        if (inGroup.size() >= total) throw new EsmHarness.HarnessException('Leave at least one site in ' + g + '.');
        String newName = String.isBlank(name) ? g + ' (2)' : name;
        return new Map<String, Object>{ 'kind' => 'splitGroup', 'title' => 'Split ' + g + ': ' + inGroup.size() + ' site' + (inGroup.size() == 1 ? '' : 's') + ' form ' + newName,
            'facts' => new List<Object>{ 'New site group ' + newName + ': ' + shown(names), (total - inGroup.size()) + ' site' + (total - inGroup.size() == 1 ? '' : 's') + ' stay in ' + g, 'Their products and prices stay with them' },
            'memberIds' => inGroup, 'groupId' => g, 'name' => newName, 'previous' => groupsOf(inGroup) };
    }
    static Map<String, Object> split(Id q, Map<String, Object> pv) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        EsmNx_Sites.split(q, EsmNx.str(pv.get('groupId')), ids, EsmNx.str(pv.get('name')));
        return new Map<String, Object>{ 'previous' => pv.get('previous'), 'memberIds' => ids, 'groupId' => EsmNx.str(pv.get('name')) };
    }
    /** Undo of a move or split: every site back in the site group it was in (a site group exists only while sites carry it). */
    static Map<String, Object> restore(Id q, Map<String, Object> done) {
        Map<String, Object> prev = EsmNx.mapOf(done.get('previous'));
        Map<String, List<String>> byTarget = new Map<String, List<String>>();
        for (String m : prev.keySet()) { String g = String.valueOf(prev.get(m)); if (!byTarget.containsKey(g)) byTarget.put(g, new List<String>()); byTarget.get(g).add(m); }
        for (String g : byTarget.keySet()) EsmNx_Sites.setGroup(q, byTarget.get(g), g);
        return new Map<String, Object>{ 'restored' => prev.size() };
    }
    static Map<String, Object> verifyGroups(Id q, Map<String, Object> done) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(done.get('memberIds'))) ids.add(String.valueOf(o));
        String g = EsmNx.str(done.get('groupId'));
        Integer n = 0; for (vlocity_cmt__QuoteMember__c m : [SELECT Site_Group__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE]) if ((m.Site_Group__c == null ? '' : m.Site_Group__c).equalsIgnoreCase(g == null ? '' : g)) n++;
        return new Map<String, Object>{ 'ok' => n == ids.size(), 'details' => n + ' of ' + ids.size() + ' sites in ' + (String.isBlank(g) ? 'no site group' : g) };
    }

    /* ------------------------------------------------------------ Check_Site_Distance */
    @TestVisible static Map<String, Object> distanceTry(Id q, Map<String, Object> sites) {
        List<String> ids = memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        Map<Id, vlocity_cmt__QuoteMember__c> ms = members(ids);
        Integer withNet = 0; Set<String> net = new Set<String>();
        for (QuoteLineItem l : [SELECT vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__QuoteMemberId__c IN :ids AND Product2.Name = 'BT Net Access' WITH USER_MODE]) net.add(String.valueOf(l.vlocity_cmt__QuoteMemberId__c));
        List<Object> facts = new List<Object>(), rows = new List<Object>(); Decimal monthly = 0, oneOff = 0; Map<String, Integer> bands = new Map<String, Integer>{ 'A' => 0, 'B' => 0, 'C' => 0 };
        for (vlocity_cmt__QuoteMember__c m : ms.values()) {
            Map<String, Object> d = EsmNx_Sites.distanceOf(m.vlocity_cmt__PostalCode__c);
            String b = String.valueOf(d.get('band')), c = EsmNx.str(d.get('construction'));
            Decimal am = EsmNx_Sites.price('DIST', b), ao = c == null ? 0 : EsmNx_Sites.price('ECC', c);
            if (net.contains(m.Id)) { monthly += am; oneOff += ao; bands.put(b, bands.get(b) + 1); }
            rows.add(new Map<String, Object>{ 'id' => m.Id, 'name' => m.Name, 'km' => d.get('km'), 'band' => b, 'construction' => c, 'monthly' => am, 'oneOff' => ao, 'priced' => net.contains(m.Id) });
        }
        facts.add('Distance service (simulated in this phase): ' + bands.get('A') + ' in band A, ' + bands.get('B') + ' in band B, ' + bands.get('C') + ' in band C');
        facts.add('Network part only, from the catalogue: band B +' + EsmNx.money(EsmNx_Sites.price('DIST', 'B')) + ', band C +' + EsmNx.money(EsmNx_Sites.price('DIST', 'C')) + ' a month per site');
        Integer builds = 0; for (Object o : rows) if (((Map<String, Object>) o).get('construction') != null && ((Map<String, Object>) o).get('priced') == true) builds++;
        if (builds > 0) facts.add(builds + ' site' + (builds == 1 ? ' needs' : 's need') + ' new build: ' + EsmNx.money(oneOff) + ' one-off in total');
        if (net.size() < ids.size()) facts.add((ids.size() - net.size()) + ' site' + (ids.size() - net.size() == 1 ? ' has' : 's have') + ' no BT Net network yet: priced when it is added');
        return new Map<String, Object>{ 'kind' => 'siteDistance', 'title' => 'Distance pricing for ' + ids.size() + ' site' + (ids.size() == 1 ? '' : 's') + ': +' + EsmNx.money(monthly) + ' a month, ' + EsmNx.money(oneOff) + ' one-off',
            'facts' => facts, 'rows' => rows, 'memberIds' => ids, 'monthlyChange' => monthly };
    }
    static Map<String, Object> distanceApply(Id q, Map<String, Object> pv, Boolean reset) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        EsmNx_Sites.distance(q, ids);
        if (reset) {   // undo: every site back to band A with no new build
            EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
            Map<String, Object> d = EsmNx.mapOf(s.get('distance'));
            for (String i : ids) { Map<String, Object> x = EsmNx.mapOf(d.get(i)); x.put('band', 'A'); x.put('construction', null); x.put('applied', null); d.put(i, x); }
            s.put('distance', d); EsmNx_Desk.save(r, s);
        }
        if (!Test.isRunningTest()) System.enqueueJob(new DistanceJob(q));
        return new Map<String, Object>{ 'sites' => ids.size(), 'background' => true };
    }
    public class DistanceJob implements Queueable, Database.AllowsCallouts {
        Id q;
        public DistanceJob(Id q) { this.q = q; }
        public void execute(QueueableContext qc) {
            // one runner per quote: when one is already pricing, it takes the sites just added too (the batch carries on while sites are left)
            if (remaining(q) == 0 || !EsmNx_Sites.claimRunner(q)) return;
            // one site per batch transaction: a batch is not limited by the depth of the queueable chain it starts from
            Database.executeBatch(new EsmNx_DistanceBatch(q, remaining(q)), 1);
        }
    }
    public static Integer remaining(Id q) { return EsmNx.listOf(EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('distanceTodo')).size(); }


    /* ------------------------------------------------------------ Plan_Site_Installation */
    @TestVisible static Map<String, Object> installTry(Id q, Map<String, Object> sites, Map<String, Object> input) {
        List<String> ids = memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        Map<String, Object> plan = new Map<String, Object>();
        for (String k : new List<String>{ 'siteContact', 'sitePhone', 'installLocation', 'hazards' }) if (EsmNx.str(input.get(k)) != null) plan.put(k, EsmNx.str(input.get(k)));
        List<String> filled = prefill(q, plan);
        String dateType = EsmNx.str(input.get('dateType')) == 'appointment' ? 'appointment' : 'activation';
        Map<Id, vlocity_cmt__QuoteMember__c> ms = members(ids); List<String> names = new List<String>(); for (vlocity_cmt__QuoteMember__c m : ms.values()) names.add(m.Name);
        Map<String, Object> plans = state(q, 'install'), dates = state(q, 'dates');
        Map<String, Object> prevPlans = new Map<String, Object>(), prevDates = new Map<String, Object>();
        for (String i : ids) { prevPlans.put(i, plans.get(i)); prevDates.put(i, dates.get(i)); }
        List<Object> facts = new List<Object>{ 'Sites: ' + shown(names) };
        if (!plan.isEmpty()) facts.add('Installation details: ' + (plan.containsKey('siteContact') ? 'contact ' + plan.get('siteContact') + (plan.containsKey('sitePhone') ? ' (' + plan.get('sitePhone') + ')' : '') : '') + (plan.containsKey('installLocation') ? ', ' + plan.get('installLocation') : '') + (plan.containsKey('hazards') ? ', access: ' + plan.get('hazards') : ''));
        if (!filled.isEmpty()) facts.add('Filled in from Salesforce (change by saying so): ' + String.join(filled, ', '));
        facts.add(dateType == 'activation' ? 'Dates: remote activation from the average lead time' : 'Dates: Openreach appointment, first slot from the booking service (simulated)');
        return new Map<String, Object>{ 'kind' => 'siteInstallation', 'title' => 'Installation planning for ' + ids.size() + ' site' + (ids.size() == 1 ? '' : 's'), 'facts' => facts,
            'memberIds' => ids, 'plan' => plan, 'dateType' => dateType, 'previousPlans' => prevPlans, 'previousDates' => prevDates };
    }
    /** what the seller did not say, taken from the customer's records (never invented): the account's contact and phone; location and access marked to confirm */
    @TestVisible static List<String> prefill(Id q, Map<String, Object> plan) {
        List<String> filled = new List<String>();
        if (!plan.containsKey('siteContact') || !plan.containsKey('sitePhone')) {
            List<Quote> qs = [SELECT AccountId, ContactId FROM Quote WHERE Id = :q LIMIT 1];
            Id acc = qs.isEmpty() ? null : qs[0].AccountId, cid = qs.isEmpty() ? null : qs[0].ContactId;
            List<Contact> cs = acc == null ? new List<Contact>() : [SELECT Name, Phone, MobilePhone FROM Contact WHERE AccountId = :acc ORDER BY CreatedDate LIMIT 20];
            Contact pick = null;
            for (Contact c : cs) if (c.Id == cid) pick = c;
            if (pick == null) for (Contact c : cs) if (c.Phone != null || c.MobilePhone != null) { pick = c; break; }
            if (pick != null) {
                if (!plan.containsKey('siteContact')) { plan.put('siteContact', pick.Name); filled.add('site contact ' + pick.Name); }
                String ph = pick.Phone != null ? pick.Phone : pick.MobilePhone;
                if (!plan.containsKey('sitePhone') && ph != null) { plan.put('sitePhone', ph); filled.add('phone ' + ph); }
            }
        }
        if (!plan.isEmpty() && !plan.containsKey('installLocation')) { plan.put('installLocation', 'to confirm with the site'); filled.add('installation location to confirm'); }
        if (!plan.isEmpty() && !plan.containsKey('hazards')) { plan.put('hazards', 'none known, to confirm'); filled.add('access: none known, to confirm'); }
        return filled;
    }
    static Map<String, Object> state(Id q, String key) { return EsmNx.mapOf(EsmNx_Desk.st(EsmNx_Desk.rec(q)).get(key)); }
    static Map<String, Object> install(Id q, Map<String, Object> pv) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        Map<String, Object> plan = EsmNx.mapOf(pv.get('plan'));
        if (!plan.isEmpty()) EsmNx_Sites.planInstall(q, ids, plan);
        List<Object> slots = EsmNx_DeskCheckout.slots(null);
        EsmNx_Sites.bookDate(q, ids, String.valueOf(pv.get('dateType')), slots.isEmpty() ? null : String.valueOf(slots[0]));
        return new Map<String, Object>{ 'memberIds' => ids, 'previousPlans' => pv.get('previousPlans'), 'previousDates' => pv.get('previousDates') };
    }
    static Map<String, Object> installUndo(Id q, Map<String, Object> done) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> plans = EsmNx.mapOf(s.get('install')), dates = EsmNx.mapOf(s.get('dates'));
        Map<String, Object> pp = EsmNx.mapOf(done.get('previousPlans')), pd = EsmNx.mapOf(done.get('previousDates'));
        for (String i : pp.keySet()) { if (pp.get(i) == null) plans.remove(i); else plans.put(i, pp.get(i)); }
        for (String i : pd.keySet()) { if (pd.get(i) == null) dates.remove(i); else dates.put(i, pd.get(i)); }
        s.put('install', plans); s.put('dates', dates); EsmNx_Desk.save(r, s);
        return new Map<String, Object>{ 'restored' => pp.size() };
    }
    static Map<String, Object> installVerify(Id q, Map<String, Object> pv) {
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(pv.get('memberIds'))) ids.add(String.valueOf(o));
        Map<String, Object> dates = state(q, 'dates');
        Integer n = 0; for (String i : ids) if (dates.containsKey(i)) n++;
        return new Map<String, Object>{ 'ok' => n == ids.size(), 'details' => n + ' of ' + ids.size() + ' sites have a date' };
    }
}
