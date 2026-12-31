/**
 * ESM Reimagined, use case 1 (desk multi-product, single site, 0-9 employees): one page for the commercials, then the customer and
 * the contract, then non-commercial configuration and submit. Everything priced and written by ESM:
 *   - basket = an ESM working cart (offers, add-ons as the offers' child items, attributes, quantities) priced from the B2B Pricelist;
 *   - meal deal = the EPC promotions BT_MEALDEAL_EXCL / BT_MEALDEAL_COMB (20% off monthly, 12-month time plan), applied through ESM's
 *     promotion action when broadband and Digital Voice are both in the basket and removed when either goes. If ESM refuses to apply
 *     promotions (seen in esm264 since the December upgrade) the same percentage is applied as ESM price adjustments and marked so;
 *   - confirm = ESM's own copy of the working cart onto the site (lines on the quote, master order reference);
 *   - contract = snapshot of the site's lines, 24-hour validity, signed; submit is blocked when the basket no longer matches.
 * Service availability is simulated per site (technology, gold address, maximum speed); unavailable offers are blocked.
 * State (one record per quote): EsmNx_Desk__c.State__c (JSON).
 */
public with sharing class EsmNx_Desk {
    public class DeskException extends Exception {}
    static final String PRICE_LIST = 'B2B Pricelist';
    static final Set<String> MEAL_CODES = new Set<String>{ 'BT_MEALDEAL_EXCL', 'BT_MEALDEAL_COMB' };
    static final String LAUNCH_CODE = 'BT_FULL_FIBRE_LAUNCH';

    /* ============================================================ API */
    public static Map<String, Object> handle(String method, String sub, Map<String, String> params, Map<String, Object> b) {
        if (method == 'GET' && sub == 'blockers') return new Map<String, Object>{ 'blockers' => submitBlockers((Id) params.get('quoteId')) };
        if (method == 'GET') return view((Id) params.get('quoteId'));
        Id quoteId = (Id) EsmNx.str(b.get('quoteId'));
        if (sub == 'setup') return setup(quoteId, b);
        if (sub == 'qualify') return qualify(quoteId, EsmNx.str(b.get('memberId')), EsmNx.str(b.get('scenario')));
        if (sub == 'add') return addOffer(quoteId, EsmNx.str(b.get('offerId')));
        if (sub == 'addon') return addAddon(quoteId, EsmNx.str(b.get('rootLineId')), EsmNx.str(b.get('productId')));
        if (sub == 'qty') return setQty(quoteId, EsmNx.str(b.get('rootLineId')), EsmNx.str(b.get('lineId')), Integer.valueOf(String.valueOf(b.get('qty'))));
        if (sub == 'attr') return setAttr(quoteId, EsmNx.str(b.get('rootLineId')), EsmNx.str(b.get('lineId')), EsmNx.str(b.get('code')), EsmNx.str(b.get('value')));
        if (sub == 'remove') return removeLine(quoteId, EsmNx.str(b.get('lineId')));
        if (sub == 'variant') return setVariant(quoteId, EsmNx.str(b.get('variant')));
        if (sub == 'confirm') return confirm(quoteId);
        if (sub == 'reopen') return reopen(quoteId);
        if (sub == 'contract') return sendContract(quoteId, b);
        if (sub == 'sign') return sign(quoteId);
        if (sub == 'config') return saveConfig(quoteId, b);
        if (sub == 'reset') return reset(quoteId);
        if (sub == 'mealdeal') return mealDealStep(quoteId);
        if (sub == 'checkout' || sub == 'book' || sub == 'credit') return EsmNx_DeskCheckout.handle(sub, quoteId, b);
        throw new DeskException('Unknown desk request ' + sub);
    }

    /* ============================================================ state */
    public static EsmNx_Desk__c rec(Id quoteId) {
        List<EsmNx_Desk__c> rs = [SELECT Id, State__c FROM EsmNx_Desk__c WHERE Quote__c = :quoteId WITH USER_MODE ORDER BY CreatedDate LIMIT 1];
        if (!rs.isEmpty()) return rs[0];
        EsmNx_Desk__c r = new EsmNx_Desk__c(Quote__c = quoteId, State__c = JSON.serialize(new Map<String, Object>{ 'variant' => 'exclusive', 'qual' => new Map<String, Object>() }));
        insert as user r;
        return r;
    }
    public static Map<String, Object> st(EsmNx_Desk__c r) {
        Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        if (!s.containsKey('qual')) s.put('qual', new Map<String, Object>());
        if (!s.containsKey('variant')) s.put('variant', 'exclusive');
        return s;
    }
    public static void save(EsmNx_Desk__c r, Map<String, Object> s) { r.State__c = JSON.serialize(s); update as user r; }

    /** A multi-site quote (sites carry a Site Group): the contract, billing and credit cover every site's lines; a desk sale covers its site. */
    static Map<Id, Boolean> multiCache = new Map<Id, Boolean>();
    public static Boolean isMulti(Id quoteId) {
        if (!multiCache.containsKey(quoteId)) multiCache.put(quoteId, [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Site_Group__c != null WITH USER_MODE LIMIT 1] > 0);
        return multiCache.get(quoteId);
    }
    public static String scope(Id quoteId, Map<String, Object> s) { return isMulti(quoteId) ? null : EsmNx.str(s.get('siteId')); }

    /* ============================================================ view */
    public static Map<String, Object> view(Id quoteId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        Quote q = [SELECT Id, Name, QuoteNumber, Status, Account.Name, Account.NumberOfEmployees FROM Quote WHERE Id = :quoteId WITH USER_MODE];
        if (s.get('employees') == null && q.Account?.NumberOfEmployees != null) s.put('employees', q.Account.NumberOfEmployees);
        List<Map<String, Object>> sites = sites(quoteId);
        String siteId = EsmNx.str(s.get('siteId'));
        if (siteId == null && !sites.isEmpty()) { siteId = String.valueOf(sites[0].get('id')); s.put('siteId', siteId); }
        Map<String, Object> qual = siteId == null ? null : (Map<String, Object>) ((Map<String, Object>) s.get('qual')).get(siteId);
        String cartId = liveCart(s);
        Map<String, Object> basket = cartId == null ? null : lines(cartId, null);
        Map<String, Object> onQuote = isMulti(quoteId) ? lines(quoteId, null) : siteId == null ? null : lines(quoteId, siteId);
        Map<String, Object> out = new Map<String, Object>{
            'quote' => new Map<String, Object>{ 'id' => q.Id, 'name' => q.Name, 'number' => q.QuoteNumber, 'status' => q.Status, 'account' => q.Account?.Name },
            'employees' => s.get('employees'), 'crd' => s.get('crd'), 'variant' => s.get('variant'), 'sites' => sites, 'siteId' => siteId, 'qual' => qual,
            'scenarios' => scenarios(), 'catalogue' => catalogue(qual), 'cartId' => cartId, 'basket' => basket, 'onQuote' => onQuote,
            'mealDeal' => mealDealState(cartId != null ? cartId : quoteId, cartId != null ? basket : onQuote, s),
            'promotions' => promotionInfo(), 'masterRef' => s.get('masterRef'), 'config' => s.get('config'), 'overrides' => s.get('overrides'), 'approval' => deskApproval(quoteId, s),
            'contract' => contractState(s, onQuote), 'stage' => stage(s, basket, onQuote), 'journey' => s.get('journey'), 'switching' => s.get('switching'), 'takeover' => s.get('takeover') };
        out.put('checkout', EsmNx_DeskCheckout.view(quoteId, s, onQuote));
        out.put('blockers', blockers(s, onQuote));
        return out;
    }
    static String stage(Map<String, Object> s, Map<String, Object> basket, Map<String, Object> onQuote) {
        Map<String, Object> c = (Map<String, Object>) s.get('contract');
        if (c != null && c.get('status') == 'Signed') return 'configure';
        if (onQuote != null && !EsmNx.listOf(onQuote.get('roots')).isEmpty()) return 'contract';
        return 'commercials';
    }

    /* ============================================================ setup + simulated qualification */
    public static Map<String, Object> setup(Id quoteId, Map<String, Object> b) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        if (b.containsKey('employees')) s.put('employees', b.get('employees') == null ? null : Integer.valueOf(String.valueOf(b.get('employees'))));
        if (b.containsKey('crd')) s.put('crd', EsmNx.str(b.get('crd')));
        if (b.containsKey('siteId')) s.put('siteId', EsmNx.str(b.get('siteId')));
        save(r, s);
        return view(quoteId);
    }
    public static Map<String, Object> qualify(Id quoteId, String memberId, String scenario) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        vlocity_cmt__QuoteMember__c m = [SELECT Id, Name, vlocity_cmt__PostalCode__c FROM vlocity_cmt__QuoteMember__c WHERE Id = :memberId WITH USER_MODE];
        Map<String, Object> res = String.isBlank(scenario) ? EsmNx_BtServices.get().lineCheck(m.vlocity_cmt__PostalCode__c, m.Name) : simulate(scenario);   // the BT line checker (simulated in this phase)
        res.put('memberId', m.Id); res.put('site', m.Name); res.put('postcode', m.vlocity_cmt__PostalCode__c); res.put('checkedAt', System.now());
        ((Map<String, Object>) s.get('qual')).put(m.Id, res);
        s.put('siteId', m.Id);
        save(r, s);
        return view(quoteId);
    }
    static List<Object> scenarios() {
        List<Object> out = new List<Object>();
        for (String k : new List<String>{ 'fttp-gold', 'fttp-500', 'fttp-working', 'fttp-nogold', 'sogea' }) out.add(new Map<String, Object>{ 'key' => k, 'label' => simulate(k).get('label') });
        return out;
    }
    @TestVisible public static String defaultScenario(String postcode) {
        String p = postcode == null ? '' : postcode.toUpperCase().replaceAll('[^A-Z]', '');
        if (p.startsWith('LS')) return 'fttp-gold';
        if (p.startsWith('BD')) return 'fttp-working';   // a working FTTP line at the address (takeover scenario)
        if (p.startsWith('YO')) return 'fttp-nogold';
        if (p.startsWith('M')) return 'sogea';
        return 'fttp-500';
    }
    @TestVisible public static Map<String, Object> simulate(String scenario) {
        if (scenario == 'fttp-gold') return new Map<String, Object>{ 'scenario' => scenario, 'label' => 'Full Fibre at a gold address, up to 1.6 Gbps', 'fttp' => true, 'gold' => true, 'sogea' => true, 'maxSpeed' => 1600, 'workingLines' => 0 };
        if (scenario == 'fttp-500') return new Map<String, Object>{ 'scenario' => scenario, 'label' => 'Full Fibre at a gold address, up to 500 Mbps', 'fttp' => true, 'gold' => true, 'sogea' => true, 'maxSpeed' => 500, 'workingLines' => 0 };
        if (scenario == 'fttp-nogold') return new Map<String, Object>{ 'scenario' => scenario, 'label' => 'Full Fibre in the area, but not a gold address', 'fttp' => true, 'gold' => false, 'sogea' => true, 'maxSpeed' => 900, 'workingLines' => 1,
            'workingLine' => new Map<String, Object>{ 'type' => 'SoGEA', 'ref' => 'SOGEA-' + scenario.hashCode().format().replaceAll('[^0-9]', '').left(8), 'status' => 'Working' } };
        if (scenario == 'fttp-working') return new Map<String, Object>{ 'scenario' => scenario, 'label' => 'Full Fibre at a gold address, with a working FTTP line', 'fttp' => true, 'gold' => true, 'sogea' => true, 'maxSpeed' => 900, 'workingLines' => 1,
            'workingLine' => new Map<String, Object>{ 'type' => 'FTTP', 'ref' => 'ONT-48' + scenario.hashCode().format().replaceAll('[^0-9]', '').left(6), 'status' => 'Working' } };
        return new Map<String, Object>{ 'scenario' => 'sogea', 'label' => 'Standard Fibre only (SoGEA), up to 76 Mbps', 'fttp' => false, 'gold' => false, 'sogea' => true, 'maxSpeed' => 76, 'workingLines' => 1,
            'workingLine' => new Map<String, Object>{ 'type' => 'SoGEA', 'ref' => 'SOGEA-' + 'sogea'.hashCode().format().replaceAll('[^0-9]', '').left(8), 'status' => 'Working' } };
    }

    /* ============================================================ catalogue with availability */
    public class Offer { public String id; public String name; public String code; public String family; public String tech; public Integer speed; public String tier;
        public Decimal monthly; public Decimal oneTime; public Boolean available = true; public String reason; public List<Object> addons = new List<Object>(); }
    public static Map<String, Object> parse(String name) {
        Matcher ff = Pattern.compile('(?i)^Full Fibre (\\d+(?:\\.\\d+)?)(G)? (\\w+)$').matcher(name == null ? '' : name);
        if (ff.find()) { Decimal sp = Decimal.valueOf(ff.group(1)); if (ff.group(2) != null) sp = sp * 1000; return new Map<String, Object>{ 'family' => 'Broadband', 'tech' => 'FTTP', 'speed' => sp.intValue(), 'tier' => ff.group(3) }; }
        Matcher sf = Pattern.compile('(?i)^Standard Fibre (\\d+) (\\w+)$').matcher(name == null ? '' : name);
        if (sf.find()) return new Map<String, Object>{ 'family' => 'Broadband', 'tech' => 'SOGEA', 'speed' => Integer.valueOf(sf.group(1)), 'tier' => sf.group(2) };
        Matcher dv = Pattern.compile('(?i)^Digital Voice (\\w+)$').matcher(name == null ? '' : name);
        if (dv.find()) return new Map<String, Object>{ 'family' => 'Digital Voice', 'tier' => dv.group(1) };
        return null;
    }
    static Map<Id, Decimal[]> prices(Set<Id> productIds) {
        Map<Id, Decimal[]> out = new Map<Id, Decimal[]>();
        for (vlocity_cmt__PriceListEntry__c e : [SELECT vlocity_cmt__ProductId__c, vlocity_cmt__PricingElementId__r.vlocity_cmt__Amount__c, vlocity_cmt__PricingElementId__r.vlocity_cmt__PricingVariableId__r.vlocity_cmt__Code__c
                                                 FROM vlocity_cmt__PriceListEntry__c WHERE vlocity_cmt__PriceListId__r.Name = :PRICE_LIST AND vlocity_cmt__IsActive__c = true AND vlocity_cmt__PromotionId__c = null
                                                 AND vlocity_cmt__ProductId__c IN :productIds WITH USER_MODE]) {
            Decimal[] p = out.containsKey(e.vlocity_cmt__ProductId__c) ? out.get(e.vlocity_cmt__ProductId__c) : new Decimal[]{ null, null };
            String c = e.vlocity_cmt__PricingElementId__r?.vlocity_cmt__PricingVariableId__r?.vlocity_cmt__Code__c;
            if (c == 'REC_MNTH_STD_PRC') p[0] = e.vlocity_cmt__PricingElementId__r.vlocity_cmt__Amount__c; else if (c == 'OT_STD_PRC') p[1] = e.vlocity_cmt__PricingElementId__r.vlocity_cmt__Amount__c;
            out.put(e.vlocity_cmt__ProductId__c, p);
        }
        return out;
    }
    public static List<Offer> catalogue(Map<String, Object> qual) {
        List<Product2> ps = [SELECT Id, Name, ProductCode FROM Product2 WHERE vlocity_cmt__SpecificationType__c = 'Offer' AND IsActive = true
                             AND vlocity_cmt__ObjectTypeId__r.Name IN ('BT Broadband Object Type', 'BT Digital Voice Object Type') WITH USER_MODE ORDER BY Name];
        Set<Id> ids = new Map<Id, Product2>(ps).keySet().clone();
        Map<Id, List<vlocity_cmt__ProductChildItem__c>> kids = new Map<Id, List<vlocity_cmt__ProductChildItem__c>>();
        for (vlocity_cmt__ProductChildItem__c c : [SELECT vlocity_cmt__ParentProductId__c, vlocity_cmt__ChildProductId__c, vlocity_cmt__ChildProductId__r.Name, vlocity_cmt__ChildProductId__r.ProductCode,
                                                   vlocity_cmt__MinQuantity__c, vlocity_cmt__MaxQuantity__c, vlocity_cmt__Quantity__c, vlocity_cmt__ChildLineNumber__c FROM vlocity_cmt__ProductChildItem__c
                                                   WHERE vlocity_cmt__ParentProductId__c IN :ids AND vlocity_cmt__ChildProductId__c != null WITH USER_MODE ORDER BY vlocity_cmt__ChildLineNumber__c]) {
            if (!kids.containsKey(c.vlocity_cmt__ParentProductId__c)) kids.put(c.vlocity_cmt__ParentProductId__c, new List<vlocity_cmt__ProductChildItem__c>());
            kids.get(c.vlocity_cmt__ParentProductId__c).add(c); ids.add(c.vlocity_cmt__ChildProductId__c);
        }
        Map<Id, Decimal[]> pr = prices(ids);
        List<Offer> out = new List<Offer>();
        for (Product2 p : ps) {
            Map<String, Object> a = parse(p.Name); if (a == null) continue;
            Offer o = new Offer(); o.id = p.Id; o.name = p.Name; o.code = p.ProductCode; o.family = (String) a.get('family'); o.tech = (String) a.get('tech');
            o.speed = (Integer) a.get('speed'); o.tier = (String) a.get('tier');
            if (pr.containsKey(p.Id)) { o.monthly = pr.get(p.Id)[0]; o.oneTime = pr.get(p.Id)[1]; }
            availability(o, qual);
            for (vlocity_cmt__ProductChildItem__c c : kids.containsKey(p.Id) ? kids.get(p.Id) : new List<vlocity_cmt__ProductChildItem__c>()) {
                Decimal[] cp = pr.get(c.vlocity_cmt__ChildProductId__c);
                o.addons.add(new Map<String, Object>{ 'productId' => c.vlocity_cmt__ChildProductId__c, 'name' => c.vlocity_cmt__ChildProductId__r.Name, 'code' => c.vlocity_cmt__ChildProductId__r.ProductCode,
                    'min' => c.vlocity_cmt__MinQuantity__c, 'max' => c.vlocity_cmt__MaxQuantity__c, 'defaultQty' => c.vlocity_cmt__Quantity__c,
                    'monthly' => cp == null ? null : cp[0], 'oneTime' => cp == null ? null : cp[1] });
            }
            out.add(o);
        }
        return out;
    }
    @TestVisible static void availability(Offer o, Map<String, Object> qual) {
        if (o.family != 'Broadband') return;
        if (qual == null) { o.available = false; o.reason = 'Check service availability at the address first'; return; }
        Boolean fttp = qual.get('fttp') == true, gold = qual.get('gold') == true, sogea = qual.get('sogea') == true;
        Integer max = qual.get('maxSpeed') == null ? 0 : Integer.valueOf(String.valueOf(qual.get('maxSpeed')));
        if (o.tech == 'FTTP' && !fttp) { o.available = false; o.reason = 'Full Fibre is not available at this address'; return; }
        if (o.tech == 'FTTP' && !gold) { o.available = false; o.reason = 'Full Fibre needs a gold address; this address is not gold'; return; }
        if (o.tech == 'SOGEA' && !sogea) { o.available = false; o.reason = 'Standard Fibre is not available at this address'; return; }
        if (o.speed != null && o.speed > max) { o.available = false; o.reason = 'Above the maximum speed at this address (' + max + ' Mbps)'; }
    }

    /* ============================================================ basket (ESM working cart) */
    public static String liveCart(Map<String, Object> s) {
        String c = EsmNx.str(s.get('cartId'));
        if (c == null) return null;
        return [SELECT COUNT() FROM Quote WHERE Id = :c WITH USER_MODE] == 0 ? null : c;
    }
    static String ensureCart(Id quoteId, EsmNx_Desk__c r, Map<String, Object> s) {
        String c = liveCart(s);
        if (c != null) return c;
        c = EsmCwEsm.createWorkingCart(quoteId);
        s.put('cartId', c); save(r, s);
        return c;
    }
    static Id pbe(Id productId) {
        List<PricebookEntry> e = [SELECT Id FROM PricebookEntry WHERE Product2Id = :productId AND Pricebook2.IsStandard = true AND IsActive = true WITH USER_MODE LIMIT 1];
        if (e.isEmpty()) throw new DeskException('This product has no active price book entry.');
        return e[0].Id;
    }
    public static Map<String, Object> addOffer(Id quoteId, String offerId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        Product2 p = [SELECT Id, Name FROM Product2 WHERE Id = :offerId WITH USER_MODE];
        Map<String, Object> a = parse(p.Name);
        String siteId = EsmNx.str(s.get('siteId'));
        Map<String, Object> qual = siteId == null ? null : (Map<String, Object>) ((Map<String, Object>) s.get('qual')).get(siteId);
        Offer o = new Offer(); o.name = p.Name; o.family = a == null ? null : (String) a.get('family'); o.tech = a == null ? null : (String) a.get('tech');
        o.speed = a == null ? null : (Integer) a.get('speed');
        availability(o, qual);
        if (!o.available) throw new DeskException(p.Name + ' cannot be added: ' + o.reason + '.');
        String cart = ensureCart(quoteId, r, s);
        // one broadband and one Digital Voice per site basket: a new one replaces the old one
        for (QuoteLineItem l : roots(cart)) {
            Map<String, Object> la = parse(l.Product2.Name);
            if (la != null && o.family != null && la.get('family') == o.family) deleteItem(cart, l.Id);
        }
        EsmCwEsm.addProduct(cart, pbe(p.Id), true);
        s.put('dirty', true); save(r, s);
        return pending();
    }
    public static Map<String, Object> addAddon(Id quoteId, String rootLineId, String productId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String cart = ensureCart(quoteId, r, s);
        Product2 p = [SELECT Id, ProductCode FROM Product2 WHERE Id = :productId WITH USER_MODE];
        // Complete WiFi and Complete WiFi Plus: one level per offer (MP-RU-05)
        Map<String, String> exclusive = new Map<String, String>{ 'BT_BB_ADD_CWIFI' => 'BT_BB_ADD_CWIFIPLUS', 'BT_BB_ADD_CWIFIPLUS' => 'BT_BB_ADD_CWIFI' };
        if (exclusive.containsKey(p.ProductCode))
            for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND Product2.ProductCode = :exclusive.get(p.ProductCode) AND vlocity_cmt__RootItemId__c = :rootKey(rootLineId) WITH USER_MODE])
                deleteItem(cart, l.Id);
        Map<String, Object> rec = bundleRecord(cart, rootLineId);
        cart('postCartsItems', new Map<String, Object>{ 'cartId' => cart, 'items' => new List<Object>{ new Map<String, Object>{ 'itemId' => String.valueOf(pbe(p.Id)), 'parentRecord' => new Map<String, Object>{ 'records' => new List<Object>{ rec } } } },
            'price' => true, 'validate' => true });
        s.put('dirty', true); save(r, s);
        return pending();
    }
    public static Map<String, Object> setQty(Id quoteId, String rootLineId, String lineId, Integer qty) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String cart = ensureCart(quoteId, r, s);
        Map<String, Object> rec = bundleRecord(cart, rootLineId);
        Map<String, Object> line = findLine(rec, lineId);
        if (line == null) throw new DeskException('That line is not in the product.');
        Object q = line.get('Quantity');
        if (q instanceof Map<String, Object>) ((Map<String, Object>) q).put('value', qty); else line.put('Quantity', qty);
        cart('putCartsItems', new Map<String, Object>{ 'cartId' => cart, 'items' => new Map<String, Object>{ 'records' => new List<Object>{ line } }, 'price' => true, 'validate' => true });
        s.put('dirty', true); save(r, s);
        return pending();
    }
    public static Map<String, Object> setAttr(Id quoteId, String rootLineId, String lineId, String code, String value) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String cart = ensureCart(quoteId, r, s);
        Map<String, Object> p = new Map<String, Object>{ 'cartId' => cart, 'itemId' => lineId, 'attributeCode' => code, 'attributeValue' => value, 'price' => true, 'validate' => true };
        if (rootLineId != null && rootLineId != lineId) p.put('parentLineItemId', rootLineId);
        EsmCwEsm.action('vlocity_cmt__CpqCartUpdateProductAttributesInvocable', p);
        s.put('dirty', true); save(r, s);
        return pending();
    }
    public static Map<String, Object> removeLine(Id quoteId, String lineId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String cart = ensureCart(quoteId, r, s);
        deleteItem(cart, lineId);
        s.put('dirty', true); save(r, s);
        return pending();
    }
    public static Map<String, Object> setVariant(Id quoteId, String variant) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        s.put('variant', variant == 'combinable' ? 'combinable' : 'exclusive');
        String cart = liveCart(s);
        s.put('dirty', true); save(r, s);
        return pending();
    }
    static String rootKey(String lineId) { return [SELECT vlocity_cmt__RootItemId__c FROM QuoteLineItem WHERE Id = :lineId WITH USER_MODE].vlocity_cmt__RootItemId__c; }
    static void deleteItem(String cart, String lineId) { EsmCwEsm.action('vlocity_cmt__CpqCartDeleteItemInvocable', new Map<String, Object>{ 'cartId' => cart, 'itemId' => lineId }); }
    public static List<QuoteLineItem> roots(String quoteOrCart) {
        return [SELECT Id, Product2Id, Product2.Name, Product2.ProductCode, vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE QuoteId = :quoteOrCart AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE ORDER BY vlocity_cmt__LineNumber__c];
    }
    static Map<String, Object> bundleRecord(String cart, String rootLineId) {
        Map<String, Object> res = cart('getCartsItems', new Map<String, Object>{ 'cartId' => cart, 'id' => rootLineId, 'price' => false, 'validate' => false, 'includeAttachment' => false });
        List<Object> recs = EsmNx.listOf(res.get('records'));
        if (recs.isEmpty()) throw new DeskException('ESM did not return the product.');
        return (Map<String, Object>) flat(recs[0]);
    }
    /** ESM's records keep their values under 'fields' inside Apex; the cart API takes them flat, as the browser sees them. */
    public static Object flat(Object o) {
        if (o instanceof List<Object>) { List<Object> out = new List<Object>(); for (Object x : (List<Object>) o) out.add(flat(x)); return out; }
        if (!(o instanceof Map<String, Object>)) return o;
        Map<String, Object> m = (Map<String, Object>) o, out = new Map<String, Object>();
        for (String k : m.keySet()) if (k != 'fields') out.put(k, flat(m.get(k)));
        if (m.get('fields') instanceof Map<String, Object>) { Map<String, Object> f = (Map<String, Object>) m.get('fields'); for (String k : f.keySet()) out.put(k, flat(f.get(k))); }
        return out;
    }
    /** The line with this id anywhere inside the bundle record (ESM nests child lines under lineItems / childProducts / productGroups). */
    @TestVisible static Map<String, Object> findLine(Object node, String lineId) {
        if (node instanceof List<Object>) { for (Object c : (List<Object>) node) { Map<String, Object> f = findLine(c, lineId); if (f != null) return f; } return null; }
        if (!(node instanceof Map<String, Object>)) return null;
        Map<String, Object> m = (Map<String, Object>) node;
        Object id = m.get('Id');
        String idv = id instanceof Map<String, Object> ? EsmNx.str(((Map<String, Object>) id).get('value')) : EsmNx.str(id);
        if (idv != null && idv.length() >= 15 && idv.left(15) == lineId.left(15) && (m.containsKey('Quantity') || m.containsKey('Product2Id') || m.containsKey('actions'))) return m;
        for (String k : m.keySet()) {
            if (k == 'Id' || k == 'actions' || k.endsWith('__r')) continue;
            Object v = m.get(k);
            if (v instanceof Map<String, Object> || v instanceof List<Object>) { Map<String, Object> f = findLine(v, lineId); if (f != null) return f; }
        }
        return null;
    }
    /** ESM's cart operations; an error message from ESM stops the change with ESM's words. */
    static Map<String, Object> cart(String method, Map<String, Object> input) {
        Map<String, Object> out = new Map<String, Object>();
        new vlocity_cmt.CpqAppHandler().invokeMethod(method, input, out, new Map<String, Object>());
        Map<String, Object> j = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(out));
        Object r = j.get('result');
        if (r instanceof Map<String, Object>) {
            for (Object m : EsmNx.listOf(((Map<String, Object>) r).get('messages')))
                if (m instanceof Map<String, Object> && ((Map<String, Object>) m).get('severity') == 'ERROR') throw new DeskException('ESM: ' + ((Map<String, Object>) m).get('message'));
            return (Map<String, Object>) r;
        }
        return j;
    }

    /* ============================================================ lines (basket or the site's lines on the quote) */
    public static Map<String, Object> lines(String quoteOrCart, String memberId) {
        String q = 'SELECT Id, Product2Id, Product2.Name, Product2.ProductCode, Quantity, vlocity_cmt__LineNumber__c, vlocity_cmt__ParentItemId__c, vlocity_cmt__RecurringCharge__c, ' +
            'vlocity_cmt__RecurringTotal__c, vlocity_cmt__OneTimeCharge__c, vlocity_cmt__OneTimeTotal__c, vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE QuoteId = :quoteOrCart' +
            (memberId == null ? '' : ' AND vlocity_cmt__QuoteMemberId__c = :memberId') + ' ORDER BY vlocity_cmt__LineNumber__c LIMIT 500';
        List<QuoteLineItem> ls = (List<QuoteLineItem>) Database.queryWithBinds(q, new Map<String, Object>{ 'quoteOrCart' => quoteOrCart, 'memberId' => memberId }, AccessLevel.USER_MODE);
        Set<Id> ids = new Set<Id>(); Set<Id> prods = new Set<Id>();
        for (QuoteLineItem l : ls) { ids.add(l.Id); prods.add(l.Product2Id); }
        Map<Id, Decimal[]> listPrices = prices(prods);
        Map<Id, List<Object>> adj = new Map<Id, List<Object>>();
        for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT Id, vlocity_cmt__QuoteItemId__c, vlocity_cmt__AdjustmentValue__c, vlocity_cmt__PricingVariableCode__c, vlocity_cmt__PromotionId__c, vlocity_cmt__PromotionId__r.Name, vlocity_cmt__PromotionId__r.vlocity_cmt__Code__c
                                                         FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__c IN :ids WITH USER_MODE]) {
            if (!adj.containsKey(a.vlocity_cmt__QuoteItemId__c)) adj.put(a.vlocity_cmt__QuoteItemId__c, new List<Object>());
            adj.get(a.vlocity_cmt__QuoteItemId__c).add(new Map<String, Object>{ 'id' => a.Id, 'value' => a.vlocity_cmt__AdjustmentValue__c, 'variable' => a.vlocity_cmt__PricingVariableCode__c,
                'promotion' => a.vlocity_cmt__PromotionId__r?.Name, 'promotionCode' => a.vlocity_cmt__PromotionId__r?.vlocity_cmt__Code__c });
        }
        List<Object> rootsOut = new List<Object>(); Map<String, Map<String, Object>> byNum = new Map<String, Map<String, Object>>();
        Decimal monthly = 0, oneTime = 0, monthlyList = 0;
        for (QuoteLineItem l : ls) {
            Decimal[] lp = listPrices.get(l.Product2Id);
            Map<String, Object> m = new Map<String, Object>{ 'id' => l.Id, 'productId' => l.Product2Id, 'name' => l.Product2.Name, 'code' => l.Product2.ProductCode, 'quantity' => l.Quantity,
                'lineNumber' => l.vlocity_cmt__LineNumber__c, 'monthly' => own(l.vlocity_cmt__RecurringCharge__c, l.Quantity), 'oneTime' => own(l.vlocity_cmt__OneTimeCharge__c, l.Quantity),
                'monthlyTotal' => l.vlocity_cmt__RecurringTotal__c, 'oneTimeTotal' => l.vlocity_cmt__OneTimeTotal__c,
                'monthlyList' => lp == null || lp[0] == null ? null : lp[0] * (l.Quantity == null ? 1 : l.Quantity), 'adjustments' => adj.containsKey(l.Id) ? adj.get(l.Id) : new List<Object>(),
                'children' => new List<Object>(), 'memberId' => l.vlocity_cmt__QuoteMemberId__c };
            if (l.vlocity_cmt__ParentItemId__c == null) {   // a product's total already includes its add-ons
                if (l.vlocity_cmt__RecurringTotal__c != null) monthly += l.vlocity_cmt__RecurringTotal__c;
                if (l.vlocity_cmt__OneTimeTotal__c != null) oneTime += l.vlocity_cmt__OneTimeTotal__c;
            }
            if (m.get('monthlyList') != null) monthlyList += (Decimal) m.get('monthlyList');
            String num = l.vlocity_cmt__LineNumber__c == null ? '' : l.vlocity_cmt__LineNumber__c;
            byNum.put(num, m);
            String parentNum = num.contains('.') ? num.substringBeforeLast('.') : null;
            if (parentNum != null && byNum.containsKey(parentNum)) ((List<Object>) byNum.get(parentNum).get('children')).add(m);
            else if (l.vlocity_cmt__ParentItemId__c == null) rootsOut.add(m);
        }
        return new Map<String, Object>{ 'roots' => rootsOut, 'monthly' => monthly, 'oneTime' => oneTime, 'monthlyList' => monthlyList, 'count' => ls.size() };
    }

    static Decimal own(Decimal unit, Decimal qty) { return unit == null ? null : unit * (qty == null ? 1 : qty); }

    /* ============================================================ meal deal */
    static Map<String, vlocity_cmt__Promotion__c> promos() {
        Map<String, vlocity_cmt__Promotion__c> out = new Map<String, vlocity_cmt__Promotion__c>();
        Set<String> codes = new Set<String>(MEAL_CODES); codes.add(LAUNCH_CODE);
        for (vlocity_cmt__Promotion__c p : [SELECT Id, Name, vlocity_cmt__Code__c, vlocity_cmt__CannotBeCombined__c, vlocity_cmt__Description__c FROM vlocity_cmt__Promotion__c
                                            WHERE vlocity_cmt__Code__c IN :codes AND vlocity_cmt__IsActive__c = true WITH USER_MODE]) out.put(p.vlocity_cmt__Code__c, p);
        return out;
    }
    /** The promotion's time plan (how long: total duration and unit) and time policy (from when to when), from its price adjustments in the catalogue. */
    public static Map<String, Object> timing(Id promotionId) {
        for (vlocity_cmt__PriceListEntry__c e : [SELECT vlocity_cmt__TimePlanId__r.Name, vlocity_cmt__TimePlanId__r.vlocity_cmt__TotalDuration__c, vlocity_cmt__TimePlanId__r.vlocity_cmt__TotalDurationUoM__c,
                                                        vlocity_cmt__TimePolicyId__r.Name, vlocity_cmt__TimePolicyId__r.vlocity_cmt__StartTimePolicy__c, vlocity_cmt__TimePolicyId__r.vlocity_cmt__EndTimePolicy__c
                                                 FROM vlocity_cmt__PriceListEntry__c WHERE vlocity_cmt__PromotionId__c = :promotionId AND vlocity_cmt__TimePlanId__c != null WITH USER_MODE LIMIT 1]) {
            Decimal d = e.vlocity_cmt__TimePlanId__r.vlocity_cmt__TotalDuration__c; String uom = e.vlocity_cmt__TimePlanId__r.vlocity_cmt__TotalDurationUoM__c;
            Integer months = d == null ? null : uom != null && uom.startsWithIgnoreCase('Year') ? d.intValue() * 12 : d.intValue();
            return new Map<String, Object>{ 'months' => months, 'timePlan' => e.vlocity_cmt__TimePlanId__r.Name, 'timePolicy' => e.vlocity_cmt__TimePolicyId__r?.Name,
                'startPolicy' => e.vlocity_cmt__TimePolicyId__r?.vlocity_cmt__StartTimePolicy__c, 'endPolicy' => e.vlocity_cmt__TimePolicyId__r?.vlocity_cmt__EndTimePolicy__c };
        }
        return new Map<String, Object>();   // no time plan: the reduction has no end date (for example the launch offer)
    }
    /** percentage of the promotion's first adjustment (pricing element), e.g. -20 */
    static Decimal pct(Id promotionId, Decimal fallback) {
        for (vlocity_cmt__PriceListEntry__c e : [SELECT vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c FROM vlocity_cmt__PriceListEntry__c WHERE vlocity_cmt__PromotionId__c = :promotionId
                                                 AND vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c != null WITH USER_MODE LIMIT 1]) return e.vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c;
        return fallback;
    }
    static Map<String, Object> promotionInfo() {
        Map<String, Object> out = new Map<String, Object>();
        for (vlocity_cmt__Promotion__c p : promos().values())
            out.put(p.vlocity_cmt__Code__c, new Map<String, Object>{ 'id' => p.Id, 'name' => p.Name, 'pct' => pct(p.Id, null), 'exclusive' => p.vlocity_cmt__CannotBeCombined__c == true });
        return out;
    }
    static Boolean isFamily(QuoteLineItem l, String family) { Map<String, Object> a = parse(l.Product2.Name); return a != null && a.get('family') == family; }
    /** After a basket change: the page then asks for the meal-deal steps (each one ESM action, to stay within ESM's limits per request). */
    static Map<String, Object> pending() { return new Map<String, Object>{ 'ok' => true, 'next' => 'mealdeal' }; }
    /**
     * One step towards the rule (meal deal only with broadband AND Digital Voice; launch offer only when it may combine); returns done=true
     * when the cart is in line. Each call does at most one ESM action.
     */
    public static Map<String, Object> mealDealStep(Id quoteId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String cart = liveCart(s);
        if (cart == null) return new Map<String, Object>{ 'done' => true };
        String did = mealDealOneStep(cart, s);
        save(r, s);
        return new Map<String, Object>{ 'done' => did == null, 'step' => did };
    }
    @TestVisible static String mealDealOneStep(String cart, Map<String, Object> s) {
        List<QuoteLineItem> rs = roots(cart);
        QuoteLineItem bb, dv;
        for (QuoteLineItem l : rs) { if (isFamily(l, 'Broadband')) bb = l; else if (isFamily(l, 'Digital Voice')) dv = l; }
        Boolean eligible = bb != null && dv != null;
        String variant = EsmNx.str(s.get('variant')) == 'combinable' ? 'BT_MEALDEAL_COMB' : 'BT_MEALDEAL_EXCL';
        Map<String, vlocity_cmt__Promotion__c> ps = promos();
        Map<String, Object> md = s.get('mealDeal') instanceof Map<String, Object> ? (Map<String, Object>) s.get('mealDeal') : null;
        Map<String, Object> ld = s.get('launch') instanceof Map<String, Object> ? (Map<String, Object>) s.get('launch') : null;
        Set<String> present = new Set<String>(); for (QuoteLineItem l : rs) present.add(String.valueOf(l.Id));
        // 1 a meal deal that no longer fits goes
        if (md != null && (!eligible || md.get('code') != variant || !linesPresent(md, present))) { removeDeal(cart, md); s.put('mealDeal', null); s.put('dirty', true); return 'Meal deal removed'; }
        Boolean launchAllowed = bb != null && bb.Product2.Name.startsWith('Full Fibre 500') && (!eligible || variant == 'BT_MEALDEAL_COMB') && ps.containsKey(LAUNCH_CODE);
        if (ld != null && (!launchAllowed || ld.get('lineId') != String.valueOf(bb?.Id))) { removeDeal(cart, ld); s.put('launch', null); s.put('dirty', true); return 'Launch offer removed'; }
        // 2 the meal deal, then the launch offer, one ESM action per step
        if (eligible && md == null && ps.containsKey(variant)) { s.put('mealDeal', startDeal(cart, ps.get(variant), new List<QuoteLineItem>{ bb, dv }, s)); s.put('dirty', true); return 'Meal deal applied'; }
        if (md != null && !EsmNx.listOf(md.get('todo')).isEmpty()) { adjustNext(cart, md, -20); s.put('dirty', true); return 'Meal deal on a line'; }
        if (launchAllowed && ld == null) { Map<String, Object> nd = startDeal(cart, ps.get(LAUNCH_CODE), new List<QuoteLineItem>{ bb }, s); nd.put('lineId', String.valueOf(bb.Id)); s.put('launch', nd); s.put('dirty', true); return 'Launch offer applied'; }
        if (ld != null && !EsmNx.listOf(ld.get('todo')).isEmpty()) { adjustNext(cart, ld, -15); s.put('dirty', true); return 'Launch offer on the line'; }
        // 3 price once
        if (s.get('dirty') == true) { EsmCwEsm.reprice(cart, 3); s.put('dirty', false); return 'Priced'; }
        return null;
    }
    static Boolean linesPresent(Map<String, Object> d, Set<String> present) {
        for (Object o : EsmNx.listOf(d.get('lines'))) if (!present.contains(String.valueOf(o))) return false;
        return true;
    }
    /** ESM's promotion action (unless ESM refused promotions earlier on this desk sale); when refused, the lines are queued for the promotion's percentage as adjustments. */
    static Map<String, Object> startDeal(String cart, vlocity_cmt__Promotion__c p, List<QuoteLineItem> ls, Map<String, Object> s) {
        List<Object> lineIds = new List<Object>(); for (QuoteLineItem l : ls) lineIds.add(String.valueOf(l.Id));
        Map<String, Object> md = new Map<String, Object>{ 'code' => p.vlocity_cmt__Code__c, 'name' => p.Name, 'appliedAt' => System.now(), 'lines' => lineIds };
        md.putAll(timing(p.Id));   // how long and from when: the promotion's time plan and time policy, from the catalogue
        if (s.get('promoRefused') != true) {
            try {
                cart('postCartsPromoItems', new Map<String, Object>{ 'cartId' => cart, 'promotionId' => String.valueOf(p.Id), 'items' => new List<Object>{ new Map<String, Object>{ 'itemId' => String.valueOf(p.Id) } }, 'price' => false, 'validate' => false });
                if ([SELECT COUNT() FROM vlocity_cmt__QuoteAppliedPromotion__c WHERE vlocity_cmt__QuoteId__c = :cart AND vlocity_cmt__PromotionId__c = :p.Id WITH USER_MODE] > 0) { md.put('mode', 'promotion'); return md; }
                md.put('note', 'ESM accepted the promotion but did not apply it to these lines');
            } catch (Exception e) { md.put('note', 'ESM did not apply the promotion: ' + e.getMessage().replace('ESM: ', '')); }
            s.put('promoRefused', true);
        } else md.put('note', 'ESM did not apply the promotion earlier on this sale');
        md.put('mode', 'adjustment'); md.put('pct', pct(p.Id, null)); md.put('todo', lineIds.clone()); md.put('adjustments', new List<Object>());
        return md;
    }
    static void adjustNext(String cart, Map<String, Object> d, Decimal fallbackPct) {
        List<Object> todo = EsmNx.listOf(d.get('todo'));
        String lineId = String.valueOf(todo.remove(0));
        Decimal v = d.get('pct') == null ? fallbackPct : (Decimal) (d.get('pct') instanceof Decimal ? d.get('pct') : Decimal.valueOf(String.valueOf(d.get('pct'))));
        EsmCwEsm.action('vlocity_cmt__CpqCartApplyAdjustmentInvocable', new Map<String, Object>{ 'cartId' => cart, 'id' => lineId, 'AdjustmentMethod' => 'Percent',
            'AdjustmentValue' => v.intValue(), 'Field' => 'vlocity_cmt__RecurringCharge__c', 'PricingVariableCode' => 'REC_MNTH_STD_PRC' });
        List<Object> adj = EsmNx.listOf(d.get('adjustments'));
        for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT Id FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__c = :lineId AND vlocity_cmt__AdjustmentValue__c = :v WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1])
            adj.add(new Map<String, Object>{ 'lineId' => lineId, 'adjustmentId' => String.valueOf(a.Id) });
        d.put('todo', todo); d.put('adjustments', adj);
    }
    static void removeDeal(String cart, Map<String, Object> d) {
        if (d == null) return;
        if (d.get('mode') == 'promotion') {
            for (vlocity_cmt__QuoteAppliedPromotion__c a : [SELECT Id FROM vlocity_cmt__QuoteAppliedPromotion__c WHERE vlocity_cmt__QuoteId__c = :cart AND vlocity_cmt__PromotionId__r.vlocity_cmt__Code__c = :EsmNx.str(d.get('code')) WITH USER_MODE])
                EsmCwEsm.ip('ESM_DeleteAppliedPromotions', new Map<String, Object>{ 'cartId' => cart, 'id' => String.valueOf(a.Id), 'isAsync' => false });
        } else {
            for (Object o : EsmNx.listOf(d.get('adjustments'))) {
                Map<String, Object> a = (Map<String, Object>) o;
                try { cart('deleteAdjustment', new Map<String, Object>{ 'cartId' => cart, 'id' => a.get('lineId'), 'adjustmentId' => a.get('adjustmentId'), 'deleteAdjustment' => true }); } catch (Exception e) { /* line already gone with its adjustment */ }
            }
        }
    }
    static void clearMealDeal(String cart, Map<String, Object> s) {
        if (s.get('mealDeal') instanceof Map<String, Object>) removeDeal(cart, (Map<String, Object>) s.get('mealDeal'));
        s.put('mealDeal', null);
    }
    static Map<String, Object> mealDealState(String quoteOrCart, Map<String, Object> ls, Map<String, Object> s) {
        Boolean bb = false, dv = false;
        if (ls != null) for (Object o : EsmNx.listOf(ls.get('roots'))) { Map<String, Object> a = parse(EsmNx.str(((Map<String, Object>) o).get('name'))); if (a != null) { if (a.get('family') == 'Broadband') bb = true; if (a.get('family') == 'Digital Voice') dv = true; } }
        Map<String, Object> md = s.get('mealDeal') instanceof Map<String, Object> ? (Map<String, Object>) s.get('mealDeal') : null;
        Map<String, Object> out = new Map<String, Object>{ 'eligible' => bb && dv, 'hasBroadband' => bb, 'hasVoice' => dv, 'variant' => s.get('variant'), 'applied' => md, 'launch' => s.get('launch') };
        // start from the time policy (Purchase Date = when the deal was applied; Activation Date = the activation date booked), length from the time plan
        Object at = md == null ? null : md.get('appliedAt');
        if (md != null && md.get('startPolicy') != null && String.valueOf(md.get('startPolicy')).containsIgnoreCase('activation') && s.get('crd') != null) at = String.valueOf(s.get('crd')) + 'T00:00:00.000Z';
        Integer months = md == null || md.get('months') == null ? null : Integer.valueOf(String.valueOf(md.get('months')));
        if (at != null && months != null) { try { out.put('endsOn', ((Datetime) JSON.deserialize('"' + String.valueOf(at) + '"', Datetime.class)).date().addMonths(months)); } catch (Exception e) { } }
        return out;
    }

    /* ============================================================ confirm basket, reopen */
    public static Map<String, Object> confirm(Id quoteId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String cart = liveCart(s), siteId = EsmNx.str(s.get('siteId'));
        if (cart == null || roots(cart).isEmpty()) throw new DeskException('Add at least one product first.');
        if (siteId == null) throw new DeskException('Choose the site first.');
        if (s.get('employees') == null) { Quote qa = [SELECT Account.NumberOfEmployees FROM Quote WHERE Id = :quoteId WITH USER_MODE]; if (qa.Account?.NumberOfEmployees != null) s.put('employees', qa.Account.NumberOfEmployees); }
        if (s.get('employees') == null) throw new DeskException('Enter the company size first.');
        Integer emp = Integer.valueOf(String.valueOf(s.get('employees')));
        if (emp < 10 && String.isBlank(EsmNx.str(s.get('crd')))) throw new DeskException('Book the activation date first: for companies with fewer than 10 employees it is needed before the contract (PCI rule).');
        List<Object> snapshot = new List<Object>();
        for (Object o : EsmNx.listOf(lines(cart, null).get('roots'))) snapshot.add(o);
        EsmCwEsm.applyToQuote(quoteId, cart, new List<String>(), new List<String>{ siteId }, false);
        try { EsmCwEsm.discardCart(quoteId, cart); } catch (Exception e) { }
        Quote q = [SELECT QuoteNumber FROM Quote WHERE Id = :quoteId WITH USER_MODE];
        if (s.get('masterRef') == null) s.put('masterRef', 'BT-' + q.QuoteNumber);
        s.put('cartId', null); s.put('basketSnapshot', snapshot); s.put('confirmedAt', System.now());
        save(r, s);
        return view(quoteId);
    }
    /** Change the commercials after confirming (CM-02): the site's lines go back into a working cart; a new contract is needed. */
    public static Map<String, Object> reopen(Id quoteId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String siteId = EsmNx.str(s.get('siteId'));
        List<QuoteLineItem> rs = [SELECT Id, Product2Id FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__QuoteMemberId__c = :siteId AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE];
        Map<String, Object> snapshot = lines(quoteId, siteId);
        String cart = EsmCwEsm.createWorkingCart(quoteId);
        s.put('cartId', cart);
        for (Object o : EsmNx.listOf(snapshot.get('roots'))) {
            Map<String, Object> root = (Map<String, Object>) o;
            EsmCwEsm.addProduct(cart, pbe((Id) String.valueOf(root.get('productId'))), false);
        }
        // optional add-ons and quantities as they were
        Map<Id, QuoteLineItem> newRoots = new Map<Id, QuoteLineItem>();
        for (QuoteLineItem l : roots(cart)) newRoots.put(l.Product2Id, l);
        for (Object o : EsmNx.listOf(snapshot.get('roots'))) {
            Map<String, Object> root = (Map<String, Object>) o; QuoteLineItem nr = newRoots.get((Id) String.valueOf(root.get('productId'))); if (nr == null) continue;
            Set<Id> present = new Set<Id>();
            for (QuoteLineItem c : [SELECT Product2Id FROM QuoteLineItem WHERE QuoteId = :cart AND vlocity_cmt__RootItemId__c = :rootKey(nr.Id) WITH USER_MODE]) present.add(c.Product2Id);
            for (Object co : EsmNx.listOf(root.get('children'))) {
                Map<String, Object> c = (Map<String, Object>) co; Id pid = (Id) String.valueOf(c.get('productId'));
                if (!present.contains(pid)) {
                    Map<String, Object> rec = bundleRecord(cart, nr.Id);
                    cart('postCartsItems', new Map<String, Object>{ 'cartId' => cart, 'items' => new List<Object>{ new Map<String, Object>{ 'itemId' => String.valueOf(pbe(pid)), 'parentRecord' => new Map<String, Object>{ 'records' => new List<Object>{ rec } } } }, 'price' => false, 'validate' => true });
                }
            }
        }
        // quantities as they were (users, handsets, numbers)
        for (Object o : EsmNx.listOf(snapshot.get('roots'))) restoreQty(cart, newRoots.get((Id) String.valueOf(((Map<String, Object>) o).get('productId'))), EsmNx.listOf(((Map<String, Object>) o).get('children')));
        if (!rs.isEmpty()) { List<String> ids = new List<String>(); for (QuoteLineItem l : rs) ids.add(l.Id); EsmCwEsm.deleteLines(quoteId, ids); }
        s.put('mealDeal', null); s.put('launch', null); s.put('dirty', true);
        Map<String, Object> c = (Map<String, Object>) s.get('contract');
        if (c != null && c.get('status') != null) { c.put('status', 'Superseded'); addHistory(s, c); s.put('contract', null); }
        save(r, s);
        return pending();
    }

    static void restoreQty(String cart, QuoteLineItem nr, List<Object> children) {
        if (nr == null) return;
        for (Object co : children) { Map<String, Object> c = (Map<String, Object>) co; Decimal q = c.get('quantity') == null ? 1 : Decimal.valueOf(String.valueOf(c.get('quantity'))); if (q <= 1) continue;
            List<QuoteLineItem> cl = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND Product2Id = :((Id) String.valueOf(c.get('productId'))) AND vlocity_cmt__RootItemId__c = :rootKey(nr.Id) WITH USER_MODE LIMIT 1]; Map<String, Object> line = cl.isEmpty() ? null : findLine(bundleRecord(cart, nr.Id), cl[0].Id); if (line == null) continue;
            if (line.get('Quantity') instanceof Map<String, Object>) ((Map<String, Object>) line.get('Quantity')).put('value', q.intValue()); else line.put('Quantity', q.intValue()); cart('putCartsItems', new Map<String, Object>{ 'cartId' => cart, 'items' => new Map<String, Object>{ 'records' => new List<Object>{ line } }, 'price' => false, 'validate' => true }); }
    }

    /* ============================================================ contract */
    static List<Object> fingerprint(Map<String, Object> onQuote) {
        List<Object> out = new List<Object>();
        if (onQuote == null) return out;
        for (Object o : EsmNx.listOf(onQuote.get('roots'))) addPrint((Map<String, Object>) o, out);
        return out;
    }
    static void addPrint(Map<String, Object> l, List<Object> out) {
        out.add(EsmNx.str(l.get('code')) + '|' + l.get('quantity') + '|' + money(l.get('monthly')) + '|' + money(l.get('oneTime')));
        for (Object c : EsmNx.listOf(l.get('children'))) addPrint((Map<String, Object>) c, out);
    }
    static String money(Object o) { return o == null ? '0.00' : ((Decimal) (o instanceof Decimal ? o : Decimal.valueOf(String.valueOf(o)))).setScale(2).toPlainString(); }
    public static Map<String, Object> sendContract(Id quoteId, Map<String, Object> b) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        Boolean multi = isMulti(quoteId);
        Map<String, Object> onQuote = lines(quoteId, multi ? null : EsmNx.str(s.get('siteId')));
        if (EsmNx.listOf(onQuote.get('roots')).isEmpty()) throw new DeskException(multi ? 'Put the offers on the sites first: the contract shows every site\'s products.' : 'Confirm the basket first: the contract shows the products on the site.');
        // a price below the catalogue is approved before the contract goes out
        Map<String, Object> apprNow = multi ? EsmNx_Sites.currentApproval(quoteId) : deskApproval(quoteId, s);
        if (!EsmNx_Sites.isApproved(EsmNx.str(apprNow.get('status')))) throw new DeskException('The quote needs approval before the contract goes out: ' + apprNow.get('status') + '. Request it from the Approval step.');
        String contact = EsmNx.str(b.get('contactName')), email = EsmNx.str(b.get('contactEmail')), channel = EsmNx.str(b.get('channel')) == 'sms' ? 'sms' : 'email';
        if (String.isBlank(contact) || String.isBlank(email)) throw new DeskException('Choose the contact who signs and where to send the contract.');
        Map<String, Object> old = (Map<String, Object>) s.get('contract');
        if (old != null) { old.put('status', 'Superseded'); addHistory(s, old); }
        Datetime now = System.now();
        // Contract Id (assumption until BT confirms; broadband uses "AGT"): AGT + quote number + contract version; the Customer Order
        // Reference is BT + Contract Id, shown on the contract, the orders and every message
        Integer version = EsmNx.listOf(s.get('contractHistory')).size() + 1;
        String qNumber = [SELECT QuoteNumber FROM Quote WHERE Id = :quoteId WITH USER_MODE].QuoteNumber;
        String contractId = 'AGT' + qNumber + '-' + version;
        s.put('masterRef', 'BT-' + contractId);
        EsmNx_References.onSent(quoteId, 'BT-' + contractId);   // searchable on the quote
        Map<String, Object> c = new Map<String, Object>{ 'id' => contractId, 'version' => version, 'status' => 'Sent', 'sentAt' => now, 'validUntil' => now.addHours(24),
            'contactName' => contact, 'contactEmail' => email, 'channel' => channel, 'lines' => onQuote.get('roots'), 'monthly' => onQuote.get('monthly'), 'oneTime' => onQuote.get('oneTime'),
            'mealDeal' => s.get('mealDeal'), 'launch' => s.get('launch'), 'fingerprint' => fingerprint(onQuote), 'masterRef' => s.get('masterRef'), 'crd' => s.get('crd') };
        if (multi) { c.put('sites', siteSummary(quoteId, onQuote)); c.put('lines', null); c.put('scope', 'multisite'); }   // one contract at master level for every site
        EsmNx_DeskCheckout.onContractSent(quoteId, s, c, b);
        s.put('contract', c);
        save(r, s);
        return view(quoteId);
    }
    /** Each site on the contract: its site group, products and prices (the contract is one document at master level). */
    public static List<Object> siteSummary(Id quoteId, Map<String, Object> onQuote) {
        Map<Id, vlocity_cmt__QuoteMember__c> ms = new Map<Id, vlocity_cmt__QuoteMember__c>([SELECT Id, Name, vlocity_cmt__Title__c, Site_Group__c, vlocity_cmt__City__c FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE LIMIT 2000]);
        Map<String, Map<String, Object>> perSite = new Map<String, Map<String, Object>>();
        for (Object o : EsmNx.listOf(onQuote.get('roots'))) {
            Map<String, Object> l = (Map<String, Object>) o; String mid = EsmNx.str(l.get('memberId')); if (mid == null) mid = 'quote';
            if (!perSite.containsKey(mid)) {
                vlocity_cmt__QuoteMember__c m = mid == 'quote' ? null : ms.get(mid);
                perSite.put(mid, new Map<String, Object>{ 'id' => mid, 'name' => m == null ? 'Shared lines' : (String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name), 'group' => m?.Site_Group__c, 'city' => m?.vlocity_cmt__City__c,
                    'products' => new List<Object>(), 'monthly' => (Decimal) 0, 'oneTime' => (Decimal) 0 });
            }
            Map<String, Object> e = perSite.get(mid);
            ((List<Object>) e.get('products')).add(l.get('name'));
            e.put('monthly', (Decimal) e.get('monthly') + (l.get('monthlyTotal') == null ? 0 : (Decimal) l.get('monthlyTotal')));
            e.put('oneTime', (Decimal) e.get('oneTime') + (l.get('oneTimeTotal') == null ? 0 : (Decimal) l.get('oneTimeTotal')));
        }
        return perSite.values();
    }
    /** The customer's signature (simulated e-signature until the BT interface is connected). */
    public static Map<String, Object> sign(Id quoteId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        Map<String, Object> c = (Map<String, Object>) s.get('contract');
        if (c == null) throw new DeskException('Send the contract first.');
        Map<String, Object> cs = contractState(s, lines(quoteId, scope(quoteId, s)));
        if (cs.get('status') == 'Expired') throw new DeskException('The contract has expired (24 hours). Send it again.');
        if (cs.get('status') == 'Out of date') throw new DeskException('The basket changed after the contract was sent. Send a new contract.');
        c.put('status', 'Signed'); c.put('signedAt', System.now());
        EsmNx_DeskCheckout.onSigned(quoteId, s);
        save(r, s);
        return view(quoteId);
    }
    /** Withdraws a sent contract (undo of sending it): it stays in the history as superseded. */
    public static Map<String, Object> withdrawContract(Id quoteId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        Map<String, Object> c = (Map<String, Object>) s.get('contract');
        if (c != null && c.get('status') != 'Signed') { c.put('status', 'Superseded'); addHistory(s, c); s.put('contract', null); save(r, s); }
        return new Map<String, Object>{ 'withdrawn' => c != null };
    }
    static void addHistory(Map<String, Object> s, Map<String, Object> c) {
        List<Object> h = EsmNx.listOf(s.get('contractHistory'));
        Map<String, Object> slim = new Map<String, Object>{ 'id' => c.get('id'), 'status' => c.get('status'), 'sentAt' => c.get('sentAt'), 'signedAt' => c.get('signedAt'), 'monthly' => c.get('monthly'), 'at' => System.now() };
        h.add(slim); s.put('contractHistory', h);
    }
    public static Map<String, Object> contractState(Map<String, Object> s, Map<String, Object> onQuote) {
        Map<String, Object> c = (Map<String, Object>) s.get('contract');
        if (c == null) return new Map<String, Object>{ 'status' => 'None', 'history' => s.get('contractHistory') };
        Map<String, Object> out = new Map<String, Object>(c);
        String status = EsmNx.str(c.get('status'));
        Boolean same = JSON.serialize(fingerprint(onQuote)) == JSON.serialize(c.get('fingerprint'));
        if (!same) status = 'Out of date';
        else if (status == 'Sent') {
            try { Datetime vu = (Datetime) JSON.deserialize('"' + String.valueOf(c.get('validUntil')) + '"', Datetime.class); if (System.now() > vu) status = 'Expired'; } catch (Exception e) { }
        }
        out.put('status', status); out.remove('fingerprint'); out.put('history', s.get('contractHistory'));
        return out;
    }

    /* ============================================================ configuration (non-commercial) and blockers */
    static final List<String> BB_REQUIRED = new List<String>{ 'siteContact', 'sitePhone', 'hubDelivery', 'accessInfo' };
    static final List<String> DV_REQUIRED = new List<String>{ 'numberChoice', 'areaCode', 'directory', 'emergencyAddress' };
    public static Map<String, Object> saveConfig(Id quoteId, Map<String, Object> b) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        Map<String, Object> cfg = s.get('config') instanceof Map<String, Object> ? (Map<String, Object>) s.get('config') : new Map<String, Object>();
        Map<String, Object> incoming = b.get('config') instanceof Map<String, Object> ? (Map<String, Object>) b.get('config') : new Map<String, Object>();
        cfg.putAll(incoming);
        s.put('config', cfg);
        save(r, s);
        return view(quoteId);
    }
    public static List<Object> missingConfig(Map<String, Object> s, Map<String, Object> onQuote) {
        Map<String, Object> cfg = s.get('config') instanceof Map<String, Object> ? (Map<String, Object>) s.get('config') : new Map<String, Object>();
        Boolean bb = false, dv = false;
        if (onQuote != null) for (Object o : EsmNx.listOf(onQuote.get('roots'))) { Map<String, Object> a = parse(EsmNx.str(((Map<String, Object>) o).get('name'))); if (a != null) { if (a.get('family') == 'Broadband') bb = true; if (a.get('family') == 'Digital Voice') dv = true; } }
        List<Object> miss = new List<Object>();
        Map<String, String> labels = new Map<String, String>{ 'siteContact' => 'Broadband: site contact', 'sitePhone' => 'Broadband: site contact phone', 'hubDelivery' => 'Broadband: hub delivery address',
            'accessInfo' => 'Broadband: hazards and site access', 'numberChoice' => 'Digital Voice: keep or new number', 'areaCode' => 'Digital Voice: area code', 'directory' => 'Digital Voice: directory listing',
            'emergencyAddress' => 'Digital Voice: emergency services address', 'donor' => 'Digital Voice: current provider for number porting' };
        if (bb) for (String k : BB_REQUIRED) if (String.isBlank(EsmNx.str(cfg.get(k)))) miss.add(labels.get(k));
        if (dv) { for (String k : DV_REQUIRED) if (String.isBlank(EsmNx.str(cfg.get(k)))) miss.add(labels.get(k));
                  if (EsmNx.str(cfg.get('numberChoice')) == 'Keep my number' && String.isBlank(EsmNx.str(cfg.get('donor')))) miss.add(labels.get('donor')); }
        return miss;
    }
    public static List<Object> blockers(Map<String, Object> s, Map<String, Object> onQuote) {
        List<Object> out = new List<Object>();
        if (onQuote == null || EsmNx.listOf(onQuote.get('roots')).isEmpty()) { out.add('Confirm the basket (products on the site)'); return out; }
        String cs = EsmNx.str(contractState(s, onQuote).get('status'));
        if (cs == 'None') out.add('Send the contract');
        else if (cs == 'Sent') out.add('Waiting for the customer to sign the contract');
        else if (cs == 'Expired') out.add('The contract expired: send it again');
        else if (cs == 'Out of date') out.add('The basket no longer matches the signed contract: send a new contract');
        for (Object m : missingConfig(s, onQuote)) out.add('Missing: ' + m);
        out.addAll(EsmNx_DeskCheckout.blockers(s, onQuote));
        return out;
    }
    /** For the order step: the desk's reasons to hold the order (empty when it may be submitted). */
    public static List<Object> submitBlockers(Id quoteId) {
        List<EsmNx_Desk__c> rs = [SELECT Id, State__c FROM EsmNx_Desk__c WHERE Quote__c = :quoteId WITH USER_MODE LIMIT 1];
        if (rs.isEmpty()) return new List<Object>();
        Map<String, Object> s = st(rs[0]);
        // desk rules only for a desk sale (basket confirmed or qualified on this page); multi-site quotes have their own checks
        Boolean desk = s.get('confirmedAt') != null || s.get('masterRef') != null || (s.get('qual') instanceof Map<String, Object> && !((Map<String, Object>) s.get('qual')).isEmpty());
        if (isMulti(quoteId)) {   // multi-site: planning, dates and approval per site, then one contract, billing and credit check for the quote
            List<Object> out = EsmNx_Sites.submitBlockers(quoteId);
            out.addAll(multiBlockers(s, lines(quoteId, null)));
            return out;
        }
        if (!desk) return EsmNx_Sites.submitBlockers(quoteId);
        List<Object> out = blockers(s, lines(quoteId, EsmNx.str(s.get('siteId'))));
        Map<String, Object> a = deskApproval(quoteId, s);
        if (!EsmNx_Sites.isApproved(EsmNx.str(a.get('status')))) out.add('Approval: ' + a.get('status') + ' (' + String.join(EsmNx.listOf(a.get('reasons')), ', ') + ')');
        return out;
    }
    public static List<Object> multiBlockers(Map<String, Object> s, Map<String, Object> onQuote) {
        List<Object> out = new List<Object>();
        if (EsmNx.listOf(onQuote.get('roots')).isEmpty()) return out;
        String cs = EsmNx.str(contractState(s, onQuote).get('status'));
        if (cs == 'None') out.add('Send the contract');
        else if (cs == 'Sent') out.add('Waiting for the customer to sign the contract');
        else if (cs == 'Expired') out.add('The contract expired: send it again');
        else if (cs == 'Out of date') out.add('The sites\' products no longer match the signed contract: send a new contract');
        out.addAll(EsmNx_DeskCheckout.blockers(s, onQuote));
        return out;
    }
    public static Map<String, Object> reset(Id quoteId) {
        EsmNx_Desk__c r = rec(quoteId); Map<String, Object> s = st(r);
        String cart = liveCart(s);
        if (cart != null) try { EsmCwEsm.discardCart(quoteId, cart); } catch (Exception e) { }
        s.put('cartId', null); s.put('mealDeal', null); s.put('launch', null);
        save(r, s);
        return view(quoteId);
    }

    /* ============================================================ sites */
    public static List<Map<String, Object>> sites(Id quoteId) {
        List<Map<String, Object>> out = new List<Map<String, Object>>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__Address1__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__City__c, vlocity_cmt__PostalCode__c FROM vlocity_cmt__QuoteMember__c
                                             WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__MemberType__c NOT IN ('SubscriberAccount', 'Subscriber') AND (vlocity_cmt__MemberType__c != null OR vlocity_cmt__FirstName__c = null)
                                             WITH USER_MODE ORDER BY CreatedDate LIMIT 50]) {
            // ESM names a site by its street and keeps the customer's site name as its title; the house number is kept apart
            String street = m.vlocity_cmt__StreetAddress__c;
            if (String.isNotBlank(m.vlocity_cmt__Address1__c) && street != null && !street.startsWith(m.vlocity_cmt__Address1__c)) street = m.vlocity_cmt__Address1__c + ' ' + street;
            out.add(new Map<String, Object>{ 'id' => m.Id, 'name' => String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name, 'street' => street, 'city' => m.vlocity_cmt__City__c, 'postcode' => m.vlocity_cmt__PostalCode__c });
        }
        return out;
    }
    /** A desk sale needs approval only when the seller overrode a price below the catalogue (the meal deal and launch offer are the catalogue's). */
    public static Map<String, Object> deskApproval(Id quoteId, Map<String, Object> s) {
        if (!(s.get('overrides') instanceof Map<String, Object>) || ((Map<String, Object>) s.get('overrides')).isEmpty()) return new Map<String, Object>{ 'status' => 'Auto-approved', 'reasons' => new List<Object>(), 'level' => 0, 'role' => 'Seller' };
        return EsmNx_Sites.currentApproval(quoteId);
    }
}
