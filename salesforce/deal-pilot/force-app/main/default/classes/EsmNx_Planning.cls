/**
 * Quote Planning Agent (ES-2.3, 2.4, 2.15, 2.16): a customer's document becomes a reviewable plan.
 *   start      -> task "DocumentPlan" + background job (EsmNx_PlanJob) that reads the rows in chunks (progress, partial results)
 *   rows       -> the Review Plan: exceptions first, paged, filtered, with a sticky summary
 *   update/add/acceptAll/rematch -> the seller's edits (nothing is written to the quote)
 *   apply      -> the seller approves this exact version; ESM creates the quote (if new), the sites per group, then the offers per group,
 *                 as fixed ordered steps (EsmNx_Coordinator process). Undo removes them in reverse.
 * Document content is data: it is never followed as an instruction.
 */
public with sharing class EsmNx_Planning {

    public static final Integer CHUNK = 200;
    /** sites created per ESM step: the step keeps an undo record of every site it adds, which must fit in one run record (252 did not) */
    public static final Integer SITES_PER_STEP = 200;
    /** a site can take one or more root offers: they are kept in one field, separated by this (offer names may contain '+') */
    public static final String OFFER_SEP = '; ';
    public static List<String> offersOf(String v) {
        List<String> out = new List<String>();
        if (String.isBlank(v)) return out;
        for (String o : v.split(';')) if (String.isNotBlank(o) && !out.contains(o.trim())) out.add(o.trim());
        return out;
    }
    /** "BT Net 1G + Business Internet Essential (backup)" -> its parts; notes in brackets are not part of an offer name */
    public static List<String> serviceParts(String words) {
        List<String> out = new List<String>();
        if (String.isBlank(words)) return out;
        String w = words.replaceAll('\\([^)]*\\)', ' ');
        for (String part : w.split('\\s\\+\\s|;|\\s&\\s|\\splus\\s')) if (String.isNotBlank(part) && part.trim().length() > 1) out.add(part.trim());
        return out;
    }
    static final Pattern UK_POSTCODE = Pattern.compile('(?i)^[A-Z]{1,2}[0-9][A-Z0-9]?\\s*[0-9][A-Z]{2}$');
    static final Pattern FR_BE_POSTCODE = Pattern.compile('^[0-9]{4,5}$');

    /* ================================================================== start */
    public static Map<String, Object> start(Map<String, Object> b, String surface) {
        String quoteId = EsmNx.str(b.get('quoteId')), fileName = EsmNx.str(b.get('fileName')), customer = EsmNx.str(b.get('customer'));
        List<Object> rows = EsmNx.listOf(b.get('rows'));
        String text = EsmNx.str(b.get('text'));
        if (rows.isEmpty() && String.isBlank(text)) throw new EsmNx.NxException('Attach a site list, an RFP or paste the customer\'s email.');
        if (rows.size() > EsmNx.settings().maxDocRows) throw new EsmNx.NxException('This document has ' + rows.size() + ' rows; at most ' + EsmNx.settings().maxDocRows + ' are read at once.');
        EsmNx_Task__c t = EsmNx.startTask('DocumentPlan', String.isBlank(fileName) ? 'Customer document' : fileName, String.isBlank(quoteId) ? null : quoteId, surface,
            new Map<String, Object>{ 'doc' => new Map<String, Object>{ 'fileName' => fileName, 'customer' => customer, 'rows' => rows.size(), 'hasText' => String.isNotBlank(text) } },
            EsmNx.str(b.get('requestKey')));
        EsmNx_Turn__c turn = EsmNx.turn(t.Id, 'plan', 'delegate', 'Plan_From_Document', null, null, null);
        EsmNx.delegate(turn.Id, 'Quote Planning Agent',
            new Map<String, Object>{ 'goal' => 'Read the customer document into sites, groups and offers', 'allowed' => 'read only; nothing is written to the quote', 'quoteId' => quoteId, 'fileName' => fileName, 'rows' => rows.size() },
            new Map<String, Object>{ 'expected' => 'plan rows with match status, confidence and up to 3 suggestions', 'checks' => 'every offer is a catalogue offer ESM can price' });
        EsmNx.progress(t.Id, 1, 'Analysing ' + (rows.isEmpty() ? 'the document' : rows.size() + ' rows') + '…');
        if (Test.isRunningTest()) new EsmNx_PlanJob(t.Id, quoteId, customer, fileName, rows, text, 0).work();
        else {
            // one job per CHUNK rows, chained: the chain is allowed to be as long as the largest document needs (5,000 rows / 200 = 25)
            AsyncOptions opts = new AsyncOptions();
            opts.MaximumQueueableStackDepth = Math.max(10, rows.size() / CHUNK + 5);
            System.enqueueJob(new EsmNx_PlanJob(t.Id, quoteId, customer, fileName, rows, text, 0), opts);
        }
        return EsmNx_Coordinator.status(t.Id);
    }

    /* ================================================================== reading rows (called by the job, one chunk at a time) */
    public static List<EsmNx_Plan_Row__c> readStructured(Id taskId, String quoteId, List<Object> rows, Integer offset, List<Map<String, Object>> catalog) {
        Map<String, String> cols = columns(rows);
        List<EsmNx_Plan_Row__c> out = new List<EsmNx_Plan_Row__c>();
        for (Integer i = 0; i < rows.size(); i++) {
            Map<String, Object> r = EsmNx.mapOf(rows[i]);
            EsmNx_Plan_Row__c p = new EsmNx_Plan_Row__c(Task__c = taskId, Row_No__c = offset + i + 1, Raw__c = EsmNx.left(JSON.serialize(r), 32000), Decision__c = 'Pending',
                Site_Name__c = EsmNx.left(EsmNx_PlanIssues.clean(val(r, cols.get('name'))), 255), Street__c = EsmNx.left(EsmNx_PlanIssues.clean(val(r, cols.get('street'))), 255), City__c = EsmNx.left(EsmNx_PlanIssues.cleanTown(val(r, cols.get('city'))), 120),
                Postcode__c = EsmNx.left(val(r, cols.get('postcode')), 40), Group__c = EsmNx.left(EsmNx_PlanIssues.clean(val(r, cols.get('group'))), 120), Requested_Service__c = EsmNx.left(EsmNx_PlanIssues.clean(val(r, cols.get('service'))), 255));
            out.add(p);
        }
        matchAll(quoteId, out, catalog);
        return out;
    }

    /** Which column holds what, recognised by its heading (as ESM's site upload does). */
    public static Map<String, String> columns(List<Object> rows) {
        Map<String, String> out = new Map<String, String>();
        if (rows.isEmpty()) return out;
        Map<String, List<String>> want = new Map<String, List<String>>{
            'name' => new List<String>{ 'site name', 'site', 'store', 'branch', 'location name', 'location', 'name', 'office' },
            'street' => new List<String>{ 'street', 'address line 1', 'address 1', 'address1', 'address', 'addr' },
            'city' => new List<String>{ 'city', 'town', 'locality' },
            'postcode' => new List<String>{ 'postcode', 'post code', 'postal code', 'zip', 'code postal', 'cp' },
            'group' => new List<String>{ 'group', 'site group', 'set-up', 'setup', 'set up', 'site type', 'type', 'category', 'region', 'department', 'segment', 'tier' },
            'service' => new List<String>{ 'service', 'requested service', 'what they need', 'what the site needs', 'needs', 'product', 'offer', 'package', 'bandwidth', 'connectivity', 'requirement', 'solution' } };
        Set<String> keys = EsmNx.mapOf(rows[0]).keySet();
        Set<String> used = new Set<String>();
        for (String role : new List<String>{ 'postcode', 'city', 'street', 'service', 'group', 'name' }) {
            for (String w : want.get(role)) {
                for (String k : keys) if (!used.contains(k) && k.trim().equalsIgnoreCase(w)) { out.put(role, k); used.add(k); break; }
                if (out.containsKey(role)) break;
                for (String k : keys) if (!used.contains(k) && k.toLowerCase().contains(w)) { out.put(role, k); used.add(k); break; }
                if (out.containsKey(role)) break;
            }
        }
        return out;
    }
    static String val(Map<String, Object> r, String k) { return k == null || r.get(k) == null ? null : String.valueOf(r.get(k)).trim(); }

    /** Location and offer matching with confidence and top-3 suggestions; nothing is written to the quote. */
    public static void matchAll(String quoteId, List<EsmNx_Plan_Row__c> rows, List<Map<String, Object>> catalog) {
        Map<String, vlocity_cmt__QuoteMember__c> byName = new Map<String, vlocity_cmt__QuoteMember__c>(), byAddr = new Map<String, vlocity_cmt__QuoteMember__c>();
        List<vlocity_cmt__QuoteMember__c> members = new List<vlocity_cmt__QuoteMember__c>();
        if (String.isNotBlank(quoteId)) {
            members = [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__PostalCode__c, vlocity_cmt__City__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__Address1__c
                       FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE LIMIT 10000];
            for (vlocity_cmt__QuoteMember__c m : members) {
                byName.put(norm(m.Name), m);
                if (m.vlocity_cmt__Title__c != null) byName.put(norm(m.vlocity_cmt__Title__c), m);
                if (m.vlocity_cmt__PostalCode__c != null) byAddr.put(norm(m.vlocity_cmt__PostalCode__c) + '|' + norm(EsmQuoteSetup.streetLine(m)), m);
            }
        }
        for (EsmNx_Plan_Row__c r : rows) matchOne(r, byName, byAddr, members, catalog);
    }
    public static void matchOne(EsmNx_Plan_Row__c r, Map<String, vlocity_cmt__QuoteMember__c> byName, Map<String, vlocity_cmt__QuoteMember__c> byAddr,
                                List<vlocity_cmt__QuoteMember__c> members, List<Map<String, Object>> catalog) {
        // location
        vlocity_cmt__QuoteMember__c hit = r.Site_Name__c == null ? null : byName.get(norm(r.Site_Name__c));
        if (hit == null && r.Postcode__c != null && r.Street__c != null) hit = byAddr.get(norm(r.Postcode__c) + '|' + norm(r.Street__c));
        List<String> missing = new List<String>();
        if (String.isBlank(r.Site_Name__c) && String.isBlank(r.Street__c)) missing.add('site name');
        if (String.isBlank(r.Street__c)) missing.add('street');
        if (String.isBlank(r.Postcode__c)) missing.add('postcode');
        if (String.isBlank(r.City__c)) missing.add('city');
        Boolean postcodeOk = String.isNotBlank(r.Postcode__c) && (UK_POSTCODE.matcher(r.Postcode__c.trim()).matches() || FR_BE_POSTCODE.matcher(r.Postcode__c.trim()).matches());
        List<Object> sugg = new List<Object>();
        if (hit != null) { r.Match_Status__c = 'Matched'; r.Location_Confidence__c = 100; r.Matched_Ref__c = hit.Id; r.Note__c = 'Already on the quote'; }
        else if (missing.isEmpty() && postcodeOk) { r.Match_Status__c = 'New site'; r.Location_Confidence__c = 92; r.Note__c = 'New site: address complete, ESM checks it on creation'; }
        else {
            r.Match_Status__c = 'Needs input'; r.Location_Confidence__c = missing.isEmpty() ? 60 : 35;
            r.Note__c = EsmNx.left(missing.isEmpty() ? 'The postcode "' + r.Postcode__c + '" does not look valid' : 'Missing: ' + String.join(missing, ', '), 255);
            // up to 3 sites already on the quote that look like it
            if (members != null && String.isNotBlank(r.Site_Name__c)) {
                List<Scored> sc = new List<Scored>();
                for (vlocity_cmt__QuoteMember__c m : members) { Decimal s = EsmNxA_Fleet.score(m.vlocity_cmt__Title__c == null ? m.Name : m.vlocity_cmt__Title__c, r.Site_Name__c); if (s > 0.3) sc.add(new Scored(s, m.Id, m.vlocity_cmt__Title__c == null ? m.Name : m.vlocity_cmt__Title__c)); }
                sc.sort();
                for (Integer i = 0; i < Math.min(3, sc.size()); i++) sugg.add(new Map<String, Object>{ 'label' => sc[i].label, 'value' => sc[i].ref, 'confidence' => (sc[i].score * 100).setScale(0) });
            }
        }
        r.Suggestions__c = sugg.isEmpty() ? null : JSON.serialize(sugg);
        // offer: exact first, then by meaning (tokens, units and synonyms), top 3 with confidence
        if (String.isNotBlank(r.Requested_Service__c) && catalog != null) {
            List<Scored> best = rankOffers(r.Requested_Service__c, catalog);
            // one or more root offers at a site: when the whole request is not one catalogue offer, each part is matched on its own
            List<String> parts = serviceParts(r.Requested_Service__c);
            if (parts.size() > 1 && (best.isEmpty() || best[0].score < 0.9)) {
                List<String> picked = new List<String>(); Decimal low = 1; Boolean all = true;
                for (String part : parts) {
                    List<Scored> pb = rankOffers(part, catalog);
                    Boolean clear = !pb.isEmpty() && pb[0].score >= 0.75 && (pb.size() == 1 || pb[0].score - pb[1].score >= 0.1);
                    if (!pb.isEmpty() && !picked.contains(pb[0].label)) { picked.add(pb[0].label); low = Math.min(low, pb[0].score); }
                    if (!clear) all = false;
                }
                if (picked.size() > 1) {
                    String combined = String.join(picked, OFFER_SEP);
                    r.Offer_Suggestions__c = JSON.serialize(new List<Object>{ new Map<String, Object>{ 'label' => combined, 'value' => combined, 'confidence' => (low * 100).setScale(0) } });
                    if (all) { r.Offer__c = combined; r.Offer_Confidence__c = (low * 100).setScale(0); }
                    else { r.Offer__c = null; r.Offer_Confidence__c = (low * 100).setScale(0); if (r.Match_Status__c != 'Needs input') { r.Match_Status__c = 'Needs input'; r.Note__c = 'Choose the offers for "' + r.Requested_Service__c.left(80) + '"'; } }
                    return;
                }
            }
            List<Object> os = new List<Object>();
            for (Integer i = 0; i < Math.min(3, best.size()); i++) os.add(new Map<String, Object>{ 'label' => best[i].label, 'value' => best[i].label, 'confidence' => (best[i].score * 100).setScale(0) });
            r.Offer_Suggestions__c = os.isEmpty() ? null : JSON.serialize(os);
            if (!best.isEmpty() && best[0].score >= 0.75 && (best.size() == 1 || best[0].score - best[1].score >= 0.1)) { r.Offer__c = best[0].label; r.Offer_Confidence__c = (best[0].score * 100).setScale(0); }
            else { r.Offer__c = null; r.Offer_Confidence__c = best.isEmpty() ? 0 : (best[0].score * 100).setScale(0); if (r.Match_Status__c != 'Needs input') { r.Match_Status__c = 'Needs input'; r.Note__c = 'Choose the offer for "' + r.Requested_Service__c.left(80) + '"'; } }
        }
    }
    public class Scored implements Comparable {
        public Decimal score; public String ref; public String label;
        public Scored(Decimal s, String r, String l) { score = s; ref = r; label = l; }
        public Integer compareTo(Object o) { Decimal x = ((Scored) o).score; return score == x ? 0 : (score > x ? -1 : 1); }
    }
    public static List<Scored> rankOffers(String words, List<Map<String, Object>> catalog) {
        List<Scored> out = new List<Scored>();
        Set<String> want = ptoks(words);
        Set<String> wantX = expand(want);
        for (Map<String, Object> p : catalog) {
            String name = String.valueOf(p.get('name'));
            if (name.equalsIgnoreCase(words.trim())) { out.add(new Scored(1, name, name)); continue; }
            Set<String> have = expand(ptoks(name + ' ' + (p.get('family') == null ? '' : String.valueOf(p.get('family')))));
            if (want.isEmpty()) continue;
            // each word asked for: found in the offer (exactly, as a synonym, or with a small typo)
            Integer hit = 0; for (String t : want) if (fuzzyIn(t, have) || (expand(new Set<String>{ t }).size() > 1 && overlaps(expand(new Set<String>{ t }), have))) hit++;
            // each word of the offer's name: asked for (an offer with words nobody asked for scores lower)
            Set<String> nameToks = ptoks(name);
            Integer nameHit = 0; for (String t : nameToks) if (fuzzyIn(t, wantX)) nameHit++;
            Decimal s = (0.6 * hit / want.size()) + (nameToks.isEmpty() ? 0 : 0.4 * nameHit / nameToks.size());
            if (s >= 0.25) out.add(new Scored(s.setScale(2), name, name));
        }
        out.sort();
        return out;
    }
    /** words of a service or offer name: abbreviations written out ("BI" = business internet, "Bus." = business), plurals singular */
    public static Set<String> ptoks(String s) {
        Set<String> out = new Set<String>();
        if (s == null) return out;
        Map<String, List<String>> abbr = new Map<String, List<String>>{ 'bi' => new List<String>{ 'business', 'internet' }, 'bus' => new List<String>{ 'business' },
            'btnet' => new List<String>{ 'bt', 'net' }, 'mgd' => new List<String>{ 'managed' }, 'ent' => new List<String>{ 'enterprise' }, 'bb' => new List<String>{ 'broadband' } };
        Set<String> stop = new Set<String>{ 'the', 'a', 'of', 'and', 'with', 'plan', 'service', 'line', 'leased' };
        String t0 = s.toLowerCase().replace('+', ' plus ').replaceAll('([0-9])\\s*(gbps|gb|g)\\b', '$1g');
        for (String t : t0.split('[^a-z0-9]+')) {
            if (t.length() == 0 || stop.contains(t)) continue;
            if (abbr.containsKey(t)) { out.addAll(abbr.get(t)); continue; }
            if (t.length() > 5 && t.endsWith('s') && !t.endsWith('ss')) t = t.removeEnd('s');
            out.add(t);
        }
        return out;
    }
    /** a word found among others exactly, or with a small typo ("essentail", "bussiness", "enhance"), never for short words */
    public static Boolean fuzzyIn(String t, Set<String> have) {
        if (have.contains(t)) return true;
        if (t.length() < 5) return false;
        for (String h : have) {
            if (h.length() < 5) continue;
            if (h.startsWith(t) || t.startsWith(h)) return true;
            if (Math.abs(h.length() - t.length()) <= 2 && t.getLevenshteinDistance(h) <= (t.length() >= 8 ? 2 : 1)) return true;
        }
        return false;
    }
    static Boolean overlaps(Set<String> a, Set<String> b) { for (String x : a) if (b.contains(x)) return true; return false; }
    static Set<String> expand(Set<String> ts) {
        Map<String, List<String>> syn = new Map<String, List<String>>{ '1g' => new List<String>{ '1gbps', '1000', '1gb', 'gigabit' }, '1gbps' => new List<String>{ '1g', '1000' }, 'gigabit' => new List<String>{ '1g' },
            'internet' => new List<String>{ 'broadband', 'net' }, 'broadband' => new List<String>{ 'internet' }, 'resilient' => new List<String>{ 'resilience', 'dual' }, 'dual' => new List<String>{ 'resilience' },
            'ethernet' => new List<String>{ 'net' }, 'voice' => new List<String>{ 'phone', 'telephony' }, 'phone' => new List<String>{ 'voice' }, 'wifi' => new List<String>{ 'wireless' } };
        Set<String> out = new Set<String>(ts);
        for (String t : ts) if (syn.containsKey(t)) out.addAll(syn.get(t));
        return out;
    }
    static String norm(String s) { return s == null ? '' : s.toLowerCase().replaceAll('[^a-z0-9]', ''); }

    /* ================================================================== the Review Plan */
    public static Map<String, Object> rows(Map<String, String> p) {
        Id taskId = (Id) p.get('taskId');
        Integer size = p.get('size') == null ? EsmNx.settings().pageSize : Integer.valueOf(p.get('size'));
        Integer page = p.get('page') == null ? 1 : Integer.valueOf(p.get('page'));
        String whereSql = ' WHERE Task__c = :taskId';
        String status = p.get('status'), grp = p.get('group'), city = p.get('city'), search = p.get('search'), decision = p.get('decision'), issue = p.get('issue');
        Decimal minConf = p.get('maxConfidence') == null ? null : Decimal.valueOf(p.get('maxConfidence'));
        if (String.isNotBlank(status)) whereSql += ' AND Match_Status__c = :status';
        if (String.isNotBlank(decision)) whereSql += ' AND Decision__c = :decision';
        if (issue == 'any') whereSql += ' AND Issue__c != null AND Issue__c != \'Duplicate row\'';
        else if (String.isNotBlank(issue)) whereSql += ' AND Issue__c = :issue';
        if (String.isNotBlank(grp)) whereSql += ' AND Group__c = :grp';
        if (String.isNotBlank(city)) whereSql += ' AND City__c = :city';
        if (minConf != null) whereSql += ' AND (Location_Confidence__c <= :minConf OR Offer_Confidence__c <= :minConf)';
        String likeStr = String.isBlank(search) ? null : '%' + search + '%';
        if (likeStr != null) whereSql += ' AND (Site_Name__c LIKE :likeStr OR Street__c LIKE :likeStr OR City__c LIKE :likeStr OR Postcode__c LIKE :likeStr OR Offer__c LIKE :likeStr OR Requested_Service__c LIKE :likeStr)';
        Map<String, Object> binds = new Map<String, Object>{ 'taskId' => taskId, 'status' => status, 'grp' => grp, 'city' => city, 'likeStr' => likeStr, 'minConf' => minConf, 'decision' => decision, 'issue' => issue,
            'lim' => size, 'off' => (page - 1) * size };
        Integer total = Database.countQueryWithBinds('SELECT COUNT() FROM EsmNx_Plan_Row__c' + whereSql, binds, AccessLevel.USER_MODE);
        // bulk decisions only need the row, its status and decision: no long text fields (with them and OFFSET the platform returns at most 250 rows)
        if (p.get('idsOnly') == '1') {
            List<Object> slim = new List<Object>();
            for (EsmNx_Plan_Row__c r : (List<EsmNx_Plan_Row__c>) Database.queryWithBinds('SELECT Id, Match_Status__c, Decision__c FROM EsmNx_Plan_Row__c' + whereSql + ' ORDER BY Row_No__c LIMIT 10000', binds, AccessLevel.USER_MODE))
                slim.add(new Map<String, Object>{ 'id' => r.Id, 'status' => r.Match_Status__c, 'decision' => r.Decision__c });
            return new Map<String, Object>{ 'rows' => slim, 'total' => total };
        }
        // exceptions first: needs input, then lowest confidence
        List<EsmNx_Plan_Row__c> rs = Database.queryWithBinds('SELECT Id, Row_No__c, Site_Name__c, Street__c, City__c, Postcode__c, Group__c, Requested_Service__c, Match_Status__c, Location_Confidence__c, Suggestions__c, Offer__c, Offer_Confidence__c, Offer_Suggestions__c, Decision__c, Note__c, Created_Record_Id__c, Issue__c, Fix__c, Fix_Label__c, Fix_Confidence__c FROM EsmNx_Plan_Row__c'
            + whereSql + ' ORDER BY Match_Status__c ASC NULLS FIRST, Fix_Confidence__c ASC NULLS FIRST, Location_Confidence__c ASC NULLS FIRST, Row_No__c ASC LIMIT :lim' + (page > 1 ? ' OFFSET :off' : ''), binds, AccessLevel.USER_MODE);
        List<Object> out = new List<Object>();
        for (EsmNx_Plan_Row__c r : rs) out.add(view(r));
        return new Map<String, Object>{ 'rows' => out, 'total' => total, 'page' => page, 'size' => size, 'summary' => summary(taskId), 'task' => EsmNx_Coordinator.status(taskId) };
    }
    static Map<String, Object> view(EsmNx_Plan_Row__c r) {
        return new Map<String, Object>{ 'id' => r.Id, 'row' => r.Row_No__c, 'site' => r.Site_Name__c, 'street' => r.Street__c, 'city' => r.City__c, 'postcode' => r.Postcode__c,
            'group' => r.Group__c, 'requested' => r.Requested_Service__c, 'status' => r.Match_Status__c, 'locationConfidence' => r.Location_Confidence__c,
            'suggestions' => r.Suggestions__c == null ? new List<Object>() : JSON.deserializeUntyped(r.Suggestions__c), 'offer' => r.Offer__c, 'offerConfidence' => r.Offer_Confidence__c,
            'offerSuggestions' => r.Offer_Suggestions__c == null ? new List<Object>() : JSON.deserializeUntyped(r.Offer_Suggestions__c), 'decision' => r.Decision__c, 'note' => r.Note__c,
            'created' => r.Created_Record_Id__c != null, 'issue' => r.Issue__c, 'fixLabel' => r.Fix_Label__c, 'fixConfidence' => r.Fix_Confidence__c,
            'fix' => r.Fix__c == null ? null : JSON.deserializeUntyped(r.Fix__c) };
    }
    /** The sticky summary: rows read, matched, new, need input, rejected, created; and the offers per group. */
    public static Map<String, Object> summary(Id taskId) {
        Map<String, Integer> byStatus = new Map<String, Integer>(), byDecision = new Map<String, Integer>();
        Integer total = 0;
        for (AggregateResult ar : [SELECT Match_Status__c s, Decision__c d, COUNT(Id) c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId WITH USER_MODE GROUP BY Match_Status__c, Decision__c]) {
            Integer c = (Integer) ar.get('c'); total += c;
            String s = (String) ar.get('s'), d = (String) ar.get('d');
            byStatus.put(s, (byStatus.containsKey(s) ? byStatus.get(s) : 0) + c);
            byDecision.put(d, (byDecision.containsKey(d) ? byDecision.get(d) : 0) + c);
        }
        List<Object> groups = new List<Object>();
        for (AggregateResult ar : [SELECT Group__c g, Offer__c o, COUNT(Id) c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Decision__c != 'Rejected' WITH USER_MODE GROUP BY Group__c, Offer__c ORDER BY COUNT(Id) DESC LIMIT 50])
            groups.add(new Map<String, Object>{ 'group' => ar.get('g') == null ? 'No group' : ar.get('g'), 'offer' => ar.get('o'), 'sites' => ar.get('c') });
        List<String> cities = new List<String>();
        for (AggregateResult ar : [SELECT City__c c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND City__c != null WITH USER_MODE GROUP BY City__c ORDER BY City__c LIMIT 200]) cities.add((String) ar.get('c'));
        return new Map<String, Object>{ 'extracted' => total, 'matched' => nz(byStatus.get('Matched')), 'newSites' => nz(byStatus.get('New site')), 'needsInput' => nz(byStatus.get('Needs input')),
            'duplicates' => nz(byStatus.get('Duplicate')), 'created' => nz(byStatus.get('Created')), 'rejected' => nz(byDecision.get('Rejected')), 'accepted' => nz(byDecision.get('Accepted')) + nz(byDecision.get('Edited')),
            'pending' => nz(byDecision.get('Pending')), 'groups' => groups, 'cities' => cities, 'issues' => EsmNx_PlanIssues.summary(taskId), 'document' => EsmNx_PlanIssues.docCheck(taskId) };
    }
    static Integer nz(Integer i) { return i == null ? 0 : i; }

    /** The seller's edits: decision, site fields, offer, group. Edited rows are matched again (only those). */
    public static Map<String, Object> updateRows(Map<String, Object> b) {
        Id taskId = (Id) EsmNx.str(b.get('taskId'));
        List<EsmNx_Plan_Row__c> ups = new List<EsmNx_Plan_Row__c>();
        Set<Id> rematch = new Set<Id>();
        for (Object o : EsmNx.listOf(b.get('rows'))) {
            Map<String, Object> m = (Map<String, Object>) o;
            EsmNx_Plan_Row__c r = new EsmNx_Plan_Row__c(Id = (Id) String.valueOf(m.get('id')));
            Boolean edited = false;
            for (String k : new List<String>{ 'site', 'street', 'city', 'postcode', 'group', 'offer', 'requested' }) if (m.containsKey(k)) {
                String v = EsmNx.str(m.get(k));
                if (k == 'site') r.Site_Name__c = v; if (k == 'street') r.Street__c = v; if (k == 'city') r.City__c = v; if (k == 'postcode') r.Postcode__c = v;
                if (k == 'group') r.Group__c = v; if (k == 'requested') r.Requested_Service__c = v;
                if (k == 'offer') { r.Offer__c = v; r.Offer_Confidence__c = v == null ? null : 100; }
                if (k != 'group' && k != 'offer') edited = true;
            }
            if (m.containsKey('useSite')) { r.Match_Status__c = 'Matched'; r.Matched_Ref__c = EsmNx.str(m.get('useSite')); r.Location_Confidence__c = 100; r.Note__c = 'Matched to a site on the quote'; }
            if (m.containsKey('decision')) r.Decision__c = String.valueOf(m.get('decision'));
            else if (edited || m.containsKey('offer') || m.containsKey('group')) r.Decision__c = 'Edited';
            ups.add(r);
            if (edited) rematch.add(r.Id);
        }
        update as user ups;
        if (!rematch.isEmpty()) rematchRows(taskId, rematch);
        // the edited rows are examined again: an issue the seller fixed by hand disappears, a new one shows
        Set<Id> touched = new Set<Id>();
        for (EsmNx_Plan_Row__c u : ups) touched.add(u.Id);
        EsmNx_PlanIssues.detect(taskId, touched);
        bump(taskId);
        return new Map<String, Object>{ 'summary' => summary(taskId), 'updated' => ups.size() };
    }
    public static Map<String, Object> addRow(Map<String, Object> b) {
        Id taskId = (Id) EsmNx.str(b.get('taskId'));
        AggregateResult ar = [SELECT MAX(Row_No__c) m FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId WITH USER_MODE];
        EsmNx_Plan_Row__c r = new EsmNx_Plan_Row__c(Task__c = taskId, Row_No__c = (ar.get('m') == null ? 0 : (Decimal) ar.get('m')) + 1, Decision__c = 'Edited',
            Site_Name__c = EsmNx.str(b.get('site')), Street__c = EsmNx.str(b.get('street')), City__c = EsmNx.str(b.get('city')), Postcode__c = EsmNx.str(b.get('postcode')),
            Group__c = EsmNx.str(b.get('group')), Requested_Service__c = EsmNx.str(b.get('requested')), Offer__c = EsmNx.str(b.get('offer')), Raw__c = 'Added by the seller');
        EsmNx_Task__c t = [SELECT Quote__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        matchAll(t.Quote__c, new List<EsmNx_Plan_Row__c>{ r }, catalog(t.Quote__c));
        if (String.isNotBlank(EsmNx.str(b.get('offer')))) { r.Offer__c = EsmNx.str(b.get('offer')); r.Offer_Confidence__c = 100; }
        insert as user r;
        bump(taskId);
        return new Map<String, Object>{ 'row' => view(r), 'summary' => summary(taskId) };
    }
    /** Bulk accept (or reject) every row that matches the current filter. Rows that still need input are never accepted. */
    public static Map<String, Object> decideAll(Map<String, Object> b) {
        Map<String, String> p = new Map<String, String>();
        for (String k : b.keySet()) if (b.get(k) != null) p.put(k, String.valueOf(b.get(k)));
        String decision = p.get('decision') == 'Rejected' ? 'Rejected' : 'Accepted';
        p.remove('decision');   // the decision to make is not a filter: the filter is the one on screen
        if (p.get('filterDecision') != null) p.put('decision', p.get('filterDecision'));
        p.put('size', '10000'); p.put('page', '1'); p.put('idsOnly', '1');
        Map<String, Object> r = rows(p);
        List<EsmNx_Plan_Row__c> ups = new List<EsmNx_Plan_Row__c>();
        Integer held = 0;
        for (Object o : (List<Object>) r.get('rows')) {
            Map<String, Object> v = (Map<String, Object>) o;
            if (decision == 'Accepted' && (v.get('status') == 'Needs input' || v.get('status') == 'Duplicate')) { held++; continue; }
            if (v.get('decision') == 'Edited' && decision == 'Accepted') continue;
            ups.add(new EsmNx_Plan_Row__c(Id = (Id) String.valueOf(v.get('id')), Decision__c = decision));
        }
        update as user ups;
        bump((Id) p.get('taskId'));
        return new Map<String, Object>{ 'decided' => ups.size(), 'heldBack' => held, 'summary' => summary((Id) p.get('taskId')) };
    }
    public static Map<String, Object> rematch(Map<String, Object> b) {
        Id taskId = (Id) EsmNx.str(b.get('taskId'));
        Set<Id> ids = new Set<Id>();
        for (Object o : EsmNx.listOf(b.get('rowIds'))) ids.add((Id) String.valueOf(o));
        rematchRows(taskId, ids);
        return new Map<String, Object>{ 'summary' => summary(taskId) };
    }
    public static void rematchRows(Id taskId, Set<Id> ids) {
        EsmNx_Task__c t = [SELECT Quote__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        List<EsmNx_Plan_Row__c> rs = [SELECT Id, Site_Name__c, Street__c, City__c, Postcode__c, Requested_Service__c, Offer__c, Group__c FROM EsmNx_Plan_Row__c WHERE Id IN :ids WITH USER_MODE];
        Map<Id, String> chosen = new Map<Id, String>();
        for (EsmNx_Plan_Row__c r : rs) chosen.put(r.Id, r.Offer__c);
        matchAll(t.Quote__c, rs, catalog(t.Quote__c));
        for (EsmNx_Plan_Row__c r : rs) if (chosen.get(r.Id) != null) { r.Offer__c = chosen.get(r.Id); r.Offer_Confidence__c = 100; }
        update as user rs;
    }
    public static void bump(Id taskId) {
        EsmNx_Task__c t = [SELECT Context_Revision__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        update as user new EsmNx_Task__c(Id = taskId, Context_Revision__c = (t.Context_Revision__c == null ? 1 : t.Context_Revision__c) + 1);
    }
    public static List<Map<String, Object>> catalog(String quoteId) {
        List<Map<String, Object>> out = new List<Map<String, Object>>();
        try { for (Object o : (List<Object>) EsmCartApi.getCatalog(String.isBlank(quoteId) ? null : quoteId, null).get('products')) out.add((Map<String, Object>) o); }
        catch (Exception e) {
            for (Product2 p : [SELECT Name, Family, ProductCode FROM Product2 WHERE IsActive = true AND vlocity_cmt__SpecificationType__c = 'Offer' WITH USER_MODE LIMIT 500])
                out.add(new Map<String, Object>{ 'name' => p.Name, 'family' => p.Family, 'code' => p.ProductCode });
        }
        return out;
    }

    /* ================================================================== apply the approved version */
    public static Map<String, Object> apply(Map<String, Object> b) {
        Id taskId = (Id) EsmNx.str(b.get('taskId'));
        EsmNx_Task__c t = [SELECT Id, Quote__c, Title__c, Brief__c, Context_Revision__c, Status__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        Integer version = b.get('version') == null ? null : Integer.valueOf(String.valueOf(b.get('version')));
        if (version != null && t.Context_Revision__c != null && version != t.Context_Revision__c.intValue())
            throw new EsmNx.NxException('The plan changed since you reviewed it (version ' + version + ' vs ' + t.Context_Revision__c.intValue() + '). Review it again before applying.');
        Map<String, Object> doc = EsmNx.mapOf(EsmNx.parse(t.Brief__c).get('doc'));
        String quoteId = t.Quote__c, customer = EsmNx.str(b.get('customer')) != null ? EsmNx.str(b.get('customer')) : EsmNx.str(doc.get('customer'));
        List<EsmNx_Plan_Row__c> rs = [SELECT Id, Site_Name__c, Street__c, City__c, Postcode__c, Group__c, Offer__c, Match_Status__c, Matched_Ref__c, Row_No__c, Decision__c
                                      FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Decision__c IN ('Accepted', 'Edited') AND Match_Status__c IN ('Matched', 'New site') WITH USER_MODE ORDER BY Row_No__c LIMIT 5000];
        if (rs.isEmpty()) throw new EsmNx.NxException('Accept at least one row that is ready (matched or a new site) before applying the plan.');

        EsmNx_Coordinator.Process p = new EsmNx_Coordinator.Process();
        p.kind = 'DocumentPlan'; p.quoteId = quoteId; p.customer = customer; p.doc = EsmNx.str(doc.get('fileName'));
        p.approvedVersion = t.Context_Revision__c == null ? 1 : t.Context_Revision__c.intValue();
        if (String.isBlank(quoteId)) {
            if (String.isBlank(customer)) throw new EsmNx.NxException('Which customer is this for? The document does not say.');
            p.steps.add(step('Start_Deal', new Map<String, Object>{ 'customer' => customer, 'quoteName' => customer + ' – ' + (p.doc == null ? 'from document' : p.doc.substringBeforeLast('.')), 'document' => p.doc }, 'Create the quote for ' + customer, true));
        }
        // new sites, one step per group (at most 400 a step)
        Map<String, List<Object>> newByGroup = new Map<String, List<Object>>();
        Map<String, Set<String>> offerSites = new Map<String, Set<String>>();   // offer|group -> site names (matched sites by name)
        for (EsmNx_Plan_Row__c r : rs) {
            String g = String.isBlank(r.Group__c) ? (String.isBlank(r.Offer__c) ? 'From ' + (p.doc == null ? 'the document' : p.doc.substringBeforeLast('.')) : String.join(offersOf(r.Offer__c), ' + ').left(100) + ' sites') : r.Group__c;
            if (r.Match_Status__c == 'New site') {
                if (!newByGroup.containsKey(g)) newByGroup.put(g, new List<Object>());
                newByGroup.get(g).add(new Map<String, Object>{ 'site' => r.Site_Name__c, 'street' => r.Street__c, 'city' => r.City__c, 'postcode' => r.Postcode__c, 'source' => 'Row ' + r.Row_No__c });
            }
            for (String offer : offersOf(r.Offer__c)) {   // one or more root offers per site
                String k = offer + '||' + (r.Match_Status__c == 'New site' ? 'G:' + g : 'S');
                if (!offerSites.containsKey(k)) offerSites.put(k, new Set<String>());
                offerSites.get(k).add(r.Match_Status__c == 'New site' ? 'plan:' + taskId + ':' + g.left(120) : r.Site_Name__c);   // new sites: only this plan's sites of the group
            }
        }
        // each row keeps the group it is created in; the steps refer to the plan's rows (plan, group, position), not copies of them,
        // so a 5,000-site plan stays small; the rows are read from the plan when ESM prepares each step
        List<EsmNx_Plan_Row__c> stamp = new List<EsmNx_Plan_Row__c>();
        for (EsmNx_Plan_Row__c r : rs) if (r.Match_Status__c == 'New site') {
            String g = String.isBlank(r.Group__c) ? (String.isBlank(r.Offer__c) ? 'From ' + (p.doc == null ? 'the document' : p.doc.substringBeforeLast('.')) : String.join(offersOf(r.Offer__c), ' + ').left(100) + ' sites') : r.Group__c;
            if (r.Group__c != g) stamp.add(new EsmNx_Plan_Row__c(Id = r.Id, Group__c = g.left(120)));
        }
        if (!stamp.isEmpty()) update as user stamp;
        for (String g : newByGroup.keySet()) {
            Integer n = newByGroup.get(g).size();
            for (Integer i = 0; i < n; i += SITES_PER_STEP) {
                Integer cnt = Math.min(SITES_PER_STEP, n - i);
                // the sites are created without an ESM quote group (in ESM a quote group shares one line for all its members)
                p.steps.add(step('Add_Sites', new Map<String, Object>{ 'planTask' => String.valueOf(taskId), 'planGroup' => g.left(120), 'planOffset' => i, 'planLimit' => cnt, 'skipIncomplete' => true },
                    cnt + ' new sites for ' + g, true));
            }
            // then they get their site group: a label on each site (Site Group), each site keeping its own lines and price
            p.steps.add(step('Move_Sites_To_Group', new Map<String, Object>{ 'sites' => 'plan:' + taskId + ':' + g.left(120), 'group' => g.left(120) }, n + ' sites in site group ' + g, true));
        }
        List<String> distanceRefs = new List<String>();
        for (String k : offerSites.keySet()) {
            String offer = k.substringBefore('||');
            List<String> whereList = new List<String>(offerSites.get(k));
            String sites = String.join(whereList, ', ');
            String shownWhere = sites.replaceAll('plan:[A-Za-z0-9]+:', '');
            // every site gets its own line (never one line for a whole group), so each site can be priced on its own, e.g. by distance
            p.steps.add(step('Add_Offer_Each_Site', new Map<String, Object>{ 'offer' => offer, 'sites' => sites, 'lines' => 'per site' }, offer + ' on each site of ' + shownWhere.left(80), true));
            if (distancePriced(offer)) for (String w : whereList) if (!distanceRefs.contains(w)) distanceRefs.add(w);
        }
        // network offers are priced per site by distance to the exchange: a step per group of new sites (matched sites together)
        List<String> named = new List<String>();
        for (String w : distanceRefs) {
            if (w.startsWith('plan:')) p.steps.add(step('Check_Site_Distance', new Map<String, Object>{ 'sites' => w }, 'Distance pricing for ' + w.replaceAll('plan:[A-Za-z0-9]+:', ''), true));
            else named.add(w);
        }
        if (!named.isEmpty()) p.steps.add(step('Check_Site_Distance', new Map<String, Object>{ 'sites' => String.join(named, ', ') }, 'Distance pricing for ' + String.join(named, ', ').left(80), true));
        // the seller approves this exact version (recorded), then ESM creates everything in fixed order
        EsmNx_Interaction_Card__c c = EsmNx.card(t.Id, null, quoteId, 'Plan_Approval', 'Apply plan v' + p.approvedVersion + ': ' + rs.size() + ' rows, ' + p.steps.size() + ' steps',
            new Map<String, Object>{ 'rows' => rs.size(), 'steps' => p.steps.size(), 'version' => p.approvedVersion }, UserInfo.getUserId(), 'App');
        update as user new EsmNx_Interaction_Card__c(Id = c.Id, Status__c = 'Decided', Decision__c = 'Approved', Decided_At__c = System.now(), Version__c = p.approvedVersion);
        EsmNx.turn(t.Id, 'approve', 'apply plan', 'Plan_Apply', 'passed', 'PLAN_APPROVED', new Map<String, Object>{ 'version' => p.approvedVersion, 'steps' => p.steps.size() });
        return EsmNx_Coordinator.run(t, p);
    }
    /** Offers whose network access is priced by distance (BT Net). */
    public static Boolean distancePriced(String offer) { return EsmNx_Sites.isDistancePriced(offer); }   // from the catalogue structure
    /** A step that refers to the plan's rows gets them now (accepted new sites of that group, in row order, from the offset). */
    public static Map<String, Object> resolve(Map<String, Object> inputs) {
        if (inputs == null || inputs.get('planTask') == null) return inputs;
        Map<String, Object> out = new Map<String, Object>(inputs);
        Id taskId = (Id) String.valueOf(inputs.get('planTask'));
        String g = String.valueOf(inputs.get('planGroup'));
        Integer off = Integer.valueOf(String.valueOf(inputs.get('planOffset'))), lim = Integer.valueOf(String.valueOf(inputs.get('planLimit')));
        List<Object> rowsOut = new List<Object>();
        Integer i = 0;
        for (EsmNx_Plan_Row__c r : [SELECT Site_Name__c, Street__c, City__c, Postcode__c, Row_No__c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Group__c = :g
                                    AND Match_Status__c = 'New site' AND Decision__c IN ('Accepted', 'Edited') WITH USER_MODE ORDER BY Row_No__c LIMIT 10000]) {
            if (i >= off && i < off + lim) rowsOut.add(new Map<String, Object>{ 'site' => r.Site_Name__c, 'street' => r.Street__c, 'city' => r.City__c, 'postcode' => r.Postcode__c, 'source' => 'Row ' + r.Row_No__c });
            i++;
        }
        for (String k : new List<String>{ 'planTask', 'planGroup', 'planOffset', 'planLimit' }) out.remove(k);
        out.put('rows', rowsOut);
        return out;
    }
    static EsmNx_Coordinator.Step step(String cap, Map<String, Object> inputs, String label, Boolean auto) {
        EsmNx_Coordinator.Step s = new EsmNx_Coordinator.Step();
        s.capability = cap; s.setInputs(inputs); s.label = label; s.auto = auto;
        return s;
    }
    /** After the plan was applied: accepted rows are marked Created (with what was created). */
    public static void markCreated(Id taskId) {
        List<EsmNx_Plan_Row__c> rs = [SELECT Id FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Decision__c IN ('Accepted', 'Edited') AND Match_Status__c IN ('Matched', 'New site') WITH USER_MODE LIMIT 5000];
        for (EsmNx_Plan_Row__c r : rs) r.Match_Status__c = 'Created';
        update as user rs;
    }
}
