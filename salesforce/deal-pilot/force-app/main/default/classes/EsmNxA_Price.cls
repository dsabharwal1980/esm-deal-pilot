/**
 * Harness adapter for price adjustments and the quote's price picture:
 *   Remove_Price_Adjustment (change): removes manual price adjustments on specific line items (by offer, site and charge: one-time,
 *     recurring or both), through ESM's own delete request; ESM prices once afterwards. Undo applies the same adjustments again.
 *   pricing(quoteId): every discount on the quote (one or more; one-time and/or recurring; status) and every manual price adjustment
 *     on its lines (offer, site, charge, method, value), for the "Discounts and price adjustments" panel.
 * Adjustments from promotions are not touched (they belong to the promotion).
 */
public with sharing class EsmNxA_Price implements EsmHarness.Adapter {
    static EsmHarnessEsm E { get { return EsmHarnessEsm.svc; } }
    @TestVisible static Boolean skipEsm = false;

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        String quoteId = input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId;
        switch on op {
            when 'adjustments' { return preview(quoteId, input); }
            when 'remove' { return remove(quoteId, EsmNx.mapOf(input.get('preview'))); }
            when 'restore' { return restore(quoteId, EsmNx.mapOf(input.get('removed'))); }
            when 'verifyRemoved' { return verifyRemoved(EsmNx.mapOf(input.get('removed'))); }
            when 'discountsPreview' { return discountsPreview(quoteId, input, ctx); }
            when 'removeDiscounts' { return removeDiscounts(EsmNx.mapOf(input.get('preview')), ctx); }
            when 'restoreDiscounts' { return restoreDiscounts(EsmNx.mapOf(input.get('removed')), ctx); }
            when 'verifyDiscountsGone' { return verifyDiscountsGone(EsmNx.mapOf(input.get('removed')), ctx); }
        }
        throw new EsmHarness.HarnessException('EsmNxA_Price has no operation ' + op);
    }

    /* ------------------------------------------------------------------ reading */
    /** recurring / oneTime from ESM's pricing variable code (REC_MNTH_STD_PRC_ADJ_PCT, OT_STD_PRC_ADJ_ABS, ...) */
    public static String chargeOf(String code) { return code != null && code.startsWith('OT') ? 'oneTime' : 'recurring'; }
    public static String methodOf(String code) {
        if (code == null) return 'Percent';
        if (code.endsWith('_ABS')) return 'Absolute';
        if (code.contains('OVRD') || code.contains('OVERRIDE')) return 'Override';
        return 'Percent';
    }
    static String words(String method, Decimal v, String charge) {
        String c = charge == 'oneTime' ? ' one-time' : ' monthly';
        if (method == 'Absolute') return (v < 0 ? '−' : '+') + EsmNx.money(Math.abs(v)) + c;
        if (method == 'Override') return 'price set to ' + EsmNx.money(v) + c;
        return (v < 0 ? '−' : '+') + Math.abs(v).stripTrailingZeros().toPlainString() + '%' + c;
    }
    public class Adj {
        public String id; public String lineId; public String offer; public String site; public String charge; public String method; public Decimal value; public String label;
    }
    /** Manual price adjustments on the quote's lines (not promotions), optionally only for an offer, sites, charge or ids. */
    public static List<Adj> adjustments(String quoteId, String offer, String sites, String charge, Set<String> ids) {
        List<Adj> out = new List<Adj>();
        List<String> siteWords = new List<String>();
        if (String.isNotBlank(sites)) for (String s : sites.split(',')) if (String.isNotBlank(s)) siteWords.add(s.trim().toLowerCase());
        for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT Id, vlocity_cmt__QuoteItemId__c, vlocity_cmt__QuoteItemId__r.Product2.Name, vlocity_cmt__QuoteItemId__r.vlocity_cmt__QuoteMemberId__r.Name,
                    vlocity_cmt__QuoteItemId__r.vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c, vlocity_cmt__QuoteItemId__r.vlocity_cmt__QuoteGroupId__r.Name,
                    vlocity_cmt__AdjustmentValue__c, vlocity_cmt__PricingVariableCode__c, vlocity_cmt__PricingVariableId__r.vlocity_cmt__AdjustmentMethod__c
                    FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__r.QuoteId = :quoteId AND vlocity_cmt__PromotionId__c = null
                    AND vlocity_cmt__QuoteAppliedPromotionId__c = null WITH USER_MODE ORDER BY CreatedDate LIMIT 2000]) {
            Adj x = new Adj();
            x.id = a.Id; x.lineId = a.vlocity_cmt__QuoteItemId__c; x.offer = a.vlocity_cmt__QuoteItemId__r?.Product2?.Name;
            QuoteLineItem l = a.vlocity_cmt__QuoteItemId__r;
            x.site = l?.vlocity_cmt__QuoteMemberId__r?.vlocity_cmt__Title__c != null ? l.vlocity_cmt__QuoteMemberId__r.vlocity_cmt__Title__c
                   : l?.vlocity_cmt__QuoteMemberId__r?.Name != null ? l.vlocity_cmt__QuoteMemberId__r.Name : l?.vlocity_cmt__QuoteGroupId__r?.Name != null ? l.vlocity_cmt__QuoteGroupId__r.Name : 'the quote';
            x.charge = chargeOf(a.vlocity_cmt__PricingVariableCode__c); x.method = a.vlocity_cmt__PricingVariableId__r?.vlocity_cmt__AdjustmentMethod__c != null ? a.vlocity_cmt__PricingVariableId__r.vlocity_cmt__AdjustmentMethod__c : methodOf(a.vlocity_cmt__PricingVariableCode__c);
            x.value = a.vlocity_cmt__AdjustmentValue__c == null ? 0 : a.vlocity_cmt__AdjustmentValue__c;
            x.label = words(x.method, x.value, x.charge);
            if (ids != null && !ids.isEmpty() && !ids.contains(x.id)) continue;
            if (String.isNotBlank(offer) && (x.offer == null || !x.offer.containsIgnoreCase(offer.trim()))) continue;
            if (charge == 'recurring' || charge == 'oneTime') { if (x.charge != charge) continue; }
            if (!siteWords.isEmpty()) { Boolean hit = false; for (String w : siteWords) if (x.site != null && x.site.toLowerCase().contains(w)) hit = true; if (!hit) continue; }
            out.add(x);
        }
        return out;
    }

    Map<String, Object> preview(String quoteId, Map<String, Object> input) {
        Set<String> ids = new Set<String>();
        Object raw = input.get('ids');
        if (raw instanceof List<Object>) for (Object o : (List<Object>) raw) ids.add(String.valueOf(o));
        else if (raw != null && String.isNotBlank(String.valueOf(raw)) && !String.valueOf(raw).startsWith('${')) for (String s : String.valueOf(raw).split(',')) ids.add(s.trim());
        String offer = clean(input.get('offer')), sites = clean(input.get('sites')), charge = clean(input.get('charge'));
        List<Adj> found = adjustments(quoteId, offer, sites, charge, ids);
        if (found.isEmpty()) throw new EsmHarness.HarnessException('There is no price adjustment' + (offer == null ? '' : ' on ' + offer) + (charge == 'oneTime' ? ' on one-time charges' : charge == 'recurring' ? ' on recurring charges' : '') + ' to remove.');
        List<Object> facts = new List<Object>(), items = new List<Object>();
        for (Adj a : found) {
            if (facts.size() < 6) facts.add(a.offer + ' at ' + a.site + ': ' + a.label);
            items.add(new Map<String, Object>{ 'id' => a.id, 'lineId' => a.lineId, 'method' => a.method, 'value' => a.value, 'charge' => a.charge, 'label' => a.offer + ' at ' + a.site + ': ' + a.label });
        }
        if (found.size() > 6) facts.add('and ' + (found.size() - 6) + ' more');
        facts.add('ESM removes them and prices the quote again; Undo applies them again');
        return new Map<String, Object>{ 'kind' => 'adjustmentRemoval', 'title' => 'Remove ' + found.size() + ' price adjustment' + (found.size() == 1 ? '' : 's') + (offer == null ? '' : ' on ' + offer),
            'facts' => facts, 'items' => items, 'count' => found.size() };
    }
    static String clean(Object o) { String s = EsmNx.str(o); return s == null || s.startsWith('${') || s == 'both' ? null : s; }

    /* ------------------------------------------------------------------ writing (through ESM) */
    Map<String, Object> remove(String quoteId, Map<String, Object> pv) {
        List<Object> items = EsmNx.listOf(pv.get('items'));
        if (!skipEsm) {
            List<String> notes = new List<String>();
            for (Object o : items) {
                Map<String, Object> m = (Map<String, Object>) o;
                try { E.deleteAdjustment(quoteId, String.valueOf(m.get('lineId')), String.valueOf(m.get('id'))); }
                catch (Exception e) { if (!cartNote(e, notes)) throw e; }
            }
            try { E.priceCart(quoteId); } catch (Exception e) { if (!cartNote(e, notes)) throw e; }
            return new Map<String, Object>{ 'items' => items, 'removed' => items.size(), 'notes' => notes };
        }
        return new Map<String, Object>{ 'items' => items, 'removed' => items.size() };
    }
    /**
     * ESM checks the whole cart after each change and reports details still to fill in (for example the Installation contact and
     * appointment) as errors. Those do not stop the removal, which ESM has done; they are kept as notes for the seller. Verify still
     * checks that every adjustment is gone.
     */
    @TestVisible static Boolean cartNote(Exception e, List<String> notes) {
        String m = e.getMessage() == null ? '' : e.getMessage();
        if (!m.containsIgnoreCase('Required attribute missing')) return false;
        if (!notes.contains(m.removeStart('ESM: '))) notes.add(m.removeStart('ESM: '));
        return true;
    }
    Map<String, Object> restore(String quoteId, Map<String, Object> removed) {
        Integer n = 0;
        for (Object o : EsmNx.listOf(removed.get('items'))) {
            Map<String, Object> m = (Map<String, Object>) o; Boolean ot = m.get('charge') == 'oneTime';
            if (!skipEsm) E.applyAdjustment(quoteId, String.valueOf(m.get('lineId')), String.valueOf(m.get('method')), EsmHarness.toDecimal(m.get('value')),
                ot ? 'vlocity_cmt__OneTimeCharge__c' : 'vlocity_cmt__RecurringCharge__c', ot ? 'OT_STD_PRC' : 'REC_MNTH_STD_PRC');
            n++;
        }
        if (!skipEsm && n > 0) E.priceCart(quoteId);
        return new Map<String, Object>{ 'restored' => n };
    }
    Map<String, Object> verifyRemoved(Map<String, Object> removed) {
        Set<String> ids = new Set<String>();
        for (Object o : EsmNx.listOf(removed.get('items'))) ids.add(String.valueOf(((Map<String, Object>) o).get('id')));
        Integer left = [SELECT COUNT() FROM vlocity_cmt__QuotePricingAdjustment__c WHERE Id IN :ids WITH USER_MODE];
        return new Map<String, Object>{ 'ok' => left == 0, 'details' => (ids.size() - left) + ' of ' + ids.size() + ' price adjustments removed' };
    }

    /* ------------------------------------------------------------------ several discounts at once (ESM's own steps, one discount at a time) */
    @TestVisible static EsmHarness.Adapter manage = null;
    static EsmHarness.Adapter mgr() { if (manage == null) manage = (EsmHarness.Adapter) Type.forName('EsmHA_Manage').newInstance(); return manage; }
    /** The discounts to remove: named ones (comma-separated), or every discount on the quote, optionally only one-time or recurring ones or with a status. */
    Map<String, Object> discountsPreview(String quoteId, Map<String, Object> input, EsmHarness.Context ctx) {
        String names = clean(input.get('discounts')), charge = clean(input.get('charge')), status = clean(input.get('status'));
        Set<String> wanted = new Set<String>();
        if (names != null && names.toLowerCase() != 'all') for (String n : names.split(',')) if (String.isNotBlank(n)) wanted.add(n.trim().toLowerCase());
        List<Object> items = new List<Object>(); List<Object> facts = new List<Object>();
        for (Object o : EsmNx.listOf(pricing(quoteId).get('discounts'))) {
            Map<String, Object> d = (Map<String, Object>) o;
            if (!wanted.isEmpty() && !wanted.contains(String.valueOf(d.get('name')).toLowerCase())) continue;
            if (charge == 'recurring' || charge == 'oneTime') { if (d.get('charge') != charge) continue; }
            if (status != null && !String.valueOf(d.get('status')).equalsIgnoreCase(status)) continue;
            items.add(new Map<String, Object>{ 'name' => d.get('name'), 'id' => d.get('id'), 'charge' => d.get('charge'), 'status' => d.get('status') });
            if (facts.size() < 6) facts.add(d.get('name') + ' (' + (d.get('charge') == 'oneTime' ? 'one-time' : 'recurring') + ', ' + d.get('status') + ')');
        }
        if (items.isEmpty()) throw new EsmHarness.HarnessException('There is no discount' + (charge == 'oneTime' ? ' on one-time charges' : charge == 'recurring' ? ' on recurring charges' : '') + ' to remove.');
        if (items.size() > 6) facts.add('and ' + (items.size() - 6) + ' more');
        facts.add('ESM removes each one and prices the quote again; Undo puts them back');
        return new Map<String, Object>{ 'kind' => 'discountRemoval', 'title' => 'Remove ' + items.size() + ' discount' + (items.size() == 1 ? '' : 's'), 'facts' => facts, 'items' => items, 'count' => items.size() };
    }
    Map<String, Object> removeDiscounts(Map<String, Object> pv, EsmHarness.Context ctx) {
        List<Object> removed = new List<Object>();
        for (Object o : EsmNx.listOf(pv.get('items'))) {
            Map<String, Object> d = (Map<String, Object>) o;
            if (skipEsm) { removed.add(new Map<String, Object>{ 'name' => d.get('name'), 'discount' => d, 'removed' => new Map<String, Object>() }); continue; }
            Map<String, Object> found = mgr().run('discount', new Map<String, Object>{ 'discount' => d.get('name') }, ctx);
            Map<String, Object> r = mgr().run('removeDiscount', new Map<String, Object>{ 'discount' => found }, ctx);
            removed.add(new Map<String, Object>{ 'name' => d.get('name'), 'discount' => found, 'removed' => r });
        }
        return new Map<String, Object>{ 'items' => removed, 'removedCount' => removed.size() };
    }
    Map<String, Object> restoreDiscounts(Map<String, Object> removed, EsmHarness.Context ctx) {
        Integer n = 0;
        for (Object o : EsmNx.listOf(removed.get('items'))) {
            Map<String, Object> d = (Map<String, Object>) o;
            if (!skipEsm) mgr().run('restoreDiscount', new Map<String, Object>{ 'removed' => d.get('removed') }, ctx);
            n++;
        }
        return new Map<String, Object>{ 'restored' => n };
    }
    Map<String, Object> verifyDiscountsGone(Map<String, Object> removed, EsmHarness.Context ctx) {
        Set<String> names = new Set<String>();
        for (Object o : EsmNx.listOf(removed.get('items'))) names.add(String.valueOf(((Map<String, Object>) o).get('name')));
        Integer left = [SELECT COUNT() FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__QuoteId__c = :ctx.quoteId AND Name IN :names WITH USER_MODE];
        return new Map<String, Object>{ 'ok' => left == 0, 'details' => (names.size() - left) + ' of ' + names.size() + ' discounts removed' };
    }

    /* ------------------------------------------------------------------ the price picture */
    /** Discounts (one or more; one-time and/or recurring) and manual price adjustments on the quote. */
    public static Map<String, Object> pricing(String quoteId) {
        List<Object> discounts = new List<Object>();
        Integer recurringD = 0, oneTimeD = 0, waiting = 0, approvedNotApplied = 0;
        Set<Id> applied = new Set<Id>();
        try { for (vlocity_cmt__QuoteDiscountPricing__c p : [SELECT vlocity_cmt__QuoteDiscountId__c FROM vlocity_cmt__QuoteDiscountPricing__c WHERE vlocity_cmt__QuoteDiscountId__r.vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE LIMIT 2000]) applied.add(p.vlocity_cmt__QuoteDiscountId__c); }
        catch (Exception e) { }
        for (vlocity_cmt__QuoteDiscount__c d : [SELECT Id, Name, vlocity_cmt__ApprovalStatus__c, CreatedDate FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__QuoteId__c = :quoteId
                                                AND vlocity_cmt__DiscountTemplateId__c = null WITH USER_MODE ORDER BY CreatedDate LIMIT 200]) {
            Map<String, Object> info = new Map<String, Object>();
            try { info = EsmNx_DealDesk.discountInfo(quoteId, d.Id); } catch (Exception e) { }
            String charge = EsmNx.str(info.get('charge')) == null ? 'recurring' : EsmNx.str(info.get('charge'));
            if (charge == 'oneTime') oneTimeD++; else recurringD++;
            String st = d.vlocity_cmt__ApprovalStatus__c;
            if (st == 'Pending' || st == 'Submitted') waiting++;
            Boolean isApplied = applied.contains(d.Id);
            if (st == 'Approved' && !isApplied) approvedNotApplied++;
            discounts.add(new Map<String, Object>{ 'id' => d.Id, 'name' => d.Name, 'status' => st == null ? 'Draft' : st, 'charge' => charge, 'label' => info.get('label'),
                'appliesTo' => info.get('appliesToAll') == true ? 'Whole quote' : info.get('productNames'), 'applied' => isApplied });
        }
        List<Object> adjs = new List<Object>();
        Integer recurringA = 0, oneTimeA = 0;
        for (Adj a : adjustments(quoteId, null, null, null, null)) {
            if (a.charge == 'oneTime') oneTimeA++; else recurringA++;
            adjs.add(new Map<String, Object>{ 'id' => a.id, 'lineId' => a.lineId, 'offer' => a.offer, 'site' => a.site, 'charge' => a.charge, 'method' => a.method, 'value' => a.value, 'label' => a.label });
        }
        return new Map<String, Object>{ 'discounts' => discounts, 'adjustments' => adjs,
            'summary' => new Map<String, Object>{ 'discounts' => discounts.size(), 'recurringDiscounts' => recurringD, 'oneTimeDiscounts' => oneTimeD, 'waitingApproval' => waiting,
                'approvedNotApplied' => approvedNotApplied, 'adjustments' => adjs.size(), 'recurringAdjustments' => recurringA, 'oneTimeAdjustments' => oneTimeA } };
    }
}
