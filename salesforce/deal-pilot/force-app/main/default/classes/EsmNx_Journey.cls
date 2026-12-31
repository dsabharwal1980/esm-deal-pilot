/**
 * One deal path for every deal (single site, small business, large enterprise): the same eight steps
 * (Intake, Serviceability, Groups, Configure, Proposals, Negotiate, Approvals, Order), with the steps that do not apply to this deal
 * skipped automatically and the reason said, so a single site is not walked through a 1,000-site process and a large estate is not
 * squeezed into a one-site form. The deal type comes from the deal itself (its sites and documents) and can be overridden by the seller;
 * when the deal grows past its type, the path says so and offers the bigger workflow.
 *
 * Read only: every step opens an existing screen (Sites, Offers Summary, Review plan, Approvals, Orders) where the agents and ESM do the work.
 * Switched off by the setting "Adaptive Deal Path" (EsmNx_Setting__mdt.Adaptive_Journey__c): the app then shows only its usual step band.
 */
public with sharing class EsmNx_Journey {

    public static final List<String> KEYS = new List<String>{ 'intake', 'serviceability', 'groups', 'configure', 'proposals', 'negotiate', 'approvals', 'order' };
    static final Map<String, String> LABELS = new Map<String, String>{ 'intake' => 'Intake', 'serviceability' => 'Serviceability', 'groups' => 'Groups', 'configure' => 'Configure',
        'proposals' => 'Proposals', 'negotiate' => 'Negotiate', 'approvals' => 'Approvals', 'order' => 'Order' };
    /** a single site reads as a simple purchase */
    /** a mobile fleet reads as subscribers and plans */
    static final Map<String, String> MOBILE_LABELS = new Map<String, String>{ 'intake' => 'Subscribers', 'groups' => 'Plan groups', 'configure' => 'Plans' };
    static final Map<String, String> SIMPLE_LABELS = new Map<String, String>{ 'intake' => 'Your site', 'configure' => 'Plans', 'proposals' => 'Add-ons and price' };

    public class Facts {
        public Integer sites = 0, subscribers = 0, accessToCheck = 0, noOffer = 0, lines = 0, groups = 0, discounts = 0, pendingApprovals = 0, documents = 0;
        public Boolean ordered = false; public String status; public String name; public Integer installedServices = 0;
    }

    /** The deal type from its size: one site is a single site; up to the setting's maximum (20) is a small business; more is a large enterprise. */
    public static String typeOf(Facts f) {
        // a customer document with no sites created yet: read as the larger workflow until the sites are known
        if (f.sites == 0 && f.documents > 0) return 'large';
        // mobile lines only, no locations: a mobile fleet (subscribers by plan, no addresses to check)
        if (f.sites == 0 && f.subscribers > 0) return 'mobile';
        if (f.sites <= 1) return 'single';
        if (f.sites <= EsmNx.settings().journeySmallMax) return 'small';
        return 'large';
    }
    public static String typeLabel(String t) { return t == 'mobile' ? 'Mobile fleet' : t == 'single' ? 'Single site' : t == 'small' ? 'Small business' : 'Large enterprise'; }

    public static Facts facts(Id quoteId) {
        Facts f = new Facts();
        EsmNx_Briefing.QuoteFacts b = EsmNx_Briefing.factsFor(quoteId);
        if (b != null) { f.accessToCheck = b.access; f.noOffer = b.noOffer; f.lines = b.lines; f.pendingApprovals = b.pending; f.ordered = b.ordered; f.status = b.status; f.name = b.name; }
        f.sites = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId
                   AND (vlocity_cmt__MemberType__c = 'Location' OR vlocity_cmt__MemberType__c = 'Premises' OR (vlocity_cmt__MemberType__c = null AND vlocity_cmt__FirstName__c = null)) WITH USER_MODE];
        f.subscribers = [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId
                   AND (vlocity_cmt__MemberType__c IN ('SubscriberAccount', 'Subscriber') OR (vlocity_cmt__MemberType__c = null AND vlocity_cmt__FirstName__c != null)) WITH USER_MODE];
        f.groups = [SELECT COUNT() FROM vlocity_cmt__QuoteGroup__c WHERE vlocity_cmt__QuoteId__c = :quoteId WITH USER_MODE];
        f.discounts = [SELECT COUNT() FROM vlocity_cmt__QuoteDiscount__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND vlocity_cmt__DiscountTemplateId__c = null WITH USER_MODE];
        f.documents = [SELECT COUNT() FROM EsmNx_Task__c WHERE Quote__c = :quoteId AND Kind__c = 'DocumentPlan' AND Status__c != 'Cancelled' WITH USER_MODE];
        f.installedServices = EsmNxA_Journeys.esmInstalled(quoteId);
        return f;
    }

    /** The deal path for a quote; asType keeps the workflow the seller chose ("Keep the current one") or switches to another. */
    public static Map<String, Object> path(Id quoteId, String asType) {
        if (!EsmNx.settings().adaptiveJourney) return new Map<String, Object>{ 'enabled' => false };
        Facts f = facts(quoteId);
        String detected = typeOf(f);
        String t = new Set<String>{ 'single', 'small', 'large', 'mobile' }.contains(asType) ? asType : detected;
        // only mobile lines and no sites: the mobile fleet path, whatever size was picked when the deal started
        if (detected == 'mobile' && f.sites == 0) t = 'mobile';
        // a small business with one site (or none yet, on a single-site start): the desk sale path, starting with the site
        if ((t == 'single' || (f.sites == 0 && asType == null)) && f.sites <= 1 && f.subscribers == 0 && isDesk(quoteId)) return exact(desk(quoteId, f));
        // BT multi-site: sites carry a site group (Site Group): the multi-site path, each step with Coworker's next suggestion
        if (f.sites >= 2 && f.subscribers == 0 && [SELECT COUNT() FROM vlocity_cmt__QuoteMember__c WHERE vlocity_cmt__QuoteId__c = :quoteId AND Site_Group__c != null WITH USER_MODE LIMIT 1] > 0) return exact(multiSite(quoteId, f));
        return exact(build(f, t, detected));
    }

    public static Map<String, Object> build(Facts f, String t, String detected) {
        Boolean simple = t == 'single', mobile = t == 'mobile';
        Map<String, String> skip = new Map<String, String>();
        if (mobile) skip.put('serviceability', 'mobile lines: no addresses to check');
        if (f.sites > 0 && f.accessToCheck == 0) skip.put('serviceability', 'no serviceability exceptions');
        if (t == 'single') skip.put('groups', 'one site, one Group');
        if (t != 'large' && f.discounts == 0) skip.put('negotiate', 'no negotiation unless you ask for a change');
        if (f.pendingApprovals == 0 && f.discounts == 0) skip.put('approvals', 'inside policy, no approvals needed');
        Map<String, Boolean> done = new Map<String, Boolean>{
            'intake' => f.sites > 0 || (mobile && f.subscribers > 0),
            'serviceability' => f.sites > 0 && f.accessToCheck == 0,
            'groups' => f.groups > 0 || t == 'single' || (t == 'small' && f.lines > 0 && f.noOffer == 0),
            'configure' => f.lines > 0 && f.noOffer == 0,
            'proposals' => f.lines > 0 && f.noOffer == 0 && new Set<String>{ 'Presented', 'Accepted', 'Approved', 'Ordered' }.contains(f.status),
            'negotiate' => f.pendingApprovals == 0 && f.lines > 0 && f.noOffer == 0,
            'approvals' => f.pendingApprovals == 0 && f.lines > 0,
            'order' => f.ordered };
        // where each step is done in the app
        Map<String, String> screen = new Map<String, String>{ 'intake' => mobile ? 'subscribers' : t == 'large' ? 'document' : 'sites', 'serviceability' => 'sites', 'groups' => mobile ? 'subscribers' : 'sites',
            'configure' => 'summary', 'proposals' => 'proposals', 'negotiate' => 'approvals', 'approvals' => 'approvals', 'order' => 'orders' };
        Map<String, String> hints = new Map<String, String>{
            'intake' => f.sites == 0 ? (t == 'large' ? 'Start from the customer\'s site list, RFP or email: the agent reads it' : t == 'single' ? 'Add the customer\'s address' : 'Add the sites, or paste the list') : f.sites + ' site' + (f.sites == 1 ? '' : 's') + ' on the quote',
            'serviceability' => f.accessToCheck == 0 ? 'Every site has its access checked' : f.accessToCheck + ' site' + (f.accessToCheck == 1 ? '' : 's') + ' still to check',
            'groups' => f.groups == 0 ? 'Put sites that buy the same into a Group' : f.groups + ' Group' + (f.groups == 1 ? '' : 's'),
            'configure' => f.lines == 0 ? 'Choose the offer' + (t == 'single' ? '' : ' for each Group') : f.noOffer > 0 ? f.noOffer + ' site' + (f.noOffer == 1 ? '' : 's') + ' with no offer yet' : f.lines + ' offer line' + (f.lines == 1 ? '' : 's') + ', priced by ESM',
            'proposals' => 'Compare options and send the proposal',
            'negotiate' => f.discounts == 0 ? 'Ask for a change when the customer does' : f.discounts + ' discount' + (f.discounts == 1 ? '' : 's') + ' on the quote',
            'approvals' => f.pendingApprovals > 0 ? f.pendingApprovals + ' waiting for approval' : 'Nothing waiting for approval',
            'order' => f.ordered ? 'Orders created' : 'Create the orders when the customer accepts' };
        if (mobile) {
            hints.put('intake', f.subscribers == 0 ? 'Say how many lines of each plan' : f.subscribers + ' subscriber' + (f.subscribers == 1 ? '' : 's') + ' on the quote');
            hints.put('groups', f.groups == 0 ? 'Lines are grouped by plan' : f.groups + ' plan group' + (f.groups == 1 ? '' : 's'));
            if (f.lines == 0) hints.put('configure', 'Choose the plan for each group');
        } else if (f.subscribers > 0 && f.sites > 0) hints.put('intake', hints.get('intake') + ' and ' + f.subscribers + ' subscriber' + (f.subscribers == 1 ? '' : 's'));
        List<Object> steps = new List<Object>();
        String current = null;
        Integer shown = 0, n = 0;
        for (String k : KEYS) {
            n++;
            Boolean skipped = skip.containsKey(k) && !(k == 'serviceability' && f.sites == 0 && !mobile);
            String state = skipped ? 'skipped' : done.get(k) ? 'done' : 'todo';
            if (state == 'todo' && current == null) { current = k; state = 'current'; }
            if (!skipped) shown++;
            Map<String, Object> nx = state == 'current' ? nextFor(k, f, t) : null;
            steps.add(new Map<String, Object>{ 'next' => nx, 'key' => k, 'no' => n, 'label' => mobile && MOBILE_LABELS.containsKey(k) ? MOBILE_LABELS.get(k) : simple && SIMPLE_LABELS.containsKey(k) ? SIMPLE_LABELS.get(k) : LABELS.get(k), 'state' => state,
                'why' => skipped ? skip.get(k) : null, 'hint' => hints.get(k), 'screen' => screen.get(k) });
        }
        List<String> skippedText = new List<String>();
        for (String k : KEYS) if (skip.containsKey(k) && !(k == 'serviceability' && f.sites == 0 && !mobile)) skippedText.add((mobile && MOBILE_LABELS.containsKey(k) ? MOBILE_LABELS.get(k) : simple && SIMPLE_LABELS.containsKey(k) ? SIMPLE_LABELS.get(k) : LABELS.get(k)) + ' (' + skip.get(k) + ')');
        String fit = shown + ' of 8 steps for this deal' + (skippedText.isEmpty() ? ' · every step applies' : ' · skipped automatically: ' + String.join(skippedText, ', ')) + ' · workflow set from deal size';
        Map<String, Object> out = new Map<String, Object>{ 'enabled' => true, 'type' => t, 'typeLabel' => typeLabel(t), 'detected' => detected, 'detectedLabel' => typeLabel(detected),
            'sites' => f.sites, 'subscribers' => f.subscribers, 'steps' => steps, 'current' => current, 'fit' => fit, 'quoteName' => f.name };
        // the deal outgrew (or is far below) the workflow in use: say so, never switch on its own
        Integer rank = rankOf(t), rankNow = rankOf(detected);
        if (rankNow > rank)
            out.put('grow', new Map<String, Object>{ 'to' => detected, 'toLabel' => typeLabel(detected), 'sites' => f.sites,
                'text' => 'This quote now has ' + f.sites + ' site' + (f.sites == 1 ? '' : 's') + '. ' + (detected == 'small'
                    ? 'The small business workflow adds a site check and Groups, with light approvals.'
                    : 'The large enterprise workflow adds document review, site-to-Group assignment, versions and approvals.') });
        return out;
    }
    /* ------------------------------------------------------------ the desk sale (ESM Reimagined use case 1) */
    /** One site and a small business (fewer than 10 employees), or a desk sale already started on the quote. */
    public static Boolean isDesk(Id quoteId) {
        for (EsmNx_Desk__c d : [SELECT State__c FROM EsmNx_Desk__c WHERE Quote__c = :quoteId WITH USER_MODE LIMIT 1]) if (d.State__c != null && d.State__c.contains('"qual":{"')) return true;
        for (Quote q : [SELECT Account.NumberOfEmployees FROM Quote WHERE Id = :quoteId WITH USER_MODE]) return q.Account?.NumberOfEmployees != null && q.Account.NumberOfEmployees < 10;
        return false;
    }
    /** The desk sale as a deal path: Basket, Contract, Details and checkout, Order. Each step says what to ask Coworker next; Coworker prepares it and the seller applies. */
    public static Map<String, Object> desk(Id quoteId, Facts f) {
        Map<String, Object> s = EsmNx_Desk.st(EsmNx_Desk.rec(quoteId));
        List<Map<String, Object>> sites = EsmNx_Desk.sites(quoteId);
        String siteId = sites.isEmpty() ? null : String.valueOf(sites[0].get('id')), site = sites.isEmpty() ? 'the site' : String.valueOf(sites[0].get('name'));
        Map<String, Object> onSite = siteId == null ? new Map<String, Object>{ 'roots' => new List<Object>() } : EsmNx_Desk.lines(quoteId, siteId);
        List<Object> roots = EsmNx.listOf(onSite.get('roots'));
        Map<String, Object> cs = EsmNx_Desk.contractState(s, onSite);
        String status = String.valueOf(cs.get('status'));
        List<String> open = new List<String>();
        for (Object b : EsmNx_Desk.blockers(s, onSite)) { String t = String.valueOf(b); if (t.startsWith('Checkout') || t.startsWith('Missing') || t.startsWith('Credit')) open.add(t); }
        Map<String, Object> appr = EsmNx_Desk.deskApproval(quoteId, s);
        Boolean needsApproval = !EsmNx_Sites.isApproved(EsmNx.str(appr.get('status')));
        String contact = EsmNx.str(cs.get('contactName'));
        if (contact == null) for (Contact c : [SELECT Name FROM Contact WHERE AccountId IN (SELECT AccountId FROM Quote WHERE Id = :quoteId) WITH USER_MODE ORDER BY CreatedDate LIMIT 1]) contact = c.Name;
        Boolean building = !EsmNx.mapOf(s.get('build')).isEmpty() && EsmNx.mapOf(s.get('build')).get('done') != true;
        List<String> names = new List<String>(); for (Object o : roots) names.add(String.valueOf(((Map<String, Object>) o).get('name')));
        Boolean basket = !roots.isEmpty(), signed = status == 'Signed', checkout = basket && signed && open.isEmpty();
        List<Object> steps = new List<Object>();
        Map<String, Object> first = sites.isEmpty() ? null : sites[0];
        // journey variants: an existing customer (services installed), a winback (from another provider), a working line takeover
        Integer installed = EsmNxA_Journeys.installed(quoteId);
        if (installed > 0) steps.add(new Map<String, Object>{ 'key' => 'existing', 'label' => 'Existing services', 'state' => 'done', 'screen' => 'summary',
            'hint' => installed + ' service' + (installed == 1 ? '' : 's') + ' installed: keep, bring in or change; billing from the account',
            'next' => EsmNxA_Journeys.esmInstalled(quoteId) > 0 && [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__AssetReferenceId__c != null AND vlocity_cmt__Action__c IN ('Existing', 'Change', 'Disconnect') WITH USER_MODE] == 0
                ? EsmNx_NextStep.action('Bring_In_Installed_Services', new Map<String, Object>{ 'services' => 'all' }) : EsmNx_NextStep.action('Installed_Base', new Map<String, Object>()) });
        Map<String, Object> sw = EsmNx.mapOf(s.get('switching'));
        if (!sw.isEmpty()) steps.add(new Map<String, Object>{ 'key' => 'switching', 'label' => 'Impact of switching', 'state' => 'done', 'screen' => 'summary',
            'hint' => 'From ' + sw.get('provider') + ': termination charge ' + EsmNx.money(Decimal.valueOf(String.valueOf(sw.get('etc') == null ? 0 : sw.get('etc')))) + ', BT credit ' + EsmNx.money(Decimal.valueOf(String.valueOf(sw.get('credit') == null ? 0 : sw.get('credit')))) });
        steps.add(new Map<String, Object>{ 'key' => 'site', 'label' => 'Site', 'state' => first != null ? 'done' : 'todo', 'screen' => 'sites',
            'hint' => first != null ? site + (first.get('street') == null ? '' : ', ' + first.get('street')) + (first.get('city') == null ? '' : ', ' + first.get('city')) : 'Where does the customer need service?',
            'ask' => null, 'placeholder' => first != null ? null : 'Type the site: its name and address, e.g. Add the site: <name>, <street>, <town> <postcode>. With another provider? Say: winback from <provider>, contract ends <date>' });
        Map<String, Object> qualNow = siteId == null ? new Map<String, Object>() : EsmNx.mapOf(EsmNx.mapOf(s.get('qual')).get(siteId));
        if (qualNow.isEmpty() && first != null) qualNow = EsmNx_Desk.simulate(EsmNx_Desk.defaultScenario(EsmNx.str(first.get('postcode'))));   // the line check for the site's address (simulated), before the basket
        Map<String, Object> wl = EsmNx.mapOf(qualNow.get('workingLine'));
        if (!wl.isEmpty() && !basket) steps.add(new Map<String, Object>{ 'key' => 'line', 'label' => 'Working line', 'state' => 'done', 'screen' => 'summary',
            'hint' => s.get('takeover') != null ? 'Taking over the working ' + wl.get('type') + ' line' : 'A working ' + wl.get('type') + ' line is at the address: new line unless you take it over',
            'next' => s.get('takeover') != null ? null : EsmNx_NextStep.action('Take_Over_Working_Line', new Map<String, Object>()) });
        steps.add(new Map<String, Object>{ 'key' => 'basket', 'label' => 'Basket', 'state' => basket ? 'done' : 'todo', 'screen' => 'summary',
            'hint' => basket ? String.join(names, ' + ') + ' · ' + EsmNx.money((Decimal) onSite.get('monthly')) + ' a month' + (needsApproval ? ' (requested price, pending approval)' : '') : building ? 'ESM is building and pricing the basket' : 'Say what the customer wants',
            'ask' => null, 'placeholder' => basket ? null : 'Type what the customer wants: broadband, phone lines and users, add-ons, offers, activation date' });
        // a price below the catalogue needs approval before the contract goes out: the Approval step comes straight after the basket
        String apprStatus = String.valueOf(appr.get('status'));
        if (needsApproval || (apprStatus != null && apprStatus.startsWith('Approved by'))) steps.add(new Map<String, Object>{ 'key' => 'approval', 'label' => 'Approval', 'state' => needsApproval ? 'todo' : 'done', 'screen' => 'details',
            'hint' => apprStatus, 'next' => needsApproval ? approvalNext(apprStatus) : null });
        steps.add(new Map<String, Object>{ 'key' => 'contract', 'label' => 'Contract', 'state' => signed ? 'done' : 'todo', 'screen' => 'summary',
            'hint' => status == 'None' ? (needsApproval ? 'After the approval' : 'Sent as soon as the basket is settled') : status == 'Sent' ? 'Sent to ' + cs.get('contactName') + ', waiting for the signature' : status == 'Signed' ? 'Signed by ' + cs.get('contactName') : 'Contract ' + status.toLowerCase() + ': send it again',
            'next' => signed ? null : needsApproval && status != 'Sent' ? EsmNx_NextStep.hint('The contract goes out once the quote is approved') : status == 'Sent' ? EsmNx_NextStep.action('Record_Desk_Signature', new Map<String, Object>()) : contact == null ? EsmNx_NextStep.hint('Type who signs the contract and how (SMS or email)') : EsmNx_NextStep.action('Send_Desk_Contract', new Map<String, Object>{ 'signer' => contact, 'channel' => 'sms' }) });
        steps.add(new Map<String, Object>{ 'key' => 'checkout', 'label' => 'Details and checkout', 'state' => checkout ? 'done' : 'todo', 'screen' => 'summary',
            'hint' => checkout ? 'Details, installation, billing and credit done' : open.isEmpty() ? 'Details, installation, billing and the credit check' : open.size() + ' thing' + (open.size() == 1 ? '' : 's') + ' to do',
            'next' => checkout ? null : EsmNx_NextStep.action('Complete_Desk_Checkout', new Map<String, Object>()) });
        steps.add(new Map<String, Object>{ 'key' => 'order', 'label' => 'Order', 'state' => f.ordered ? 'done' : 'todo', 'screen' => 'orders',
            'hint' => f.ordered ? 'Orders created' : 'First add the customer\'s order details (Details › Order and enrichment), then create the orders' + (s.get('masterRef') == null ? '' : ' (' + s.get('masterRef') + ')'),
            // ESM's own quote-to-order: one master order and its sub-orders, then submitted to fulfilment
            'next' => f.ordered ? submitNext(quoteId) : checkout && !needsApproval ? EsmNx_NextStep.action('Create_Orders', new Map<String, Object>()) : null });
        String current = null; Integer n = 0;
        for (Object o : steps) { Map<String, Object> m = (Map<String, Object>) o; n++; m.put('no', n); if (m.get('state') == 'todo' && current == null) { current = String.valueOf(m.get('key')); m.put('state', 'current'); } }
        return new Map<String, Object>{ 'enabled' => true, 'type' => 'desk', 'typeLabel' => 'Desk sale', 'detected' => 'single', 'detectedLabel' => typeLabel('single'), 'sites' => f.sites, 'subscribers' => f.subscribers,
            'steps' => steps, 'current' => current, 'quoteName' => f.name,
            'fit' => 'One site, small business: broadband and Digital Voice in one conversation. Coworker prepares each step; you review and apply.' };
    }
    /** BT multi-site as a deal path: (Existing services), Sites (with the line check), Site groups, Offers, Distance, Planning, Approval, Order; each open step says what to ask Coworker next. */
    /** once the orders exist: Submit only when ESM has sub-orders Ready To Submit (it builds them in the background); nothing once all are submitted */
    @TestVisible static Map<String, Object> submitNext(Id quoteId) {
        List<Order> master = [SELECT Id FROM Order WHERE vlocity_cmt__QuoteId__c = :quoteId AND RecordType.DeveloperName = 'MasterOrder' WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        if (master.isEmpty()) return EsmNx_NextStep.hint('ESM is creating the orders; Submit appears here when they are ready');
        Integer ready = 0, subs = 0;
        for (Order o : [SELECT vlocity_cmt__OrderStatus__c FROM Order WHERE vlocity_cmt__ParentOrderId__c = :master[0].Id WITH USER_MODE LIMIT 2000]) { subs++; if (o.vlocity_cmt__OrderStatus__c == 'Ready To Submit') ready++; }
        // ESM's submit in this org's package needs fields of a newer ESM release (it cannot read the order), so it is not offered here yet
        if (ready > 0) return EsmNx_NextStep.hint('Orders created. Submitting them to fulfilment needs the newer ESM release, not yet in this org');
        return subs == 0 ? EsmNx_NextStep.hint('ESM is finishing the sub-orders; Submit appears here when they are ready') : null;
    }
    public static Map<String, Object> multiSite(Id quoteId, Facts f) {
        Map<String, Object> v = EsmNx_Sites.view(quoteId);
        List<Object> sites = EsmNx.listOf(v.get('sites')), groups = EsmNx.listOf(v.get('groups'));
        Integer n = sites.size(), loose = 0, noLines = 0, netSites = 0, priced = 0, missing = 0, unplanned = 0, toConfirm = 0;
        String looseName = null, noLinesGroup = null, unpricedGroup = null, missingGroup = null;
        List<String> unpricedNames = new List<String>(), missingNames = new List<String>();
        for (Object o : sites) {
            Map<String, Object> st = (Map<String, Object>) o;
            String g = EsmNx.str(st.get('groupName'));
            if (g == null) { loose++; if (looseName == null) looseName = EsmNx.str(st.get('name')); }
            List<Object> ls = EsmNx.listOf(st.get('lines'));
            if (ls.isEmpty()) { noLines++; if (noLinesGroup == null) noLinesGroup = g; }
            Boolean net = false; for (Object l : ls) if (EsmNx_Sites.isDistancePriced(String.valueOf(((Map<String, Object>) l).get('name')))) net = true;   // from the catalogue structure
            if (net) { netSites++; if (st.get('band') != null || st.get('distance') != null) priced++; else { if (unpricedGroup == null) unpricedGroup = g; if (g == null) unpricedNames.add(EsmNx.str(st.get('name'))); } }
            if (!ls.isEmpty() && !EsmNx.listOf(st.get('missing')).isEmpty()) {
                missing++;
                // planned already when only details 'to confirm' are left (they come from the customer's documents in order enrichment): not suggested again
                Boolean hard = false; for (Object m : EsmNx.listOf(st.get('missing'))) if (!String.valueOf(m).endsWith('(to confirm)')) hard = true;
                if (hard) { unplanned++; if (missingGroup == null) missingGroup = g; if (g == null) missingNames.add(EsmNx.str(st.get('name'))); } else toConfirm++;
            }
        }
        List<String> gText = new List<String>(); for (Object o : groups) { Map<String, Object> g = (Map<String, Object>) o; gText.add(g.get('name') + ' ' + g.get('sites')); }
        Map<String, Object> appr = EsmNx.mapOf(v.get('approval'));
        String apprStatus = EsmNx.str(appr.get('status')) == null ? '' : EsmNx.str(appr.get('status'));
        Boolean approved = apprStatus.containsIgnoreCase('approved');
        List<Object> steps = new List<Object>();
        // installed services at the customer (existing customer): brought into the quote through ESM's asset-based ordering
        Integer installedEsm = EsmNxA_Journeys.esmInstalled(quoteId);
        if (installedEsm > 0) {
            Integer onQuote = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__AssetReferenceId__c != null AND vlocity_cmt__ParentItemId__c = null AND vlocity_cmt__Action__c IN ('Existing', 'Change', 'Disconnect') WITH USER_MODE];
            steps.add(new Map<String, Object>{ 'key' => 'installed', 'label' => 'Existing services', 'state' => onQuote > 0 ? 'done' : 'todo', 'screen' => 'sites',
                'hint' => onQuote > 0 ? onQuote + ' installed service' + (onQuote == 1 ? '' : 's') + ' on the quote: keep, re-sign or regrade' : 'Optional: the customer has ' + installedEsm + ' installed services; bring them in only to upgrade or re-sign them',
                'next' => onQuote > 0 ? null : EsmNx_NextStep.hint('The customer has ' + installedEsm + ' installed services: say which to bring in, e.g. Bring in the <offer> services at <sites>') });
        }
        // the BT line checker per site (journey stage 5): sets each site's connection type, which ESM eligibility reads
        Integer unchecked = 0; String uncheckedGroup = null; List<String> uncheckedNames = new List<String>();
        for (Object o : sites) { Map<String, Object> st = (Map<String, Object>) o; if (st.get('line') != null) continue; unchecked++; if (st.get('groupName') != null && uncheckedGroup == null) uncheckedGroup = EsmNx.str(st.get('groupName')); if (uncheckedNames.size() < 5) uncheckedNames.add(EsmNx.str(st.get('name'))); }
        steps.add(new Map<String, Object>{ 'key' => 'sites', 'label' => 'Sites', 'state' => n > 0 && unchecked == 0 ? 'done' : 'todo', 'screen' => 'sites',
            'hint' => n + ' sites' + (unchecked == 0 ? ' · lines checked' : ' · ' + unchecked + ' line' + (unchecked == 1 ? '' : 's') + ' not checked'),
            'next' => n > 0 && unchecked > 0 ? EsmNx_NextStep.action('Check_Site_Lines', new Map<String, Object>{ 'sites' => unchecked == n ? 'all sites' : uncheckedGroup != null ? 'the ' + uncheckedGroup + ' group' : String.join(uncheckedNames, ', ') }) : null });
        steps.add(new Map<String, Object>{ 'key' => 'groups', 'label' => 'Site groups', 'state' => loose == 0 && !groups.isEmpty() ? 'done' : 'todo', 'screen' => 'sites',
            'hint' => groups.isEmpty() ? 'Gather the sites into site groups' : String.join(gText, ', ') + (loose > 0 ? ' · ' + loose + ' not in a group' : ''),
            'next' => loose > 0 && !groups.isEmpty() ? EsmNx_NextStep.hint('Which site group for ' + looseName + '? Tick it in the group summary and choose Move, or type: Move ' + looseName + ' to <group>') : null });
        steps.add(new Map<String, Object>{ 'key' => 'offers', 'label' => 'Offers', 'state' => noLines == 0 ? 'done' : 'todo', 'screen' => 'sites',
            'hint' => noLines == 0 ? 'Every site has its own lines' : noLines + ' site' + (noLines == 1 ? '' : 's') + ' without products',
            'next' => noLines == 0 ? null : commonOffer(groups, noLinesGroup) != null ? EsmNx_NextStep.action('Add_Offer_Each_Site', new Map<String, Object>{ 'offer' => commonOffer(groups, noLinesGroup), 'sites' => 'the ' + noLinesGroup + ' group', 'lines' => 'per site' })
                : EsmNx_NextStep.hint('Type the offer for the sites without products, e.g. Add <offer> to each site in <group>') });
        steps.add(new Map<String, Object>{ 'key' => 'distance', 'label' => 'Distance', 'state' => netSites == priced ? 'done' : 'todo', 'screen' => 'sites',
            'hint' => netSites == 0 ? 'No network product to price by distance' : priced + ' of ' + netSites + ' sites priced by distance',
            'next' => netSites > priced ? EsmNx_NextStep.action('Check_Site_Distance', new Map<String, Object>{ 'sites' => unpricedGroup != null ? 'the ' + unpricedGroup + ' group' : String.join(unpricedNames, ', ') }) : null });
        steps.add(new Map<String, Object>{ 'key' => 'approval', 'label' => 'Approval', 'state' => approved ? 'done' : 'todo', 'screen' => 'details',
            'hint' => apprStatus + (EsmNx.listOf(appr.get('reasons')).isEmpty() ? '' : ': ' + String.join((List<String>) JSON.deserialize(JSON.serialize(appr.get('reasons')), List<String>.class), '; ')), 'next' => approved ? null : approvalNext(apprStatus) });
        // one contract at master level for every site, then billing and one credit check for the quote (the BT board's stages 9 to 11)
        Map<String, Object> ds = EsmNx_Desk.st(EsmNx_Desk.rec(quoteId));
        Map<String, Object> cst = EsmNx_Desk.contractState(ds, EsmNx_Desk.lines(quoteId, null));
        String cStatus = EsmNx.str(cst.get('status')), signer = EsmNx.str(cst.get('contactName'));
        if (signer == null) for (Contact ct : [SELECT Name FROM Contact WHERE AccountId IN (SELECT AccountId FROM Quote WHERE Id = :quoteId) WITH USER_MODE ORDER BY CreatedDate LIMIT 1]) signer = ct.Name;
        Boolean signed = cStatus == 'Signed';
        steps.add(new Map<String, Object>{ 'key' => 'contract', 'label' => 'Contract', 'state' => signed ? 'done' : 'todo', 'screen' => 'details',
            'hint' => cStatus == 'None' ? 'One contract for all sites' : cStatus == 'Sent' ? 'Sent to ' + signer + ', waiting for the signature' : signed ? 'Signed by ' + signer : 'Contract ' + cStatus.toLowerCase() + ': send it again',
            'next' => signed || noLines > 0 ? null : cStatus == 'Sent' ? EsmNx_NextStep.action('Record_Desk_Signature', new Map<String, Object>())
                : signer == null ? EsmNx_NextStep.hint('Type who signs the contract and how (email or SMS)') : EsmNx_NextStep.action('Send_Desk_Contract', new Map<String, Object>{ 'signer' => signer, 'channel' => 'email' }) });
        steps.add(new Map<String, Object>{ 'key' => 'planning', 'label' => 'Planning', 'state' => unplanned == 0 && noLines == 0 ? 'done' : 'todo', 'screen' => 'details',
            'hint' => missing == 0 ? 'Installation details and dates complete' : unplanned == 0 ? 'Planned · ' + toConfirm + ' site' + (toConfirm == 1 ? '' : 's') + ' with location or access to confirm (from the customer\'s documents)' : unplanned + ' site' + (unplanned == 1 ? '' : 's') + ' missing installation details',
            'next' => unplanned > 0 ? EsmNx_NextStep.action('Plan_Site_Installation', new Map<String, Object>{ 'sites' => missingGroup != null ? 'the ' + missingGroup + ' group' : String.join(missingNames, ', ') }) : null });
        Map<String, Object> co = EsmNx_DeskCheckout.co(ds);
        Map<String, Object> cr = co.get('credit') instanceof Map<String, Object> ? (Map<String, Object>) co.get('credit') : null, bl = co.get('billing') instanceof Map<String, Object> ? (Map<String, Object>) co.get('billing') : null;
        Boolean billed = bl != null && bl.get('method') != null && cr != null && cr.get('status') == 'Approved';
        steps.add(new Map<String, Object>{ 'key' => 'checkout', 'label' => 'Billing and credit', 'state' => billed ? 'done' : 'todo', 'screen' => 'details',
            'hint' => billed ? EsmNx.str(bl.get('method')) + ' · credit approved' : cr != null ? 'Credit ' + String.valueOf(cr.get('status')).toLowerCase() : 'Billing once for all sites, one credit check',
            'next' => billed || !signed ? null : EsmNx_NextStep.action('Complete_Desk_Checkout', new Map<String, Object>()) });
        steps.add(new Map<String, Object>{ 'key' => 'order', 'label' => 'Order', 'state' => f.ordered ? 'done' : 'todo', 'screen' => 'orders', 'hint' => f.ordered ? 'Orders created' : 'First add the customer\'s order details (Details › Order and enrichment), then one master order and a sub-order per site',
            'next' => f.ordered ? submitNext(quoteId) : billed && missing == 0 && approved ? EsmNx_NextStep.action('Create_Orders', new Map<String, Object>()) : null });
        String current = null; Integer no = 0;
        // Existing services is offered, never forced: a new deal for an existing customer need not bring anything in
        for (Object o : steps) { Map<String, Object> m = (Map<String, Object>) o; no++; m.put('no', no); if (m.get('state') == 'todo' && current == null && m.get('key') != 'installed') { current = String.valueOf(m.get('key')); m.put('state', 'current'); } }
        return new Map<String, Object>{ 'enabled' => true, 'type' => 'multisite', 'typeLabel' => 'Multi-site', 'detected' => 'large', 'detectedLabel' => typeLabel('large'), 'sites' => f.sites, 'subscribers' => f.subscribers,
            'steps' => steps, 'current' => current, 'quoteName' => f.name,
            'fit' => 'Several sites in site groups, each site priced on its own. Coworker suggests each next step; you review and apply.' };
    }
    static Integer rankOf(String t) { return t == 'mobile' || t == 'single' ? 1 : t == 'small' ? 2 : 3; }

    /**
     * The next step of any deal (single site, small business, large enterprise, mobile fleet): an action from the registry where it is
     * known with its inputs, a question for Coworker where the quote must be read first, a hint where only the seller knows the answer.
     */
    @TestVisible static Map<String, Object> nextFor(String k, Facts f, String t) {
        Boolean mobile = t == 'mobile';
        if (k == 'intake' && f.sites == 0 && f.lines == 0 && f.installedServices > 0) return EsmNx_NextStep.hint('The customer has ' + f.installedServices + ' installed services: say which to bring in, e.g. Bring in the <offer> services at <sites>');
        if (k == 'intake') return EsmNx_NextStep.hint(mobile ? 'Type how many lines of each plan, e.g. Add 20 lines of <plan>' : t == 'large' ? 'Use From a document, or type the sites: name and address of each' : 'Type the sites: name and address, or paste the list');
        if (k == 'serviceability') return first(EsmNx_NextStep.action('Check_Site_Lines', new Map<String, Object>{ 'sites' => 'all sites' }), EsmNx_NextStep.said('Which sites have no access check?'));
        if (k == 'groups') return EsmNx_NextStep.hint(mobile ? 'Type how to group the lines by plan' : 'Type a group and its sites, e.g. Put <sites> in a group called <name>');
        if (k == 'configure') return f.noOffer > 0 ? EsmNx_NextStep.said('Which sites have no offer yet?') : EsmNx_NextStep.hint(mobile ? 'Type the plan for each group' : 'Type the offer and where, e.g. Add <offer> to <sites or group>');
        if (k == 'proposals') return first(EsmNx_NextStep.action('Proposal', new Map<String, Object>()), EsmNx_NextStep.said('Make a proposal'));
        if (k == 'negotiate') return EsmNx_NextStep.hint('Type what the customer asks for, e.g. 10% off <offer> because <reason>');
        if (k == 'approvals') return first(EsmNx_NextStep.action('Quote_Discounts', new Map<String, Object>()), EsmNx_NextStep.said('What is waiting for approval?'));
        if (k == 'order') return first(EsmNx_NextStep.action('Order_Readiness', new Map<String, Object>()), EsmNx_NextStep.said('What is left before ordering?'));
        return null;
    }
    static Map<String, Object> first(Map<String, Object> a, Map<String, Object> b) { return a != null ? a : b; }
    /** the approval step's next step from its status: request it; once submitted, it waits for the approver (who decides in words, with a reason) */
    @TestVisible static Map<String, Object> approvalNext(String status) {
        String st = status == null ? '' : status;
        if (st.startsWith('Needs')) return EsmNx_NextStep.action('Request_Quote_Approval', new Map<String, Object>());
        if (st.startsWith('Submitted to ')) return EsmNx_NextStep.hint('Waiting for the ' + st.removeStart('Submitted to ') + ' to decide. The approver types: Approve the quote, or Reject the quote: <reason>');
        if (st.startsWith('Rejected')) return EsmNx_NextStep.hint('Rejected: change the quote, then type: Request approval for this quote');
        return null;
    }
    /** each step's next suggestion (an action from the registry, words, or a hint) onto the step: ask, prepare, placeholder */
    public static Map<String, Object> exact(Map<String, Object> j) {
        for (Object o : EsmNx.listOf(j.get('steps'))) {
            Map<String, Object> st = (Map<String, Object>) o;
            if (st.containsKey('next')) { Object nx = st.remove('next'); EsmNx_NextStep.onStep(st, nx == null ? null : (Map<String, Object>) nx); }
        }
        return j;
    }
    /** the offer every site of the group already has (from the group's own products) */
    @TestVisible static String commonOffer(List<Object> groups, String groupName) {
        if (groupName == null) return null;
        for (Object o : groups) {
            Map<String, Object> g = (Map<String, Object>) o;
            if (g.get('name') != groupName) continue;
            // the product most of the group's sites have (at least half)
            String best = null; Integer most = 0, n = g.get('sites') == null ? 0 : Integer.valueOf(String.valueOf(g.get('sites')));
            for (Object p : EsmNx.listOf(g.get('products'))) { Map<String, Object> pm = (Map<String, Object>) p; Integer c = pm.get('sites') == null ? (pm.get('all') == true ? n : 0) : Integer.valueOf(String.valueOf(pm.get('sites'))); if (c > most) { most = c; best = EsmNx.str(pm.get('name')); } }
            return most * 2 >= n ? best : null;
        }
        return null;
    }
}
