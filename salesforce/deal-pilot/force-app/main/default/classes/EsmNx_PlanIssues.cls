/**
 * Site list correction (ES-2.3 / 2.4 at scale): the Quote Planning Agent points out which rows of a customer's site list have an issue,
 * what the issue is, and a suggested fix with its confidence; the seller applies one fix or all suggested fixes of a kind in one go.
 *
 *   detect(taskId, only)  -> issue type, reason, suggested fix (fields) and confidence for each row; clean rows pass untouched
 *   applyFix(body)        -> applies the suggested fix to the chosen rows (or to every row with that issue), matches them again
 *
 * The town of a postcode is learnt from the document itself (the town most rows give for the same postcode district) and, when the
 * document does not say, from the postcode area. Nothing is guessed when there is nothing to go on: a missing postcode or street is
 * left for the customer. Nothing is written to the quote here.
 */
public with sharing class EsmNx_PlanIssues {

    public static final String STREET_MISSING = 'Street missing', POSTCODE_MISSING = 'Postcode missing', POSTCODE_INVALID = 'Postcode invalid',
        POSTCODE_FORMAT = 'Postcode badly formatted', TOWN_MISSING = 'Town missing', TOWN_MISMATCH = 'Town does not match postcode',
        SERVICE_UNCLEAR = 'Service unclear', SERVICE_UNKNOWN = 'Service not in catalogue', DUPLICATE = 'Duplicate row', NO_SERVICE = 'No service asked for', NOT_SITE_REQUEST = 'Not a site request';
    /** the order issues are shown in: what needs the customer first, then what the agent can fix */
    public static final List<String> ORDER = new List<String>{ NOT_SITE_REQUEST, STREET_MISSING, POSTCODE_MISSING, POSTCODE_INVALID, SERVICE_UNKNOWN, TOWN_MISMATCH, TOWN_MISSING,
        SERVICE_UNCLEAR, POSTCODE_FORMAT, NO_SERVICE, DUPLICATE };

    static final Pattern UK_STRICT = Pattern.compile('^[A-Z]{1,2}[0-9][A-Z0-9]? [0-9][A-Z]{2}$');
    static final Pattern NUMERIC = Pattern.compile('^[0-9]{4,5}$');
    /** postcode area -> town, used when the document itself does not say */
    @TestVisible static final Map<String, String> AREA = new Map<String, String>{
        'LS' => 'Leeds', 'BD' => 'Bradford', 'M' => 'Manchester', 'B' => 'Birmingham', 'S' => 'Sheffield', 'HU' => 'Hull', 'YO' => 'York', 'NE' => 'Newcastle',
        'L' => 'Liverpool', 'EC' => 'London', 'WC' => 'London', 'W' => 'London', 'SE' => 'London', 'SW' => 'London', 'N' => 'London', 'NW' => 'London', 'E' => 'London',
        'G' => 'Glasgow', 'EH' => 'Edinburgh', 'CF' => 'Cardiff', 'BS' => 'Bristol', 'NG' => 'Nottingham', 'LE' => 'Leicester', 'WF' => 'Wakefield', 'HG' => 'Harrogate',
        'DN' => 'Doncaster', 'HX' => 'Halifax', 'HD' => 'Huddersfield', 'OL' => 'Oldham', 'BL' => 'Bolton', 'WA' => 'Warrington', 'CV' => 'Coventry', 'OX' => 'Oxford',
        'CB' => 'Cambridge', 'RG' => 'Reading', 'MK' => 'Milton Keynes', 'SO' => 'Southampton', 'PO' => 'Portsmouth', 'BN' => 'Brighton', 'EX' => 'Exeter',
        'PL' => 'Plymouth', 'AB' => 'Aberdeen', 'DD' => 'Dundee', 'BT' => 'Belfast', 'CH' => 'Chester', 'ST' => 'Stoke-on-Trent', 'DE' => 'Derby', 'NR' => 'Norwich',
        'IP' => 'Ipswich', 'SN' => 'Swindon', 'GL' => 'Gloucester', 'TS' => 'Middlesbrough', 'SR' => 'Sunderland', 'DH' => 'Durham', 'PR' => 'Preston', 'SK' => 'Stockport',
        'WV' => 'Wolverhampton', 'WS' => 'Walsall', 'DY' => 'Dudley' };

    /* ------------------------------------------------------------------ postcode helpers */
    /** "ls14ab", "LS1  4AB" -> "LS1 4AB"; null when it cannot be a postcode. Numeric (FR/BE) postcodes are kept as they are. */
    public static String normPostcode(String raw) {
        if (String.isBlank(raw)) return null;
        String t = raw.trim();
        if (NUMERIC.matcher(t).matches()) return t;
        String u = t.toUpperCase().replaceAll('\\s+', ' ');
        // written with a space: it must already be right apart from capitals and extra spaces (never moved into another postcode)
        if (u.contains(' ')) return UK_STRICT.matcher(u).matches() ? u : null;
        if (u.length() < 5 || u.length() > 7) return null;
        String n = u.left(u.length() - 3) + ' ' + u.right(3);
        return UK_STRICT.matcher(n).matches() ? n : null;
    }
    public static String district(String pc) { return pc == null || !pc.contains(' ') ? pc : pc.substringBefore(' '); }
    public static String area(String pc) {
        if (pc == null) return null;
        Matcher m = Pattern.compile('^([A-Z]+)').matcher(pc);
        return m.find() ? m.group(1) : null;
    }
    static String key(String s) { return s == null ? '' : s.trim().toLowerCase(); }
    static String title(String s) {
        if (String.isBlank(s)) return s;
        List<String> out = new List<String>();
        for (String w : s.trim().toLowerCase().split('\\s+')) out.add(w.length() == 0 ? w : w.left(1).toUpperCase() + w.substring(1));
        return String.join(out, ' ');
    }
    /** whitespace collapsed; a town written in capitals ("LEEDS") reads as "Leeds" (formatting is not an issue) */
    public static String clean(String s) { return s == null ? null : s.replaceAll('\\s+', ' ').trim(); }
    public static String cleanTown(String s) { String c = clean(s); return c != null && c.length() > 2 && c.equals(c.toUpperCase()) && !c.equals(c.toLowerCase()) ? title(c) : c; }

    /* ------------------------------------------------------------------ document-level check */
    /** words a request for connectivity or telecom services uses (English, French, Dutch) */
    static final List<String> TELECOM = new List<String>{ 'internet', 'broadband', 'fibre', 'fiber', 'connectivity', 'leased line', 'ethernet', 'bt net', 'mpls', 'sd-wan', 'sdwan', 'wan',
        'mobile', 'sim', 'voip', 'phone', 'telephon', 'network', 'router', 'wifi', 'wi-fi', 'bandwidth', 'mbps', 'gbps', 'quote', 'quotation', 'rfp', 'tender', 'site', 'connexion',
        'réseau', 'reseau', 'devis', 'offerte', 'verbinding', 'netwerk', 'glasvezel', 'abonnement', 'contract', 'circuit', 'access', 'lte', '4g', '5g' };
    /** How many connectivity / telecom words a document uses (0 = nothing about connectivity at all). */
    public static Integer telecomWords(String text) {
        if (String.isBlank(text)) return 0;
        String t = ' ' + text.toLowerCase().replaceAll('[^a-z0-9éèà\\-]+', ' ') + ' ';
        Integer n = 0;
        for (String w : TELECOM) if (t.contains(' ' + w) ) n++;
        return n;
    }
    /**
     * A document that does not look like a request for sites: prose with no connectivity or service vocabulary and no row asking for a
     * service (a cafe menu, an invoice, a CV). Structured site lists without a service column are not flagged (sites can be added first).
     */
    public static Boolean notSiteRequest(String text, Integer rows, Integer rowsAskingService) {
        if (String.isBlank(text)) return false;
        return rowsAskingService == 0 && telecomWords(text) <= 1;
    }
    /** the plan's document facts, read once per transaction */
    static Map<Id, Map<String, Object>> docCache = new Map<Id, Map<String, Object>>();
    static Map<String, Object> docOf(Id taskId) {
        if (!docCache.containsKey(taskId)) {
            List<EsmNx_Task__c> ts = [SELECT Brief__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
            docCache.put(taskId, ts.isEmpty() ? new Map<String, Object>() : EsmNx.mapOf(EsmNx.parse(ts[0].Brief__c).get('doc')));
        }
        return docCache.get(taskId);
    }
    static Boolean flagged(Id taskId) {
        Map<String, Object> doc = docOf(taskId);
        return doc.get('notSiteRequest') == true && doc.get('confirmedSiteRequest') != true;
    }
    /** Marks (or clears) the document-level flag; the seller confirms "It is a site request" to clear it. */
    public static void setFlag(Id taskId, String key, Boolean value) {
        EsmNx_Task__c t = [SELECT Brief__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        Map<String, Object> b = EsmNx.parse(t.Brief__c); Map<String, Object> doc = EsmNx.mapOf(b.get('doc')); doc.put(key, value); b.put('doc', doc);
        update as user new EsmNx_Task__c(Id = taskId, Brief__c = JSON.serialize(b));
        docCache.remove(taskId);
    }
    public static Map<String, Object> confirmSiteRequest(Map<String, Object> b) {
        Id taskId = (Id) EsmNx.str(b.get('taskId'));
        setFlag(taskId, 'confirmedSiteRequest', true);
        detect(taskId, null);
        EsmNx_Planning.bump(taskId);
        return new Map<String, Object>{ 'summary' => EsmNx_Planning.summary(taskId) };
    }
    public static Map<String, Object> docCheck(Id taskId) {
        Boolean flaggedNow = flagged(taskId);
        return flaggedNow ? new Map<String, Object>{ 'notSiteRequest' => true, 'why' => 'It does not mention connectivity or any service, and no row asks for one.' } : null;
    }

    /* ------------------------------------------------------------------ detection */
    public class Expect { public String town; public Integer confidence; public String why; /** only the postcode area's main town (an area holds many towns) */ public Boolean broad = false; }

    /** The town the document gives for each postcode district (only when most rows agree), learnt from rows whose postcode is valid. */
    public static Map<String, Expect> learn(List<EsmNx_Plan_Row__c> rows) {
        Map<String, Map<String, Integer>> votes = new Map<String, Map<String, Integer>>();
        Map<String, String> label = new Map<String, String>();
        for (EsmNx_Plan_Row__c r : rows) {
            String pc = normPostcode(r.Postcode__c);
            if (pc == null || String.isBlank(r.City__c) || r.Match_Status__c == 'Duplicate') continue;
            String d = district(pc), t = key(r.City__c);
            if (!votes.containsKey(d)) votes.put(d, new Map<String, Integer>());
            Map<String, Integer> v = votes.get(d);
            v.put(t, (v.containsKey(t) ? v.get(t) : 0) + 1);
            label.put(t, cleanTown(r.City__c));
        }
        Map<String, Expect> out = new Map<String, Expect>();
        for (String d : votes.keySet()) {
            Integer total = 0, best = 0; String top = null;
            for (String t : votes.get(d).keySet()) { Integer n = votes.get(d).get(t); total += n; if (n > best) { best = n; top = t; } }
            if (best >= 3 && best * 10 >= total * 8) {
                Expect e = new Expect(); e.town = label.get(top); e.confidence = best * 20 >= total * 19 ? 96 : 90;
                e.why = best + ' of ' + total + ' rows in this document give ' + e.town + ' for ' + d;
                out.put(d, e);
            }
        }
        return out;
    }
    static Set<String> areaTownKeys;
    static Set<String> areaTowns() { if (areaTownKeys == null) { areaTownKeys = new Set<String>(); for (String t : AREA.values()) areaTownKeys.add(key(t)); } return areaTownKeys; }
    public static Expect expected(String pc, Map<String, Expect> learnt) {
        if (pc == null || NUMERIC.matcher(pc).matches()) return null;
        if (learnt != null && learnt.containsKey(district(pc))) return learnt.get(district(pc));
        String a = area(pc);
        if (a != null && AREA.containsKey(a)) { Expect e = new Expect(); e.town = AREA.get(a); e.confidence = 85; e.why = a + ' is the ' + e.town + ' postcode area'; e.broad = true; return e; }
        return null;
    }

    public class Finding {
        public List<String> issues = new List<String>();
        public Map<String, Object> fix = new Map<String, Object>();
        public List<String> fixWords = new List<String>();
        public Integer confidence;
        public String reason;
        public String primary() { for (String o : ORDER) if (issues.contains(o)) return o; return issues.isEmpty() ? null : issues[0]; }
        void add(String issue, String why) { issues.add(issue); reason = reason == null ? why : reason + ' · ' + why; }
        void suggest(String field, Object value, String words, Integer conf) { fix.put(field, value); fixWords.add(words); confidence = confidence == null ? conf : Math.min(confidence, conf); }
    }

    /** What is wrong with one row, and what the agent suggests (nothing is changed here). */
    public static Finding examine(EsmNx_Plan_Row__c r, Map<String, Expect> learnt) {
        Finding f = new Finding();
        if (r.Match_Status__c == 'Duplicate') { f.add(DUPLICATE, 'Listed twice in the document; rejected automatically'); return f; }
        if (String.isBlank(r.Street__c)) f.add(STREET_MISSING, 'No street address: ask the customer');
        String pc = null;
        if (String.isBlank(r.Postcode__c)) f.add(POSTCODE_MISSING, 'No postcode: ask the customer (not guessed)');
        else {
            pc = normPostcode(r.Postcode__c);
            if (pc == null) f.add(POSTCODE_INVALID, '"' + r.Postcode__c + '" is not a valid postcode: ask the customer');
            else if (!pc.equals(r.Postcode__c.trim())) { f.add(POSTCODE_FORMAT, 'Postcode written as "' + r.Postcode__c + '"'); f.suggest('postcode', pc, 'postcode ' + pc, 98); }
        }
        Expect e = expected(pc, learnt);
        if (String.isBlank(r.City__c)) {
            if (e != null) { f.add(TOWN_MISSING, 'No town; ' + e.why); f.suggest('city', e.town, 'town ' + e.town, e.confidence); }
            else f.add(TOWN_MISSING, 'No town and the postcode does not tell it');
        } else if (e != null && key(e.town) != key(r.City__c) && (!e.broad || areaTowns().contains(key(r.City__c)))) {
            // a postcode area holds many towns (WF: Wakefield, Castleford, Pontefract…): from the area alone, only another area's main town is a mismatch
            f.add(TOWN_MISMATCH, r.City__c + ' does not match ' + pc + '; ' + e.why);
            f.suggest('city', e.town, 'town ' + e.town, Math.max(60, e.confidence - 6));
        }
        if (String.isNotBlank(r.Requested_Service__c) && String.isBlank(r.Offer__c)) {
            List<Object> os = r.Offer_Suggestions__c == null ? new List<Object>() : (List<Object>) JSON.deserializeUntyped(r.Offer_Suggestions__c);
            Map<String, Object> best = os.isEmpty() ? null : (Map<String, Object>) os[0];
            Integer bc = best == null || best.get('confidence') == null ? 0 : Integer.valueOf(String.valueOf(best.get('confidence')));
            if (best != null && bc >= 45) { f.add(SERVICE_UNCLEAR, '"' + r.Requested_Service__c.left(60) + '" is closest to ' + best.get('label')); f.suggest('offer', best.get('label'), 'offer ' + best.get('label'), bc); }
            else f.add(SERVICE_UNKNOWN, '"' + r.Requested_Service__c.left(60) + '" is not in the catalogue: choose an offer or ask the customer');
        }
        // a new site with no service asked for and no offer: never created empty (an unrelated document lands here too)
        if (String.isBlank(r.Requested_Service__c) && String.isBlank(r.Offer__c) && r.Matched_Ref__c == null && r.Match_Status__c != 'Matched')
            f.add(NO_SERVICE, 'No service asked for at this site: choose an offer or ask the customer');
        return f;
    }

    /** Examines the rows of a plan (all, or only the given ones) and records issue, reason, suggested fix and confidence. */
    public static Map<String, Integer> detect(Id taskId, Set<Id> only) {
        List<EsmNx_Plan_Row__c> all = [SELECT Id, Site_Name__c, Street__c, City__c, Postcode__c, Requested_Service__c, Offer__c, Offer_Suggestions__c, Match_Status__c,
                                       Matched_Ref__c, Decision__c, Note__c, Location_Confidence__c, Issue__c
                                       FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId WITH USER_MODE ORDER BY Row_No__c LIMIT 10000];
        Map<String, Expect> learnt = learn(all);
        Boolean notRequest = flagged(taskId);
        List<EsmNx_Plan_Row__c> ups = new List<EsmNx_Plan_Row__c>();
        Map<String, Integer> counts = new Map<String, Integer>();
        for (EsmNx_Plan_Row__c r : all) {
            if (only != null && !only.contains(r.Id)) continue;
            if (r.Match_Status__c == 'Created') continue;
            Finding f = examine(r, learnt);
            if (notRequest && r.Match_Status__c != 'Duplicate') f.add(NOT_SITE_REQUEST, 'This document does not look like a site request: confirm it is one before adding these sites');
            String issue = f.primary();
            EsmNx_Plan_Row__c u = new EsmNx_Plan_Row__c(Id = r.Id, Issue__c = issue, Fix__c = f.fix.isEmpty() ? null : JSON.serialize(f.fix),
                Fix_Label__c = f.fix.isEmpty() ? null : EsmNx.left('Use ' + String.join(f.fixWords, ', '), 255), Fix_Confidence__c = f.fix.isEmpty() ? null : f.confidence);
            // "no service asked for" alone is a warning: the site can still be added and its offer chosen later (as in a site list without services)
            Boolean warningOnly = issue == NO_SERVICE && f.issues.size() == 1;
            if (issue != null && issue != DUPLICATE && !warningOnly) {
                u.Match_Status__c = 'Needs input';
                u.Note__c = EsmNx.left(f.reason, 255);
                u.Location_Confidence__c = f.fix.isEmpty() ? 35 : Math.min(r.Location_Confidence__c == null ? 92 : r.Location_Confidence__c, f.confidence);
            } else if ((issue == null || warningOnly) && r.Match_Status__c == 'Needs input') {
                // nothing left to fix: the row is ready again
                u.Match_Status__c = r.Matched_Ref__c != null ? 'Matched' : 'New site';
                u.Note__c = r.Matched_Ref__c != null ? 'Already on the quote' : warningOnly ? 'New site, no service asked for: added without an offer unless you choose one' : 'New site: address complete, ESM checks it on creation';
                u.Location_Confidence__c = r.Matched_Ref__c != null ? 100 : 92;
            }
            if (issue != null) counts.put(issue, (counts.containsKey(issue) ? counts.get(issue) : 0) + 1);
            ups.add(u);
        }
        if (!ups.isEmpty()) update as user ups;
        return counts;
    }

    /** The issues of a plan for the Issues panel: count, how many have a suggested fix, and the average confidence of the fixes. */
    public static List<Object> summary(Id taskId) {
        Map<String, Map<String, Object>> byIssue = new Map<String, Map<String, Object>>();
        for (AggregateResult ar : [SELECT Issue__c i, COUNT(Id) c, COUNT(Fix_Confidence__c) f, AVG(Fix_Confidence__c) a FROM EsmNx_Plan_Row__c
                                   WHERE Task__c = :taskId AND Issue__c != null WITH USER_MODE GROUP BY Issue__c]) {
            Decimal avg = (Decimal) ar.get('a');
            byIssue.put((String) ar.get('i'), new Map<String, Object>{ 'issue' => ar.get('i'), 'rows' => ar.get('c'), 'fixable' => ar.get('f'),
                'confidence' => avg == null ? null : avg.setScale(0), 'needsCustomer' => (Integer) ar.get('f') == 0 && ar.get('i') != DUPLICATE && ar.get('i') != SERVICE_UNKNOWN,
                'hint' => hint((String) ar.get('i')) });
        }
        List<Object> out = new List<Object>();
        for (String o : ORDER) if (byIssue.containsKey(o)) out.add(byIssue.remove(o));
        out.addAll((List<Object>) byIssue.values());
        return out;
    }
    static String hint(String issue) {
        if (issue == POSTCODE_FORMAT) return 'The agent rewrites the postcode in the standard form';
        if (issue == TOWN_MISSING) return 'The agent fills the town from the postcode';
        if (issue == TOWN_MISMATCH) return 'The agent suggests the town of the postcode';
        if (issue == SERVICE_UNCLEAR) return 'The agent matched the service by meaning';
        if (issue == SERVICE_UNKNOWN) return 'Not in the catalogue: choose one of the suggestions or ask the customer';
        if (issue == DUPLICATE) return 'Rejected automatically';
        if (issue == NOT_SITE_REQUEST) return 'The document does not mention connectivity or any service: confirm it is a site request, or reject the rows';
        if (issue == NO_SERVICE) return 'These sites can be added now and their offer chosen later; choose it, or ask the customer what they need';
        return 'Needs the customer: nothing is guessed';
    }

    /** The catalogue offers written on the document line that names this site ("BT Net 1G Resilient" counts, not also "BT Net 1G" inside it). */
    public static String offerOnLine(String site, List<String> lines, List<String> names) {
        if (String.isBlank(site) || lines == null || names == null) return null;
        // every catalogue offer written on the site's line (one or more root offers); a name inside a longer one found there does not count twice
        List<String> found = new List<String>();
        for (String l : lines) {
            if (!l.containsIgnoreCase(site.trim())) continue;
            for (String n : names) if (n.length() >= 6 && l.containsIgnoreCase(n) && !found.contains(n)) found.add(n);
        }
        List<String> keep = new List<String>();
        for (String n : found) { Boolean inside = false; for (String m : found) if (m != n && m.length() > n.length() && m.containsIgnoreCase(n)) inside = true; if (!inside) keep.add(n); }
        return keep.isEmpty() ? null : String.join(keep, EsmNx_Planning.OFFER_SEP);
    }

    /** Applies the suggested fix to the chosen rows, or to every row with the given issue (as filtered on screen), then matches them again. */
    public static Map<String, Object> applyFix(Map<String, Object> b) {
        Id taskId = (Id) EsmNx.str(b.get('taskId'));
        String issue = EsmNx.str(b.get('issue'));
        Set<Id> ids = new Set<Id>();
        for (Object o : EsmNx.listOf(b.get('rowIds'))) ids.add((Id) String.valueOf(o));
        Integer minConf = b.get('minConfidence') == null ? 0 : Integer.valueOf(String.valueOf(b.get('minConfidence')));
        String q = 'SELECT Id, Fix__c, Fix_Confidence__c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Fix_Confidence__c != null AND Match_Status__c != \'Created\'';
        if (!ids.isEmpty()) q += ' AND Id IN :ids';
        if (String.isNotBlank(issue)) q += ' AND Issue__c = :issue';
        q += ' AND Fix_Confidence__c >= :minConf ORDER BY Row_No__c LIMIT 2000';
        List<EsmNx_Plan_Row__c> rs = Database.queryWithBinds(q, new Map<String, Object>{ 'taskId' => taskId, 'ids' => ids, 'issue' => issue, 'minConf' => minConf }, AccessLevel.USER_MODE);
        List<EsmNx_Plan_Row__c> ups = new List<EsmNx_Plan_Row__c>();
        Set<Id> changed = new Set<Id>();
        for (EsmNx_Plan_Row__c r : rs) {
            Map<String, Object> fix = (Map<String, Object>) JSON.deserializeUntyped(r.Fix__c);
            EsmNx_Plan_Row__c u = new EsmNx_Plan_Row__c(Id = r.Id, Decision__c = 'Edited', Issue__c = null, Fix__c = null, Fix_Label__c = null, Fix_Confidence__c = null);
            if (fix.containsKey('postcode')) u.Postcode__c = EsmNx.str(fix.get('postcode'));
            if (fix.containsKey('city')) u.City__c = EsmNx.str(fix.get('city'));
            if (fix.containsKey('offer')) { u.Offer__c = EsmNx.str(fix.get('offer')); u.Offer_Confidence__c = r.Fix_Confidence__c; }
            ups.add(u); changed.add(r.Id);
        }
        if (!ups.isEmpty()) {
            update as user ups;
            EsmNx_Planning.rematchRows(taskId, changed);
            detect(taskId, changed);
            EsmNx_Planning.bump(taskId);
        }
        return new Map<String, Object>{ 'fixed' => ups.size(), 'summary' => EsmNx_Planning.summary(taskId) };
    }
}
