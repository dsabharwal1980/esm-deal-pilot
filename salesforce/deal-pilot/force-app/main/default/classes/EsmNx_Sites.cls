/**
 * ESM Reimagined, use case 2 (multi-site, 3-10 sites designed for 50). Decision: BT's groups are SITE GROUPS, a way to identify and
 * manage sites (quote members) together; every site keeps its own products and settings (own root lines). So:
 *   - a site group is the site's Site Group field (vlocity_cmt__QuoteMember__c.Site_Group__c), a label: it is NOT the ESM quote group,
 *     which in ESM means one shared root line for all its members. ESM quote groups keep that meaning and are shown apart;
 *   - products are added to, or removed from, the sites of a group (or chosen sites) through ESM's working cart and copy to locations;
 *   - moving a site can also give it the target group's set-up (the products every other site in that group has);
 *   - splitting a group puts the chosen sites in a new group; their lines and prices stay with them;
 *   - distance pricing: a (simulated) distance interface gives each site its distance to the exchange and the new build needed; the app
 *     sets the Distance band (A/B/C) on the site's Network Distance Charge and, when new build is needed, the site's Excess
 *     Construction Charge (Construction band); ESM's attribute-based pricing prices both from the catalogue (no price in code).
 * Distances are kept with the quote's ESM Deal Pilot state (EsmNx_Desk__c.State__c 'distance').
 */
public with sharing class EsmNx_Sites {
    public class SitesException extends Exception {}
    public static final String DIST_PRODUCT = 'BT_NET_DIST_CHARGE', ECC_PRODUCT = 'BT_NET_ECC';
    public static final String DIST_ATTR = 'BT_ATTR_DIST_BAND', ECC_ATTR = 'BT_ATTR_ECC_BAND';

    public static Map<String, Object> handle(String method, String sub, Map<String, String> params, Map<String, Object> b) {
        if (method == 'GET') return view((Id) params.get('quoteId'));
        Id quoteId = (Id) EsmNx.str(b.get('quoteId'));
        List<String> memberIds = new List<String>(); for (Object o : EsmNx.listOf(b.get('memberIds'))) memberIds.add(String.valueOf(o));
        String groupId = EsmNx.str(b.get('groupId'));
        if (sub == 'group') return newGroup(quoteId, memberIds, EsmNx.str(b.get('name')));
        if (sub == 'move') return move(quoteId, memberIds, EsmNx.str(b.get('toGroupId')), b.get('takeSetup') == true);
        if (sub == 'removegroup') return view(quoteId);   // a site group exists only while sites carry it
        if (sub == 'split') return split(quoteId, groupId, memberIds, EsmNx.str(b.get('name')));
        if (sub == 'addproduct') return addProduct(quoteId, EsmNx.str(b.get('productId')), targets(quoteId, groupId, memberIds));
        if (sub == 'removeproduct') return removeProduct(quoteId, EsmNx.str(b.get('productId')), targets(quoteId, groupId, memberIds));
        if (sub == 'distance') return distance(quoteId, targets(quoteId, groupId, memberIds));
        if (sub == 'distancestep') return distanceStep(quoteId);
        if (sub == 'install') return planInstall(quoteId, targets(quoteId, groupId, memberIds), b.get('plan') instanceof Map<String, Object> ? (Map<String, Object>) b.get('plan') : new Map<String, Object>());
        if (sub == 'date') return bookDate(quoteId, targets(quoteId, groupId, memberIds), EsmNx.str(b.get('type')), EsmNx.str(b.get('slot')));
        if (sub == 'approval') return approvalAction(quoteId, EsmNx.str(b.get('action')), EsmNx.str(b.get('note')));
        throw new SitesException('Unknown sites request ' + sub);
    }
    static List<String> targets(Id quoteId, String groupId, List<String> memberIds) {
        if (!memberIds.isEmpty()) return memberIds;
        List<String> out = new List<String>();
        if (String.isNotBlank(groupId)) for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Site_Group__c = :groupId WITH USER_MODE]) out.add(m.Id);
        if (out.isEmpty()) throw new SitesException('Choose the sites or a site group.');
        return out;
    }

    /* ============================================================ view */
    public static Map<String, Object> view(Id quoteId) {
        Map<String, Object> dist = state(quoteId, 'distance'), ovs = state(quoteId, 'overrides');
        Map<Id, vlocity_cmt__QuoteGroup__c> esmGroups = new Map<Id, vlocity_cmt__QuoteGroup__c>([SELECT Id, Name FROM vlocity_cmt__QuoteGroup__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE ORDER BY Name]);
        List<vlocity_cmt__QuoteMember__c> ms = [SELECT Id, Name, vlocity_cmt__Title__c, vlocity_cmt__Address1__c, vlocity_cmt__StreetAddress__c, vlocity_cmt__City__c, vlocity_cmt__PostalCode__c, vlocity_cmt__QuoteGroupId__c, Site_Group__c FROM vlocity_cmt__QuoteMember__c
                                                WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__MemberType__c NOT IN ('SubscriberAccount', 'Subscriber') AND (vlocity_cmt__MemberType__c != null OR vlocity_cmt__FirstName__c = null)
                                                WITH USER_MODE ORDER BY vlocity_cmt__City__c, Name LIMIT 1000];
        Map<Id, List<Object>> siteLines = new Map<Id, List<Object>>(); Map<Id, Decimal> mo = new Map<Id, Decimal>(), ot = new Map<Id, Decimal>();
        Map<Id, Map<String, Object>> settings = new Map<Id, Map<String, Object>>();
        Integer groupLevel = 0; Map<Id, Integer> sharedLines = new Map<Id, Integer>(); Map<Id, List<String>> sharedNames = new Map<Id, List<String>>();
        for (QuoteLineItem l : [SELECT Id, Product2Id, Product2.Name, Product2.ProductCode, Quantity, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__QuoteGroupId__c, vlocity_cmt__ParentItemId__c,
                                       vlocity_cmt__RecurringTotal__c, vlocity_cmt__OneTimeTotal__c, vlocity_cmt__RecurringCharge__c, vlocity_cmt__OneTimeCharge__c, vlocity_cmt__AttributeSelectedValues__c
                                FROM QuoteLineItem WHERE QuoteId = :quoteId WITH USER_MODE LIMIT 5000]) {
            if (l.vlocity_cmt__QuoteMemberId__c == null) {
                if (l.vlocity_cmt__QuoteGroupId__c != null && l.vlocity_cmt__ParentItemId__c == null) {   // ESM's group line: one root line shared by the group's members
                    groupLevel++; Id eg = l.vlocity_cmt__QuoteGroupId__c;
                    sharedLines.put(eg, (sharedLines.containsKey(eg) ? sharedLines.get(eg) : 0) + 1);
                    if (!sharedNames.containsKey(eg)) sharedNames.put(eg, new List<String>()); sharedNames.get(eg).add(l.Product2.Name);
                }
                continue;
            }
            Id m = l.vlocity_cmt__QuoteMemberId__c;
            if (l.vlocity_cmt__ParentItemId__c == null) {
                if (!siteLines.containsKey(m)) siteLines.put(m, new List<Object>());
                siteLines.get(m).add(new Map<String, Object>{ 'id' => l.Id, 'productId' => l.Product2Id, 'name' => l.Product2.Name, 'code' => l.Product2.ProductCode,
                    'monthly' => nz(l.vlocity_cmt__RecurringTotal__c), 'oneTime' => nz(l.vlocity_cmt__OneTimeTotal__c) });
                mo.put(m, nz(mo.get(m)) + nz(l.vlocity_cmt__RecurringTotal__c)); ot.put(m, nz(ot.get(m)) + nz(l.vlocity_cmt__OneTimeTotal__c));
            } else if (l.Product2.ProductCode == DIST_PRODUCT || l.Product2.ProductCode == ECC_PRODUCT) {
                if (!settings.containsKey(m)) settings.put(m, new Map<String, Object>());
                Map<String, Object> sv = new Map<String, Object>();
                try { if (String.isNotBlank(l.vlocity_cmt__AttributeSelectedValues__c)) sv = (Map<String, Object>) JSON.deserializeUntyped(l.vlocity_cmt__AttributeSelectedValues__c); } catch (Exception e) { }
                if (l.Product2.ProductCode == DIST_PRODUCT) settings.get(m).putAll(new Map<String, Object>{ 'band' => sv.get(DIST_ATTR), 'bandMonthly' => nz(l.vlocity_cmt__RecurringCharge__c) });
                else settings.get(m).putAll(new Map<String, Object>{ 'construction' => sv.get(ECC_ATTR), 'constructionOneTime' => nz(l.vlocity_cmt__OneTimeCharge__c) });
            }
        }
        Map<String, Integer> size = new Map<String, Integer>(); Map<String, Map<Id, Integer>> productCount = new Map<String, Map<Id, Integer>>(); Map<Id, String> productName = new Map<Id, String>();
        Map<Id, Integer> esmMembers = new Map<Id, Integer>();
        List<Object> sOut = new List<Object>(); Decimal total = 0, totalOneTime = 0;
        for (vlocity_cmt__QuoteMember__c m : ms) {
            String g = String.isBlank(m.Site_Group__c) ? null : m.Site_Group__c;
            if (m.vlocity_cmt__QuoteGroupId__c != null) esmMembers.put(m.vlocity_cmt__QuoteGroupId__c, (esmMembers.containsKey(m.vlocity_cmt__QuoteGroupId__c) ? esmMembers.get(m.vlocity_cmt__QuoteGroupId__c) : 0) + 1);
            if (g != null) {
                size.put(g, (size.containsKey(g) ? size.get(g) : 0) + 1);
                if (!productCount.containsKey(g)) productCount.put(g, new Map<Id, Integer>());
                Set<Id> seen = new Set<Id>();
                for (Object o : siteLines.containsKey(m.Id) ? siteLines.get(m.Id) : new List<Object>()) {
                    Id p = (Id) ((Map<String, Object>) o).get('productId'); productName.put(p, String.valueOf(((Map<String, Object>) o).get('name')));
                    if (seen.add(p)) productCount.get(g).put(p, (productCount.get(g).containsKey(p) ? productCount.get(g).get(p) : 0) + 1);
                }
            }
            // ESM names a site by its street and keeps the customer's site name as its title
            Map<String, Object> s = new Map<String, Object>{ 'id' => m.Id, 'name' => String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name,
                'street' => ((m.vlocity_cmt__Address1__c == null ? '' : m.vlocity_cmt__Address1__c + ' ') + (m.vlocity_cmt__StreetAddress__c == null ? '' : m.vlocity_cmt__StreetAddress__c)).trim(), 'city' => m.vlocity_cmt__City__c, 'postcode' => m.vlocity_cmt__PostalCode__c,
                'groupId' => g, 'groupName' => g, 'esmGroup' => m.vlocity_cmt__QuoteGroupId__c == null ? null : esmGroups.get(m.vlocity_cmt__QuoteGroupId__c)?.Name, 'lines' => siteLines.containsKey(m.Id) ? siteLines.get(m.Id) : new List<Object>(),
                'monthly' => nz(mo.get(m.Id)), 'oneTime' => nz(ot.get(m.Id)), 'distance' => dist.get(m.Id) };
            if (settings.containsKey(m.Id)) s.putAll(settings.get(m.Id));
            else if (dist.get(m.Id) instanceof Map<String, Object>) {   // priced by adjustment: band and amounts from the check and the catalogue
                Map<String, Object> dd = (Map<String, Object>) dist.get(m.Id); String ap = EsmNx.str(dd.get('applied'));
                if (ap != null && ap.startsWith('Band ')) s.putAll(new Map<String, Object>{ 'band' => dd.get('band'), 'bandMonthly' => price('DIST', EsmNx.str(dd.get('band'))), 'construction' => dd.get('construction'), 'constructionOneTime' => dd.get('construction') == null ? 0 : price('ECC', EsmNx.str(dd.get('construction'))), 'pricedBy' => 'adjustment' });
                if (ovs.get('dist:' + m.Id) instanceof Map<String, Object>) { s.put('bandMonthly', ((Map<String, Object>) ovs.get('dist:' + m.Id)).get('value')); s.put('override', true); }
                if (ovs.get('ecc:' + m.Id) instanceof Map<String, Object>) { s.put('constructionOneTime', ((Map<String, Object>) ovs.get('ecc:' + m.Id)).get('value')); s.put('override', true); }
            }
            sOut.add(s); total += nz(mo.get(m.Id)); totalOneTime += nz(ot.get(m.Id));
        }
        List<Object> gOut = new List<Object>();
        List<String> gNames = new List<String>(size.keySet()); gNames.sort();
        for (String g : gNames) {
            List<Object> common = new List<Object>();
            Integer n = size.get(g);
            if (productCount.containsKey(g)) for (Id p : productCount.get(g).keySet()) common.add(new Map<String, Object>{ 'productId' => p, 'name' => productName.get(p), 'sites' => productCount.get(g).get(p), 'all' => productCount.get(g).get(p) == n });
            gOut.add(new Map<String, Object>{ 'id' => g, 'name' => g, 'sites' => n, 'products' => common, 'kind' => 'site' });
        }
        // ESM quote groups, shown apart: one shared root line for all their members
        List<Object> shared = new List<Object>();
        for (vlocity_cmt__QuoteGroup__c eg : esmGroups.values())
            shared.add(new Map<String, Object>{ 'id' => eg.Id, 'name' => eg.Name, 'sites' => esmMembers.containsKey(eg.Id) ? esmMembers.get(eg.Id) : 0, 'sharedLines' => sharedLines.containsKey(eg.Id) ? sharedLines.get(eg.Id) : 0, 'products' => sharedNames.containsKey(eg.Id) ? sharedNames.get(eg.Id) : new List<String>(), 'kind' => 'shared' });
        Map<String, Object> plans = state(quoteId, 'install'), dates = state(quoteId, 'dates'), subRefs = state(quoteId, 'subRefs'), siteKcis = state(quoteId, 'siteKcis'), quals = state(quoteId, 'qual');
        Map<String, Object> billAccounts = EsmNx.mapOf(EsmNx.mapOf(state(quoteId, 'checkout').get('billing')).get('accounts'));
        for (Object o : sOut) {
            Map<String, Object> sm = (Map<String, Object>) o; String id = String.valueOf(sm.get('id'));
            sm.put('plan', plans.get(id)); sm.put('date', dates.get(id)); sm.put('subRef', subRefs.get(id)); sm.put('messages', siteKcis.get(id)); sm.put('line', quals.get(id));
            Boolean bb = false; for (Object lo : EsmNx.listOf(sm.get('lines'))) { Map<String, Object> pr = EsmNx_Desk.parse(EsmNx.str(((Map<String, Object>) lo).get('name'))); if (pr != null && pr.get('family') == 'Broadband') bb = true; }
            sm.put('broadband', bb);   // a broadband offer on the site: its line should be checked (catalogue naming, as the desk sale reads it)
            Map<String, Object> ba = EsmNx.mapOf(billAccounts.get(id)); if (ba.isEmpty() && sm.get('groupName') != null) ba = EsmNx.mapOf(billAccounts.get(String.valueOf(sm.get('groupName')))); if (ba.isEmpty()) ba = EsmNx.mapOf(billAccounts.get('all'));
            if (!ba.isEmpty()) sm.put('billingAccount', ba.get('ref'));
            sm.put('missing', siteMissing(plans.get(id), dates.get(id), !EsmNx.listOf(sm.get('lines')).isEmpty()));
        }
        Map<String, Object> appr = approval(quoteId, total, sOut.size());
        return new Map<String, Object>{ 'groups' => gOut, 'sharedGroups' => shared, 'overrides' => ovs, 'sites' => sOut, 'monthly' => total, 'oneTime' => totalOneTime, 'groupLevelLines' => groupLevel, 'approval' => appr, 'changes' => EsmNx_Journal.recent(quoteId), 'slots' => EsmNx_DeskCheckout.slots(null), 'activationDate' => leadTimeDate(),
            'catalogue' => new Map<String, Object>{ 'distance' => [SELECT COUNT() FROM Product2 WHERE ProductCode IN (:DIST_PRODUCT, :ECC_PRODUCT) AND IsActive = true WITH USER_MODE] == 2, 'distanceBands' => bands('DIST'), 'constructionBands' => bands('ECC') },
            'offers' => offers(), 'distanceOffers' => new List<String>(distanceOffers()) };
    }
    /** offers on the B2B Pricelist (active), for pickers */
    static List<Object> offers() {
        List<Object> out = new List<Object>(); Set<Id> seen = new Set<Id>();
        for (vlocity_cmt__PriceListEntry__c e : [SELECT vlocity_cmt__ProductId__c, vlocity_cmt__ProductId__r.Name FROM vlocity_cmt__PriceListEntry__c
                WHERE vlocity_cmt__PriceListId__r.Name = 'B2B Pricelist' AND vlocity_cmt__IsActive__c = true AND vlocity_cmt__ProductId__r.IsActive = true
                AND vlocity_cmt__ProductId__r.vlocity_cmt__SpecificationType__c = 'Offer' WITH USER_MODE ORDER BY vlocity_cmt__ProductId__r.Name LIMIT 2000])
            if (seen.add(e.vlocity_cmt__ProductId__c)) out.add(new Map<String, Object>{ 'id' => e.vlocity_cmt__ProductId__c, 'name' => e.vlocity_cmt__ProductId__r.Name });
        return out;
    }
    /** offers priced per site by distance: their product structure holds the Network Distance Charge (from the catalogue, not from names) */
    static Set<String> distanceNames;
    public static Set<String> distanceOffers() {
        if (distanceNames == null) {
            distanceNames = new Set<String>();
            for (vlocity_cmt__ProductChildItem__c c : [SELECT vlocity_cmt__ParentProductId__r.Name FROM vlocity_cmt__ProductChildItem__c WHERE vlocity_cmt__ChildProductId__r.ProductCode = :DIST_PRODUCT WITH USER_MODE LIMIT 200])
                if (c.vlocity_cmt__ParentProductId__r != null) distanceNames.add(c.vlocity_cmt__ParentProductId__r.Name);
        }
        return distanceNames;
    }
    public static Boolean isDistancePriced(String offer) {
        if (offer == null) return false;
        for (String n : distanceOffers()) if (offer.equalsIgnoreCase(n) || offer.startsWithIgnoreCase(n + ' ')) return true;
        return false;
    }
    static Decimal nz(Decimal d) { return d == null ? 0 : d; }

    /* ============================================================ site groups (membership) */
    public static Map<String, Object> newGroup(Id quoteId, List<String> memberIds, String name) {
        if (String.isBlank(name)) throw new SitesException('Name the site group.');
        if (memberIds.isEmpty()) throw new SitesException('Choose the sites for the group.');
        setGroup(quoteId, memberIds, name.trim());
        return view(quoteId);
    }
    /** The site group of these sites (null: no group). Only the label changes: lines and prices stay with each site. */
    public static void setGroup(Id quoteId, List<String> memberIds, String name) {
        List<vlocity_cmt__QuoteMember__c> ms = new List<vlocity_cmt__QuoteMember__c>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Id IN :memberIds WITH USER_MODE])
            ms.add(new vlocity_cmt__QuoteMember__c(Id = m.Id, Site_Group__c = String.isBlank(name) ? null : name.left(120)));
        update as user ms;
    }
    /** Into a site group, between groups, or out of any group (toGroupId empty). takeSetup: the site also gets the target group's set-up. */
    public static Map<String, Object> move(Id quoteId, List<String> memberIds, String toGroupId, Boolean takeSetup) {
        if (memberIds.isEmpty()) throw new SitesException('Choose the sites to move.');
        Map<Id, Integer> cnt = new Map<Id, Integer>(); Integer n = 0;
        if (String.isNotBlank(toGroupId) && takeSetup) {
            // the target group's set-up: the products every site already in it has (read before the move)
            Set<String> moving = new Set<String>(memberIds);
            Map<Id, Set<Id>> bySite = new Map<Id, Set<Id>>();
            for (vlocity_cmt__QuoteMember__c m : [SELECT Id FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Site_Group__c = :toGroupId WITH USER_MODE]) if (!moving.contains(m.Id)) bySite.put(m.Id, new Set<Id>());
            for (QuoteLineItem l : [SELECT Product2Id, vlocity_cmt__QuoteMemberId__c FROM QuoteLineItem WHERE vlocity_cmt__QuoteMemberId__c IN :bySite.keySet() AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) bySite.get(l.vlocity_cmt__QuoteMemberId__c).add(l.Product2Id);
            n = bySite.size();
            for (Set<Id> ps : bySite.values()) for (Id p : ps) cnt.put(p, (cnt.containsKey(p) ? cnt.get(p) : 0) + 1);
        }
        setGroup(quoteId, memberIds, toGroupId);
        if (takeSetup && n > 0) {
            Set<Id> have = new Set<Id>(); for (QuoteLineItem l : [SELECT Product2Id FROM QuoteLineItem WHERE vlocity_cmt__QuoteMemberId__c IN :memberIds AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) have.add(l.Product2Id);
            for (Id p : cnt.keySet()) if (cnt.get(p) == n && !have.contains(p)) { addLines(quoteId, p, memberIds); break; }   // one product per request (ESM limits); repeat to add more
        }
        return view(quoteId);
    }
    /** Split: the chosen sites of a group become a new site group; their lines and prices stay with them. */
    public static Map<String, Object> split(Id quoteId, String groupId, List<String> memberIds, String name) {
        if (String.isBlank(groupId) || memberIds.isEmpty()) throw new SitesException('Choose the group and the sites that form the new group.');
        Integer inGroup = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Site_Group__c = :groupId WITH USER_MODE];
        if (memberIds.size() >= inGroup) throw new SitesException('Leave at least one site in the original group.');
        setGroup(quoteId, memberIds, String.isBlank(name) ? groupId + ' (2)' : name);
        return view(quoteId);
    }
    /** The site groups on a quote, by name. */
    public static List<String> groupNames(Id quoteId) {
        Set<String> out = new Set<String>();
        for (AggregateResult r : [SELECT Site_Group__c g FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Site_Group__c != null WITH USER_MODE GROUP BY Site_Group__c LIMIT 500]) out.add(String.valueOf(r.get('g')));
        List<String> l = new List<String>(out); l.sort(); return l;
    }

    /* ============================================================ products on sites */
    public static Map<String, Object> addProduct(Id quoteId, String productId, List<String> memberIds) {
        if (String.isBlank(productId)) throw new SitesException('Choose the product.');
        addLines(quoteId, (Id) productId, memberIds);
        return new Map<String, Object>{ 'ok' => true, 'sites' => memberIds.size() };
    }
    /** The product as configured by default, copied by ESM to each site as the site's own lines (ESM's copy removes the working cart). */
    static void addLines(Id quoteId, Id productId, List<String> memberIds) {
        List<PricebookEntry> pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :productId AND Pricebook2.IsStandard = true AND IsActive = true WITH USER_MODE LIMIT 1];
        if (pbe.isEmpty()) throw new SitesException('This product has no active price book entry.');
        String cart = EsmCwEsm.createWorkingCart(quoteId);
        EsmCwEsm.addProduct(cart, pbe[0].Id, true);
        EsmCwEsm.applyToQuote(quoteId, cart, new List<String>(), memberIds, memberIds.size() > 20);
    }
    public static Map<String, Object> removeProduct(Id quoteId, String productId, List<String> memberIds) {
        List<String> ids = new List<String>();
        for (QuoteLineItem l : [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quoteId AND Product2Id = :productId AND vlocity_cmt__QuoteMemberId__c IN :memberIds AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) ids.add(l.Id);
        if (ids.isEmpty()) throw new SitesException('None of these sites has that product.');
        EsmCwEsm.deleteLines(quoteId, ids);
        return new Map<String, Object>{ 'ok' => true, 'removed' => ids.size() };
    }

    /* ============================================================ distance pricing */
    /** Simulated distance interface (BT's network checker later): distance to the exchange and new build needed, per site. */
    /** the distance to the exchange, from the BT distance service (simulated in this phase) */
    public static Map<String, Object> distanceOf(String postcode) { return EsmNx_BtServices.get().distance(postcode); }
    public static Map<String, Object> simDistance(String postcode) {
        String p = postcode == null ? '' : postcode.toUpperCase().replaceAll('[^A-Z0-9]', '');
        Integer h = 0; for (Integer i = 0; i < p.length(); i++) h = Math.mod(h * 31 + p.charAt(i), 997);
        Decimal km = (0.3 + Math.mod(h, 90) / 10.0).setScale(1);
        Integer newBuild = km > 8 ? 1200 : km > 6 ? 450 : km > 5 ? 150 : 0;
        return new Map<String, Object>{ 'km' => km, 'newBuildMetres' => newBuild, 'band' => band(km), 'construction' => construction(newBuild), 'source' => 'Simulated distance service', 'checkedAt' => System.now() };
    }
    @TestVisible static String band(Decimal km) { return km <= 2 ? 'A' : km <= 5 ? 'B' : 'C'; }
    @TestVisible static String construction(Integer metres) { return metres <= 0 ? null : metres <= 200 ? 'Up to 200 m' : metres <= 1000 ? '200 m to 1 km' : 'Over 1 km'; }
    /** Checks the distance of the sites and records it; the band and construction then go on each site through ESM (one site per call). */
    public static Map<String, Object> distance(Id quoteId, List<String> memberIds) {
        if (memberIds.size() > 50) throw new SitesException('Check up to 50 sites at a time.');
        EsmNx_Desk__c r = lockedState(quoteId);
        Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Map<String, Object> d = s.get('distance') instanceof Map<String, Object> ? (Map<String, Object>) s.get('distance') : new Map<String, Object>();
        // add to what is still to do (another group's distance may still be running in the background): never replace it
        List<Object> todo = EsmNx.listOf(s.get('distanceTodo')); Set<String> queued = new Set<String>(); for (Object o : todo) queued.add(String.valueOf(o));
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, vlocity_cmt__PostalCode__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :memberIds WITH USER_MODE]) { d.put(m.Id, distanceOf(m.vlocity_cmt__PostalCode__c)); if (queued.add(String.valueOf(m.Id))) todo.add(String.valueOf(m.Id)); }
        s.put('distance', d); s.put('distanceTodo', todo); r.State__c = JSON.serialize(s); update as user r;
        return new Map<String, Object>{ 'ok' => true, 'next' => 'distancestep', 'sites' => todo.size() };
    }
    /** One site per call: its Distance band and, when new build is needed, its Excess Construction Charge, through ESM's edit (working cart). */
    public static Map<String, Object> distanceStep(Id quoteId) {
        EsmNx_Desk__c r = stateRec(quoteId);
        Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        List<Object> todo = EsmNx.listOf(s.get('distanceTodo'));
        if (todo.isEmpty()) return new Map<String, Object>{ 'done' => true };
        String site = String.valueOf(todo.remove(0));
        Map<String, Object> dd = (Map<String, Object>) ((Map<String, Object>) s.get('distance')).get(site);
        String note;
        try { note = applyDistance(quoteId, site, String.valueOf(dd.get('band')), EsmNx.str(dd.get('construction'))); } catch (Exception e) { note = 'Not applied: ' + e.getMessage(); }
        // read the state again, locked, before saving: other steps may have changed it while ESM priced this site
        r = lockedState(quoteId);
        s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        List<Object> fresh = EsmNx.listOf(s.get('distanceTodo')), left = new List<Object>();
        for (Object o : fresh) if (String.valueOf(o) != site) left.add(o);
        Map<String, Object> dm = s.get('distance') instanceof Map<String, Object> ? (Map<String, Object>) s.get('distance') : new Map<String, Object>();
        if (dm.get(site) instanceof Map<String, Object>) ((Map<String, Object>) dm.get(site)).put('applied', note); else { dd.put('applied', note); dm.put(site, dd); }
        s.put('distance', dm); s.put('distanceTodo', left); r.State__c = JSON.serialize(s); update as user r;
        try { sweepOld(quoteId); } catch (Exception e) { /* tried again at the end */ }
        return new Map<String, Object>{ 'done' => left.isEmpty(), 'site' => site, 'note' => note };
    }
    /**
     * Puts the site's band (and new build) on the site's own BT Net product through ESM's edit (working cart, then back to the site).
     * Mode 'charge': the product carries the Network Distance Charge (and Excess Construction Charge) child items; their band attributes
     * are set and attribute pricing prices them. Mode 'adjustment' (lines added before those child items existed, or while the cart
     * engine does not offer them): an ESM price adjustment on the site's BT Net Access line, the network part, monthly for the band and
     * one-off for new build, with the amounts read from the same pricing matrix rows. Router and circuit are untouched.
     */
    public static String applyDistance(Id quoteId, String site, String bandKey, String constr) {
        Map<String, Id> rootIdByKey = new Map<String, Id>(); Set<String> withCharge = new Set<String>(), withAccess = new Set<String>();
        for (QuoteLineItem l : [SELECT Id, vlocity_cmt__ParentItemId__c, vlocity_cmt__RootItemId__c, Product2.ProductCode, Product2.Name FROM QuoteLineItem
                                WHERE QuoteId = :quoteId AND vlocity_cmt__QuoteMemberId__c = :site WITH USER_MODE]) {
            if (l.vlocity_cmt__ParentItemId__c == null) rootIdByKey.put(l.vlocity_cmt__RootItemId__c, l.Id);
            else if (l.Product2.ProductCode == DIST_PRODUCT) withCharge.add(l.vlocity_cmt__RootItemId__c);
            else if (l.Product2.Name == ACCESS_NAME) withAccess.add(l.vlocity_cmt__RootItemId__c);
        }
        String mode = null; Id rootId = null;
        for (String k : rootIdByKey.keySet()) { if (withCharge.contains(k)) { mode = 'charge'; rootId = rootIdByKey.get(k); break; } if (withAccess.contains(k) && rootId == null) { mode = 'adjustment'; rootId = rootIdByKey.get(k); } }
        if (rootId == null) return 'No BT Net network product on this site';
        Decimal monthly = price('DIST', bandKey), oneOff = constr == null ? 0 : price('ECC', constr);
        Map<String, Object> ov = overrides(quoteId);   // seller overrides of this site's charges
        if (ov.get('dist:' + site) instanceof Map<String, Object>) monthly = Decimal.valueOf(String.valueOf(((Map<String, Object>) ov.get('dist:' + site)).get('value')));
        if (constr != null && ov.get('ecc:' + site) instanceof Map<String, Object>) oneOff = Decimal.valueOf(String.valueOf(((Map<String, Object>) ov.get('ecc:' + site)).get('value')));
        List<Object> rootRef = new List<Object>{ new Map<String, Object>{ 'Id' => rootId } };
        Map<String, Object> prep = EsmCartApi.prepareEditSave(new Map<String, Object>{ 'quoteId' => quoteId, 'oldRootIds' => new List<Object>{ String.valueOf(rootId) } });
        String cart = EsmNx.str(EsmCwEsm.ip('CloneSalesQToWC_Discounts', new Map<String, Object>{ 'SalesQuoteId' => quoteId, 'RootItemIds' => rootRef }).get('WorkingCartId'));
        if (cart == null) throw new SitesException('ESM did not open the site\'s product.');
        QuoteLineItem root = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND vlocity_cmt__ParentItemId__c = null LIMIT 1];
        if (mode == 'charge') { chargeMode(cart, root.Id, bandKey, constr); overrideCharges(cart, monthly, price('DIST', bandKey), oneOff, constr == null ? 0 : price('ECC', constr)); }
        else adjustmentMode(cart, monthly, oneOff);
        EsmCwEsm.reprice(cart, 3);
        try { EsmCwEsm.ip('CloneModifyTo_SalesQLIs', new Map<String, Object>{ 'SalesQuoteId' => quoteId, 'GroupCartId' => cart, 'RootItemIds' => rootRef }); } catch (Exception e) { /* completed by finishEdit */ }
        EsmCartApi.finishEdit(new Map<String, Object>{ 'quoteId' => quoteId, 'workingCartId' => cart, 'oldRootIds' => new List<Object>{ String.valueOf(rootId) }, 'oldLineIds' => prep.get('oldLineIds') });
        // ESM may put its copy of the line on the quote a moment after finishEdit looked for it: the old line is then kept, and removed later by sweepOld
        if ([SELECT COUNT() FROM QuoteLineItem WHERE Id = :rootId] > 0) rememberOld(quoteId, site, rootId, EsmNx.listOf(prep.get('oldLineIds')));
        try { EsmHA_Order.linkChildrenToSites(quoteId); } catch (Exception e) { /* done again when the orders are created */ }
        return 'Band ' + bandKey + (monthly > 0 ? ' (+' + monthly.setScale(2) + ' a month)' : '') + (constr == null ? '' : ', excess construction ' + constr + ' (' + oneOff.setScale(2) + ' one-off)') + (mode == 'adjustment' ? ' as a price adjustment on ' + ACCESS_NAME : '');
    }
    @TestVisible static void chargeMode(String cart, Id rootId, String bandKey, String constr) {
        QuoteLineItem dl = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND Product2.ProductCode = :DIST_PRODUCT LIMIT 1];
        EsmCwEsm.action('vlocity_cmt__CpqCartUpdateProductAttributesInvocable', new Map<String, Object>{ 'cartId' => cart, 'itemId' => String.valueOf(dl.Id), 'parentLineItemId' => String.valueOf(rootId), 'attributeCode' => DIST_ATTR, 'attributeValue' => bandKey, 'price' => false, 'validate' => true });
        List<QuoteLineItem> ecc = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND Product2.ProductCode = :ECC_PRODUCT LIMIT 1];
        if (constr == null) { if (!ecc.isEmpty()) EsmCwEsm.action('vlocity_cmt__CpqCartDeleteItemInvocable', new Map<String, Object>{ 'cartId' => cart, 'itemId' => String.valueOf(ecc[0].Id) }); return; }
        if (ecc.isEmpty()) {
            Id pbe = [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :ECC_PRODUCT AND Pricebook2.IsStandard = true AND IsActive = true LIMIT 1].Id;
            Map<String, Object> rec = (Map<String, Object>) EsmNx_Desk.flat(EsmNx.listOf(cartCall('getCartsItems', new Map<String, Object>{ 'cartId' => cart, 'id' => String.valueOf(rootId), 'price' => false, 'validate' => false }).get('records'))[0]);
            cartCall('postCartsItems', new Map<String, Object>{ 'cartId' => cart, 'items' => new List<Object>{ new Map<String, Object>{ 'itemId' => String.valueOf(pbe), 'parentRecord' => new Map<String, Object>{ 'records' => new List<Object>{ rec } } } }, 'price' => false, 'validate' => true });
            ecc = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND Product2.ProductCode = :ECC_PRODUCT LIMIT 1];
        }
        if (!ecc.isEmpty()) EsmCwEsm.action('vlocity_cmt__CpqCartUpdateProductAttributesInvocable', new Map<String, Object>{ 'cartId' => cart, 'itemId' => String.valueOf(ecc[0].Id), 'parentLineItemId' => String.valueOf(rootId), 'attributeCode' => ECC_ATTR, 'attributeValue' => constr, 'price' => false, 'validate' => true });
    }
    /**
     * A seller override of the distance or construction charge: the charge line keeps its band (priced by ESM from the matrix) and gets an
     * ESM price adjustment for the difference, so ESM's totals show the agreed price. An earlier override adjustment is replaced; none when
     * the price is the catalogue's.
     */
    @TestVisible static void overrideCharges(String cart, Decimal monthly, Decimal monthlyList, Decimal oneOff, Decimal oneOffList) {
        for (QuoteLineItem l : [SELECT Id, Product2.ProductCode FROM QuoteLineItem WHERE QuoteId = :cart AND Product2.ProductCode IN (:DIST_PRODUCT, :ECC_PRODUCT)]) {
            Boolean dist = l.Product2.ProductCode == DIST_PRODUCT;
            for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT Id FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__c = :l.Id AND vlocity_cmt__PricingVariableCode__c IN :ADJ_CODES])
                cartCall('deleteAdjustment', new Map<String, Object>{ 'cartId' => cart, 'id' => String.valueOf(l.Id), 'adjustmentId' => String.valueOf(a.Id), 'deleteAdjustment' => true });
            Decimal delta = dist ? nzd(monthly) - nzd(monthlyList) : nzd(oneOff) - nzd(oneOffList);
            if (delta == 0) continue;
            EsmCwEsm.action('vlocity_cmt__CpqCartApplyAdjustmentInvocable', new Map<String, Object>{ 'cartId' => cart, 'id' => String.valueOf(l.Id), 'AdjustmentMethod' => 'Absolute', 'AdjustmentValue' => delta,
                'Field' => dist ? 'vlocity_cmt__RecurringCharge__c' : 'vlocity_cmt__OneTimeCharge__c', 'PricingVariableCode' => dist ? 'REC_MNTH_STD_PRC' : 'OT_STD_PRC' });
        }
    }
    static Decimal nzd(Decimal d) { return d == null ? 0 : d; }
    /** Replaces the site's earlier distance adjustments on the network line with the current ones. */
    @TestVisible static void adjustmentMode(String cart, Decimal monthly, Decimal oneOff) {
        QuoteLineItem acc = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :cart AND Product2.Name = :ACCESS_NAME LIMIT 1];
        for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT Id FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__c = :acc.Id AND vlocity_cmt__PricingVariableCode__c IN :ADJ_CODES AND vlocity_cmt__AdjustmentValue__c > 0])
            cartCall('deleteAdjustment', new Map<String, Object>{ 'cartId' => cart, 'id' => String.valueOf(acc.Id), 'adjustmentId' => String.valueOf(a.Id), 'deleteAdjustment' => true });
        if (monthly > 0) EsmCwEsm.action('vlocity_cmt__CpqCartApplyAdjustmentInvocable', new Map<String, Object>{ 'cartId' => cart, 'id' => String.valueOf(acc.Id), 'AdjustmentMethod' => 'Absolute', 'AdjustmentValue' => monthly, 'Field' => 'vlocity_cmt__RecurringCharge__c', 'PricingVariableCode' => 'REC_MNTH_STD_PRC' });
        if (oneOff > 0) EsmCwEsm.action('vlocity_cmt__CpqCartApplyAdjustmentInvocable', new Map<String, Object>{ 'cartId' => cart, 'id' => String.valueOf(acc.Id), 'AdjustmentMethod' => 'Absolute', 'AdjustmentValue' => oneOff, 'Field' => 'vlocity_cmt__OneTimeCharge__c', 'PricingVariableCode' => 'OT_STD_PRC' });
    }
    static final String ACCESS_NAME = 'BT Net Access';
    static final List<String> ADJ_CODES = new List<String>{ 'REC_MNTH_STD_PRC_ADJ_ABS', 'OT_STD_PRC_ADJ_ABS' };
    static Map<String, Decimal> prices;
    /** Band and construction amounts from the catalogue's attribute pricing matrix (enabled versions): 'DIST' = MRC by band, 'ECC' = NRC by construction band. */
    public static Decimal price(String kind, String value) {
        if (prices == null) {
            prices = new Map<String, Decimal>();
            for (vlocity_cmt__CalculationMatrixRow__c r : [SELECT vlocity_cmt__InputData__c, vlocity_cmt__OutputData__c FROM vlocity_cmt__CalculationMatrixRow__c
                    WHERE vlocity_cmt__CalculationMatrixVersionId__r.vlocity_cmt__CalculationMatrixId__r.Name = 'AttributePricingMatrix' AND vlocity_cmt__CalculationMatrixVersionId__r.vlocity_cmt__IsEnabled__c = true AND Name != 'Header' WITH USER_MODE LIMIT 2000]) {
                if (r.vlocity_cmt__InputData__c == null || !(r.vlocity_cmt__InputData__c.contains(DIST_PRODUCT) || r.vlocity_cmt__InputData__c.contains(ECC_PRODUCT))) continue;
                Map<String, Object> i = (Map<String, Object>) JSON.deserializeUntyped(r.vlocity_cmt__InputData__c), o = (Map<String, Object>) JSON.deserializeUntyped(r.vlocity_cmt__OutputData__c);
                Boolean dist = i.get('Source Product Code') == DIST_PRODUCT;
                prices.put((dist ? 'DIST|' : 'ECC|') + i.get('Characteristic Value'), Decimal.valueOf(String.valueOf(o.get(dist ? 'MRC' : 'NRC'))));
            }
        }
        Decimal v = prices.get(kind + '|' + value);
        return v == null ? 0 : v;
    }
    /** The band prices from the catalogue's attribute pricing matrix, cheapest first: [{band, price}] ('DIST' monthly, 'ECC' one-off). */
    public static List<Object> bands(String kind) {
        price(kind, '');   // loads the matrix
        List<Object> out = new List<Object>();
        List<String> keys = new List<String>(prices.keySet()); keys.sort();
        List<Map<String, Object>> rows = new List<Map<String, Object>>();
        for (String k : keys) if (k.startsWith(kind + '|')) rows.add(new Map<String, Object>{ 'band' => k.substringAfter('|'), 'price' => prices.get(k) });
        // cheapest first (Up to 200 m, 200 m to 1 km, Over 1 km; A, B, C)
        for (Integer i = 0; i < rows.size(); i++) for (Integer j = i + 1; j < rows.size(); j++)
            if ((Decimal) rows[j].get('price') < (Decimal) rows[i].get('price')) { Map<String, Object> t = rows[i]; rows[i] = rows[j]; rows[j] = t; }
        out.addAll(rows);
        return out;
    }
    public static Map<String, Object> cartCall(String method, Map<String, Object> input) {
        Map<String, Object> out = new Map<String, Object>();
        new vlocity_cmt.CpqAppHandler().invokeMethod(method, input, out, new Map<String, Object>());
        Object r = ((Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(out))).get('result');
        return r instanceof Map<String, Object> ? (Map<String, Object>) r : new Map<String, Object>();
    }

    /* ============================================================ installation planning and dates (per site, spec 3.2 stages 8 and 8a) */
    public static final List<String> PLAN_REQUIRED = new List<String>{ 'siteContact', 'sitePhone', 'installLocation', 'hazards' };
    static final Map<String, String> PLAN_LABEL = new Map<String, String>{ 'siteContact' => 'site contact', 'sitePhone' => 'site contact phone', 'installLocation' => 'installation location', 'hazards' => 'hazards and access' };
    /** Saves the same installation details on each chosen site (each site can then be changed on its own). */
    public static Map<String, Object> planInstall(Id quoteId, List<String> memberIds, Map<String, Object> plan) {
        if (plan.isEmpty()) throw new SitesException('Enter the installation details.');
        EsmNx_Desk__c r = stateRec(quoteId); Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Map<String, Object> all = s.get('install') instanceof Map<String, Object> ? (Map<String, Object>) s.get('install') : new Map<String, Object>();
        for (String id : memberIds) { Map<String, Object> cur = all.get(id) instanceof Map<String, Object> ? (Map<String, Object>) all.get(id) : new Map<String, Object>(); for (String k : plan.keySet()) if (plan.get(k) != null && String.valueOf(plan.get(k)) != '') cur.put(k, plan.get(k)); all.put(id, cur); }
        s.put('install', all); r.State__c = JSON.serialize(s); update as user r;
        EsmNx_References.siteMessage(quoteId, memberIds, 'Installation planned', 'installation details recorded' + (plan.get('siteContact') == null ? '' : ', site contact ' + plan.get('siteContact')));
        return view(quoteId);
    }
    /** Activation date (remote activation from the average lead time) or an Openreach appointment (simulated booking), per site. */
    public static Map<String, Object> bookDate(Id quoteId, List<String> memberIds, String type, String slot) {
        if (type != 'activation' && type != 'appointment') throw new SitesException('Choose remote activation or an Openreach appointment.');
        if (type == 'appointment' && String.isBlank(slot)) throw new SitesException('Choose the appointment slot.');
        EsmNx_Desk__c r = stateRec(quoteId); Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Map<String, Object> all = s.get('dates') instanceof Map<String, Object> ? (Map<String, Object>) s.get('dates') : new Map<String, Object>();
        for (String id : memberIds) all.put(id, new Map<String, Object>{ 'type' => type, 'slot' => type == 'activation' ? String.valueOf(leadTimeDate()) : slot,
            'ref' => (type == 'activation' ? 'ACT-' : 'OR-') + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(8), 'source' => type == 'activation' ? 'Average lead time (10 working days)' : 'Simulated booking service', 'at' => System.now() });
        s.put('dates', all); r.State__c = JSON.serialize(s); update as user r;
        EsmNx_References.siteMessage(quoteId, memberIds, 'Date booked', type == 'activation' ? 'remote activation on ' + leadTimeDate().format() : 'Openreach appointment ' + slot);
        return view(quoteId);
    }
    @TestVisible static Date leadTimeDate() { Date d = Date.today(); Integer n = 0; while (n < 10) { d = d.addDays(1); String dow = Datetime.newInstance(d, Time.newInstance(12, 0, 0, 0)).format('EEE'); if (dow != 'Sat' && dow != 'Sun') n++; } return d; }
    @TestVisible static List<Object> siteMissing(Object plan, Object booked, Boolean hasProducts) {
        List<Object> out = new List<Object>();
        if (!hasProducts) { out.add('no products'); return out; }
        Map<String, Object> p = plan instanceof Map<String, Object> ? (Map<String, Object>) plan : new Map<String, Object>();
        for (String k : PLAN_REQUIRED) { String v = EsmNx.str(p.get(k)); if (String.isBlank(v)) out.add(PLAN_LABEL.get(k)); else if (v.containsIgnoreCase('to confirm')) out.add(PLAN_LABEL.get(k) + ' (to confirm)'); }   // a value filled in as 'to confirm' is still open
        if (booked == null) out.add('activation date or appointment');
        return out;
    }

    /** What holds a multi-site order: Commercial approval when needed, and each site's installation details and date. */
    public static List<Object> submitBlockers(Id quoteId) {
        List<Object> out = new List<Object>();
        if ([SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__MemberType__c = 'Location' WITH USER_MODE] < 2) return out;
        Map<String, Object> v = view(quoteId); Map<String, Object> a = (Map<String, Object>) v.get('approval');
        if (!isApproved(EsmNx.str(a.get('status')))) out.add('Quote approval: ' + a.get('status') + ' (' + String.join(EsmNx.listOf(a.get('reasons')), ', ') + ')');
        Integer n = 0; List<String> names = new List<String>();
        for (Object o : EsmNx.listOf(v.get('sites'))) { Map<String, Object> sm = (Map<String, Object>) o; List<Object> m = EsmNx.listOf(sm.get('missing')); if (!m.isEmpty() && !m.contains('no products')) { n++; if (names.size() < 3) names.add(String.valueOf(sm.get('name'))); } }
        if (n > 0) out.add('Installation planning: ' + n + ' site(s) still need details or a date (' + String.join(names, ', ') + (n > 3 ? ', …' : '') + ')');
        return out;
    }

    /* ============================================================ quote approval (spec MS-OR-01, simulated business rules) */
    public static final Decimal AUTO_APPROVE_MONTHLY = 10000; public static final Integer AUTO_APPROVE_SITES = 10;
    /** Auto-approved when there are no seller discounts, the monthly total is within the limit and the site count is within the first slice; otherwise Commercial approves. Distance markups are not discounts. */
    /**
     * Quote approval with levels (assumption until BT confirms): the reduction below the catalogue price, from seller overrides
     * (distance and construction charges, meal deal) or manual discounts: up to 5% the seller (auto), above 5% Sales Manager, above 10%
     * Commercial, above 20% Commercial Director. Also Commercial for more than AUTO_APPROVE_SITES sites or a monthly total above
     * AUTO_APPROVE_MONTHLY (multi-site). desk: a desk sale's own meal deal and launch adjustments are not discounts.
     */
    public static final List<String> ROLES = new List<String>{ 'Seller', 'Sales Manager', 'Commercial', 'Commercial Director' };
    public static Integer levelFor(Decimal pct) { return pct == null || pct <= 5 ? 0 : pct <= 10 ? 1 : pct <= 20 ? 2 : 3; }
    public static Boolean isApproved(String status) { return status != null && (status == 'Auto-approved' || status.startsWith('Approved by')); }
    @TestVisible static Map<String, Object> approval(Id quoteId, Decimal monthly, Integer sites) { return approval(quoteId, monthly, sites, false); }
    public static Map<String, Object> approval(Id quoteId, Decimal monthly, Integer sites, Boolean desk) {
        List<Object> reasons = new List<Object>(); Integer level = 0;
        if (!desk) {
            Integer disc = [SELECT COUNT() FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__r.QuoteId = :quoteId AND vlocity_cmt__AdjustmentValue__c < 0 AND vlocity_cmt__QuoteItemId__r.Product2.ProductCode NOT IN (:DIST_PRODUCT, :ECC_PRODUCT) WITH USER_MODE];
            if (disc > 0) { reasons.add(disc + ' discount(s) on the quote'); level = Math.max(level, 2); }
            if (monthly > AUTO_APPROVE_MONTHLY) { reasons.add('monthly total above ' + AUTO_APPROVE_MONTHLY.format()); level = Math.max(level, 2); }
            if (sites > AUTO_APPROVE_SITES) { reasons.add('more than ' + AUTO_APPROVE_SITES + ' sites'); level = Math.max(level, 2); }
        }
        // seller overrides below the catalogue price
        Decimal maxPct = 0; List<String> all = new List<String>();
        for (Object o : state(quoteId, 'overrides').values()) {
            Map<String, Object> ov = (Map<String, Object>) o; Decimal pct = ov.get('pct') == null ? 0 : Decimal.valueOf(String.valueOf(ov.get('pct')));
            if (pct > 0) { maxPct = Math.max(maxPct, pct); if (!all.contains(String.valueOf(ov.get('label')))) all.add(String.valueOf(ov.get('label'))); }
        }
        all.sort();   // the same reasons read the same way every time (the stored order is not stable), so a decision is not lost
        List<String> what = new List<String>(); for (String w : all) if (what.size() < 3) what.add(w);
        if (maxPct > 0) { Integer l = levelFor(maxPct); reasons.add('seller override ' + maxPct.setScale(1) + '% below the catalogue price (' + String.join(what, '; ') + ')' + (l == 0 ? ', within the seller\'s authority' : '')); level = Math.max(level, l); }
        if (level == 0) reasons = new List<Object>();   // within the seller's authority: nothing to approve
        Map<String, Object> a = state(quoteId, 'approval');
        String role = ROLES[level];
        String status = level == 0 ? 'Auto-approved' : a.get('status') != null ? String.valueOf(a.get('status')) : 'Needs ' + role + ' approval';
        // the quote changed after the decision (other reasons, or a higher level): it needs approval again
        if (level > 0 && a.get('reasonsKey') != null && a.get('reasonsKey') != String.join(reasons, '|')) status = 'Needs ' + role + ' approval';
        if (level > 0 && a.get('role') != null && ROLES.indexOf(String.valueOf(a.get('role'))) < level && !status.startsWith('Needs')) status = 'Needs ' + role + ' approval';
        return new Map<String, Object>{ 'status' => status, 'reasons' => reasons, 'history' => a.get('history'), 'level' => level, 'role' => role,
            'rules' => 'Seller up to 5% below the catalogue price; Sales Manager above 5%; Commercial above 10%, more than ' + AUTO_APPROVE_SITES + ' sites or above ' + AUTO_APPROVE_MONTHLY.format() + ' a month; Commercial Director above 20%' };
    }
    /** request, withdraw, approve, reject: recorded with who and when; the role is the level the quote needs now. */
    public static Map<String, Object> approvalAction(Id quoteId, String action, String note) {
        if (!new Set<String>{ 'request', 'withdraw', 'approve', 'reject', 'reopen' }.contains(action)) throw new SitesException('Unknown approval action.');
        Map<String, Object> cur = currentApproval(quoteId);
        if (cur.get('status') == 'Auto-approved') throw new SitesException('This quote is within the seller\'s authority; no approval is needed.');
        String role = String.valueOf(cur.get('role'));
        EsmNx_Desk__c r = stateRec(quoteId); Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Map<String, Object> a = s.get('approval') instanceof Map<String, Object> ? (Map<String, Object>) s.get('approval') : new Map<String, Object>();
        String st = action == 'request' || action == 'reopen' ? 'Submitted to ' + role : action == 'approve' ? 'Approved by ' + role : action == 'reject' ? 'Rejected by ' + role : 'Needs ' + role + ' approval';
        List<Object> h = EsmNx.listOf(a.get('history')); h.add(new Map<String, Object>{ 'status' => action == 'withdraw' ? 'Request withdrawn' : st, 'at' => System.now(), 'by' => UserInfo.getName(), 'note' => note });
        a.put('status', st); a.put('history', h); a.put('role', role); a.put('reasonsKey', String.join(EsmNx.listOf(cur.get('reasons')), '|'));
        s.put('approval', a); r.State__c = JSON.serialize(s); r.Approval_Status__c = st.left(120); update as user r;
        // rejected: the seller's overrides come off again (ESM's undo, recorded), so the quote is back at the catalogue price
        if (action == 'reject' && !Test.isRunningTest()) System.enqueueJob(new RevertOverridesJob(quoteId));
        return currentApproval(quoteId);
    }
    /** After a rejection: undoes the seller's applied price overrides on the quote, newest first, through the harness (each recorded as undone). */
    public class RevertOverridesJob implements Queueable, Database.AllowsCallouts {
        Id q; public RevertOverridesJob(Id q) { this.q = q; }
        public void execute(QueueableContext qc) { revertOverrides(q); }
    }
    @TestVisible static Integer revertOverrides(Id q) {
        // each override is reversed by its own undo step with what it recorded (it need not be the latest change on the quote), newest first
        Integer n = 0; EsmHarness.Context ctx = new EsmHarness.Context(q, 'App', 'App');
        List<ESM_Harness_Run__c> done = new List<ESM_Harness_Run__c>();
        for (ESM_Harness_Run__c r : [SELECT Id, Capability__c, Result__c FROM ESM_Harness_Run__c WHERE Quote__c = :q AND Capability__c IN ('Override_Meal_Deal', 'Override_Site_Charge') AND Status__c = 'Verified' ORDER BY CreatedDate DESC LIMIT 5]) {
            try {
                Map<String, Object> res = String.isBlank(r.Result__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.Result__c);
                new EsmNxA_Overrides().run(r.Capability__c == 'Override_Meal_Deal' ? 'mealUndo' : 'chargeUndo', new Map<String, Object>{ 'quoteId' => q, 'done' => res }, ctx);
                done.add(new ESM_Harness_Run__c(Id = r.Id, Status__c = 'Undone', Message__c = 'Undone: the approval was rejected')); n++;
            } catch (Exception e) { System.debug(LoggingLevel.WARN, 'override not undone: ' + e.getMessage()); }
        }
        if (!done.isEmpty()) update done;
        if (n > 0) EsmNx.changed(q, null, null, 'approval');
        return n;
    }
    /** The quote's approval now, for a desk sale or multi-site quote. */
    public static Map<String, Object> currentApproval(Id quoteId) {
        Integer n = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__MemberType__c = 'Location' WITH USER_MODE];
        Decimal monthly = 0; for (AggregateResult ar : [SELECT SUM(vlocity_cmt__RecurringTotal__c) t FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) monthly = ar.get('t') == null ? 0 : (Decimal) ar.get('t');
        return approval(quoteId, monthly, n, n <= 1);
    }
    /** Seller overrides on this quote (key -> {label, list, value, pct, reason, by, at}). */
    public static Map<String, Object> overrides(Id quoteId) { return state(quoteId, 'overrides'); }
    public static void putOverrides(Id quoteId, Map<String, Object> changes) {
        EsmNx_Desk__c r = stateRec(quoteId); Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Map<String, Object> ov = s.get('overrides') instanceof Map<String, Object> ? (Map<String, Object>) s.get('overrides') : new Map<String, Object>();
        for (String k : changes.keySet()) { if (changes.get(k) == null) ov.remove(k); else ov.put(k, changes.get(k)); }
        s.put('overrides', ov);
        // a new or changed override is a new request: an earlier approval or rejection no longer applies (it stays in the history)
        Map<String, Object> a = s.get('approval') instanceof Map<String, Object> ? (Map<String, Object>) s.get('approval') : null;
        if (a != null && a.get('status') != null && (String.valueOf(a.get('status')).startsWith('Approved') || String.valueOf(a.get('status')).startsWith('Rejected'))) {
            List<Object> h = EsmNx.listOf(a.get('history')); Boolean removed = true; for (Object v : changes.values()) if (v != null) removed = false;
            h.add(new Map<String, Object>{ 'status' => removed ? 'Override undone' : 'Override changed: approval needed again', 'at' => System.now(), 'by' => UserInfo.getName() });
            a.put('history', h); a.remove('status'); a.remove('reasonsKey'); a.remove('role'); s.put('approval', a); r.Approval_Status__c = null;
        }
        r.State__c = JSON.serialize(s); update as user r;
    }
    /** Re-price these sites' distance and construction (the overrides apply), one site per transaction in the background. */
    public static void repriceDistance(Id quoteId, List<String> memberIds) {
        EsmNx_Desk__c r = stateRec(quoteId); Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        List<Object> todo = EsmNx.listOf(s.get('distanceTodo'));
        Map<String, Object> dist = s.get('distance') instanceof Map<String, Object> ? (Map<String, Object>) s.get('distance') : new Map<String, Object>();
        for (String id : memberIds) if (dist.containsKey(id) && !todo.contains(id)) todo.add(id);
        s.put('distanceTodo', todo); r.State__c = JSON.serialize(s); update as user r;
        if (!todo.isEmpty() && !Test.isRunningTest()) System.enqueueJob(new EsmNxA_SiteGroups.DistanceJob(quoteId));
    }

    /* ============================================================ state */
    /** One distance runner per quote (two would price the same site twice): true when this caller may start it. A runner older than 15 minutes is taken as stopped. */
    public static Boolean claimRunner(Id quoteId) {
        EsmNx_Desk__c r = lockedState(quoteId);
        Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Object at = s.get('distanceRunner');
        if (at != null) { try { if ((Datetime) JSON.deserialize(JSON.serialize(at), Datetime.class) > System.now().addMinutes(-15)) return false; } catch (Exception e) { } }
        s.put('distanceRunner', System.now()); r.State__c = JSON.serialize(s); update as user r;
        return true;
    }
    public static void releaseRunner(Id quoteId) {
        EsmNx_Desk__c r = lockedState(quoteId);
        Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        s.remove('distanceRunner'); r.State__c = JSON.serialize(s); update as user r;
    }
    static void rememberOld(Id quoteId, String site, Id rootId, List<Object> lineIds) {
        EsmNx_Desk__c r = lockedState(quoteId);
        Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Map<String, Object> old = s.get('distanceOld') instanceof Map<String, Object> ? (Map<String, Object>) s.get('distanceOld') : new Map<String, Object>();
        old.put(String.valueOf(rootId), new Map<String, Object>{ 'site' => site, 'lines' => lineIds, 'at' => System.now() });
        s.put('distanceOld', old); r.State__c = JSON.serialize(s); update as user r;
    }
    /** Removes the old lines left behind by a distance edit once ESM's copy is on the quote (same offer, same site, another record). Returns how many are still waiting. */
    public static Integer sweepOld(Id quoteId) {
        EsmNx_Desk__c r = lockedState(quoteId);
        Map<String, Object> s = String.isBlank(r.State__c) ? new Map<String, Object>() : (Map<String, Object>) JSON.deserializeUntyped(r.State__c);
        Map<String, Object> old = s.get('distanceOld') instanceof Map<String, Object> ? (Map<String, Object>) s.get('distanceOld') : new Map<String, Object>();
        if (old.isEmpty()) return 0;
        List<Id> toDelete = new List<Id>();
        for (String rootKey : new List<String>(old.keySet())) {
            Map<String, Object> e = (Map<String, Object>) old.get(rootKey);
            Set<Id> lines = new Set<Id>(); for (Object o : EsmNx.listOf(e.get('lines'))) lines.add((Id) String.valueOf(o)); lines.add((Id) rootKey);
            List<QuoteLineItem> root = [SELECT Id, Product2Id, vlocity_cmt__QuoteMemberId__c, vlocity_cmt__QuoteGroupId__c FROM QuoteLineItem WHERE Id = :rootKey];
            if (root.isEmpty()) { old.remove(rootKey); continue; }
            Integer copies = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__ParentItemId__c = null AND Product2Id = :root[0].Product2Id
                              AND vlocity_cmt__QuoteMemberId__c = :root[0].vlocity_cmt__QuoteMemberId__c AND vlocity_cmt__QuoteGroupId__c = :root[0].vlocity_cmt__QuoteGroupId__c AND Id NOT IN :lines];
            if (copies > 0) { toDelete.addAll(lines); old.remove(rootKey); }
        }
        if (!toDelete.isEmpty()) {
            delete [SELECT Id FROM vlocity_cmt__QuoteAppliedPromotionItem__c WHERE vlocity_cmt__QuoteLineItemId__c IN :toDelete];
            delete [SELECT Id FROM QuoteLineItem WHERE Id IN :toDelete];
        }
        s.put('distanceOld', old); r.State__c = JSON.serialize(s); update as user r;
        return old.size();
    }
    public class SweepJob implements Queueable {
        Id q; Integer attempt;
        public SweepJob(Id q, Integer attempt) { this.q = q; this.attempt = attempt; }
        public void execute(QueueableContext qc) { if (sweepOld(q) > 0 && attempt < 6) System.enqueueJob(new SweepJob(q, attempt + 1), 1); }
    }
    static EsmNx_Desk__c lockedState(Id quoteId) {
        Id rid = stateRec(quoteId).Id;
        return [SELECT Id, State__c FROM EsmNx_Desk__c WHERE Id = :rid WITH USER_MODE FOR UPDATE];
    }
    static EsmNx_Desk__c stateRec(Id quoteId) {
        List<EsmNx_Desk__c> rs = [SELECT Id, State__c FROM EsmNx_Desk__c WHERE Quote__c = :quoteId WITH USER_MODE ORDER BY CreatedDate LIMIT 1];
        if (!rs.isEmpty()) return rs[0];
        EsmNx_Desk__c r = new EsmNx_Desk__c(Quote__c = quoteId, State__c = '{}'); insert as user r; return r;
    }
    static Map<String, Object> state(Id quoteId, String key) {
        List<EsmNx_Desk__c> rs = [SELECT State__c FROM EsmNx_Desk__c WHERE Quote__c = :quoteId WITH USER_MODE ORDER BY CreatedDate LIMIT 1];
        if (rs.isEmpty() || String.isBlank(rs[0].State__c)) return new Map<String, Object>();
        Object b = ((Map<String, Object>) JSON.deserializeUntyped(rs[0].State__c)).get(key);
        return b instanceof Map<String, Object> ? (Map<String, Object>) b : new Map<String, Object>();
    }
}
