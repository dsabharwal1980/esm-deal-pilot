/**
 * ESM Reimagined use case 1, the desk sale after the commercials: what BT needs before the order can go (spec 2.9 and 2.10).
 *   - Pre-contract document: a PDF of the contract (products, prices, promotions per product, master order reference, billing set-up,
 *     validity) stored on the quote when the contract is sent; sent by email or SMS to the chosen contact (sending is simulated).
 *   - Delivery address per product (defaults to the site), appointments (Openreach installation; Expert Setup when ordered) from a
 *     simulated booking service, billing set-up with Direct Debit set up by the customer or the agent (no bank details held here).
 *   - Basket-level credit check (simulated): director details; approved, referred (to the credit referral team) or declined (whole order
 *     cancelled). The opportunity is closed won once credit is approved and the contract is signed.
 *   - Offers still valid before submission; customer communications (KCIs): consolidated acknowledgement and confirmation on the master
 *     order reference, product references refer to it.
 * Everything is kept in the desk state (EsmNx_Desk__c.State__c 'checkout'); BT's real services replace the simulated ones later.
 */
public with sharing class EsmNx_DeskCheckout {
    public class CheckoutException extends Exception {}

    public static Map<String, Object> handle(String sub, Id quoteId, Map<String, Object> b) {
        act(sub, quoteId, b);
        return EsmNx_Desk.view(quoteId);
    }
    /** The same actions without reading the whole desk sale back (used by the harness adapter, several in one step). */
    public static void act(String sub, Id quoteId, Map<String, Object> b) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(quoteId); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> c = co(s);
        if (sub == 'checkout') {
            for (String k : new List<String>{ 'delivery', 'billing', 'director' })
                if (b.get(k) instanceof Map<String, Object>) { Map<String, Object> cur = c.get(k) instanceof Map<String, Object> ? (Map<String, Object>) c.get(k) : new Map<String, Object>(); cur.putAll((Map<String, Object>) b.get(k)); c.put(k, cur); }
            Map<String, Object> bl = (Map<String, Object>) c.get('billing');
            if (bl != null && bl.get('method') == 'Direct Debit' && bl.get('ddBy') == 'agent' && bl.get('ddStatus') == null) { bl.put('ddStatus', 'Mandate set up by the agent'); kci(c, 'Direct Debit', 'Direct Debit mandate confirmation sent to the bill payer', 'email'); }
            if (bl != null && bl.get('method') == 'Direct Debit' && bl.get('ddBy') == 'customer' && bl.get('ddStatus') == null) { bl.put('ddStatus', 'Link sent to the customer'); kci(c, 'Direct Debit', 'Direct Debit set-up link sent to the bill payer', 'email'); }
        } else if (sub == 'book') {
            String kind = EsmNx.str(b.get('kind')), slot = EsmNx.str(b.get('slot'));
            if (kind != 'openreach' && kind != 'expert') throw new CheckoutException('Choose the appointment type.');
            if (String.isBlank(slot)) throw new CheckoutException('Choose a slot.');
            Map<String, Object> ap = c.get('appointments') instanceof Map<String, Object> ? (Map<String, Object>) c.get('appointments') : new Map<String, Object>();
            String ref = (kind == 'openreach' ? 'OR-' : 'ES-') + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(8);
            ap.put(kind, new Map<String, Object>{ 'slot' => slot, 'ref' => ref, 'bookedAt' => System.now(), 'source' => 'Simulated booking service' });
            c.put('appointments', ap);
            kci(c, 'Appointment', (kind == 'openreach' ? 'Openreach installation' : 'Expert Setup') + ' booked for ' + slot + ' (' + ref + ')', 'email');
        } else if (sub == 'credit') {
            credit(quoteId, s, c);
        } else throw new CheckoutException('Unknown checkout request ' + sub);
        s.put('checkout', c);
        EsmNx_Desk.save(r, s);
    }
    public static Map<String, Object> co(Map<String, Object> s) {
        if (!(s.get('checkout') instanceof Map<String, Object>)) s.put('checkout', new Map<String, Object>());
        return (Map<String, Object>) s.get('checkout');
    }
    static void kci(Map<String, Object> c, String type, String text, String channel) {
        List<Object> k = EsmNx.listOf(c.get('kcis'));
        k.add(new Map<String, Object>{ 'at' => System.now(), 'type' => type, 'text' => text, 'channel' => channel });
        c.put('kcis', k);
    }

    /* ------------------------------------------------------------ credit check (simulated) */
    @TestVisible public static Map<String, Object> decide(String director) {
        String n = director == null ? '' : director.toLowerCase();
        if (n.contains('decline')) return new Map<String, Object>{ 'status' => 'Declined', 'note' => 'Credit declined: the whole order is cancelled (spec MP-RU-13).' };
        if (n.contains('refer')) return new Map<String, Object>{ 'status' => 'Referred', 'note' => 'Referred to the credit referral team; they contact the customer (the seller does not need to act).' };
        return new Map<String, Object>{ 'status' => 'Approved', 'note' => 'Approved, no deposit needed.', 'score' => 600 + Math.mod(Math.abs(n.hashCode()), 300) };
    }
    static void credit(Id quoteId, Map<String, Object> s, Map<String, Object> c) {
        Map<String, Object> d = c.get('director') instanceof Map<String, Object> ? (Map<String, Object>) c.get('director') : null;
        if (d == null || String.isBlank(EsmNx.str(d.get('name'))) || String.isBlank(EsmNx.str(d.get('dob')))) throw new CheckoutException('Enter the director or proprietor name and date of birth for the credit check.');
        Map<String, Object> res = EsmNx_BtServices.get().credit(EsmNx.str(d.get('name')), EsmNx.str(d.get('dob')), null);   // the BT credit service (simulated in this phase)
        res.put('ref', 'CR-' + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(8)); res.put('at', System.now()); if (!res.containsKey('source')) res.put('source', 'Simulated credit service');
        c.put('credit', res);
        kci(c, 'Credit', 'Credit check ' + String.valueOf(res.get('status')).toLowerCase() + ' (' + res.get('ref') + ')', 'internal');
        if (res.get('status') == 'Declined') kci(c, 'Order', 'Order cancelled after the credit decision; the customer is told by email', 'email');
        closeIfReady(quoteId, s, c);
    }
    /** Closes the opportunity once credit is approved and the contract is signed (spec MP-OD-04). */
    public static void closeIfReady(Id quoteId, Map<String, Object> s, Map<String, Object> c) {
        Map<String, Object> cr = (Map<String, Object>) c.get('credit'), ct = (Map<String, Object>) s.get('contract');
        if (cr == null || cr.get('status') != 'Approved' || ct == null || ct.get('status') != 'Signed' || c.get('opportunityClosed') != null) return;
        Quote q = [SELECT OpportunityId FROM Quote WHERE Id = :quoteId WITH USER_MODE];
        if (q.OpportunityId == null) return;
        try { update as user new Opportunity(Id = q.OpportunityId, StageName = 'Closed Won'); c.put('opportunityClosed', System.now()); kci(c, 'Opportunity', 'Opportunity closed won', 'internal'); }
        catch (Exception e) { c.put('opportunityNote', 'The opportunity could not be closed: ' + e.getMessage()); }
    }

    /* ------------------------------------------------------------ contract document and sending */
    /** Called when the contract is sent: checks where it goes, stores the pre-contract PDF on the quote, records the message. */
    public static void onContractSent(Id quoteId, Map<String, Object> s, Map<String, Object> ct, Map<String, Object> b) {
        Map<String, Object> c = co(s);
        String phone = EsmNx.str(b.get('contactPhone'));
        if (ct.get('channel') == 'sms' && String.isBlank(phone)) throw new CheckoutException('Enter the mobile number to send the contract by SMS.');
        if (phone != null) ct.put('contactPhone', phone);
        ct.put('documentId', document(quoteId, s, ct));
        ct.put('documentUrl', URL.getOrgDomainUrl().toExternalForm() + '/sfc/servlet.shepherd/version/download/' + ct.get('documentId'));
        kci(c, 'Contract', 'Pre-contract ' + ct.get('id') + ' sent by ' + (ct.get('channel') == 'sms' ? 'SMS to ' + phone : 'email to ' + ct.get('contactEmail')) + '; valid for 24 hours', String.valueOf(ct.get('channel')));
    }
    public static void onSigned(Id quoteId, Map<String, Object> s) {
        Map<String, Object> c = co(s), ct = (Map<String, Object>) s.get('contract');
        kci(c, 'Contract', 'Contract ' + ct.get('id') + ' signed by ' + ct.get('contactName') + '; a copy is stored on the quote and in My Account', 'email');
        EsmNx_References.onSigned(quoteId, s);   // sub-order references (per site or per product) and the order confirmation
        closeIfReady(quoteId, s, c);
    }
    @TestVisible static String document(Id quoteId, Map<String, Object> s, Map<String, Object> ct) {
        Quote q = [SELECT Name, QuoteNumber, Account.Name FROM Quote WHERE Id = :quoteId WITH USER_MODE];
        String rows = '';
        for (Object o : EsmNx.listOf(ct.get('lines'))) {
            Map<String, Object> l = (Map<String, Object>) o; String promo = '';
            for (Object a : EsmNx.listOf(l.get('adjustments'))) { Map<String, Object> am = (Map<String, Object>) a; promo += (promo == '' ? '' : '; ') + (am.get('promotion') != null ? am.get('promotion') : am.get('value') + '% for 12 months'); }
            rows += '<tr><td>' + esc(l.get('name')) + '</td><td>' + money(l.get('monthlyList')) + '</td><td>' + money(l.get('monthlyTotal')) + '</td><td>' + money(l.get('oneTimeTotal')) + '</td><td>' + esc(promo == '' ? '-' : promo) + '</td></tr>';
            for (Object k : EsmNx.listOf(l.get('children'))) { Map<String, Object> km = (Map<String, Object>) k; rows += '<tr><td style="padding-left:16px">' + esc(km.get('name')) + (Decimal.valueOf(String.valueOf(km.get('quantity') == null ? 1 : km.get('quantity'))) > 1 ? ' x' + km.get('quantity') : '') + '</td><td></td><td>' + money(km.get('monthly')) + '</td><td>' + money(km.get('oneTime')) + '</td><td></td></tr>'; }
        }
        if (ct.get('sites') != null) {   // multi-site: one row per site, by site group
            rows = '';
            for (Object o : EsmNx.listOf(ct.get('sites'))) { Map<String, Object> e = (Map<String, Object>) o;
                rows += '<tr><td>' + esc(e.get('name')) + (e.get('city') == null ? '' : ', ' + esc(e.get('city'))) + '</td><td>' + esc(e.get('group')) + '</td><td>' + money(e.get('monthly')) + '</td><td>' + money(e.get('oneTime')) + '</td><td>' + esc(String.join((List<String>) JSON.deserialize(JSON.serialize(e.get('products')), List<String>.class), ' + ')) + '</td></tr>'; }
        }
        Map<String, Object> bl = co(s).get('billing') instanceof Map<String, Object> ? (Map<String, Object>) co(s).get('billing') : new Map<String, Object>();
        String head = ct.get('sites') != null ? '<tr><th>Site</th><th>Site group</th><th>Monthly</th><th>One-off</th><th>Products</th></tr>' : '<tr><th>Product</th><th>Monthly list</th><th>Monthly</th><th>One-off</th><th>Promotions and discounts</th></tr>';
        String html = '<html><body style="font-family:sans-serif;font-size:11px"><h2>BT Business pre-contract information and contract summary</h2>' +
            '<p><b>Customer:</b> ' + esc(q.Account?.Name) + '<br/><b>Contract:</b> ' + esc(ct.get('id')) + '<br/><b>Master order reference:</b> ' + esc(ct.get('masterRef')) + '<br/><b>Signer:</b> ' + esc(ct.get('contactName')) +
            '<br/><b>Activation date (booked before the contract):</b> ' + esc(ct.get('crd')) + '<br/><b>Valid until:</b> ' + esc(ct.get('validUntil')) + ' (24 hours; can be regenerated up to 14 days)</p>' +
            '<table border="1" cellspacing="0" cellpadding="4" width="100%">' + head + rows + '</table>' +
            '<p><b>Total:</b> ' + money(ct.get('monthly')) + ' a month, ' + money(ct.get('oneTime')) + ' one-off. Prices rise each April in line with the published price rise.</p>' +
            '<p><b>Billing:</b> ' + esc(bl.get('method') == null ? 'to be set up at checkout' : bl.get('method')) + (bl.get('address') == null ? '' : ', billing address ' + esc(bl.get('address'))) + '</p>' +
            (s.get('switching') instanceof Map<String, Object> ? '<p><b>Switching from ' + esc(((Map<String, Object>) s.get('switching')).get('provider')) + ':</b> early termination charge estimate ' + money(((Map<String, Object>) s.get('switching')).get('etc')) + ', BT switching credit ' + money(((Map<String, Object>) s.get('switching')).get('credit')) + '; BT arranges the switch.</p>' : '') +
            (s.get('takeover') instanceof Map<String, Object> ? '<p><b>Working line takeover:</b> the working ' + esc(((Map<String, Object>) s.get('takeover')).get('type')) + ' line ' + esc(((Map<String, Object>) s.get('takeover')).get('ref')) + ' is taken over; no engineer visit.</p>' : '') +
            promoEnd(s) + '<p>Any change to the products or prices after this contract is sent needs a new contract.</p></body></html>';
        ContentVersion v = new ContentVersion(Title = 'Pre-contract ' + ct.get('id'), PathOnClient = 'Pre-contract-' + ct.get('id') + '.pdf', VersionData = Test.isRunningTest() ? Blob.valueOf(html) : Blob.toPdf(html), FirstPublishLocationId = quoteId);
        insert as user v;
        return v.Id;
    }
    static String esc(Object o) { return o == null ? '' : String.valueOf(o).escapeHtml4(); }
    /** When the meal deal ends, from its time plan and time policy (catalogue) */
    static String promoEnd(Map<String, Object> s) {
        Map<String, Object> md = s.get('mealDeal') instanceof Map<String, Object> ? (Map<String, Object>) s.get('mealDeal') : null;
        if (md == null || md.get('months') == null) return '';
        return '<p>The ' + esc(md.get('name')) + ' runs for ' + md.get('months') + ' months from the ' + esc(String.valueOf(md.get('startPolicy') == null ? 'purchase date' : md.get('startPolicy')).toLowerCase()) + ' (time plan ' + esc(md.get('timePlan')) + ', time policy ' + esc(md.get('timePolicy')) + ').</p>';
    }
    static String money(Object o) { return o == null ? '-' : EsmNx.money(Decimal.valueOf(String.valueOf(o)).setScale(2)); }   // the org's currency

    /* ------------------------------------------------------------ view and blockers */
    public static Map<String, Object> view(Id quoteId, Map<String, Object> s, Map<String, Object> onQuote) {
        Map<String, Object> c = co(s);
        List<Object> roots = onQuote == null ? new List<Object>() : EsmNx.listOf(onQuote.get('roots'));
        Boolean bb = false, expert = false;
        for (Object o : roots) { Map<String, Object> l = (Map<String, Object>) o; if (String.valueOf(l.get('code')).startsWith('BT_BB_')) bb = true; for (Object k : EsmNx.listOf(l.get('children'))) if (((Map<String, Object>) k).get('code') == 'BT_BB_ADD_EXPERT') expert = true; }
        List<Object> contacts = new List<Object>();
        for (Contact x : [SELECT Id, Name, Email, MobilePhone, Title FROM Contact WHERE AccountId IN (SELECT AccountId FROM Quote WHERE Id = :quoteId) WITH USER_MODE ORDER BY Name LIMIT 20])
            contacts.add(new Map<String, Object>{ 'id' => x.Id, 'name' => x.Name, 'email' => x.Email, 'phone' => x.MobilePhone, 'title' => x.Title });
        Map<String, Object> out = c.clone();
        out.put('needs', new Map<String, Object>{ 'openreach' => bb, 'expert' => expert });
        out.put('slots', slots(EsmNx.str(s.get('crd'))));
        out.put('contacts', contacts);
        out.put('offers', offerValidity(s));
        out.put('orders', orders(quoteId, s, roots));
        return out;
    }
    /** Simulated booking service: six working days from the activation date (or three working days from today), morning or afternoon. */
    /** appointment slots from the BT booking service (simulated in this phase) */
    public static List<Object> slots(String crd) { return EsmNx_BtServices.get().slots('openreach', crd); }
    public static List<Object> simSlots(String crd) {
        Date d = String.isBlank(crd) ? Date.today().addDays(3) : Date.valueOf(crd);
        if (d < Date.today().addDays(1)) d = Date.today().addDays(1);
        List<Object> out = new List<Object>();
        while (out.size() < 12) {
            String dow = Datetime.newInstance(d, Time.newInstance(12, 0, 0, 0)).format('EEE');
            if (dow != 'Sat' && dow != 'Sun') for (String p : new List<String>{ 'AM (8:00-13:00)', 'PM (13:00-18:00)' }) out.add(Datetime.newInstance(d, Time.newInstance(12, 0, 0, 0)).format('EEE d MMM yyyy') + ' ' + p);
            d = d.addDays(1);
        }
        return out;
    }
    /** The promotions on the basket must still be active and in date before the order is submitted (spec MP-PR-06). */
    static Map<String, List<Object>> validityCache = new Map<String, List<Object>>();
    @TestVisible static List<Object> offerValidity(Map<String, Object> s) {
        Set<String> codes = new Set<String>();
        Map<String, Object> md = s.get('mealDeal') instanceof Map<String, Object> ? (Map<String, Object>) s.get('mealDeal') : null, la = s.get('launch') instanceof Map<String, Object> ? (Map<String, Object>) s.get('launch') : null;
        if (md != null && md.get('code') != null) codes.add(String.valueOf(md.get('code')));
        if (la != null && la.get('code') != null) codes.add(String.valueOf(la.get('code')));
        List<Object> out = new List<Object>();
        if (codes.isEmpty()) return out;
        String key = String.join(new List<String>(codes), ',');
        if (validityCache.containsKey(key)) return validityCache.get(key);
        validityCache.put(key, out);
        for (vlocity_cmt__Promotion__c p : [SELECT Name, vlocity_cmt__Code__c, vlocity_cmt__IsActive__c, vlocity_cmt__EffectiveStartDate__c, vlocity_cmt__EffectiveEndDate__c FROM vlocity_cmt__Promotion__c WHERE vlocity_cmt__Code__c IN :codes WITH USER_MODE]) {
            Boolean ok = p.vlocity_cmt__IsActive__c && (p.vlocity_cmt__EffectiveStartDate__c == null || p.vlocity_cmt__EffectiveStartDate__c <= System.now()) && (p.vlocity_cmt__EffectiveEndDate__c == null || p.vlocity_cmt__EffectiveEndDate__c >= System.now());
            out.add(new Map<String, Object>{ 'code' => p.vlocity_cmt__Code__c, 'name' => p.Name, 'valid' => ok, 'endsOn' => p.vlocity_cmt__EffectiveEndDate__c });
        }
        return out;
    }
    /** The quote's orders (primary and sub-orders) with product references on the master order reference, and the consolidated KCIs. */
    static Map<String, Object> orders(Id quoteId, Map<String, Object> s, List<Object> roots) {
        String master = EsmNx.str(s.get('masterRef'));
        List<Object> refs = new List<Object>(); Integer i = 1;
        Map<String, Object> siteRefs = EsmNx.mapOf(s.get('subRefs'));
        if (!siteRefs.isEmpty()) {   // multi-site: a sub-order per site
            Set<Id> ids = new Set<Id>(); for (String k : siteRefs.keySet()) ids.add((Id) k);
            for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE ORDER BY Sub_Order_Reference__c LIMIT 2000])
                refs.add(new Map<String, Object>{ 'product' => String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name, 'ref' => siteRefs.get(m.Id), 'site' => true });
        } else if (s.get('productRefs') != null) refs = EsmNx.listOf(s.get('productRefs'));
        // a desk sale's product references exist only once the customer order reference is given (when the contract is sent); a multi-site quote has a sub-order per site instead
        else if (master != null && !EsmNx_Desk.isMulti(quoteId)) for (Object o : roots) { Map<String, Object> l = (Map<String, Object>) o; refs.add(new Map<String, Object>{ 'product' => l.get('name'), 'ref' => master + '-' + String.valueOf(i).leftPad(2, '0') }); i++; }
        List<Object> os = new List<Object>(); Boolean submitted = false, hasOrders = false;
        if (master != null) for (Order o : [SELECT Id, OrderNumber, Status, vlocity_cmt__OrderStatus__c, vlocity_cmt__ParentOrderId__c, CreatedDate FROM Order WHERE QuoteId = :quoteId WITH USER_MODE ORDER BY CreatedDate LIMIT 20]) {
            hasOrders = true; String st = o.vlocity_cmt__OrderStatus__c != null ? o.vlocity_cmt__OrderStatus__c : o.Status;
            if (st != null && !st.containsIgnoreCase('draft') && !st.containsIgnoreCase('ready')) submitted = true;
            os.add(new Map<String, Object>{ 'id' => o.Id, 'number' => o.OrderNumber, 'status' => st, 'primary' => o.vlocity_cmt__ParentOrderId__c == null });
        }
        List<Object> k = new List<Object>();
        if (hasOrders) k.add(new Map<String, Object>{ 'type' => 'Order acknowledgement', 'text' => 'Consolidated order acknowledgement on ' + master + ' (one message for all products)' });
        Map<String, Object> ct = (Map<String, Object>) s.get('contract');
        if (submitted && ct != null && ct.get('status') == 'Signed') {
            k.add(new Map<String, Object>{ 'type' => 'Order confirmation', 'text' => 'Consolidated order confirmation on ' + master + ' (contract signed)' });
            for (Object r : refs) { Map<String, Object> rm = (Map<String, Object>) r; k.add(new Map<String, Object>{ 'type' => rm.get('site') == true ? 'Site update' : 'Product update', 'text' => rm.get('product') + ': sub-order ' + rm.get('ref') + ' received, part of ' + master }); }
        }
        return new Map<String, Object>{ 'productRefs' => refs, 'orders' => os, 'kcis' => k };
    }
    /** What still holds the order after the contract and configuration: checkout items (spec MP-OR-01, MP-PR-06, MP-FP, MP-BP). */
    public static List<Object> blockers(Map<String, Object> s, Map<String, Object> onQuote) {
        List<Object> out = new List<Object>();
        if (onQuote == null || EsmNx.listOf(onQuote.get('roots')).isEmpty()) return out;
        Map<String, Object> c = co(s);
        Boolean bb = false, expert = false;
        for (Object o : EsmNx.listOf(onQuote.get('roots'))) { Map<String, Object> l = (Map<String, Object>) o; if (String.valueOf(l.get('code')).startsWith('BT_BB_')) bb = true; for (Object k : EsmNx.listOf(l.get('children'))) if (((Map<String, Object>) k).get('code') == 'BT_BB_ADD_EXPERT') expert = true; }
        Map<String, Object> ap = c.get('appointments') instanceof Map<String, Object> ? (Map<String, Object>) c.get('appointments') : new Map<String, Object>();
        if (bb && ap.get('openreach') == null && s.get('takeover') == null) out.add('Checkout: book the Openreach installation appointment');   // a taken-over working line needs no appointment
        if (expert && ap.get('expert') == null) out.add('Checkout: book the Expert Setup appointment');
        Map<String, Object> bl = c.get('billing') instanceof Map<String, Object> ? (Map<String, Object>) c.get('billing') : new Map<String, Object>();
        if (String.isBlank(EsmNx.str(bl.get('address'))) || String.isBlank(EsmNx.str(bl.get('method')))) out.add('Checkout: set up billing (billing address and payment method)');
        Map<String, Object> cr = c.get('credit') instanceof Map<String, Object> ? (Map<String, Object>) c.get('credit') : null;
        if (cr == null) out.add('Checkout: run the credit check');
        else if (cr.get('status') == 'Referred') out.add('Credit referred: waiting for the credit referral team');
        else if (cr.get('status') == 'Declined') out.add('Credit declined: the order cannot be submitted');
        for (Object o : offerValidity(s)) { Map<String, Object> m = (Map<String, Object>) o; if (m.get('valid') != true) out.add('Offer no longer valid: ' + m.get('name') + ' (reopen the basket to reprice)'); }
        return out;
    }
}
