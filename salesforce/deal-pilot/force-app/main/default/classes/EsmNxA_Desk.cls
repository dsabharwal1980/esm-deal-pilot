/**
 * Harness adapter, ESM Reimagined use case 1 (one site, fewer than 10 employees, broadband and Digital Voice): the desk sale as
 * registered capabilities, so Coworker and the screens prepare it, the seller applies it, and ESM does the work.
 *   Build_Desk_Basket      ground check (address, offers the address can take, add-ons, size and date) · try basket (ESM builds and prices it
 *                          in a working cart, one ESM action per background step, with the meal deal and launch offer) · apply confirm (onto the
 *                          site) · undo takeOff · verify · discard
 *   Send_Desk_Contract     ground signer · try contractPreview · apply send (pre-contract PDF, email or SMS) · undo withdraw · verify
 *   Record_Desk_Signature  try signPreview · apply sign (simulated e-signature in this phase) · verify
 *   Complete_Desk_Checkout ground checkoutCheck (details, appointment, billing, credit from the account) · try · apply · undo · verify
 * The state lives with the quote's desk record (EsmNx_Desk__c); prices are ESM's.
 */
public with sharing class EsmNxA_Desk implements EsmHarness.Adapter {
    public class DeskException extends Exception {}
    public static final String BUILD_CAPABILITY = 'Build_Desk_Basket';

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = (Id) (input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId);
        switch on op {
            when 'check' { return check(q, input); }
            when 'basket' { return basket(q, EsmNx.mapOf(input.get('checked'))); }
            when 'confirm' { return confirmBasket(q); }
            when 'takeOff' { EsmNx_Desk.reopen(q); EsmNx_Desk.reset(q); return new Map<String, Object>{ 'removed' => true }; }
            when 'verifyBasket' { return verifyBasket(q); }
            when 'discardBasket' { EsmNx_Desk.reset(q); return new Map<String, Object>{ 'discarded' => true }; }
            when 'signer' { return signer(q, input); }
            when 'contractPreview' { return contractPreview(q, EsmNx.mapOf(input.get('signer'))); }
            when 'send' { return send(q, EsmNx.mapOf(input.get('signer'))); }
            when 'withdraw' { return EsmNx_Desk.withdrawContract(q); }
            when 'verifyContract' { return verifyStatus(q, 'Sent'); }
            when 'signPreview' { return signPreview(q); }
            when 'sign' { EsmNx_Desk.sign(q); return new Map<String, Object>{ 'signed' => true }; }
            when 'verifySigned' { return verifyStatus(q, 'Signed'); }
            when 'checkoutCheck' { return checkoutCheck(q, input); }
            when 'checkoutPreview' { return checkoutPreview(EsmNx.mapOf(input.get('checked'))); }
            when 'checkout' { return checkout(q, EsmNx.mapOf(input.get('checked'))); }
            when 'clearCheckout' { return clearCheckout(q, EsmNx.mapOf(input.get('done'))); }
            when 'verifyCheckout' { return verifyCheckout(q); }
        }
        throw new EsmHarness.HarnessException('EsmNxA_Desk has no operation ' + op);
    }

    /* ------------------------------------------------------------ helpers */
    static Map<String, Object> question(String kind, String input, String prompt, List<String> options) {
        List<Object> opts = new List<Object>();
        if (options != null) for (String o : options) opts.add(new Map<String, Object>{ 'label' => o, 'value' => o });
        return new Map<String, Object>{ 'kind' => kind, 'input' => input, 'prompt' => prompt, 'options' => opts, 'suggested' => opts.isEmpty() ? null : ((Map<String, Object>) opts[0]).get('value') };
    }
    static Map<String, Object> questions(List<Object> qs) { return new Map<String, Object>{ 'questions' => qs }; }
    static final List<String> MONTHS = new List<String>{ 'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec' };
    /** A date said in words or numbers ("20 January 2027", "20/01/2027", "2027-01-20") as yyyy-mm-dd, or null. */
    @TestVisible public static String isoDate(String v) {
        if (String.isBlank(v)) return null;
        String t = v.trim().toLowerCase();
        try { if (Pattern.matches('\\d{4}-\\d{1,2}-\\d{1,2}.*', t)) return String.valueOf(Date.valueOf(t.left(10))); } catch (Exception e) { }
        Matcher m = Pattern.compile('(\\d{1,2})[/.-](\\d{1,2})[/.-](\\d{2,4})').matcher(t);
        if (m.find()) { Integer y = Integer.valueOf(m.group(3)); if (y < 100) y += 2000; return String.valueOf(Date.newInstance(y, Integer.valueOf(m.group(2)), Integer.valueOf(m.group(1)))); }
        m = Pattern.compile('(\\d{1,2})(st|nd|rd|th)?\\s+([a-z]+)\\s+(\\d{4})').matcher(t);
        if (m.find()) { Integer mo = MONTHS.indexOf(m.group(3).left(3)); if (mo >= 0) return String.valueOf(Date.newInstance(Integer.valueOf(m.group(4)), mo + 1, Integer.valueOf(m.group(1)))); }
        m = Pattern.compile('([a-z]+)\\s+(\\d{1,2})(st|nd|rd|th)?,?\\s+(\\d{4})').matcher(t);
        if (m.find()) { Integer mo = MONTHS.indexOf(m.group(1).left(3)); if (mo >= 0) return String.valueOf(Date.newInstance(Integer.valueOf(m.group(4)), mo + 1, Integer.valueOf(m.group(2)))); }
        return null;
    }
    static Set<String> toks(String s) {
        Set<String> out = new Set<String>();
        if (s == null) return out;
        for (String t : s.toLowerCase().replaceAll('[^a-z0-9]+', ' ').split(' ')) if (t.length() > 0 && t != 'bt' && t != 'the' && t != 'and' && t != 'with') out.add(t.replaceAll('^(mbps|mb|m)$', '').replaceAll('(mbps|mb|m)$', ''));
        out.remove('');
        return out;
    }
    /** The offer of the family that best matches the words (speed, tier, technology), or null. */
    @TestVisible static EsmNx_Desk.Offer bestOffer(String words, String family, List<EsmNx_Desk.Offer> cat) {
        Set<String> w = toks(words);
        if (w.isEmpty()) return null;
        EsmNx_Desk.Offer best; Integer bestScore = 0;
        for (EsmNx_Desk.Offer o : cat) {
            if (o.family != family) continue;
            Set<String> ot = toks(o.name); Integer score = 0;
            for (String t : w) if (ot.contains(t)) score += (t.isNumeric() ? 3 : 2);
            if (w.contains('fibre') && !w.contains('standard') && o.tech == 'FTTP') score += 1;
            if ((w.contains('sogea') || w.contains('standard')) && o.tech == 'SOGEA') score += 2;
            if (o.available) score += 1;
            if (score > bestScore) { best = o; bestScore = score; }
        }
        return bestScore >= 3 ? best : null;
    }
    static List<String> names(List<EsmNx_Desk.Offer> cat, String family, Boolean availableOnly) {
        List<String> out = new List<String>();
        for (EsmNx_Desk.Offer o : cat) if (o.family == family && (!availableOnly || o.available)) out.add(o.name);
        return out;
    }

    /* ------------------------------------------------------------ Build_Desk_Basket */
    @TestVisible static Map<String, Object> check(Id q, Map<String, Object> input) {
        List<Map<String, Object>> sites = EsmNx_Desk.sites(q);
        if (sites.size() != 1) throw new EsmHarness.HarnessException('The desk sale is for a quote with one site; this quote has ' + sites.size() + '.');
        String siteId = String.valueOf(sites[0].get('id'));
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> quals = EsmNx.mapOf(s.get('qual'));
        if (!quals.containsKey(siteId)) { EsmNx_Desk.qualify(q, siteId, null); s = EsmNx_Desk.st(EsmNx_Desk.rec(q)); quals = EsmNx.mapOf(s.get('qual')); }
        Map<String, Object> qual = EsmNx.mapOf(quals.get(siteId));
        List<Object> qs = new List<Object>();
        Integer emp = input.get('employees') != null && String.valueOf(input.get('employees')) != '' ? Integer.valueOf(String.valueOf(input.get('employees'))) : s.get('employees') != null ? Integer.valueOf(String.valueOf(s.get('employees'))) : null;
        if (emp == null) for (Quote x : [SELECT Account.NumberOfEmployees FROM Quote WHERE Id = :q WITH USER_MODE]) if (x.Account?.NumberOfEmployees != null) emp = x.Account.NumberOfEmployees;
        if (emp == null) qs.add(question('Add', 'employees', 'How many employees does the business have?', null));
        String crd = isoDate(EsmNx.str(input.get('activationDate'))) != null ? isoDate(EsmNx.str(input.get('activationDate'))) : EsmNx.str(s.get('crd'));
        if (emp != null && emp < 10 && String.isBlank(crd)) qs.add(question('Add', 'activationDate', 'When should the service start? With fewer than 10 employees the activation date is needed before the contract (PCI rule).', null));
        List<EsmNx_Desk.Offer> cat = EsmNx_Desk.catalogue(qual);
        String bbWords = EsmNx.str(input.get('broadband')), dvWords = EsmNx.str(input.get('voice'));
        if (String.isBlank(bbWords) && String.isBlank(dvWords)) qs.add(question('Add', 'broadband', 'Which broadband? The address takes: ' + (String) qual.get('label') + '.', names(cat, 'Broadband', true)));
        EsmNx_Desk.Offer bb = bestOffer(bbWords, 'Broadband', cat), dv = bestOffer(dvWords, 'Digital Voice', cat);
        if (String.isNotBlank(bbWords) && bb == null) qs.add(question('Clarify', 'broadband', 'Which broadband do you mean by "' + bbWords + '"?', names(cat, 'Broadband', true)));
        else if (bb != null && !bb.available) qs.add(question('Fix', 'broadband', bb.name + ' cannot be sold here: ' + bb.reason + '. Which broadband instead?', names(cat, 'Broadband', true)));
        if (String.isNotBlank(dvWords) && dv == null) qs.add(question('Clarify', 'voice', 'Which Digital Voice offer do you mean by "' + dvWords + '"?', names(cat, 'Digital Voice', true)));
        List<Object> addons = new List<Object>();
        String addWords = EsmNx.str(input.get('addons'));
        if (String.isNotBlank(addWords)) for (String part : addWords.split(',|;| and ')) {
            if (String.isBlank(part)) continue;
            Set<String> pt = toks(part); Map<String, Object> hit; String parent;
            for (EsmNx_Desk.Offer o : new List<EsmNx_Desk.Offer>{ bb, dv }) if (o != null) for (Object a : o.addons) {
                Map<String, Object> am = (Map<String, Object>) a; Set<String> at = toks(String.valueOf(am.get('name')));
                Integer n = 0; for (String t : pt) if (at.contains(t)) n++;
                if (n > 0 && n * 2 >= pt.size() && Decimal.valueOf(String.valueOf(am.get('min') == null ? 0 : am.get('min'))) == 0) { hit = am; parent = o.id; }
            }
            if (hit == null) {
                List<String> opts = new List<String>();
                for (EsmNx_Desk.Offer o : new List<EsmNx_Desk.Offer>{ bb, dv }) if (o != null) for (Object a : o.addons) { Map<String, Object> am = (Map<String, Object>) a; if (Decimal.valueOf(String.valueOf(am.get('min') == null ? 0 : am.get('min'))) == 0) opts.add(String.valueOf(am.get('name'))); }
                qs.add(question('Fix', 'addons', '"' + part.trim() + '" is not an add-on of these offers. Which add-on?', opts));
            } else addons.add(new Map<String, Object>{ 'productId' => hit.get('productId'), 'name' => hit.get('name'), 'parent' => parent });
        }
        if (!qs.isEmpty()) return questions(qs);
        Integer users = input.get('users') == null || String.valueOf(input.get('users')) == '' ? 1 : Integer.valueOf(String.valueOf(input.get('users')));
        String variant = dealVariant(EsmNx.str(input.get('mealDeal')));
        return new Map<String, Object>{ 'siteId' => siteId, 'site' => sites[0].get('name'), 'qual' => qual.get('label'), 'employees' => emp, 'crd' => crd,
            'broadband' => bb == null ? null : new Map<String, Object>{ 'id' => bb.id, 'name' => bb.name }, 'voice' => dv == null ? null : new Map<String, Object>{ 'id' => dv.id, 'name' => dv.name },
            'addons' => addons, 'users' => dv == null ? 0 : users, 'variant' => variant };
    }

    /** Try: ESM builds and prices the basket in the desk's working cart, as many ESM actions now as the limits allow, the rest in background steps. */
    @TestVisible static Map<String, Object> basket(Id q, Map<String, Object> c) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        if (!EsmNx.listOf(EsmNx_Desk.lines(q, EsmNx.str(c.get('siteId'))).get('roots')).isEmpty()) throw new EsmHarness.HarnessException('The basket is already on the site. Reopen it on the quote to change it.');
        if (EsmNx_Desk.liveCart(s) != null) EsmNx_Desk.reset(q);
        EsmNx_Desk.setup(q, new Map<String, Object>{ 'employees' => c.get('employees'), 'crd' => c.get('crd'), 'siteId' => c.get('siteId') });
        EsmNx_Desk.setVariant(q, String.valueOf(c.get('variant')));
        // the line check's result on the site in ESM (its connection type: Fiber for Full Fibre, Copper for Standard Fibre only), as the multi-site line check does
        setConnection(EsmNx.str(c.get('siteId')), EsmNx.mapOf(EsmNx.mapOf(s.get('qual')).get(EsmNx.str(c.get('siteId')))));
        List<Object> actions = new List<Object>();
        Map<String, Object> bb = EsmNx.mapOf(c.get('broadband')), dv = EsmNx.mapOf(c.get('voice'));
        if (!bb.isEmpty()) actions.add(new Map<String, Object>{ 'a' => 'add', 'id' => bb.get('id') });
        for (Object o : EsmNx.listOf(c.get('addons'))) { Map<String, Object> a = (Map<String, Object>) o; if (a.get('parent') == bb.get('id')) actions.add(new Map<String, Object>{ 'a' => 'addon', 'parent' => a.get('parent'), 'pid' => a.get('productId') }); }
        if (!dv.isEmpty()) actions.add(new Map<String, Object>{ 'a' => 'add', 'id' => dv.get('id') });
        for (Object o : EsmNx.listOf(c.get('addons'))) { Map<String, Object> a = (Map<String, Object>) o; if (a.get('parent') == dv.get('id')) actions.add(new Map<String, Object>{ 'a' => 'addon', 'parent' => a.get('parent'), 'pid' => a.get('productId') }); }
        if (!dv.isEmpty() && Integer.valueOf(String.valueOf(c.get('users'))) > 1) actions.add(new Map<String, Object>{ 'a' => 'users', 'parent' => dv.get('id'), 'n' => c.get('users') });
        actions.add(new Map<String, Object>{ 'a' => 'mealdeal' });
        s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        s.put('build', new Map<String, Object>{ 'actions' => actions, 'next' => 0, 'done' => false, 'startedAt' => System.now() });
        EsmNx_Desk.save(EsmNx_Desk.rec(q), s);
        Boolean finished = step(q);
        if (!finished && !Test.isRunningTest()) System.enqueueJob(new BuildJob(q));
        return preview(q);
    }
    @TestVisible static String setConnection(String siteId, Map<String, Object> qual) {
        if (qual.isEmpty() || siteId == null) return null;
        String t = qual.get('fttp') == true ? 'Fiber' : 'Copper';
        update as user new vlocity_cmt__QuoteMember__c(Id = (Id) siteId, vlocity_cmt__BroadbandConnectionType__c = t);
        return t;
    }
    /** Runs the next build actions while the limits allow; true when the basket is complete. */
    public static Boolean step(Id q) {
        for (Integer guard = 0; guard < 20; guard++) {
            EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
            Map<String, Object> b = EsmNx.mapOf(s.get('build'));
            List<Object> actions = EsmNx.listOf(b.get('actions'));
            Integer i = b.get('next') == null ? 0 : Integer.valueOf(String.valueOf(b.get('next')));
            if (i >= actions.size()) { b.put('done', true); s.put('build', b); EsmNx_Desk.save(r, s); return true; }
            if (Limits.getQueries() + 60 > Limits.getLimitQueries()) return false;
            Map<String, Object> a = (Map<String, Object>) actions[i];
            String cart = EsmNx_Desk.liveCart(s);
            Boolean advance = true;
            switch on String.valueOf(a.get('a')) {
                when 'add' { EsmNx_Desk.addOffer(q, String.valueOf(a.get('id'))); }
                when 'addon' { EsmNx_Desk.addAddon(q, rootOf(cart, String.valueOf(a.get('parent'))), String.valueOf(a.get('pid'))); }
                when 'users' {
                    String root = rootOf(cart, String.valueOf(a.get('parent')));
                    List<QuoteLineItem> u = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND Product2.ProductCode = 'BT_DV_ADD_USER' WITH USER_MODE LIMIT 1];
                    if (!u.isEmpty()) EsmNx_Desk.setQty(q, root, u[0].Id, Integer.valueOf(String.valueOf(a.get('n'))));
                }
                when 'mealdeal' { Map<String, Object> m = EsmNx_Desk.mealDealStep(q); advance = m.get('done') == true; }
            }
            s = EsmNx_Desk.st(EsmNx_Desk.rec(q)); b = EsmNx.mapOf(s.get('build'));
            if (advance) b.put('next', i + 1);
            s.put('build', b); EsmNx_Desk.save(EsmNx_Desk.rec(q), s);
        }
        return false;
    }
    static String rootOf(String cart, String productId) {
        for (QuoteLineItem l : EsmNx_Desk.roots(cart)) if (String.valueOf(l.Product2Id) == productId) return l.Id;
        throw new DeskException('The product is not in the basket yet.');
    }
    public static Boolean building(Id q) {
        Map<String, Object> b = EsmNx.mapOf(EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('build'));
        return !b.isEmpty() && b.get('done') != true;
    }
    /** What the prepared change shows: ESM's prices from the working cart, or that ESM is still building it. */
    public static Map<String, Object> preview(Id q) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        String cart = EsmNx_Desk.liveCart(s);
        Boolean busy = building(q);
        Map<String, Object> ls = cart == null ? new Map<String, Object>{ 'roots' => new List<Object>(), 'monthly' => 0, 'oneTime' => 0, 'monthlyList' => 0 } : EsmNx_Desk.lines(cart, null);
        List<Object> facts = new List<Object>();
        for (Object o : EsmNx.listOf(ls.get('roots'))) {
            Map<String, Object> l = (Map<String, Object>) o;
            List<String> extras = new List<String>(), offers = new List<String>();
            for (Object k : EsmNx.listOf(l.get('children'))) { Map<String, Object> km = (Map<String, Object>) k; Decimal qn = km.get('quantity') == null ? 1 : Decimal.valueOf(String.valueOf(km.get('quantity'))); if (qn > 1) extras.add(km.get('name') + ' x' + qn.intValue()); else if (km.get('monthly') != null && Decimal.valueOf(String.valueOf(km.get('monthly'))) > 0) extras.add(String.valueOf(km.get('name'))); }
            for (Object a : EsmNx.listOf(l.get('adjustments'))) { Map<String, Object> am = (Map<String, Object>) a; offers.add(Decimal.valueOf(String.valueOf(am.get('value'))).intValue() + '%'); }
            facts.add(l.get('name') + (extras.isEmpty() ? '' : ' with ' + String.join(extras, ', ')) + ': ' + EsmNx.money(dec(l.get('monthlyTotal'))) + ' a month'
                + (l.get('monthlyList') != null ? ' (list ' + EsmNx.money(dec(l.get('monthlyList'))) + (offers.isEmpty() ? '' : ', ' + String.join(offers, ' and ')) + ')' : ''));
        }
        Map<String, Object> md = EsmNx.mapOf(s.get('mealDeal')), la = EsmNx.mapOf(s.get('launch'));
        if (!md.isEmpty()) facts.add('Meal deal: ' + (md.get('pct') == null ? '' : String.valueOf(md.get('pct')).replace('-', '').replace('.00', '') + '% ') + 'off both' + (md.get('months') == null ? '' : ' for ' + md.get('months') + ' months') + (md.get('timePolicy') == null ? '' : ', from the ' + String.valueOf(md.get('startPolicy')).toLowerCase() + ' (time plan ' + md.get('timePlan') + ', time policy ' + md.get('timePolicy') + ')') + ' (' + (md.get('code') == 'BT_MEALDEAL_COMB' ? 'combinable' : 'exclusive') + ')');
        if (!la.isEmpty()) facts.add('Full Fibre 500 launch offer: 15% off the broadband');
        if (busy) facts.add('ESM is still building and pricing the basket; it is ready to apply in a moment');
        else facts.add('Apply puts the basket on the site and creates the order reference; the contract follows');
        Decimal m = dec(ls.get('monthly')), listTotal = dec(ls.get('monthlyList'));
        return new Map<String, Object>{ 'kind' => 'deskBasket', 'title' => busy ? 'Desk basket: ESM is building and pricing it' : 'Desk basket: ' + EsmNx.money(m) + ' a month' + (listTotal > m ? ' (saving ' + EsmNx.money(listTotal - m) + ')' : ''),
            'facts' => facts, 'monthly' => m, 'oneTime' => dec(ls.get('oneTime')), 'cartId' => cart, 'building' => busy, 'lines' => ls.get('roots') };
    }
    static Decimal dec(Object o) { return o == null ? 0 : Decimal.valueOf(String.valueOf(o)).setScale(2); }
    /** The last build step completes the prepared change: its preview becomes ESM's priced basket. */
    public static void finishRun(Id q) {
        for (ESM_Harness_Run__c run : [SELECT Id, Preview__c FROM ESM_Harness_Run__c WHERE Quote__c = :q AND Capability__c = :BUILD_CAPABILITY AND Status__c IN ('Previewed', 'Preparing') WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1]) {
            Map<String, Object> pv = String.isBlank(run.Preview__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(run.Preview__c);
            Map<String, Object> p = preview(q);
            pv.put('summary', p);
            update as user new ESM_Harness_Run__c(Id = run.Id, Preview__c = JSON.serialize(pv), Message__c = String.valueOf(p.get('title')).left(255));
        }
    }
    public class BuildJob implements Queueable, Database.AllowsCallouts {
        Id q;
        public BuildJob(Id q) { this.q = q; }
        public void execute(QueueableContext qc) {
            Boolean done = false;
            try { done = step(q); } catch (Exception e) {
                EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r); Map<String, Object> b = EsmNx.mapOf(s.get('build'));
                b.put('done', true); b.put('error', e.getMessage()); s.put('build', b); EsmNx_Desk.save(r, s); done = true;
            }
            if (done) finishRun(q); else System.enqueueJob(new BuildJob(q));
        }
    }
    static Map<String, Object> confirmBasket(Id q) {
        if (building(q)) throw new EsmHarness.HarnessException('ESM is still building the basket. Apply again in a moment.');
        String err = EsmNx.str(EsmNx.mapOf(EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('build')).get('error'));
        if (err != null) throw new EsmHarness.HarnessException('ESM could not build the basket: ' + err);
        Map<String, Object> v = EsmNx_Desk.confirm(q);
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(EsmNx.mapOf(v.get('onQuote')).get('roots'))) ids.add(String.valueOf(((Map<String, Object>) o).get('id')));
        return new Map<String, Object>{ 'lineIds' => ids, 'masterRef' => v.get('masterRef') };
    }
    static Map<String, Object> verifyBasket(Id q) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        Integer n = EsmNx.listOf(EsmNx_Desk.lines(q, EsmNx_Desk.scope(q, s)).get('roots')).size();
        return new Map<String, Object>{ 'ok' => n > 0, 'details' => n + ' product' + (n == 1 ? '' : 's') + ' on the site · order reference ' + s.get('masterRef') };
    }

    /* ------------------------------------------------------------ Send_Desk_Contract */
    @TestVisible static Map<String, Object> signer(Id q, Map<String, Object> input) {
        String name = EsmNx.str(input.get('signer')), channel = EsmNx.str(input.get('channel'));
        List<Contact> cs = [SELECT Id, Name, Email, MobilePhone, Title FROM Contact WHERE AccountId IN (SELECT AccountId FROM Quote WHERE Id = :q) WITH USER_MODE ORDER BY Name LIMIT 50];
        Contact hit;
        if (String.isNotBlank(name)) {
            for (Contact c : cs) if (c.Name.toLowerCase().contains(name.toLowerCase().trim()) || name.toLowerCase().contains(c.Name.toLowerCase())) { hit = c; break; }
        }
        if (hit == null && cs.size() == 1 && String.isBlank(name)) hit = cs[0];
        if (hit == null) { List<String> opts = new List<String>(); for (Contact c : cs) opts.add(c.Name); return questions(new List<Object>{ question(String.isBlank(name) ? 'Add' : 'Clarify', 'signer', 'Who signs the contract?', opts) }); }
        if (channel != null) channel = Pattern.matches('(?i).*(sms|text|mobile|phone).*', channel) ? 'sms' : Pattern.matches('(?i).*(mail).*', channel) ? 'email' : channel;
        if (channel != 'email' && channel != 'sms') channel = String.isNotBlank(hit.MobilePhone) ? 'sms' : 'email';
        if (channel == 'sms' && String.isBlank(hit.MobilePhone)) return questions(new List<Object>{ question('Fix', 'channel', hit.Name + ' has no mobile number on record. Send by email instead?', new List<String>{ 'email' }) });
        return new Map<String, Object>{ 'name' => hit.Name, 'email' => hit.Email, 'phone' => hit.MobilePhone, 'channel' => channel, 'title' => hit.Title };
    }
    static Map<String, Object> contractPreview(Id q, Map<String, Object> sg) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        Map<String, Object> onSite = EsmNx_Desk.lines(q, EsmNx_Desk.scope(q, s));
        if (EsmNx.listOf(onSite.get('roots')).isEmpty()) throw new EsmHarness.HarnessException('Put the products on the site(s) first; the contract shows them.');
        List<Object> facts = new List<Object>{ 'Pre-contract to ' + sg.get('name') + ' by ' + (sg.get('channel') == 'sms' ? 'SMS to ' + sg.get('phone') : 'email to ' + sg.get('email')) + ', valid for 24 hours' };
        if (EsmNx_Desk.isMulti(q)) {   // one contract at master level for every site, summarised by site group
            Map<String, Integer> sites = new Map<String, Integer>(); Map<String, Decimal> money = new Map<String, Decimal>(); Set<String> seen = new Set<String>();
            for (Object o : EsmNx_Desk.siteSummary(q, onSite)) { Map<String, Object> e = (Map<String, Object>) o; String g = EsmNx.str(e.get('group')) == null ? 'Not in a site group' : EsmNx.str(e.get('group'));
                sites.put(g, (sites.containsKey(g) ? sites.get(g) : 0) + 1); money.put(g, (money.containsKey(g) ? money.get(g) : 0) + (Decimal) e.get('monthly')); }
            for (String g : sites.keySet()) facts.add(g + ': ' + sites.get(g) + ' site' + (sites.get(g) == 1 ? '' : 's') + ', ' + EsmNx.money(money.get(g)) + ' a month');
            facts.add('One contract for all sites; each site becomes a sub-order of the order reference when it is signed');
        } else for (Object o : EsmNx.listOf(onSite.get('roots'))) { Map<String, Object> l = (Map<String, Object>) o; facts.add(l.get('name') + ': ' + EsmNx.money(dec(l.get('monthlyTotal'))) + ' a month'); }
        facts.add('A PDF of the contract summary is stored on the quote; any later change to the basket needs a new contract');
        return new Map<String, Object>{ 'kind' => 'deskContract', 'title' => 'Send the contract to ' + sg.get('name') + ': ' + EsmNx.money(dec(onSite.get('monthly'))) + ' a month', 'facts' => facts };
    }
    static Map<String, Object> send(Id q, Map<String, Object> sg) {
        Map<String, Object> v = EsmNx_Desk.sendContract(q, new Map<String, Object>{ 'contactName' => sg.get('name'), 'contactEmail' => sg.get('email') == null ? 'no-email@example.invalid' : sg.get('email'), 'contactPhone' => sg.get('phone'), 'channel' => sg.get('channel') });
        return new Map<String, Object>{ 'contractId' => EsmNx.mapOf(v.get('contract')).get('id') };
    }
    static Map<String, Object> verifyStatus(Id q, String want) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        Map<String, Object> cs = EsmNx_Desk.contractState(s, EsmNx_Desk.lines(q, EsmNx_Desk.scope(q, s)));
        return new Map<String, Object>{ 'ok' => cs.get('status') == want, 'details' => 'Contract ' + String.valueOf(cs.get('status')).toLowerCase() };
    }
    static Map<String, Object> signPreview(Id q) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        Map<String, Object> cs = EsmNx_Desk.contractState(s, EsmNx_Desk.lines(q, EsmNx_Desk.scope(q, s)));
        if (cs.get('status') != 'Sent') throw new EsmHarness.HarnessException('There is no contract waiting for a signature (' + String.valueOf(cs.get('status')).toLowerCase() + ').');
        return new Map<String, Object>{ 'kind' => 'deskSignature', 'title' => 'Record the signature of ' + cs.get('contactName'),
            'facts' => new List<Object>{ 'Contract ' + cs.get('id') + ', sent ' + cs.get('sentAt'), 'Simulated e-signature in this phase: the e-signature service records it later', 'From now on any change to the basket needs a new contract' } };
    }

    /** the director's date of birth from their contact on the customer's account (never guessed) */
    @TestVisible static String birthdate(Id q, String name, String contactId) {
        List<Quote> qs = [SELECT AccountId FROM Quote WHERE Id = :q LIMIT 1];
        if (qs.isEmpty() || qs[0].AccountId == null) return null;
        Id acc = qs[0].AccountId;
        for (Contact c : [SELECT Id, Name, Birthdate FROM Contact WHERE AccountId = :acc AND Birthdate != null LIMIT 50])
            if ((contactId != null && String.valueOf(c.Id).startsWith(contactId.left(15))) || c.Name.equalsIgnoreCase(name.trim())) return String.valueOf(c.Birthdate);
        return null;
    }

    /* ------------------------------------------------------------ Complete_Desk_Checkout */
    @TestVisible static Map<String, Object> checkoutCheck(Id q, Map<String, Object> input) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        String siteId = EsmNx.str(s.get('siteId'));
        Map<String, Object> onSite = EsmNx_Desk.lines(q, EsmNx_Desk.scope(q, s));
        if (EsmNx.listOf(onSite.get('roots')).isEmpty()) throw new EsmHarness.HarnessException('Put the products on the site(s) first.');
        Map<String, Object> ct = EsmNx.mapOf(s.get('contract'));
        String director = EsmNx.str(input.get('director')) != null ? EsmNx.str(input.get('director')) : EsmNx.str(ct.get('contactName'));
        String dob = isoDate(EsmNx.str(input.get('directorDob')));
        if (dob == null && director != null) dob = birthdate(q, director, EsmNx.str(ct.get('contactId')));   // from the contact record, when Salesforce holds it
        List<Object> qs = new List<Object>();
        if (director == null) qs.add(question('Add', 'director', 'Who is the director or proprietor (for the credit check)?', null));
        if (dob == null) qs.add(question('Add', 'directorDob', 'What is ' + (director == null ? 'the director' : director) + '\'s date of birth? It is needed for the credit check.', null));
        if (!qs.isEmpty()) return questions(qs);
        String payment0 = EsmNx.str(input.get('payment')) != null && EsmNx.str(input.get('payment')).containsIgnoreCase('invoice') ? 'Invoice' : 'Direct Debit';
        String ddBy0 = EsmNx.str(input.get('ddBy')) != null && Pattern.matches('(?i).*(agent|seller|now|me|us|we).*', EsmNx.str(input.get('ddBy'))) ? 'agent' : 'customer';
        if (EsmNx_Desk.isMulti(q)) {   // multi-site: billing once for the quote and one credit check; product details and dates are planned per site
            Account a = [SELECT BillingStreet, BillingCity, BillingPostalCode FROM Account WHERE Id IN (SELECT AccountId FROM Quote WHERE Id = :q) WITH USER_MODE LIMIT 1];
            String bill = EsmNx.str(input.get('billingAddress')) != null ? EsmNx.str(input.get('billingAddress')) : String.join(new List<String>{ a.BillingStreet, a.BillingCity, a.BillingPostalCode }, ', ').replaceAll('(, )+$', '').replaceAll('^(, )+', '');
            if (String.isBlank(bill.replace(',', '').trim())) return questions(new List<Object>{ question('Add', 'billingAddress', 'What is the billing address?', null) });
            String said = EsmNx.str(input.get('billingBy')) == null ? '' : EsmNx.str(input.get('billingBy')).toLowerCase();
            String billingBy = said.contains('group') ? 'per site group' : (said.contains('site') || said.contains('separate') || said.contains('each')) ? 'per site' : 'one bill';
            return new Map<String, Object>{ 'multi' => true, 'billingBy' => billingBy, 'payment' => payment0, 'ddBy' => ddBy0, 'billingAddress' => bill, 'director' => director, 'dob' => dob, 'dobFromRecord' => isoDate(EsmNx.str(input.get('directorDob'))) == null, 'accountsShown' => accountsShown(billingAccounts(q, billingBy, bill)) };
        }
        vlocity_cmt__QuoteMember__c m = [SELECT Name, vlocity_cmt__StreetAddress__c, vlocity_cmt__City__c, vlocity_cmt__PostalCode__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :siteId WITH USER_MODE];
        String addr = String.join(new List<String>{ m.vlocity_cmt__StreetAddress__c, m.vlocity_cmt__City__c, m.vlocity_cmt__PostalCode__c }, ', ');
        Boolean voice = false; for (Object o : EsmNx.listOf(onSite.get('roots'))) if (String.valueOf(((Map<String, Object>) o).get('code')).startsWith('BT_DV')) voice = true;
        List<Object> slots = EsmNx_DeskCheckout.slots(EsmNx.str(s.get('crd')));
        Boolean takeover = s.get('takeover') != null;   // a working line taken over: no engineer, no Openreach appointment
        String slot = takeover ? null : pickSlot(EsmNx.str(input.get('slot')), slots);
        String phone = EsmNx.str(ct.get('contactPhone'));
        Map<String, Object> cfg = new Map<String, Object>{ 'siteContact' => ct.get('contactName') == null ? director : ct.get('contactName'), 'sitePhone' => phone == null ? '' : phone, 'hubDelivery' => addr, 'accessInfo' => EsmNx.str(input.get('access')) == null ? 'Front entrance; no known hazards' : EsmNx.str(input.get('access')) };
        // AiR (assumption until BT confirms what it covers): the installation requirements for the broadband install
        cfg.putAll(new Map<String, Object>{ 'airAccessHours' => dflt(input.get('airAccessHours'), 'Mon–Fri 08:00–18:00'), 'airConsent' => dflt(input.get('airConsent'), 'Not needed (customer owns the premises)'),
            'airParking' => dflt(input.get('airParking'), 'On-street parking nearby'), 'airPower' => dflt(input.get('airPower'), 'Yes, a socket within 1 m of the hub location'), 'airFloor' => dflt(input.get('airFloor'), 'Ground floor, back office') });
        if (voice) cfg.putAll(new Map<String, Object>{ 'numberChoice' => EsmNx.str(input.get('number')) != null && EsmNx.str(input.get('number')).containsIgnoreCase('keep') ? 'Keep my number' : 'New number', 'areaCode' => areaCode(m.vlocity_cmt__PostalCode__c), 'directory' => 'Listed', 'emergencyAddress' => addr });
        String payment = EsmNx.str(input.get('payment')) != null && EsmNx.str(input.get('payment')).containsIgnoreCase('invoice') ? 'Invoice' : 'Direct Debit';
        // an existing customer: the billing account and address already on the account
        Boolean existing = EsmNxA_Journeys.installed(q) > 0;
        if (existing && EsmNx.str(input.get('billingAddress')) == null) {
            Account a = [SELECT BillingStreet, BillingCity, BillingPostalCode FROM Account WHERE Id IN (SELECT AccountId FROM Quote WHERE Id = :q) WITH USER_MODE LIMIT 1];
            String bill = String.join(new List<String>{ a.BillingStreet, a.BillingCity, a.BillingPostalCode }, ', ').replaceAll('(, )+$', '').replaceAll('^(, )+', '').replace('null, ', '').replace(', null', '');
            if (String.isNotBlank(bill) && bill != 'null') addr = bill;
        }
        return new Map<String, Object>{ 'existing' => existing, 'takeover' => takeover, 'config' => cfg, 'slot' => slot, 'payment' => payment, 'ddBy' => EsmNx.str(input.get('ddBy')) != null && Pattern.matches('(?i).*(agent|seller|now|me|us|we).*', EsmNx.str(input.get('ddBy'))) ? 'agent' : 'customer', 'billingAddress' => addr, 'director' => director, 'dob' => dob, 'dobFromRecord' => isoDate(EsmNx.str(input.get('directorDob'))) == null, 'voice' => voice };
    }
    static String areaCode(String pc) {
        String p = pc == null ? '' : pc.toUpperCase();
        Map<String, String> codes = new Map<String, String>{ 'LS' => '0113', 'M' => '0161', 'YO' => '01904', 'BS' => '0117', 'BA' => '01225', 'EX' => '01392', 'HG' => '01423', 'B' => '0121', 'G' => '0141', 'EH' => '0131' };
        String area = p.replaceAll('[0-9].*$', '');
        return codes.containsKey(area) ? codes.get(area) : '0300';
    }
    static Map<String, Object> checkoutPreview(Map<String, Object> c) {
        if (c.get('multi') == true) return new Map<String, Object>{ 'kind' => 'deskCheckout', 'title' => 'Billing (' + c.get('billingBy') + ') and credit check for the quote', 'facts' => new List<Object>{
            (c.get('billingBy') == 'per site' ? 'A billing account per site (each site billed on its own, at its address)' : c.get('billingBy') == 'per site group' ? 'A billing account per site group (head-office address)' : 'One bill for all sites') + ': ' + c.get('payment') + (c.get('payment') == 'Direct Debit' ? (c.get('ddBy') == 'agent' ? ', mandate set up by the agent now' : ', set-up link sent to the bill payer') : '') + ' · billing address ' + c.get('billingAddress') + ' (from the customer\'s account)' + (c.get('accountsShown') == null ? '' : ' · ' + c.get('accountsShown')),
            'One credit check for the order: director ' + c.get('director') + (c.get('dobFromRecord') == true ? ', date of birth from their contact record' : '') + ' (credit service simulated)',
            'Each site\'s installation details and date are planned per site (Plan installation); approved credit and a signed contract close the opportunity as won' } };
        Map<String, Object> cfg = EsmNx.mapOf(c.get('config'));
        List<Object> facts = new List<Object>{
            'Installation requirements (AiR): access ' + cfg.get('airAccessHours') + '; landlord consent ' + String.valueOf(cfg.get('airConsent')).toLowerCase() + '; ' + String.valueOf(cfg.get('airParking')).toLowerCase() + '; power near the hub: ' + String.valueOf(cfg.get('airPower')).toLowerCase() + '; ' + cfg.get('airFloor'),
            'Product details: site contact ' + cfg.get('siteContact') + ', hub delivered to the site' + (c.get('voice') == true ? ', ' + String.valueOf(cfg.get('numberChoice')).toLowerCase() + ' (' + cfg.get('areaCode') + '), listed, emergency address the site' : ''),
            c.get('takeover') == true ? 'Working line taken over: no engineer visit, no Openreach appointment; remote activation on the activation date' : 'Openreach installation: ' + c.get('slot') + ' (from the booking service, after the activation date; simulated)',
            'Billing: ' + (c.get('existing') == true ? 'existing billing account, ' : '') + c.get('payment') + (c.get('payment') == 'Direct Debit' ? (c.get('ddBy') == 'agent' ? ', mandate set up by the agent now' : ', set-up link sent to the bill payer') : '') + ' · billing address ' + c.get('billingAddress'),
            'Credit check for the basket: director ' + c.get('director') + (c.get('dobFromRecord') == true ? ', date of birth from their contact record' : '') + ' (credit service simulated); approved credit and a signed contract close the opportunity as won' };
        return new Map<String, Object>{ 'kind' => 'deskCheckout', 'title' => 'Details and checkout for the desk sale', 'facts' => facts };
    }
    static Map<String, Object> checkout(Id q, Map<String, Object> c) {
        Map<String, Object> before = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        Map<String, Object> prev = new Map<String, Object>{ 'config' => before.get('config'), 'checkout' => before.get('checkout') };
        EsmNx_Desk__c rc = EsmNx_Desk.rec(q); Map<String, Object> sc = EsmNx_Desk.st(rc);
        if (c.get('multi') != true) { Map<String, Object> cfg = EsmNx.mapOf(sc.get('config')); cfg.putAll(EsmNx.mapOf(c.get('config'))); sc.put('config', cfg); EsmNx_Desk.save(rc, sc); }
        Map<String, Object> billing = new Map<String, Object>{ 'address' => c.get('billingAddress'), 'method' => c.get('payment'), 'ddBy' => c.get('ddBy') };
        if (c.get('multi') == true) { billing.put('by', c.get('billingBy')); billing.put('accounts', billingAccounts(q, String.valueOf(c.get('billingBy')), String.valueOf(c.get('billingAddress')))); }
        EsmNx_DeskCheckout.act('checkout', q, new Map<String, Object>{ 'billing' => billing,
            'delivery' => new Map<String, Object>{ 'default' => 'site' }, 'director' => new Map<String, Object>{ 'name' => c.get('director'), 'dob' => c.get('dob') } });
        if (c.get('slot') != null) EsmNx_DeskCheckout.act('book', q, new Map<String, Object>{ 'kind' => 'openreach', 'slot' => c.get('slot') });
        EsmNx_DeskCheckout.act('credit', q, new Map<String, Object>());
        Map<String, Object> co = EsmNx.mapOf(EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('checkout'));
        return new Map<String, Object>{ 'credit' => EsmNx.mapOf(co.get('credit')).get('status'), 'previous' => prev };
    }
    static String accountsShown(Map<String, Object> accs) {
        List<String> refs = new List<String>();
        for (Object o : accs.values()) { Map<String, Object> e = EsmNx.mapOf(o); refs.add(e.get('ref') + (e.get('sites') != null ? ' (' + e.get('name') + ', ' + e.get('sites') + ' sites)' : '')); }
        return accs.size() + ' billing account' + (accs.size() == 1 ? '' : 's') + ': ' + (refs.size() <= 4 ? String.join(refs, ', ') : refs[0] + ', ' + refs[1] + ' … ' + refs[refs.size() - 1]);
    }
    /** billing accounts for a multi-site quote: one, one per site (at the site's address), or one per site group (at the billing address) */
    @TestVisible static Map<String, Object> billingAccounts(Id q, String mode, String address) {
        Map<String, Object> out = new Map<String, Object>();
        String qn = [SELECT QuoteNumber FROM Quote WHERE Id = :q WITH USER_MODE].QuoteNumber;
        if (mode == 'one bill') { out.put('all', new Map<String, Object>{ 'ref' => 'BA-' + qn, 'name' => 'All sites', 'address' => address }); return out; }
        Set<Id> withLines = new Set<Id>();
        for (AggregateResult a : [SELECT vlocity_cmt__QuoteMemberId__c m FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteMemberId__c != null WITH USER_MODE GROUP BY vlocity_cmt__QuoteMemberId__c]) withLines.add((Id) a.get('m'));
        Integer i = 1;
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c, Site_Group__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__City__c, vlocity_cmt__PostalCode__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :withLines WITH USER_MODE ORDER BY Site_Group__c, vlocity_cmt__Title__c LIMIT 2000]) {
            if (mode == 'per site group') {
                String g = m.Site_Group__c == null ? 'Not in a site group' : m.Site_Group__c;
                if (!out.containsKey(g)) out.put(g, new Map<String, Object>{ 'ref' => 'BA-' + qn + '-' + g.replaceAll('[^A-Za-z]', '').left(4).toUpperCase(), 'name' => g, 'address' => address, 'sites' => 0 });
                Map<String, Object> e = (Map<String, Object>) out.get(g); e.put('sites', (Integer) e.get('sites') + 1);
            } else {
                out.put(m.Id, new Map<String, Object>{ 'ref' => 'BA-' + qn + '-' + String.valueOf(i++).leftPad(3, '0'), 'name' => String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name,
                    'address' => String.join(new List<String>{ m.vlocity_cmt__StreetAddress__c, m.vlocity_cmt__City__c, m.vlocity_cmt__PostalCode__c }, ', ').replace('null, ', ''), 'group' => m.Site_Group__c });
            }
        }
        return out;
    }
    static Map<String, Object> clearCheckout(Id q, Map<String, Object> done) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> prev = EsmNx.mapOf(done.get('previous'));
        s.put('config', prev.get('config')); s.put('checkout', prev.get('checkout'));
        EsmNx_Desk.save(r, s);
        return new Map<String, Object>{ 'cleared' => true };
    }
    static Map<String, Object> verifyCheckout(Id q) {
        List<String> open = new List<String>();
        for (Object b : EsmNx_Desk.submitBlockers(q)) { String t = String.valueOf(b); if (t.startsWith('Checkout') || t.startsWith('Missing') || t.startsWith('Credit')) open.add(t); }
        return new Map<String, Object>{ 'ok' => open.isEmpty(), 'details' => open.isEmpty() ? 'Details, appointment, billing and credit done' : String.join(open, '; ') };
    }
    /** "first", "earliest" or nothing: the first free slot; otherwise the slot that matches what was said ("Thursday PM"), else as said. */
    @TestVisible static String pickSlot(String said, List<Object> slots) {
        if (slots.isEmpty()) return said;
        if (String.isBlank(said) || Pattern.matches('(?i).*\\b(first|earliest|next|soonest|any)\\b.*', said)) return String.valueOf(slots[0]);
        for (Object o : slots) if (String.valueOf(o).containsIgnoreCase(said.trim())) return String.valueOf(o);
        List<String> words = said.toLowerCase().split('\\W+');
        for (Object o : slots) { Boolean all = true; for (String w : words) if (w.length() > 1 && !String.valueOf(o).toLowerCase().contains(w.left(3))) all = false; if (all) return String.valueOf(o); }
        return said;
    }
    /** the meal deal as said: "exclusive", "not combinable", "cannot be combined" -> exclusive; anything else -> combinable */
    @TestVisible static String dealVariant(String said) {
        return said != null && Pattern.matches('(?i).*(exclusive|not combin|non.?combin|cannot be combined|can\\x27t be combined|uncombin).*', said) ? 'exclusive' : 'combinable';
    }
    static String dflt(Object v, String d) { String t = EsmNx.str(v); return String.isBlank(t) ? d : t; }
}
