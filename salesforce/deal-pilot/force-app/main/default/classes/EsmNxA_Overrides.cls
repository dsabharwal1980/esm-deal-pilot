/**
 * ESM Reimagined: the seller overrides an amount and asks for approval, as harness capabilities (prepare, apply, verify, undo).
 *   Override_Site_Charge  : the distance charge (monthly) or the excess construction charge (one-off) of chosen sites;
 *   Override_Meal_Deal    : the meal deal percentage on a desk sale;
 *   Request_Quote_Approval / Decide_Quote_Approval : the approval the quote needs at its level (EsmNx_Sites.approval).
 * The reduction is measured against the catalogue price; the approval level follows it (Seller up to 5%, Sales Manager, Commercial, Commercial Director).
 */
public with sharing class EsmNxA_Overrides implements EsmHarness.Adapter {
    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = (Id) (input.get('quoteId') != null ? String.valueOf(input.get('quoteId')) : ctx.quoteId);
        switch on op {
            when 'chargeTry' { return chargeTry(q, EsmNx.mapOf(input.get('sites')), EsmNx.str(input.get('charge')), num(input.get('amount')), EsmNx.str(input.get('reason'))); }
            when 'chargeApply' { return chargeApply(q, EsmNx.mapOf(input.get('preview'))); }
            when 'chargeUndo' { return chargeUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'mealTry' { return mealTry(q, num(input.get('percent')), EsmNx.str(input.get('reason'))); }
            when 'mealApply' { return mealApply(q, EsmNx.mapOf(input.get('preview'))); }
            when 'mealUndo' { return mealUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'verifyOverrides' { return verifyOverrides(q, EsmNx.mapOf(input.get('done'))); }
            when 'approvalTry' { return approvalTry(q, EsmNx.str(input.get('decision'))); }
            when 'approvalApply' { return approvalApply(q, EsmNx.mapOf(input.get('preview')), EsmNx.str(input.get('note'))); }
            when 'approvalUndo' { return approvalUndo(q, EsmNx.mapOf(input.get('done'))); }
            when 'approvalVerify' { Map<String, Object> a = EsmNx_Sites.currentApproval(q); return new Map<String, Object>{ 'ok' => true, 'details' => 'Approval: ' + a.get('status') }; }
        }
        throw new EsmHarness.HarnessException('Unknown overrides step ' + op);
    }
    static Decimal num(Object o) { if (o == null) return null; String t = String.valueOf(o).replaceAll('[^0-9.\\-]', ''); return String.isBlank(t) ? null : Decimal.valueOf(t); }
    public static Decimal reduction(Decimal listPrice, Decimal value) { return listPrice == null || listPrice <= 0 || value >= listPrice ? 0 : ((listPrice - value) / listPrice * 100).setScale(1); }
    static String levelText(Decimal pct) {
        Integer l = EsmNx_Sites.levelFor(pct);
        return pct <= 0 ? 'At or above the catalogue price: no approval needed' : pct.setScale(1) + '% below the catalogue price: ' + (l == 0 ? 'within the seller\'s authority' : 'needs ' + EsmNx_Sites.ROLES[l] + ' approval');
    }

    /* ------------------------------------------------------------ site charges */
    @TestVisible static String chargeKind(String said) { return said != null && Pattern.matches('(?i).*(construct|new build|excess|one.?off|ecc).*', said) ? 'ecc' : 'dist'; }
    @TestVisible static Map<String, Object> chargeTry(Id q, Map<String, Object> sites, String charge, Decimal amount, String reason) {
        if (amount == null || amount < 0) throw new EsmHarness.HarnessException('What amount should it be?');
        List<String> ids = EsmNxA_SiteGroups.memberIds(sites);
        if (ids.isEmpty()) throw new EsmHarness.HarnessException('No sites found for that.');
        String kind = chargeKind(charge);
        Map<String, Object> dist = EsmNx.mapOf(EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('distance')), ov = EsmNx_Sites.overrides(q);
        Map<String, String> names = new Map<String, String>();
        for (vlocity_cmt__QuoteMember__c m : [SELECT Id, Name, vlocity_cmt__Title__c FROM vlocity_cmt__QuoteMember__c WHERE Id IN :ids WITH USER_MODE]) names.put(m.Id, String.isNotBlank(m.vlocity_cmt__Title__c) ? m.vlocity_cmt__Title__c : m.Name);
        List<String> ok = new List<String>(), skipped = new List<String>(); Decimal maxPct = 0, listShown = null; Map<String, Object> previous = new Map<String, Object>(), lists = new Map<String, Object>();
        for (String id : ids) {
            Map<String, Object> d = EsmNx.mapOf(dist.get(id));
            String band = EsmNx.str(d.get('band')), constr = EsmNx.str(d.get('construction'));
            if (kind == 'dist' && band == null || kind == 'ecc' && constr == null) { skipped.add(names.get(id)); continue; }
            Decimal listPrice = kind == 'dist' ? EsmNx_Sites.price('DIST', band) : EsmNx_Sites.price('ECC', constr);
            ok.add(id); lists.put(id, listPrice); previous.put(id, ov.get(kind + ':' + id)); listShown = listPrice;
            maxPct = Math.max(maxPct, reduction(listPrice, amount));
        }
        if (ok.isEmpty()) throw new EsmHarness.HarnessException(kind == 'dist' ? 'Those sites have no distance band yet: check distance first.' : 'None of those sites needs new build, so there is no construction charge.');
        List<String> okNames = new List<String>(); for (String id : ok) okNames.add(names.get(id));
        String what = kind == 'dist' ? 'Network distance charge' : 'Excess construction charge';
        List<Object> facts = new List<Object>{ what + ': ' + EsmNx.money(amount) + (kind == 'dist' ? ' a month' : ' one-off') + ' instead of the catalogue ' + (listShown == null ? '' : EsmNx.money(listShown)) + (ok.size() > 1 ? ' (or each site\'s band price)' : ''),
            'Sites: ' + EsmNxA_SiteGroups.shown(okNames), levelText(maxPct) };
        if (String.isNotBlank(reason)) facts.add('Reason: ' + reason);
        if (!skipped.isEmpty()) facts.add('Left as they are (no ' + (kind == 'dist' ? 'distance band' : 'new build') + '): ' + EsmNxA_SiteGroups.shown(skipped));
        return new Map<String, Object>{ 'kind' => 'overrideCharge', 'title' => what + ' ' + EsmNx.money(amount) + ' at ' + ok.size() + ' site' + (ok.size() == 1 ? '' : 's'),
            'facts' => facts, 'memberIds' => ok, 'charge' => kind, 'amount' => amount, 'reason' => reason, 'lists' => lists, 'previous' => previous, 'pct' => maxPct, 'names' => names };
    }
    static Map<String, Object> chargeApply(Id q, Map<String, Object> pv) {
        String kind = EsmNx.str(pv.get('charge')); Decimal amount = num(pv.get('amount')); Map<String, Object> lists = EsmNx.mapOf(pv.get('lists')), names = EsmNx.mapOf(pv.get('names'));
        Map<String, Object> changes = new Map<String, Object>(); List<String> ids = new List<String>();
        for (Object o : EsmNx.listOf(pv.get('memberIds'))) {
            String id = String.valueOf(o); ids.add(id); Decimal listPrice = num(lists.get(id));
            changes.put(kind + ':' + id, new Map<String, Object>{ 'label' => (kind == 'dist' ? 'distance charge' : 'construction charge') + ' at ' + names.get(id), 'list' => listPrice, 'value' => amount,
                'pct' => reduction(listPrice, amount), 'reason' => pv.get('reason'), 'by' => UserInfo.getName(), 'at' => System.now() });
        }
        EsmNx_Sites.putOverrides(q, changes);
        EsmNx_Sites.repriceDistance(q, ids);
        return new Map<String, Object>{ 'keys' => new List<String>(changes.keySet()), 'previous' => prefixed(kind, EsmNx.mapOf(pv.get('previous'))), 'memberIds' => ids, 'kind' => 'charge' };
    }
    static Map<String, Object> prefixed(String kind, Map<String, Object> prev) { Map<String, Object> out = new Map<String, Object>(); for (String id : prev.keySet()) out.put(kind + ':' + id, prev.get(id)); return out; }
    static Map<String, Object> chargeUndo(Id q, Map<String, Object> done) {
        Map<String, Object> changes = new Map<String, Object>(); Map<String, Object> prev = EsmNx.mapOf(done.get('previous'));
        for (Object k : EsmNx.listOf(done.get('keys'))) changes.put(String.valueOf(k), prev.get(String.valueOf(k)));
        EsmNx_Sites.putOverrides(q, changes);
        List<String> ids = new List<String>(); for (Object o : EsmNx.listOf(done.get('memberIds'))) ids.add(String.valueOf(o));
        EsmNx_Sites.repriceDistance(q, ids);
        return new Map<String, Object>{ 'restored' => changes.size() };
    }
    static Map<String, Object> verifyOverrides(Id q, Map<String, Object> done) {
        Map<String, Object> ov = EsmNx_Sites.overrides(q); Integer n = 0; List<Object> keys = EsmNx.listOf(done.get('keys'));
        for (Object k : keys) if (ov.containsKey(String.valueOf(k))) n++;
        return new Map<String, Object>{ 'ok' => n == keys.size(), 'details' => n + ' of ' + keys.size() + ' overrides recorded; ESM re-prices in the background' };
    }

    /* ------------------------------------------------------------ meal deal (desk sale) */
    @TestVisible static Map<String, Object> mealTry(Id q, Decimal percent, String reason) {
        if (percent == null || percent <= 0 || percent >= 100) throw new EsmHarness.HarnessException('What percentage should the meal deal take off?');
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q)), md = EsmNx.mapOf(s.get('mealDeal'));
        if (md.isEmpty()) throw new EsmHarness.HarnessException('There is no meal deal on this quote yet: it applies when broadband and Digital Voice are both on the site.');
        Decimal cur = md.get('pct') == null ? 20 : Math.abs(num(md.get('pct'))).stripTrailingZeros();
        Map<String, Object> ov = EsmNx_Sites.overrides(q);
        Decimal catalogue = (ov.get('mealdeal') instanceof Map<String, Object> ? num(((Map<String, Object>) ov.get('mealdeal')).get('list')) : cur).stripTrailingZeros();
        if (percent == cur) return new Map<String, Object>{ 'nothingToDo' => true, 'title' => 'The meal deal already takes ' + cur + '% off' };
        // the price compared with the catalogue price (with the catalogue meal deal): (1 - new) / (1 - catalogue)
        Decimal pct = percent <= catalogue ? 0 : ((1 - (1 - percent / 100) / (1 - catalogue / 100)) * 100).setScale(1);
        Decimal before = 0, after = 0;
        // each line's monthly price already includes the current meal deal: the new price takes that off first, then applies the new percentage
        for (QuoteLineItem l : [SELECT Product2.Name, vlocity_cmt__RecurringCharge__c FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) {
            Map<String, Object> fam = EsmNx_Desk.parse(l.Product2.Name);
            if (fam == null || (fam.get('family') != 'Broadband' && fam.get('family') != 'Digital Voice')) continue;
            Decimal now = l.vlocity_cmt__RecurringCharge__c == null ? 0 : l.vlocity_cmt__RecurringCharge__c;
            before += now; after += cur >= 100 ? now : (now / (1 - cur / 100) * (1 - percent / 100)).setScale(2);
        }
        List<Object> facts = new List<Object>{ 'Meal deal: ' + percent.stripTrailingZeros().toPlainString() + '% off broadband and Digital Voice instead of ' + cur.toPlainString() + '% (catalogue ' + catalogue.toPlainString() + '%)', 'About ' + EsmNx.money(before) + ' → ' + EsmNx.money(after) + ' a month for the meal deal lines', levelText(pct) };
        if (String.isNotBlank(reason)) facts.add('Reason: ' + reason);
        return new Map<String, Object>{ 'kind' => 'overrideMealDeal', 'title' => 'Meal deal ' + percent.stripTrailingZeros().toPlainString() + '% instead of ' + cur.toPlainString() + '%', 'facts' => facts, 'percent' => percent, 'previousPct' => cur, 'catalogue' => catalogue, 'pct' => pct, 'reason' => reason,
            'previous' => ov.get('mealdeal'), 'monthlyChange' => after - before };
    }
    /** The catalogue's meal deal percentage for the promotion on this quote (its price adjustment), e.g. 20 */
    @TestVisible static Decimal cataloguePct(Id q) {
        String code = EsmNx.str(EsmNx.mapOf(EsmNx_Desk.st(EsmNx_Desk.rec(q)).get('mealDeal')).get('code'));
        if (code == null) return null;
        for (vlocity_cmt__PriceListEntry__c e : [SELECT vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c FROM vlocity_cmt__PriceListEntry__c WHERE vlocity_cmt__PromotionId__r.vlocity_cmt__Code__c = :code
                                                 AND vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c != null WITH USER_MODE LIMIT 1]) return Math.abs(e.vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c);
        return null;
    }
    /** The meal deal percentage on the quote's lines now: the Digital Voice line carries only the meal deal (the launch offer is on broadband). */
    @TestVisible static Decimal currentMealPct(Id q) {
        for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT vlocity_cmt__AdjustmentValue__c FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__r.QuoteId = :q
                AND vlocity_cmt__QuoteItemId__r.vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__QuoteItemId__r.Product2.Name LIKE 'Digital Voice%' AND vlocity_cmt__PricingVariableCode__c = 'REC_MNTH_STD_PRC_ADJ_PCT' AND vlocity_cmt__AdjustmentValue__c < 0 WITH USER_MODE LIMIT 1])
            return Math.abs(a.vlocity_cmt__AdjustmentValue__c);
        return null;
    }
    /** The quote's root lines that carry the meal deal adjustment (value -pct). */
    public static List<QuoteLineItem> mealLines(Id q, Decimal pct) {
        Set<Id> lineIds = new Set<Id>();
        for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT vlocity_cmt__QuoteItemId__c FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__r.QuoteId = :q AND vlocity_cmt__AdjustmentValue__c = :(-pct) AND vlocity_cmt__QuoteItemId__r.vlocity_cmt__ParentItemId__c = null WITH USER_MODE])
            lineIds.add(a.vlocity_cmt__QuoteItemId__c);
        return [SELECT Id, vlocity_cmt__RecurringCharge__c, vlocity_cmt__RootItemId__c FROM QuoteLineItem WHERE Id IN :lineIds WITH USER_MODE];
    }
    static Map<String, Object> mealApply(Id q, Map<String, Object> pv) {
        Decimal percent = num(pv.get('percent')), prev = num(pv.get('previousPct'));
        EsmNx_Sites.putOverrides(q, new Map<String, Object>{ 'mealdeal' => new Map<String, Object>{ 'label' => 'meal deal ' + percent + '%', 'list' => pv.get('catalogue'), 'value' => percent, 'pct' => pv.get('pct'), 'reason' => pv.get('reason'), 'by' => UserInfo.getName(), 'at' => System.now() } });
        startMealReprice(q, prev, percent);
        return new Map<String, Object>{ 'keys' => new List<String>{ 'mealdeal' }, 'previous' => new Map<String, Object>{ 'mealdeal' => pv.get('previous') }, 'percent' => percent, 'previousPct' => prev, 'kind' => 'mealdeal' };
    }
    static Map<String, Object> mealUndo(Id q, Map<String, Object> done) {
        Map<String, Object> prevOv = EsmNx.mapOf(EsmNx.mapOf(done.get('previous')).get('mealdeal'));
        EsmNx_Sites.putOverrides(q, new Map<String, Object>{ 'mealdeal' => prevOv.isEmpty() ? null : prevOv });
        // back to the earlier override if there was one, otherwise to the catalogue's meal deal percentage (the promotion's adjustment)
        Decimal back = !prevOv.isEmpty() && prevOv.get('value') != null ? num(prevOv.get('value')) : cataloguePct(q);
        startMealReprice(q, num(done.get('percent')), back != null ? back : num(done.get('previousPct')));
        return new Map<String, Object>{ 'restored' => 1 };
    }
    /** The desk sale's meal deal percentage changes on each meal deal line, one line per transaction (an ESM edit uses most of a transaction's queries). */
    public static void startMealReprice(Id q, Decimal fromPct, Decimal toPct) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Decimal actual = currentMealPct(q);   // what is on the lines now (the preview's figure can be out of date)
        if (actual != null) fromPct = actual;
        // every broadband and Digital Voice line now on the quote carries the meal deal (the lines can have been replaced since it was applied)
        List<Object> todo = new List<Object>();
        for (QuoteLineItem l : [SELECT Id, Product2.Name FROM QuoteLineItem WHERE QuoteId = :q AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE]) {
            Map<String, Object> fam = EsmNx_Desk.parse(l.Product2.Name);
            if (fam != null && (fam.get('family') == 'Broadband' || fam.get('family') == 'Digital Voice')) todo.add(String.valueOf(l.Id));
        }
        Map<String, Object> md = EsmNx.mapOf(s.get('mealDeal')); md.put('pct', -toPct); s.put('mealDeal', md);
        s.put('mealReprice', new Map<String, Object>{ 'todo' => todo, 'from' => fromPct, 'to' => toPct });
        EsmNx_Desk.save(r, s);
        if (!todo.isEmpty() && !Test.isRunningTest()) System.enqueueJob(new MealJob(q));
    }
    public class MealJob implements Queueable, Database.AllowsCallouts {
        Id q; public MealJob(Id q) { this.q = q; }
        public void execute(QueueableContext qc) { if (mealStep(q) && !Test.isRunningTest()) System.enqueueJob(new MealJob(q)); }
    }
    /** One meal deal line: ESM opens it in a working cart, the old percentage adjustment goes, the new one is applied, and the line goes back. */
    public static Boolean mealStep(Id q) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> job = EsmNx.mapOf(s.get('mealReprice')); List<Object> todo = EsmNx.listOf(job.get('todo'));
        if (todo.isEmpty()) return false;
        Id lineId = (Id) String.valueOf(todo.remove(0)); Decimal toPct = num(job.get('to'));
        job.put('todo', todo); s.put('mealReprice', job); EsmNx_Desk.save(r, s);
        try { setLineOffers(q, lineId, toPct, s); } catch (Exception e) { System.debug(LoggingLevel.WARN, 'meal deal line ' + lineId + ': ' + e.getMessage()); }
        if (todo.isEmpty()) { try { EsmCwEsm.reprice(q, 3); } catch (Exception e) { System.debug(LoggingLevel.WARN, 'reprice: ' + e.getMessage()); } }
        return !todo.isEmpty();
    }
    /**
     * Directly on the quote's line (a desk sale has one site): the percentage adjustments on its monthly price are replaced by the meal deal at
     * the new percentage and, on Full Fibre 500 broadband with the combinable meal deal, the launch offer from the catalogue. ESM prices it after.
     */
    @TestVisible static void setLineOffers(Id q, Id lineId, Decimal mealPct, Map<String, Object> s) {
        QuoteLineItem l = [SELECT Id, Product2.Name FROM QuoteLineItem WHERE Id = :lineId WITH USER_MODE];
        for (vlocity_cmt__QuotePricingAdjustment__c a : [SELECT Id FROM vlocity_cmt__QuotePricingAdjustment__c WHERE vlocity_cmt__QuoteItemId__c = :lineId AND vlocity_cmt__AdjustmentValue__c < 0 AND vlocity_cmt__PricingVariableCode__c = 'REC_MNTH_STD_PRC_ADJ_PCT' WITH USER_MODE])
            EsmNx_Sites.cartCall('deleteAdjustment', new Map<String, Object>{ 'cartId' => String.valueOf(q), 'id' => String.valueOf(lineId), 'adjustmentId' => String.valueOf(a.Id), 'deleteAdjustment' => true });
        List<Decimal> pcts = new List<Decimal>();
        Map<String, Object> la = EsmNx.mapOf(s.get('launch'));
        if (!la.isEmpty() && l.Product2.Name.startsWith('Full Fibre 500')) { Decimal lp = codePct(EsmNx.str(la.get('code')) == null ? 'BT_FULL_FIBRE_LAUNCH' : EsmNx.str(la.get('code'))); if (lp != null) pcts.add(lp); }
        if (mealPct != null && mealPct > 0) pcts.add(mealPct);
        for (Decimal p : pcts) EsmCwEsm.action('vlocity_cmt__CpqCartApplyAdjustmentInvocable', new Map<String, Object>{ 'cartId' => String.valueOf(q), 'id' => String.valueOf(lineId), 'AdjustmentMethod' => 'Percent',
            'AdjustmentValue' => -p.intValue(), 'Field' => 'vlocity_cmt__RecurringCharge__c', 'PricingVariableCode' => 'REC_MNTH_STD_PRC' });
    }
    /** A promotion's percentage in the catalogue (its price adjustment), e.g. 15 for the launch offer */
    @TestVisible static Decimal codePct(String code) {
        for (vlocity_cmt__PriceListEntry__c e : [SELECT vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c FROM vlocity_cmt__PriceListEntry__c WHERE vlocity_cmt__PromotionId__r.vlocity_cmt__Code__c = :code
                                                 AND vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c != null WITH USER_MODE LIMIT 1]) return Math.abs(e.vlocity_cmt__PricingElementId__r.vlocity_cmt__AdjustmentValue__c);
        return null;
    }

    /* ------------------------------------------------------------ approval */
    @TestVisible static Map<String, Object> approvalTry(Id q, String decision) {
        Map<String, Object> a = EsmNx_Sites.currentApproval(q);
        String status = EsmNx.str(a.get('status')), role = EsmNx.str(a.get('role'));
        List<Object> reasons = EsmNx.listOf(a.get('reasons'));
        if (status == 'Auto-approved') return new Map<String, Object>{ 'nothingToDo' => true, 'title' => 'No approval needed: the quote is within the seller\'s authority' };
        String act = decision == null ? 'request' : Pattern.matches('(?i).*(reject|decline|refuse).*', decision) ? 'reject' : 'approve';
        if (act == 'request' && (status.startsWith('Submitted') || status.startsWith('Approved'))) return new Map<String, Object>{ 'nothingToDo' => true, 'title' => 'Approval already ' + status.toLowerCase() };
        List<Object> facts = new List<Object>{ 'Needs: ' + role + ' approval', 'Why: ' + (reasons.isEmpty() ? '—' : String.join(reasons, '; ')), 'Now: ' + status };
        return new Map<String, Object>{ 'kind' => 'quoteApproval', 'title' => act == 'request' ? 'Request ' + role + ' approval' : (act == 'approve' ? 'Approve' : 'Reject') + ' as ' + role, 'facts' => facts, 'action' => act, 'previous' => status };
    }
    static Map<String, Object> approvalApply(Id q, Map<String, Object> pv, String note) {
        String act = EsmNx.str(pv.get('action'));
        if (note != null && Pattern.matches('(?i)(a note for the approver|only if the seller.*|why)', note.trim())) note = null;   // a description echoed back, not the seller's note
        Map<String, Object> a = EsmNx_Sites.approvalAction(q, act, note);
        return new Map<String, Object>{ 'action' => act, 'status' => a.get('status') };
    }
    static Map<String, Object> approvalUndo(Id q, Map<String, Object> done) {
        EsmNx_Sites.approvalAction(q, EsmNx.str(done.get('action')) == 'request' ? 'withdraw' : 'reopen', 'Undone');
        return new Map<String, Object>{ 'undone' => true };
    }
}
