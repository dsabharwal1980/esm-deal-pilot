/**
 * Desk sale journey variants (spec MP-SC-03, section 2.12), as harness capabilities:
 *  - Record_Winback: the customer is with another provider; a switching check (simulated in this phase) gives the notice period,
 *    the months left and an estimated early termination charge, with BT's switching credit; shown on the contract and in Details.
 *  - Take_Over_Working_Line: the line checker found a working line at the address; it is taken over with no engineer visit,
 *    and the activation date replaces the Openreach appointment.
 * Existing customers (installed services on the account) are recognised from the account; their billing is pre-filled from it.
 * Each is prepared, applied by the seller, verified and undoable. Amounts are proposals to confirm with BT.
 */
public with sharing class EsmNxA_Journeys implements EsmHarness.Adapter {
    public static final Decimal SWITCH_CREDIT = 200;          // BT switching credit (to confirm)
    public static final Decimal DEFAULT_MONTHLY = 30;         // current provider's monthly price when not said (to confirm)
    public static final Integer NOTICE_DAYS = 30;

    public Map<String, Object> run(String op, Map<String, Object> input, EsmHarness.Context ctx) {
        Id q = ctx.quoteId;
        switch on op {
            when 'winbackTry' { return winbackTry(q, input); }
            when 'winbackApply' { return put(q, 'switching', EsmNx.mapOf(input.get('preview')).get('switching'), 'winback'); }
            when 'winbackUndo' { return restore(q, 'switching', EsmNx.mapOf(input.get('done'))); }
            when 'winbackVerify' { return verify(q, 'switching'); }
            when 'takeoverTry' { return takeoverTry(q); }
            when 'takeoverApply' { return put(q, 'takeover', EsmNx.mapOf(input.get('preview')).get('takeover'), 'takeover'); }
            when 'takeoverUndo' { return restore(q, 'takeover', EsmNx.mapOf(input.get('done'))); }
            when 'takeoverVerify' { return verify(q, 'takeover'); }
        }
        throw new EsmHarness.HarnessException('Unknown journey request ' + op);
    }

    /* ------------------------------------------------------------ winback */
    @TestVisible static Map<String, Object> winbackTry(Id q, Map<String, Object> input) {
        String provider = EsmNx.str(input.get('provider'));
        if (provider == null) return questions(new List<Object>{ question('provider', 'Which provider is the customer with now?') });
        String endDate = EsmNxA_Desk.isoDate(EsmNx.str(input.get('contractEnd')));
        Decimal monthly = input.get('currentMonthly') == null ? null : dec(input.get('currentMonthly'));
        Map<String, Object> chk = EsmNx_BtServices.get().switching(provider, endDate, monthly);   // the switching check (simulated in this phase)
        Integer monthsLeft = chk.get('monthsLeft') == null ? 0 : Integer.valueOf(String.valueOf(chk.get('monthsLeft')));
        Decimal etc = dec(chk.get('etc')) == null ? 0 : dec(chk.get('etc'));
        Decimal credit = dec(chk.get('credit')) == null ? 0 : dec(chk.get('credit'));
        Map<String, Object> sw = new Map<String, Object>{ 'provider' => provider, 'contractEnd' => endDate, 'monthsLeft' => monthsLeft, 'currentMonthly' => monthly,
            'etc' => etc, 'credit' => credit, 'noticeDays' => chk.get('noticeDays') == null ? NOTICE_DAYS : chk.get('noticeDays'), 'source' => chk.get('source'), 'at' => System.now() };
        List<Object> facts = new List<Object>{
            'Current provider: ' + provider + (endDate == null ? ', contract end not known' : ', contract ends ' + Date.valueOf(endDate).format() + ' (' + monthsLeft + ' month' + (monthsLeft == 1 ? '' : 's') + ' left)'),
            'Early termination charge (estimate): ' + EsmNx.money(etc) + (monthly == null ? ' at ' + EsmNx.money(DEFAULT_MONTHLY) + ' a month' : ''),
            'BT switching credit: ' + EsmNx.money(credit) + ' (up to ' + EsmNx.money(SWITCH_CREDIT) + '; to confirm)',
            'Switching: BT arranges the switch; the customer gives ' + NOTICE_DAYS + ' days\' notice to ' + provider + ' (switching check simulated in this phase)',
            'Shown on the contract and in Details; the journey becomes a winback' };
        return new Map<String, Object>{ 'kind' => 'deskWinback', 'title' => 'Winback from ' + provider + ': impact of switching', 'facts' => facts, 'switching' => sw };
    }

    /** the simulated switching check: months left, an estimated early termination charge, BT's switching credit (amounts to confirm) */
    public static Map<String, Object> simSwitching(String provider, String endDate, Decimal monthly) {
        Integer monthsLeft = 0;
        if (endDate != null) { try { monthsLeft = Math.max(0, Date.today().monthsBetween(Date.valueOf(endDate))); } catch (Exception e) { } }
        Decimal etc = (monthly == null ? DEFAULT_MONTHLY : monthly) * monthsLeft;
        return new Map<String, Object>{ 'monthsLeft' => monthsLeft, 'etc' => etc, 'credit' => Math.min(etc, SWITCH_CREDIT), 'noticeDays' => NOTICE_DAYS, 'source' => 'Simulated switching check' };
    }

    /* ------------------------------------------------------------ working line takeover */
    @TestVisible static Map<String, Object> takeoverTry(Id q) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(q));
        String siteId = EsmNx.str(s.get('siteId'));
        if (siteId == null) { List<Map<String, Object>> ss = EsmNx_Desk.sites(q); if (!ss.isEmpty()) siteId = String.valueOf(ss[0].get('id')); }
        if (siteId != null && !EsmNx.mapOf(s.get('qual')).containsKey(siteId)) { EsmNx_Desk.qualify(q, siteId, null); s = EsmNx_Desk.st(EsmNx_Desk.rec(q)); }   // the line check, when not run yet
        Map<String, Object> qual = siteId == null ? new Map<String, Object>() : EsmNx.mapOf(EsmNx.mapOf(s.get('qual')).get(siteId));
        Map<String, Object> wl = EsmNx.mapOf(qual.get('workingLine'));
        if (wl.isEmpty()) throw new EsmHarness.HarnessException('The line checker found no working line at this address, so there is nothing to take over: it is a new line.');
        Map<String, Object> t = new Map<String, Object>{ 'type' => wl.get('type'), 'ref' => wl.get('ref'), 'installType' => 'Working line takeover (no engineer visit)', 'at' => System.now() };
        List<Object> facts = new List<Object>{
            'Working ' + wl.get('type') + ' line ' + wl.get('ref') + ' at the address (line checker, simulated)',
            'Taken over: no engineer visit and no Openreach appointment; the service starts by remote activation on the activation date' + (s.get('crd') == null ? '' : ' (' + s.get('crd') + ')'),
            wl.get('type') == 'FTTP' ? 'The ONT already at the premises is reused (serial ' + wl.get('ref') + ')' : 'The existing SoGEA line is reused',
            'Shown on the contract; the checkout books no Openreach slot' };
        return new Map<String, Object>{ 'kind' => 'deskTakeover', 'title' => 'Take over the working ' + wl.get('type') + ' line', 'facts' => facts, 'takeover' => t };
    }

    /* ------------------------------------------------------------ state */
    static Map<String, Object> put(Id q, String key, Object value, String journey) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> prev = new Map<String, Object>{ 'value' => s.get(key), 'journey' => s.get('journey') };
        s.put(key, value); s.put('journey', journey);
        EsmNx_Desk.save(r, s);
        return new Map<String, Object>{ 'previous' => prev };
    }
    static Map<String, Object> restore(Id q, String key, Map<String, Object> done) {
        EsmNx_Desk__c r = EsmNx_Desk.rec(q); Map<String, Object> s = EsmNx_Desk.st(r);
        Map<String, Object> prev = EsmNx.mapOf(done.get('previous'));
        s.put(key, prev.get('value')); s.put('journey', prev.get('journey'));
        EsmNx_Desk.save(r, s);
        return new Map<String, Object>{ 'restored' => true };
    }
    static Map<String, Object> verify(Id q, String key) {
        Boolean ok = EsmNx_Desk.st(EsmNx_Desk.rec(q)).get(key) != null;
        return new Map<String, Object>{ 'ok' => ok, 'details' => ok ? 'Recorded on the desk sale' : 'Not recorded' };
    }
    /** An existing customer: services installed on the account (they can be kept, brought in or changed; billing comes from the account). */
    /** ESM installed services (assets ESM can bring into a quote) */
    public static Integer esmInstalled(Id q) {
        return [SELECT COUNT() FROM Asset WHERE AccountId IN (SELECT AccountId FROM Quote WHERE Id = :q) AND vlocity_cmt__RootItemId__c != null AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__ProvisioningStatus__c = 'Active' WITH USER_MODE];
    }
    public static Integer installed(Id q) {
        return [SELECT COUNT() FROM Asset WHERE AccountId IN (SELECT AccountId FROM Quote WHERE Id = :q) WITH USER_MODE];
    }

    static Decimal dec(Object o) { try { return Decimal.valueOf(String.valueOf(o).replaceAll('[^0-9.]', '')); } catch (Exception e) { return null; } }
    static Map<String, Object> question(String input, String prompt) { return new Map<String, Object>{ 'kind' => 'Add', 'input' => input, 'prompt' => prompt }; }
    static Map<String, Object> questions(List<Object> qs) { return new Map<String, Object>{ 'questions' => qs }; }
}
