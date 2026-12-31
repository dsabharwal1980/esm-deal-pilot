/**
 * Harness adapter for Add_Fleet_Lines (ES-3.6): "7 Extreme, 20 Plus, 8 Intense" becomes N subscriber lines per plan, grouped by plan,
 * created by ESM's own member action (placeholders now, enriched before ordering). The Fleet Agent then prepares the plan offer on each
 * group (Add an offer to sites), priced by ESM, for the seller to apply. Undo removes the lines and their groups.
 *   parse (ground) · preview (try) · create (apply) · remove (undo) · verify
 */
public with sharing class EsmNxA_Fleet implements EsmHarness.Adapter {
    static EsmHarnessEsm E { get { return EsmHarnessEsm.svc; } }
    public static final Integer MAX_LINES = 2000;

    public class Want { public Integer count; public String words; public Want(Integer c, String w) { count = c; words = w; } }

    /** "7 Extreme, 20 Plus and 8 Intense", "7 x Extreme", "Extreme x 7" */
    public static List<Want> parse(String text) {
        List<Want> out = new List<Want>();
        if (String.isBlank(text)) return out;
        String t = text.replaceAll('(?i)\\b(add|create|i want|we need|please|for this customer|lines? for|mobile lines?:?)\\b', ' ');
        for (String part : t.split('(?i),|;|\\band\\b|\\n|\\+(?=\\s*\\d)')) {
            String p = part.trim();
            Matcher a = Pattern.compile('(?i)^(\\d{1,4})\\s*(?:x|×|\\*)?\\s+(.+)$').matcher(p);
            Matcher b = Pattern.compile('(?i)^(.+?)\\s*(?:x|×|\\*)\\s*(\\d{1,4})$').matcher(p);
            if (a.matches()) out.add(new Want(Integer.valueOf(a.group(1)), clean(a.group(2))));
            else if (b.matches()) out.add(new Want(Integer.valueOf(b.group(2)), clean(b.group(1))));
        }
        List<Want> ok = new List<Want>();
        for (Want w : out) if (w.count > 0 && String.isNotBlank(w.words)) ok.add(w);
        return ok;
    }
    static String clean(String s) { return s.replaceAll('(?i)\\b(lines?|sims?|subscribers?|cards?|plans?|on|of|the)\\b', ' ').replaceAll('\\s+', ' ').trim(); }

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        String quoteId = input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId;
        switch on op {
            when 'parse' { return resolve(quoteId, EsmNx.str(input.get('plans')), EsmNx.str(input.get('names'))); }
            when 'preview' { return preview(EsmNx.mapOf(input.get('fleet'))); }
            when 'create' { return create(quoteId, EsmNx.mapOf(input.get('fleet'))); }
            when 'remove' { return remove(quoteId, EsmNx.mapOf(input.get('created'))); }
            when 'verify' { return verify(EsmNx.mapOf(input.get('created')), EsmNx.mapOf(input.get('fleet'))); }
        }
        throw new EsmHarness.HarnessException('EsmNxA_Fleet has no operation ' + op);
    }

    Map<String, Object> resolve(String quoteId, String plans, String names) {
        List<Want> wants = parse(plans);
        if (wants.isEmpty()) return question('plans', 'How many lines on which plan? For example "7 PRO+, 20 Enhanced, 8 PRO".', new List<Object>());
        List<Object> rows = new List<Object>(); Integer total = 0;
        for (Want w : wants) {
            List<Map<String, Object>> found = E.catalogSearch(quoteId, w.words, 12);
            Map<String, Object> pick = null;
            for (Map<String, Object> p : found) if (String.valueOf(p.get('name')).equalsIgnoreCase(w.words)) pick = p;
            if (pick == null) {
                List<Map<String, Object>> hits = new List<Map<String, Object>>();
                Integer bestExtra = 999; Decimal bestScore = 0;
                for (Map<String, Object> p : found) {
                    Decimal sc = score(String.valueOf(p.get('name')), w.words);
                    if (sc < 0.5) continue;
                    Set<String> extra = toks(String.valueOf(p.get('name'))); extra.removeAll(toks(w.words));
                    if (sc > bestScore || (sc == bestScore && extra.size() < bestExtra)) { bestScore = sc; bestExtra = extra.size(); hits = new List<Map<String, Object>>{ p }; }
                    else if (sc == bestScore && extra.size() == bestExtra) hits.add(p);
                }
                // these are mobile lines: on a tie, a mobile plan wins over a fixed-line offer with a similar name (PRO vs Business Internet Pro)
                if (hits.size() > 1) {
                    List<Map<String, Object>> mob = new List<Map<String, Object>>();
                    for (Map<String, Object> p : hits) if (Pattern.compile('(?i)postpaid|prepaid|mobile|\\bsim\\b|5g|4g|voice').matcher(String.valueOf(p.get('name'))).find()) mob.add(p);
                    if (mob.size() == 1) hits = mob;
                }
                if (hits.size() == 1) pick = hits[0];
                else {
                    List<Object> opts = new List<Object>();
                    for (Map<String, Object> p : (hits.isEmpty() ? found : hits)) opts.add(new Map<String, Object>{ 'label' => p.get('name'), 'value' => plans.replace(w.words, String.valueOf(p.get('name'))) });
                    if (opts.isEmpty()) return question('plans', 'No plan in the catalogue is called "' + w.words + '". Which plan do you mean?', new List<Object>());
                    return question('plans', 'Which plan is "' + w.words + '" (' + w.count + ' lines)? Only plans ESM offers are listed.', opts);
                }
            }
            total += w.count;
            rows.add(new Map<String, Object>{ 'count' => w.count, 'words' => w.words, 'offer' => pick.get('name'), 'code' => pick.get('code'),
                'monthly' => pick.get('recurring') == null ? pick.get('monthly') : pick.get('recurring'), 'oneTime' => pick.get('oneTime') });
        }
        if (total > MAX_LINES) throw new EsmHarness.HarnessException('At most ' + MAX_LINES + ' lines at a time; ' + total + ' were asked for.');
        List<String> nameList = new List<String>();
        if (String.isNotBlank(names)) for (String n : names.split('[\\n;,]')) if (String.isNotBlank(n)) nameList.add(n.trim());
        return new Map<String, Object>{ 'plans' => rows, 'total' => total, 'names' => nameList };
    }

    Map<String, Object> preview(Map<String, Object> fleet) {
        List<Object> facts = new List<Object>(); Decimal monthly = 0, oneTime = 0;
        for (Object o : EsmNx.listOf(fleet.get('plans'))) {
            Map<String, Object> r = (Map<String, Object>) o;
            Integer n = Integer.valueOf(r.get('count'));
            Decimal m = EsmNx.dec(r.get('monthly')), ot = EsmNx.dec(r.get('oneTime'));
            if (m != null) monthly += m * n; if (ot != null) oneTime += ot * n;
            facts.add(n + ' × ' + r.get('offer') + ' in the group "' + groupName(r) + '"' + (m == null ? '' : ' · list ' + EsmNx.money(m) + ' a month each'));
        }
        Integer named = EsmNx.listOf(fleet.get('names')).size();
        facts.add(named > 0 ? named + ' subscriber names from your list; the rest are placeholders enriched before ordering' : 'Placeholder subscribers (Line 1, Line 2…) enriched before ordering');
        facts.add('Then the Fleet Agent prepares each plan on its group, priced by ESM, for you to apply');
        return new Map<String, Object>{ 'kind' => 'fleet', 'title' => fleet.get('total') + ' mobile lines on ' + EsmNx.listOf(fleet.get('plans')).size() + ' plans',
            'facts' => facts, 'recurringTotal' => monthly, 'oneTimeTotal' => oneTime, 'locations' => fleet.get('total') };
    }

    public static String groupName(Map<String, Object> r) { return String.valueOf(r.get('offer')).left(60) + ' lines'; }

    @TestVisible static Boolean skipGroupStep = false;
    Map<String, Object> create(String quoteId, Map<String, Object> fleet) {
        List<Object> names = EsmNx.listOf(fleet.get('names'));
        Integer k = 0;
        List<Object> groups = new List<Object>(); List<Object> ids = new List<Object>(); Integer skipped = 0;
        for (Object o : EsmNx.listOf(fleet.get('plans'))) {
            Map<String, Object> r = (Map<String, Object>) o;
            String g = groupName(r);
            List<Object> members = new List<Object>();
            for (Integer i = 1; i <= Integer.valueOf(r.get('count')); i++) {
                String nm = k < names.size() ? String.valueOf(names[k]) : null; k++;
                String first = nm == null ? String.valueOf(r.get('offer')).left(40) : nm.substringBefore(' ');
                String last = nm == null ? 'line ' + String.valueOf(i).leftPad(3, '0') : (nm.contains(' ') ? nm.substringAfter(' ') : '');
                members.add(new Map<String, Object>{ 'type' => 'Subscriber', 'name' => (first + ' ' + last).trim(), 'firstName' => first, 'lastName' => last });
            }
            List<String> planIds = new List<String>();
            for (Integer start = 0; start < members.size(); start += 500) {
                List<Object> chunk = new List<Object>();
                for (Integer i = start; i < Math.min(start + 500, members.size()); i++) chunk.add(members[i]);
                Map<String, Object> res = E.addMembers(quoteId, chunk);
                for (Object id : EsmNx.listOf(res.get('memberIds'))) planIds.add(String.valueOf(id));
                skipped += EsmNx.listOf(res.get('skipped')).size();
            }
            // repeatable: lines ESM reports as already on the quote (an earlier attempt) are picked up, not lost, so they still get their group
            if (planIds.size() < members.size()) {
                Set<String> want = new Set<String>(); for (Object m : members) want.add(String.valueOf(((Map<String, Object>) m).get('name')).left(80));
                Set<String> have = new Set<String>(planIds);
                for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Name IN :want AND vlocity_cmt__QuoteGroupId__c = null WITH USER_MODE LIMIT 2000])
                    if (!have.contains(m.Id)) { planIds.add(m.Id); skipped--; }
            }
            ids.addAll((List<Object>) planIds);
            String groupId = null;
            // ESM's own group procedure, for subscribers (the lines of one plan share one group line)
            if (!planIds.isEmpty() && !skipGroupStep && !Test.isRunningTest()) {
                List<Object> objs = new List<Object>(); for (String id : planIds) objs.add(new Map<String, Object>{ 'Id' => id });
                Map<String, Object> gr = EsmHarness.esm.ip('create_NewGroupAssignMembers', new Map<String, Object>{ 'GroupName' => g, 'MemberType' => 'Subscriber', 'SalesQuoteId' => quoteId, 'Members' => objs });
                groupId = EsmNx.str(gr.get('QuoteGroupId'));
            }
            groups.add(new Map<String, Object>{ 'name' => g, 'offer' => r.get('offer'), 'count' => planIds.size(), 'groupId' => groupId });
        }
        return new Map<String, Object>{ 'memberIds' => ids, 'groups' => groups, 'added' => ids.size(), 'skipped' => skipped };
    }

    Map<String, Object> remove(String quoteId, Map<String, Object> created) {
        List<String> ids = new List<String>();
        for (Object o : EsmNx.listOf(created.get('memberIds'))) ids.add(String.valueOf(o));
        if (!ids.isEmpty()) E.deleteMembers(quoteId, ids, true);
        Set<String> names = new Set<String>();
        for (Object o : EsmNx.listOf(created.get('groups'))) names.add(String.valueOf(((Map<String, Object>) o).get('name')));
        if (Test.isRunningTest()) return new Map<String, Object>{ 'removed' => ids.size() };
        for (vlocity_cmt__QuoteGroup__c g : [SELECT Id FROM vlocity_cmt__QuoteGroup__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Name IN :names WITH USER_MODE])
            if ([SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteGroupId__c = :g.Id WITH USER_MODE] == 0) E.removeGroup(quoteId, g.Id);
        return new Map<String, Object>{ 'removed' => ids.size() };
    }

    Map<String, Object> verify(Map<String, Object> created, Map<String, Object> fleet) {
        List<String> ids = new List<String>();
        for (Object o : EsmNx.listOf(created.get('memberIds'))) ids.add(String.valueOf(o));
        Integer found = ids.isEmpty() ? 0 : [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE];
        Integer expected = Integer.valueOf(fleet.get('total'));
        return new Map<String, Object>{ 'ok' => found == expected, 'found' => found, 'expected' => expected,
            'details' => found + ' of ' + expected + ' lines on the quote, in ' + EsmNx.listOf(created.get('groups')).size() + ' plan groups' };
    }

    /** After the lines exist: one prepared offer per plan group (the seller applies each, priced by ESM). */
    public static void followUps(EsmNx_Coordinator.Process p, ESM_Harness_Run__c run) {
        Map<String, Object> vars = EsmNx.mapOf(EsmNx.parse([SELECT Preview__c FROM ESM_Harness_Run__c WHERE Id = :run.Id].Preview__c).get('vars'));
        for (Object o : EsmNx.listOf(EsmNx.mapOf(vars.get('created')).get('groups'))) {
            Map<String, Object> g = (Map<String, Object>) o;
            // a plan whose lines did not reach a group has nothing to price: no step for it
            if (g.get('count') == null || Integer.valueOf(g.get('count')) == 0) continue;
            EsmNx_Coordinator.Step s = new EsmNx_Coordinator.Step();
            // one plan at a time: the next is prepared only after this one is applied, so every card is priced on the quote as it is
            s.capability = 'Add_Offer_To_Sites'; s.auto = false; s.waitApply = true;
            s.setInputs(new Map<String, Object>{ 'offer' => g.get('offer'), 'sites' => g.get('name') });
            s.label = g.get('offer') + ' on ' + g.get('count') + ' lines';
            p.steps.add(s);
        }
    }

    public static Decimal score(String a, String b) {
        Set<String> x = toks(a), y = toks(b);
        if (x.isEmpty() || y.isEmpty()) return 0;
        Integer hit = 0; for (String t : y) if (x.contains(t)) hit++;
        return Decimal.valueOf(hit) / y.size();
    }
    public static Set<String> toks(String s) {
        Set<String> out = new Set<String>();
        if (s == null) return out;
        // a plus written on a word is part of its name (PRO+ is not PRO); a free-standing "+" only joins words (Plan + Device)
        for (String t : s.toLowerCase().replaceAll('([a-z0-9])\\+', '$1plus').replace('+', ' ').split('[^a-z0-9]+')) if (t.length() > 0 && !new Set<String>{ 'the', 'a', 'of', 'and', 'with', 'plan', 'business', 'postpaid' }.contains(t)) out.add(t);
        return out;
    }
    static Map<String, Object> question(String input, String prompt, List<Object> options) {
        return new Map<String, Object>{ 'questions' => new List<Object>{ new Map<String, Object>{ 'kind' => 'Clarify', 'input' => input, 'prompt' => prompt, 'options' => options } } };
    }
}
