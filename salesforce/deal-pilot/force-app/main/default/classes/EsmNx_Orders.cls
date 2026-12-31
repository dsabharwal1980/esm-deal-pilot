/**
 * Order Readiness Agent (ES-8.1, 8.2, 8.4): path to order, and order-enrichment data (billing id, customer request date, number type,
 * MSISDN, SIM/eSIM, donor operator for porting) pre-filled from the customer's documents and forms, per line, with missing fields flagged.
 * No CSV round-trip: rows read from the uploaded file are matched to the quote's subscribers and reviewed in a table.
 */
public with sharing class EsmNx_Orders {
    public static final List<String> REQUIRED = new List<String>{ 'Billing_Id__c', 'Customer_Request_Date__c', 'Number_Type__c', 'SIM_Type__c' };

    public static Map<String, Object> enrichment(String quoteId) {
        List<Object> rows = new List<Object>(); Integer missing = 0, esim = 0;
        for (EsmNx_Enrichment_Row__c r : [SELECT Id, Member_Ref__c, Subscriber__c, Billing_Id__c, Customer_Request_Date__c, Number_Type__c, MSISDN__c, SIM_Type__c, Donor_Operator__c, Missing_Fields__c, Source__c, Status__c, Link_Token__c
                                          FROM EsmNx_Enrichment_Row__c WHERE Quote__c = :quoteId WITH USER_MODE ORDER BY Subscriber__c LIMIT 2000]) {
            if (String.isNotBlank(r.Missing_Fields__c)) missing++;
            if (r.SIM_Type__c == 'eSIM') esim++;
            rows.add(r);
        }
        Integer subscribers = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__MemberType__c IN ('SubscriberAccount', 'Subscriber') WITH USER_MODE]
            + [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__MemberType__c = null AND vlocity_cmt__FirstName__c != null WITH USER_MODE];
        return new Map<String, Object>{ 'rows' => rows, 'count' => rows.size(), 'missing' => missing, 'esim' => esim, 'subscribers' => subscribers,
            'link' => rows.isEmpty() ? null : EsmNx.appUrl(quoteId, 'enrich=' + ((EsmNx_Enrichment_Row__c) rows[0]).Link_Token__c) };
    }

    /** Rows read from the customer's file (number-porting forms, SIM lists): matched to subscribers on the quote, missing fields flagged. */
    public static Map<String, Object> capture(Map<String, Object> b) {
        String quoteId = EsmNx.str(b.get('quoteId')), source = EsmNx.str(b.get('fileName'));
        List<Object> rows = EsmNx.listOf(b.get('rows'));
        if (rows.isEmpty()) throw new EsmNx.NxException('No rows were read from the file.');
        Map<String, String> cols = cols(EsmNx.mapOf(rows[0]).keySet());
        Map<String, vlocity_cmt__QuoteMember__c> byName = new Map<String, vlocity_cmt__QuoteMember__c>(), byMsisdn = new Map<String, vlocity_cmt__QuoteMember__c>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__MSISDN__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE LIMIT 5000]) {
            byName.put(m.Name.toLowerCase(), m); if (m.vlocity_cmt__MSISDN__c != null) byMsisdn.put(digits(m.vlocity_cmt__MSISDN__c), m);
        }
        String token = existingToken(quoteId);
        List<EsmNx_Enrichment_Row__c> ups = new List<EsmNx_Enrichment_Row__c>();
        for (Object o : rows) {
            Map<String, Object> r = EsmNx.mapOf(o);
            String name = v(r, cols.get('name')), msisdn = v(r, cols.get('msisdn'));
            vlocity_cmt__QuoteMember__c m = msisdn != null && byMsisdn.containsKey(digits(msisdn)) ? byMsisdn.get(digits(msisdn)) : (name == null ? null : byName.get(name.toLowerCase()));
            EsmNx_Enrichment_Row__c e = new EsmNx_Enrichment_Row__c(Quote__c = quoteId, Member_Ref__c = m == null ? null : m.Id, Subscriber__c = name != null ? name : (m == null ? null : m.Name),
                Billing_Id__c = v(r, cols.get('billing')), MSISDN__c = msisdn, Donor_Operator__c = v(r, cols.get('donor')), Source__c = EsmNx.left(source, 255), Link_Token__c = token,
                Number_Type__c = numberType(v(r, cols.get('numberType')), v(r, cols.get('donor'))), SIM_Type__c = simType(v(r, cols.get('sim'))));
            String d = v(r, cols.get('date'));
            try { if (d != null) e.Customer_Request_Date__c = d.contains('/') ? Date.parse(d) : Date.valueOf(d.left(10)); } catch (Exception ex) { }
            fill(e);
            ups.add(e);
        }
        insert as user ups;
        return enrichment(quoteId);
    }
    public static Map<String, Object> save(Map<String, Object> b) {
        List<EsmNx_Enrichment_Row__c> ups = new List<EsmNx_Enrichment_Row__c>();
        for (Object o : EsmNx.listOf(b.get('rows'))) {
            Map<String, Object> m = (Map<String, Object>) o;
            EsmNx_Enrichment_Row__c e = new EsmNx_Enrichment_Row__c(Id = (Id) String.valueOf(m.get('Id')));
            for (String f : new List<String>{ 'Billing_Id__c', 'MSISDN__c', 'Donor_Operator__c', 'Number_Type__c', 'SIM_Type__c', 'Subscriber__c' }) if (m.containsKey(f)) e.put(f, EsmNx.str(m.get(f)));
            if (m.containsKey('Customer_Request_Date__c')) e.Customer_Request_Date__c = m.get('Customer_Request_Date__c') == null ? null : Date.valueOf(String.valueOf(m.get('Customer_Request_Date__c')).left(10));
            ups.add(e);
        }
        update as user ups;
        List<EsmNx_Enrichment_Row__c> fresh = [SELECT Id, Quote__c, Billing_Id__c, Customer_Request_Date__c, Number_Type__c, MSISDN__c, SIM_Type__c, Donor_Operator__c, Member_Ref__c FROM EsmNx_Enrichment_Row__c WHERE Id IN :ups WITH USER_MODE];
        for (EsmNx_Enrichment_Row__c e : fresh) fill(e);
        update as user fresh;
        // the numbers go onto the subscribers themselves (ESM's own field), so the orders carry them
        List<vlocity_cmt__QuoteMember__c> ms = new List<vlocity_cmt__QuoteMember__c>();
        for (EsmNx_Enrichment_Row__c e : fresh) if (e.Member_Ref__c != null && e.MSISDN__c != null) ms.add(new vlocity_cmt__QuoteMember__c(Id = (Id) e.Member_Ref__c, vlocity_cmt__MSISDN__c = e.MSISDN__c));
        if (!ms.isEmpty()) Database.update(ms, false, AccessLevel.USER_MODE);
        return fresh.isEmpty() ? new Map<String, Object>() : enrichment(fresh[0].Quote__c);
    }
    static void fill(EsmNx_Enrichment_Row__c e) {
        List<String> miss = new List<String>();
        if (String.isBlank(e.Billing_Id__c)) miss.add('billing id');
        if (e.Customer_Request_Date__c == null) miss.add('request date');
        if (e.Number_Type__c == null || e.Number_Type__c == 'Not set') miss.add('number type');
        if (e.SIM_Type__c == null || e.SIM_Type__c == 'Not set') miss.add('SIM or eSIM');
        if (e.Number_Type__c == 'MNP (porting)' && (String.isBlank(e.MSISDN__c) || String.isBlank(e.Donor_Operator__c))) miss.add('number and donor operator for porting');
        e.Missing_Fields__c = miss.isEmpty() ? null : String.join(miss, ', ');
        e.Status__c = !miss.isEmpty() ? 'Needs input' : (e.SIM_Type__c == 'eSIM' ? 'eSIM requested' : 'Complete');
    }
    static String existingToken(String quoteId) {
        List<EsmNx_Enrichment_Row__c> rs = [SELECT Link_Token__c FROM EsmNx_Enrichment_Row__c WHERE Quote__c = :quoteId AND Link_Token__c != null WITH USER_MODE LIMIT 1];
        return rs.isEmpty() ? EncodingUtil.convertToHex(Crypto.generateAesKey(128)).left(32) : rs[0].Link_Token__c;
    }
    static Map<String, String> cols(Set<String> keys) {
        Map<String, List<String>> want = new Map<String, List<String>>{ 'msisdn' => new List<String>{ 'msisdn', 'number', 'mobile', 'phone' }, 'name' => new List<String>{ 'subscriber', 'name', 'user', 'employee' },
            'billing' => new List<String>{ 'billing', 'account' }, 'date' => new List<String>{ 'request date', 'crd', 'date' }, 'numberType' => new List<String>{ 'number type', 'type', 'port' },
            'sim' => new List<String>{ 'sim', 'esim' }, 'donor' => new List<String>{ 'donor', 'operator', 'current provider' } };
        Map<String, String> out = new Map<String, String>(); Set<String> used = new Set<String>();
        for (String role : new List<String>{ 'donor', 'date', 'billing', 'numberType', 'sim', 'msisdn', 'name' })
            for (String w : want.get(role)) { for (String k : keys) if (!used.contains(k) && k.toLowerCase().contains(w)) { out.put(role, k); used.add(k); break; } if (out.containsKey(role)) break; }
        return out;
    }
    static String v(Map<String, Object> r, String k) { return k == null || r.get(k) == null || String.isBlank(String.valueOf(r.get(k))) ? null : String.valueOf(r.get(k)).trim(); }
    static String digits(String s) { return s == null ? '' : s.replaceAll('[^0-9]', '').right(9); }
    static String numberType(String s, String donor) {
        String l = s == null ? '' : s.toLowerCase();
        if (l.contains('port') || l.contains('mnp') || String.isNotBlank(donor)) return 'MNP (porting)';
        if (l.contains('prepaid')) return 'Prepaid migration';
        if (l.contains('easy') || l.contains('golden')) return 'Easy number';
        if (l.contains('new') || l.contains('operator') || l.contains('defined')) return 'Defined by operator';
        return 'Not set';
    }
    static String simType(String s) { String l = s == null ? '' : s.toLowerCase(); return l.contains('esim') || l.contains('e-sim') ? 'eSIM' : (l.contains('sim') || l.contains('physical') ? 'SIM' : 'Not set'); }
}
