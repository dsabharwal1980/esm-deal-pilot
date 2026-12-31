/**
 * The New Experience coordinator (Meta Harness, in-org): records each request as a task, decides the next action, wraps every
 * prepared change in a write intent with an operation key, and runs fixed processes (document plan, fleet lines) as ordered steps.
 * The ESM harness engine prices, checks and writes; nothing reaches the quote before Apply. Steps advance when a harness run changes
 * status (trigger on ESM_Harness_Run__c), and resume() continues any step that stalled (browser closed, job limit, approval wait).
 */
public with sharing class EsmNx_Coordinator {

    public static final Set<String> PROCESS_KINDS = new Set<String>{ 'DocumentPlan', 'Fleet', 'Decision', 'Version' };
    static final Set<String> FLEET_WORDS = new Set<String>{ 'line', 'lines', 'sim', 'sims', 'subscriber', 'subscribers', 'card', 'cards', 'mobile' };

    /* ================================================================== conversation */
    public static Map<String, Object> ask(Map<String, Object> body, String surface) {
        String quoteId = EsmNx.str(body.get('quoteId')), text = EsmNx.str(body.get('text'));
        if (String.isBlank(text)) throw new EsmNx.NxException('Ask something, or say what to change.');
        EsmNx_Task__c task = EsmNx.startTask('Ask', text, quoteId, surface, new Map<String, Object>{ 'text' => text, 'selection' => body.get('selection'), 'screen' => body.get('screen') }, EsmNx.str(body.get('requestKey')));

        // 1. the page follows the conversation: naming a quote opens it
        Map<String, Object> nav = navigation(text);
        if (nav != null) {
            EsmNx.turn(task.Id, 'understand', 'navigate', null, 'passed', 'OPEN_QUOTE', nav);
            EsmNx.finishTask(task.Id, 'Done', nav, null);
            nav.put('taskId', task.Id);
            return nav;
        }
        // 2. a fleet said by intent ("7 Extreme, 20 Plus, 8 Intense") goes to the fleet capability, deterministically
        if (String.isNotBlank(quoteId) && isFleet(text)) {
            EsmNx.turn(task.Id, 'understand', 'delegate', 'Add_Fleet_Lines', 'passed', 'FLEET_INTENT', null);
            EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'delegated' => 'Fleet Agent' }, null);
            Map<String, Object> r = startFleet(quoteId, text, EsmNx.str(body.get('names')), surface);
            r.put('askTaskId', task.Id);
            return r;
        }
        // 3. a new version of the quote: ESM's own Create Version, prepared for the seller to apply (Undo deletes the version)
        if (String.isNotBlank(quoteId) && Pattern.compile('(?i)\\b(new version|versio(n|ning) (of )?(this|the) quote|clone (this|the) quote|copy (of )?(this|the) quote)\\b').matcher(text).find()) {
            EsmNx.turn(task.Id, 'understand', 'delegate', 'Clone_Quote', 'passed', 'VERSION_INTENT', null);
            EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'delegated' => 'Clone_Quote' }, null);
            Map<String, Object> r = newVersion(quoteId, null, surface);
            r.put('askTaskId', task.Id);
            return r;
        }
        // 3a. an approver's decision on the quote ("approve the quote: strategic customer", "reject the quote: too deep"): Decide_Quote_Approval, deterministically
        Map<String, Object> decision = approvalDecision(text);
        if (String.isNotBlank(quoteId) && decision != null) {
            EsmNx.turn(task.Id, 'understand', 'delegate', 'Decide_Quote_Approval', 'passed', 'APPROVAL_DECISION', null);
            EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'delegated' => 'Decide_Quote_Approval' }, null);
            Map<String, Object> r = prepare(new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => 'Decide_Quote_Approval', 'inputs' => decision, 'by' => 'Seller' }, surface, null);
            r.put('kind', 'change'); r.put('askTaskId', task.Id);
            return r;
        }
        // 3a'. the checkout ("complete the checkout, billing per site group"): Complete_Desk_Checkout, deterministically, with what was said about billing
        Map<String, Object> checkout = checkoutIntent(text);
        if (String.isNotBlank(quoteId) && checkout != null) {
            EsmNx.turn(task.Id, 'understand', 'delegate', 'Complete_Desk_Checkout', 'passed', 'CHECKOUT', null);
            EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'delegated' => 'Complete_Desk_Checkout' }, null);
            Map<String, Object> r = prepare(new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => 'Complete_Desk_Checkout', 'inputs' => checkout, 'by' => 'Seller' }, surface, null);
            r.put('kind', 'change'); r.put('askTaskId', task.Id);
            return r;
        }
        // 3b. remove several price adjustments or discounts in one go (bulk), said in plain words
        Boolean removeWord = Pattern.compile('(?i)\\b(remove|delete|clear|drop|take off)\\b').matcher(text).find();
        if (String.isNotBlank(quoteId) && removeWord && Pattern.compile('(?i)\\b(price )?adjustments?\\b').matcher(text).find()) {
            EsmNx.turn(task.Id, 'understand', 'delegate', 'Remove_Price_Adjustment', 'passed', 'BULK_ADJUSTMENTS', null);
            EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'delegated' => 'Remove_Price_Adjustment' }, null);
            Map<String, Object> r = removeAdjustments(new Map<String, Object>{ 'quoteId' => quoteId, 'charge' => chargeIn(text) }, surface);
            r.put('askTaskId', task.Id); return r;
        }
        if (String.isNotBlank(quoteId) && removeWord && Pattern.compile('(?i)\\b(all|every|both|these|the) ([a-z-]+ )?discounts\\b').matcher(text).find()) {
            EsmNx.turn(task.Id, 'understand', 'delegate', 'Remove_Discounts', 'passed', 'BULK_DISCOUNTS', null);
            EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'delegated' => 'Remove_Discounts' }, null);
            Map<String, Object> r = removeDiscounts(new Map<String, Object>{ 'quoteId' => quoteId, 'discounts' => 'all', 'charge' => chargeIn(text) }, surface);
            r.put('askTaskId', task.Id); return r;
        }
        // 3c. a discount said in plain words ("4% off the one-time and recurring charges because..."): read here, prepared with ESM's Draft_Discount
        Map<String, Object> disc = String.isBlank(quoteId) || removeWord ? null : discountIntent(text, quoteId);
        if (disc != null) {
            EsmNx.turn(task.Id, 'understand', 'delegate', 'Draft_Discount', 'passed', 'DISCOUNT_INTENT', disc);
            EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'delegated' => 'Deal Desk Agent' }, null);
            List<String> charges = disc.get('charge') == 'both' ? new List<String>{ 'recurring', 'oneTime' } : new List<String>{ String.valueOf(disc.get('charge')) };
            Map<String, Object> first = null;
            for (String c : charges) {
                Map<String, Object> inputs = new Map<String, Object>{ 'value' => disc.get('value'), 'method' => disc.get('method'), 'charge' => c, 'reason' => disc.get('reason') };
                if (disc.get('offer') != null) inputs.put('offer', disc.get('offer'));
                // a name that says what it is and is unique on the quote ("4% off recurring", "€20 off one-time on BT Net Access")
                Decimal v = (Decimal) disc.get('value');
                inputs.put('name', ((disc.get('method') == 'percent' ? v.stripTrailingZeros().toPlainString() + '%' : EsmNx.money(v)) + ' off ' + (c == 'oneTime' ? 'one-time' : 'recurring')
                    + (disc.get('offer') != null ? ' on ' + disc.get('offer') : '')).left(80));
                Map<String, Object> r = prepare(new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => 'Draft_Discount', 'inputs' => inputs, 'by' => 'Agent', 'agent' => 'Deal Desk Agent' }, surface, null);
                r.put('kind', 'change');
                if (first == null) first = r; else first.put('also', r);
            }
            first.put('reply', charges.size() == 2 ? 'Prepared two discounts, on the recurring and on the one-time charges, priced by ESM. Apply them to send them for approval.' : 'Prepared the discount, priced by ESM. Apply it to send it for approval.');
            first.put('askTaskId', task.Id);
            return first;
        }
        // 4. everything else: the ESM harness understands it against the registry and reads or prepares
        // "on the one-time and recurring charges": the engine reads one charge at a time, so it is asked for the recurring one and the one-time one is prepared after
        String forEngine = bothCharges(text) ? oneChargeText(text) : text;
        Map<String, Object> r = harness('POST', 'ask', new Map<String, Object>{ 'quoteId' => quoteId, 'text' => forEngine, 'selection' => body.get('selection') });
        // a request the engine could not read as it was said: a friendly prompt with an example, never a raw error
        if (r.get('error') != null && String.valueOf(r.get('error')).startsWith('Not run:')) {
            r = new Map<String, Object>{ 'kind' => 'read', 'reply' => 'I could not read that as it was said (' + String.valueOf(r.get('error')).removeStart('Not run: ').removeEnd('.') + '). Say it like "8% off monthly on BT Net Managed because they commit to 36 months", or choose from what can be done.' };
        }
        Map<String, Object> res = EsmNx.mapOf(r.get('result')), und = EsmNx.mapOf(r.get('understood'));
        String cap = EsmNx.str(und.get('capability')) != null ? EsmNx.str(und.get('capability')) : EsmNx.str(res.get('capability'));
        EsmNx_Turn__c t = EsmNx.turn(task.Id, 'understand', String.valueOf(r.get('kind')), cap, r.containsKey('error') ? 'failed' : 'passed', null, und);
        if (r.get('kind') == 'change' && res.get('runId') != null) {
            EsmNx_Write_Intent__c w = EsmNx.intent(task.Id, t.Id, (Id) (String.isBlank(quoteId) ? null : quoteId), cap, EsmNx.str(res.get('label')), EsmNx.mapOf(res.get('inputs')), (Id) String.valueOf(res.get('runId')), 'Agent', 'Coworker');
            r.put('intentId', w.Id);
        }
        // a discount or price adjustment asked for on one-time AND recurring charges: the same change is prepared for the other charge too
        if (r.get('kind') == 'change' && (cap == 'Draft_Discount' || cap == 'Adjust_Price') && bothCharges(text) && res.get('runId') != null) {
            Map<String, Object> inputs = new Map<String, Object>(EsmNx.mapOf(res.get('inputs')));
            String other = inputs.get('charge') == 'oneTime' ? 'recurring' : 'oneTime';
            inputs.put('charge', other);
            Map<String, Object> second = prepare(new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => cap, 'inputs' => inputs, 'by' => 'Agent', 'agent' => 'Coworker' }, surface, null);
            r.put('also', second);
            r.put('reply', 'Prepared for both charges: ' + (other == 'oneTime' ? 'the recurring and the one-time charge' : 'the one-time and the recurring charge') + '. Each waits for you to apply it.');
        }
        EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'kind' => r.get('kind'), 'capability' => cap }, EsmNx.str(r.get('error')));
        r.put('taskId', task.Id);
        return r;
    }
    /** "one-time and recurring", "monthly and one-off", "both charges", "all charges" */
    public static Boolean bothCharges(String text) {
        if (String.isBlank(text)) return false;
        String t = text.toLowerCase();
        Boolean ot = Pattern.compile('one[- ]?(time|off)|upfront|installation').matcher(t).find(), rec = Pattern.compile('recurring|monthly|per month|a month').matcher(t).find();
        return (ot && rec) || Pattern.compile('both charges|all charges|every charge').matcher(t).find();
    }
    /** "8% off ...", "a discount of 5%", "€20 off the installation": value, method, charge, offer (one on the quote, when named) and reason; null when it is not a discount */
    public static Map<String, Object> discountIntent(String text, String quoteId) {
        if (String.isBlank(text)) return null;
        String t = text.toLowerCase();
        if (!Pattern.compile('\\b(off|discount|reduction|rebate)\\b').matcher(t).find() || Pattern.compile('\\b(what if|compare|how much|why|which)\\b').matcher(t).find()) return null;
        Decimal value = null; String method = null;
        Matcher m = Pattern.compile('(\\d+(?:[.,]\\d+)?)\\s*(%|percent|per cent)').matcher(t);
        if (m.find()) { value = Decimal.valueOf(m.group(1).replace(',', '.')); method = 'percent'; }
        else {
            m = Pattern.compile('(?:€|£|\\$|eur |gbp )\\s?(\\d+(?:[.,]\\d+)?)|(\\d+(?:[.,]\\d+)?)\\s?(?:€|£|eur|euro|euros|gbp|pounds)').matcher(t);
            if (m.find()) { value = Decimal.valueOf((m.group(1) != null ? m.group(1) : m.group(2)).replace(',', '.')); method = 'amount'; }
        }
        if (value == null || value <= 0) return null;
        String offer = null;
        if (String.isNotBlank(quoteId)) {
            for (AggregateResult ar : [SELECT Product2.Name n FROM QuoteLineItem WHERE QuoteId = :quoteId AND vlocity_cmt__ParentItemId__c = null WITH USER_MODE GROUP BY Product2.Name LIMIT 100]) {
                String n = (String) ar.get('n');
                if (n != null && t.contains(n.toLowerCase()) && (offer == null || n.length() > offer.length())) offer = n;
            }
        }
        String reason = null;
        m = Pattern.compile('(?i)\\b(because|as|since|for)\\b(.*)$').matcher(text);
        if (m.find() && m.group(2).trim().length() > 3) reason = m.group(2).trim();
        return new Map<String, Object>{ 'value' => value, 'method' => method, 'charge' => chargeIn(text), 'offer' => offer, 'reason' => reason == null ? text.left(250) : reason.left(250) };
    }
    /** the same request said for the recurring charge only */
    public static String oneChargeText(String text) {
        String t = text;
        t = t.replaceAll('(?i)(on |for )?(the )?(both |all )?(one[- ]?(time|off)|upfront|installation)( charges?)? (and|&|as well as|plus) (the )?(recurring|monthly)( charges?)?', 'monthly');
        t = t.replaceAll('(?i)(on |for )?(the )?(both |all )?(recurring|monthly)( charges?)? (and|&|as well as|plus) (the )?(one[- ]?(time|off)|upfront|installation)( charges?)?', 'monthly');
        t = t.replaceAll('(?i)(on |for )?(both|all|every) charges?', 'monthly');
        return t;
    }
    /** which charge a request is about: oneTime, recurring, or both (when it says both or neither) */
    public static String chargeIn(String text) {
        if (bothCharges(text)) return 'both';
        String t = text == null ? '' : text.toLowerCase();
        if (Pattern.compile('one[- ]?(time|off)|upfront|installation').matcher(t).find()) return 'oneTime';
        if (Pattern.compile('recurring|monthly|per month|a month').matcher(t).find()) return 'recurring';
        return 'both';
    }

    /* ================================================================== bulk price adjustments and discounts */
    @TestVisible public static Integer ADJ_CHUNK = 200;
    /**
     * Removes many price adjustments in one go (all, by charge, by offer or sites, or the ones chosen). Up to 200 are one prepared change;
     * more become an ordered process of 200 per step, applied by ESM in order, with one Undo for the whole process.
     */
    public static Map<String, Object> removeAdjustments(Map<String, Object> b, String surface) {
        String quoteId = EsmNx.str(b.get('quoteId'));
        String charge = EsmNx.str(b.get('charge'));
        Set<String> ids = new Set<String>();
        for (Object o : EsmNx.listOf(b.get('ids'))) ids.add(String.valueOf(o));
        List<EsmNxA_Price.Adj> found = EsmNxA_Price.adjustments(quoteId, EsmNx.str(b.get('offer')), EsmNx.str(b.get('sites')), charge == 'both' ? null : charge, ids);
        if (found.isEmpty()) return new Map<String, Object>{ 'kind' => 'read', 'reply' => 'There is no price adjustment' + (charge == 'oneTime' ? ' on one-time charges' : charge == 'recurring' ? ' on recurring charges' : '') + ' to remove on this quote.' };
        if (found.size() <= ADJ_CHUNK) {
            List<String> chosen = new List<String>(); for (EsmNxA_Price.Adj a : found) chosen.add(a.id);
            Map<String, Object> r = prepare(new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => 'Remove_Price_Adjustment', 'inputs' => new Map<String, Object>{ 'ids' => String.join(chosen, ','), 'charge' => 'both' },
                'by' => 'Agent', 'agent' => 'Deal Desk Agent' }, surface, null);
            r.put('kind', 'change');
            r.put('reply', 'Prepared: remove ' + found.size() + ' price adjustment' + (found.size() == 1 ? '' : 's') + '. Nothing changes until you apply it; Undo puts them back.');
            return r;
        }
        EsmNx_Task__c t = EsmNx.startTask('Decision', 'Remove ' + found.size() + ' price adjustments', quoteId, surface, b, EsmNx.str(b.get('requestKey')));
        Process p = new Process(); p.kind = 'Decision'; p.quoteId = quoteId; p.mode = 'apply';
        for (Integer i = 0; i < found.size(); i += ADJ_CHUNK) {
            List<String> chunk = new List<String>();
            for (Integer j = i; j < Math.min(i + ADJ_CHUNK, found.size()); j++) chunk.add(found[j].id);
            Step s = new Step(); s.capability = 'Remove_Price_Adjustment'; s.setInputs(new Map<String, Object>{ 'ids' => String.join(chunk, ','), 'charge' => 'both' });
            s.label = 'Remove price adjustments ' + (i + 1) + '–' + (i + chunk.size()) + ' of ' + found.size(); s.auto = true;
            p.steps.add(s);
        }
        Map<String, Object> st = run(t, p);
        return new Map<String, Object>{ 'kind' => 'process', 'taskId' => t.Id, 'process' => st,
            'reply' => 'Removing ' + found.size() + ' price adjustments in ' + p.steps.size() + ' ESM steps of up to ' + ADJ_CHUNK + '. Follow it under Agents at work; Undo puts them all back.' };
    }
    /** Removes several discounts in one go (named, all, by charge or status): one prepared change, ESM's own steps per discount. */
    public static Map<String, Object> removeDiscounts(Map<String, Object> b, String surface) {
        String quoteId = EsmNx.str(b.get('quoteId'));
        Map<String, Object> inputs = new Map<String, Object>{ 'discounts' => b.get('discounts') == null ? 'all' : b.get('discounts'), 'charge' => b.get('charge') == null ? 'both' : b.get('charge') };
        if (b.get('status') != null) inputs.put('status', b.get('status'));
        Map<String, Object> r = prepare(new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => 'Remove_Discounts', 'inputs' => inputs, 'by' => 'Agent', 'agent' => 'Deal Desk Agent' }, surface, null);
        r.put('kind', 'change');
        r.put('reply', 'Prepared: remove the discounts. Nothing changes until you apply it; Undo puts them back.');
        return r;
    }

    /** "open the Northgate quote", "show Acme – small office": the quote that is meant, when exactly one matches. */
    @TestVisible static Map<String, Object> navigation(String text) {
        Matcher m = Pattern.compile('(?i)^\\s*(?:please\\s+)?(?:open|show|go to|take me to)\\s+(?:the\\s+|my\\s+)?(.+?)(?:\\s+quote)?\\s*[.!?]?\\s*$').matcher(text);
        if (!m.matches()) return null;
        String words = m.group(1).trim();
        if (words.length() < 3 || words.equalsIgnoreCase('today') || words.equalsIgnoreCase('my day')) return words.containsIgnoreCase('day') || words.equalsIgnoreCase('today') ? new Map<String, Object>{ 'kind' => 'navigate', 'screen' => 'today' } : null;
        String likeStr = '%' + words.replace('*', '').replace('%', '') + '%';
        List<Quote> qs = [SELECT Id, Name, Opportunity.Account.Name FROM Quote WHERE Name LIKE :likeStr AND RecordType.DeveloperName != 'WorkingCart' WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 6];
        if (qs.isEmpty()) return null;
        if (qs.size() == 1) return new Map<String, Object>{ 'kind' => 'navigate', 'screen' => 'quote', 'quoteId' => qs[0].Id, 'quoteName' => qs[0].Name };
        List<Object> opts = new List<Object>();
        for (Quote q : qs) opts.add(new Map<String, Object>{ 'label' => q.Name, 'value' => q.Id, 'detail' => q.Opportunity?.Account?.Name });
        return new Map<String, Object>{ 'kind' => 'choose', 'prompt' => 'Which quote do you mean?', 'options' => opts };
    }

    /** The Fleet Agent: lines per plan are prepared for the seller to apply; then the plan offer on each group is prepared, priced by ESM. */
    public static Map<String, Object> startFleet(String quoteId, String plans, String names, String surface) {
        EsmNx_Task__c t = EsmNx.startTask('Fleet', 'Fleet: ' + plans, quoteId, surface, new Map<String, Object>{ 'plans' => plans }, null);
        Process p = new Process();
        p.kind = 'Fleet'; p.quoteId = quoteId;
        Step s = new Step();
        s.capability = 'Add_Fleet_Lines'; s.setInputs(new Map<String, Object>{ 'plans' => plans, 'names' => names }); s.label = 'Mobile lines: ' + plans; s.auto = false; s.waitApply = true;
        p.steps.add(s);
        Map<String, Object> st = run(t, p);
        List<Object> steps = EsmNx.listOf(st.get('steps'));
        String runId = steps.isEmpty() ? null : EsmNx.str(((Map<String, Object>) steps[0]).get('runId'));
        Map<String, Object> r = runId == null ? new Map<String, Object>{ 'kind' => 'process' } : harness('GET', 'run', new Map<String, Object>{ 'id' => runId });
        r.put('kind', r.get('kind') == null ? 'change' : r.get('kind'));
        r.put('taskId', t.Id); r.put('process', st);
        return r;
    }

    @TestVisible static Boolean isFleet(String text) {
        List<EsmNxA_Fleet.Want> ws = EsmNxA_Fleet.parse(text);
        if (ws.size() >= 2) return true;
        if (ws.size() == 1) { for (String w : text.toLowerCase().split('[^a-z]+')) if (FLEET_WORDS.contains(w)) return true; }
        return false;
    }

    /** "approve the quote ...", "approve it: <reason>", "reject the quote: <reason>": the decision and its reason; null for anything else */
    /** "complete the checkout", "do the checkout, billing per site": the inputs said (billing by, payment); null when it is not an instruction to check out */
    @TestVisible static Map<String, Object> checkoutIntent(String text) {
        if (String.isBlank(text)) return null;
        String t = text.toLowerCase().trim();
        if (!Pattern.matches('(?s)^(please\\s+)?(complete|do|finish|run)\\s+(the\\s+)?check-?out\\b.*', t)) return null;
        Map<String, Object> inputs = new Map<String, Object>();
        if (t.contains('site group') || t.contains('per group')) inputs.put('billingBy', 'per site group');
        else if (Pattern.compile('\\b(per|each|every|separate)\\s+(site|bill)').matcher(t).find()) inputs.put('billingBy', 'per site');
        else if (t.contains('one bill')) inputs.put('billingBy', 'one bill');
        if (t.contains('invoice')) inputs.put('payment', 'Invoice');
        return inputs;
    }
    @TestVisible static Map<String, Object> approvalDecision(String text) {
        Matcher m = Pattern.compile('(?i)^\\s*(approve|reject|decline)\\s+(the quote|this quote|it|the approval)\\b[\\s:,.-]*(.*)$').matcher(text == null ? '' : text);
        if (!m.matches()) return null;
        Map<String, Object> out = new Map<String, Object>{ 'decision' => m.group(1).toLowerCase() == 'approve' ? 'approve' : 'reject' };
        if (String.isNotBlank(m.group(3))) out.put('note', m.group(3).trim());
        return out;
    }
    /* ================================================================== changes, wrapped in write intents */
    /** A new version of the quote by ESM's own Create Version: prepared like any change, so the seller applies it (and can undo it). */
    public static Map<String, Object> newVersion(String quoteId, String name, String surface) {
        Map<String, Object> inputs = new Map<String, Object>();
        if (String.isNotBlank(name)) inputs.put('name', name);
        Map<String, Object> r = prepare(new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => 'Clone_Quote', 'inputs' => inputs, 'by' => 'Agent', 'agent' => 'Quote Agent' }, surface, null);
        r.put('kind', 'change');
        r.put('reply', 'I prepared a new version of this quote with ESM\'s own Create Version. Nothing is copied until you apply it; Undo deletes the version.');
        return r;
    }
    public static Map<String, Object> prepare(Map<String, Object> body, String surface, EsmNx_Task__c task) {
        String quoteId = EsmNx.str(body.get('quoteId')), cap = EsmNx.str(body.get('capability'));
        EsmNx_Registry.require(cap);
        if (task == null) task = EsmNx.startTask('Change', cap, quoteId, surface, body, EsmNx.str(body.get('requestKey')));
        Map<String, Object> r = harness('POST', 'prepare', body);
        Map<String, Object> res = EsmNx.mapOf(r.get('result'));
        EsmNx_Turn__c t = EsmNx.turn(task.Id, 'prepare', 'prepare', cap, r.containsKey('error') ? 'failed' : 'passed', EsmNx.str(res.get('status')), null);
        if (res.get('runId') != null) {
            EsmNx_Write_Intent__c w = EsmNx.intent(task.Id, t.Id, String.isBlank(quoteId) ? null : (Id) quoteId, cap, EsmNx.str(res.get('label')), EsmNx.mapOf(body.get('inputs')),
                (Id) String.valueOf(res.get('runId')), EsmNx.str(body.get('by')) == 'Agent' ? 'Agent' : 'Seller', EsmNx.str(body.get('agent')));
            r.put('intentId', w.Id);
        }
        EsmNx.finishTask(task.Id, 'Done', new Map<String, Object>{ 'runId' => res.get('runId'), 'status' => res.get('status') }, EsmNx.str(r.get('error')));
        r.put('taskId', task.Id);
        return r;
    }

    /** Apply, idempotently: a second Apply of the same prepared change (a retry, a double click, another surface) never writes twice. */
    public static Map<String, Object> apply(Map<String, Object> body) {
        Id runId = (Id) EsmNx.str(body.get('runId'));
        EsmNx_Write_Intent__c w = EsmNx.intentForRun(runId);
        if (w != null && (w.Status__c == 'Applied' || w.Status__c == 'Applying')) {
            Map<String, Object> again = harness('GET', 'run', new Map<String, Object>{ 'id' => runId });
            again.put('alreadyApplied', true);
            return again;
        }
        if (w == null) w = EsmNx.intent(null, null, (Id) EsmNx.str(body.get('quoteId')), null, null, null, runId, 'Seller', null);
        Map<String, Object> r = harness('POST', 'apply', body);
        if (!r.containsKey('error')) update as user new EsmNx_Write_Intent__c(Id = w.Id, Status__c = 'Applying');
        r.put('intentId', w.Id);
        return r;
    }
    public static Map<String, Object> undo(Map<String, Object> body) { return lifecycle('undo', body); }
    public static Map<String, Object> discard(Map<String, Object> body) { return lifecycle('discard', body); }
    static Map<String, Object> lifecycle(String op, Map<String, Object> body) {
        Id runId = (Id) EsmNx.str(body.get('runId'));
        EsmNx_Write_Intent__c w = EsmNx.intentForRun(runId);
        if (w != null && op == 'undo' && w.Status__c == 'Undone') return harness('GET', 'run', new Map<String, Object>{ 'id' => runId });
        if (w != null && op == 'discard' && w.Status__c == 'Discarded') return harness('GET', 'run', new Map<String, Object>{ 'id' => runId });
        return harness('POST', op, body);
    }

    /* ================================================================== the ESM harness engine (reused as it is) */
    /** The ESM harness engine's lifecycle calls (replaced in unit tests, where ESM cannot price). */
    public virtual class Engine {
        public virtual Map<String, Object> prepare(String cap, Map<String, Object> inputs, EsmHarness.Context c) { return EsmHarness.prepare(cap, inputs, c); }
        public virtual Map<String, Object> apply(Id runId, EsmHarness.Context c) { return EsmHarness.apply(runId, c); }
        public virtual Map<String, Object> undo(Id runId, EsmHarness.Context c) { return EsmHarness.undoApplied(runId, c); }
    }
    @TestVisible static Engine engine = new Engine();
    @TestVisible static Map<String, Map<String, Object>> harnessStub;

    public static Map<String, Object> harness(String method, String action, Map<String, Object> body) {
        if (harnessStub != null && harnessStub.containsKey(action)) return (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(harnessStub.get(action)));
        Map<String, String> params = new Map<String, String>();
        if (method == 'GET' && body != null) for (String k : body.keySet()) if (body.get(k) != null) params.put(k, String.valueOf(body.get(k)));
        Map<String, Object> r = EsmHarnessApi.handle(method, action, params, method == 'GET' ? null : body);
        // cards are Apex objects: give the screen plain JSON
        return (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(r));
    }

    /* ================================================================== fixed processes: ordered steps, gated, resumable */
    public class Step {
        public String capability; public String inputsJson; public String label;
        public Map<String, Object> inputs() { return EsmNx.parse(inputsJson); }
        public void setInputs(Map<String, Object> m) { inputsJson = m == null ? '{}' : JSON.serialize(m); }
         public Boolean auto = true;
        public String state = 'waiting'; public String runId; public String note; public Boolean waitApply = false; public Integer retries = 0;
    }
    public class Process {
        public String kind; public String quoteId; public String customer; public String quoteName; public Integer cursor = 0; public String mode = 'apply';
        public List<Step> steps = new List<Step>(); public Integer approvedVersion; public String doc;
    }
    public static Process load(EsmNx_Task__c t) {
        Map<String, Object> b = EsmNx.parse(t.Brief__c);
        if (b.get('process') == null) return null;
        return (Process) JSON.deserialize(JSON.serialize(b.get('process')), Process.class);
    }
    public static void save(Id taskId, Process p, String status, String progressText) {
        EsmNx_Task__c t = [SELECT Id, Brief__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        Map<String, Object> b = EsmNx.parse(t.Brief__c);
        b.put('process', JSON.deserializeUntyped(JSON.serialize(p)));
        Integer done = 0; for (Step s : p.steps) if (s.state == 'applied' || s.state == 'ready' || s.state == 'undone' || s.state == 'skipped') done++;
        EsmNx_Task__c u = new EsmNx_Task__c(Id = taskId, Brief__c = JSON.serialize(b), Progress_Text__c = EsmNx.left(progressText, 255),
            Progress__c = p.steps.isEmpty() ? 0 : (100.0 * done / p.steps.size()).setScale(0));
        if (String.isNotBlank(p.quoteId)) u.Quote__c = p.quoteId;
        if (status != null) u.Status__c = status;
        update as user u;
    }

    /** Starts a process the person approved: prepares its first step. Later steps follow the run statuses. */
    public static Map<String, Object> run(EsmNx_Task__c task, Process p) {
        save(task.Id, p, 'Running', 'Starting: ' + (p.steps.isEmpty() ? '' : p.steps[0].label));
        advance(task.Id, null);
        return status(task.Id);
    }

    /** Moves a process on. Called with the run that just changed, or with null to look at where it stands (resume). */
    static Integer depth = 0;
    public static void advance(Id taskId, ESM_Harness_Run__c changed) {
        depth++;
        try { advanceNow(taskId, changed); } finally { depth--; }
    }
    static void advanceNow(Id taskId, ESM_Harness_Run__c changed) {
        // locked: two ESM status changes arriving together (Applying, then Verified) are handled one after the other, so a late one never
        // writes an older state over a finished process
        EsmNx_Task__c t = [SELECT Id, Status__c, Brief__c, Quote__c, Kind__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE FOR UPDATE];
        if (t.Status__c != 'Running' && t.Status__c != 'Waiting') return;
        Process p = load(t);
        if (p == null) return;
        Integer guard = 0;
        while (p.cursor >= 0 && p.cursor < p.steps.size() && guard++ < 200) {
            Step s = p.steps[p.cursor];
            ESM_Harness_Run__c run = s.runId == null ? null : (changed != null && changed.Id == s.runId ? changed : runOf(s.runId));
            String st = run == null ? null : run.Status__c;
            if (p.mode == 'undo') {
                if (s.state != 'applied') { p.cursor--; continue; }
                if (st == 'Undone') { s.state = 'undone'; EsmNx.outcome(EsmNx.intentForRun(run.Id), 'Undone', run.Id, null); p.cursor--; continue; }
                if (st == 'Undoing') break;
                if (!capacity()) { save(t.Id, p, 'Waiting', 'Undo continues: ' + s.label); return; }
                engine.undo(run.Id, ctx(p.quoteId));
                save(t.Id, p, 'Running', 'Undoing: ' + s.label); return;
            }
            if (s.runId == null) {
                if (!capacity()) { save(t.Id, p, 'Waiting', 'Next: ' + s.label); return; }
                Map<String, Object> v = engine.prepare(s.capability, EsmNx_Planning.resolve(s.inputs()), ctx(p.quoteId));
                s.runId = String.valueOf(v.get('runId')); s.state = 'preparing';
                EsmNx.intent(t.Id, null, String.isBlank(p.quoteId) ? null : (Id) p.quoteId, s.capability, s.label, s.inputs(), (Id) s.runId, 'Agent', p.kind == 'Fleet' ? 'Fleet Agent' : 'Quote Planning Agent');
                // ESM answered at once (a question, a block, nothing to prepare): look at it now; otherwise its status change moves the process on
                if (v.get('status') != 'Preparing') { changed = null; continue; }
                save(t.Id, p, 'Running', 'Preparing: ' + s.label); return;
            }
            if (st == 'Preparing' || st == 'Applying') break;
            if (st == 'Previewed') {
                if (!s.auto && s.waitApply) { s.state = 'ready'; save(t.Id, p, 'Waiting', 'Prepared: ' + s.label + '. Waiting for you to apply it'); return; }
                if (!s.auto) { s.state = 'ready'; p.cursor++; continue; }   // waits for the person's Apply on its own card
                if (!capacity()) { save(t.Id, p, 'Waiting', 'Apply next: ' + s.label); return; }
                engine.apply(run.Id, ctx(p.quoteId)); s.state = 'applying';
                save(t.Id, p, 'Running', 'Applying: ' + s.label); return;
            }
            if (st == 'Verified' || st == 'Mismatch' || st == 'No change') {
                s.state = st == 'No change' ? 'skipped' : 'applied';
                if (s.capability == 'Start_Deal' && String.isBlank(p.quoteId)) p.quoteId = EsmNx.str(EsmNx.parse(run.Result__c).get('quoteId'));
                if (s.capability == 'Add_Fleet_Lines' && p.kind == 'Fleet') EsmNxA_Fleet.followUps(p, run);
                p.cursor++; continue;
            }
            // ESM was still finishing the previous step in the background: the step is prepared again by itself (at most 20 times,
            // at least 45 seconds apart), instead of asking the person to retry
            if (st == 'Blocked' && s.auto && waitsForEsm(run) && (s.retries == null || s.retries < MAX_RETRIES)) {
                if (!settled(run.Id)) { s.state = 'waiting'; s.note = 'ESM is finishing the previous step; this one follows by itself.'; save(t.Id, p, 'Running', s.label + ': waiting for ESM to finish the previous step'); return; }
                // the held run is closed quietly (it was not a failure): Activity shows it as held and prepared again
                try { update new ESM_Harness_Run__c(Id = run.Id, Status__c = 'Discarded', Message__c = 'Held while ESM finished the previous step; prepared again automatically'); } catch (Exception e) { System.debug(LoggingLevel.WARN, e.getMessage()); }
                s.retries = (s.retries == null ? 0 : s.retries) + 1; s.runId = null; s.note = null; changed = null; continue;
            }
            // Question, Blocked, Failed, Discarded: the person decides
            s.state = st == null ? 'waiting' : st.toLowerCase(); s.note = run == null ? null : run.Message__c;
            save(t.Id, p, 'Waiting', s.label + ': ' + (run == null ? 'waiting' : EsmHarness.statusWords(st)) + (run?.Message__c == null ? '' : ' (' + run.Message__c + ')'));
            return;
        }
        if (p.mode == 'undo' && p.cursor < 0) { save(t.Id, p, 'Cancelled', 'Undone: everything the plan added was removed'); EsmNx.changed(p.quoteId, t.Id, null, 'undo'); return; }
        if (p.mode == 'apply' && p.cursor >= p.steps.size()) {
            save(t.Id, p, 'Done', doneText(p));
            EsmNx.changed(p.quoteId, t.Id, null, p.kind);
            if (p.kind == 'DocumentPlan') EsmNx_Planning.markCreated(t.Id);
            return;
        }
        save(t.Id, p, null, 'Working: ' + p.steps[Math.max(0, Math.min(p.cursor, p.steps.size() - 1))].label);
    }
    public static final Integer MAX_RETRIES = 20;
    public static Boolean waitsForEsm(ESM_Harness_Run__c run) { return run != null && run.Message__c != null && run.Message__c.containsIgnoreCase('background job'); }
    @TestVisible static Integer SETTLE_SECONDS = 45;
    static Boolean settled(Id runId) {
        List<ESM_Harness_Run__c> rs = [SELECT LastModifiedDate FROM ESM_Harness_Run__c WHERE Id = :runId];
        return rs.isEmpty() || rs[0].LastModifiedDate.addSeconds(SETTLE_SECONDS) <= System.now();
    }
    static String doneText(Process p) {
        Integer applied = 0, ready = 0;
        for (Step s : p.steps) { if (s.state == 'applied') applied++; if (s.state == 'ready') ready++; }
        return applied + ' step' + (applied == 1 ? '' : 's') + ' applied by ESM' + (ready > 0 ? ' · ' + ready + ' prepared change' + (ready == 1 ? '' : 's') + ' waiting for you' : '');
    }
    /** The step that waits on a question, a block or a failure: the person's answers are added to its inputs and it is prepared again. */
    public static Map<String, Object> retryStep(Id taskId, Map<String, Object> answers) {
        EsmNx_Task__c t = [SELECT Id, Status__c, Brief__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        Process p = load(t);
        if (p == null || p.cursor < 0 || p.cursor >= p.steps.size()) throw new EsmNx.NxException('Nothing is waiting in this process.');
        Step s = p.steps[p.cursor];
        Map<String, Object> in2 = s.inputs();
        if (answers != null) in2.putAll(answers);
        s.setInputs(in2); s.runId = null; s.state = 'waiting'; s.note = null;
        save(t.Id, p, 'Running', 'Preparing again: ' + s.label);
        advance(t.Id, null);
        return status(t.Id);
    }
    public static Map<String, Object> undoProcess(Id taskId) {
        EsmNx_Task__c t = [SELECT Id, Status__c, Brief__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        Process p = load(t);
        if (p == null) throw new EsmNx.NxException('Nothing to undo.');
        p.mode = 'undo'; p.cursor = p.steps.size() - 1;
        save(t.Id, p, 'Running', 'Undoing the plan');
        advance(t.Id, null);
        return status(t.Id);
    }
    public static Map<String, Object> status(Id taskId) {
        EsmNx_Task__c t = [SELECT Id, Name, Kind__c, Title__c, Status__c, Progress__c, Progress_Text__c, Quote__c, Quote__r.Name, Brief__c, Error__c, CreatedDate FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
        Process p = load(t);
        List<Object> steps = new List<Object>();
        if (p != null) for (Step s : p.steps) steps.add(new Map<String, Object>{ 'label' => s.label, 'capability' => s.capability, 'state' => s.state, 'runId' => s.runId, 'note' => s.note, 'auto' => s.auto });
        return new Map<String, Object>{ 'taskId' => t.Id, 'name' => t.Name, 'kind' => t.Kind__c, 'title' => t.Title__c, 'status' => t.Status__c, 'progress' => t.Progress__c,
            'progressText' => t.Progress_Text__c, 'quoteId' => t.Quote__c, 'quoteName' => t.Quote__r?.Name, 'steps' => steps, 'mode' => p?.mode, 'error' => t.Error__c };
    }
    /** Continues a process that stalled: called by the screen when it looks, and by the nightly briefing. */
    public static Map<String, Object> resume(Id taskId) {
        try { advance(taskId, null); } catch (Exception e) { System.debug(LoggingLevel.WARN, 'resume: ' + e.getMessage()); }
        return status(taskId);
    }

    /**
     * Changes that do not touch the quote's lines (site groups, line checks, installation planning, contract, signature, checkout, winback and takeover) are not made out of date
     * by price changes elsewhere on the quote, such as distance pricing still running in the background: their quote stamp is not kept.
     */
    public static final Set<String> LINE_FREE = new Set<String>{ 'Enrich_Order', 'Move_Sites_To_Group', 'Split_Site_Group', 'Plan_Site_Installation', 'Send_Desk_Contract', 'Record_Desk_Signature', 'Request_Quote_Approval', 'Decide_Quote_Approval', 'Check_Site_Lines', 'Complete_Desk_Checkout', 'Record_Winback', 'Take_Over_Working_Line' };
    public static void lineFree(List<ESM_Harness_Run__c> runs) {
        for (ESM_Harness_Run__c r : runs) {
            if (r.Status__c != 'Previewed' || !LINE_FREE.contains(r.Capability__c) || String.isBlank(r.Preview__c) || !r.Preview__c.contains('_quoteStamp')) continue;
            try {
                Map<String, Object> pv = (Map<String, Object>) JSON.deserializeUntyped(r.Preview__c);
                Map<String, Object> vars = (Map<String, Object>) pv.get('vars');
                if (vars != null && vars.remove('_quoteStamp') != null) r.Preview__c = JSON.serialize(pv);
            } catch (Exception e) { System.debug(LoggingLevel.WARN, 'lineFree: ' + e.getMessage()); }
        }
    }

    /* ================================================================== run status -> intent status -> next step */
    public static void onRuns(List<ESM_Harness_Run__c> runs, Map<Id, ESM_Harness_Run__c> old) {
        try {
            Map<Id, ESM_Harness_Run__c> moved = new Map<Id, ESM_Harness_Run__c>();
            for (ESM_Harness_Run__c r : runs) if (old == null || old.get(r.Id) == null || old.get(r.Id).Status__c != r.Status__c) moved.put(r.Id, r);
            if (moved.isEmpty()) return;
            List<EsmNx_Write_Intent__c> ws = [SELECT Id, Harness_Run__c, Status__c, Task__c, Task__r.Kind__c, Task__r.Status__c, Quote__c FROM EsmNx_Write_Intent__c WHERE Harness_Run__c IN :moved.keySet()];
            if (ws.isEmpty()) return;
            Map<String, String> statusMap = new Map<String, String>{ 'Previewed' => 'Prepared', 'Applying' => 'Applying', 'Verified' => 'Applied', 'Mismatch' => 'Applied',
                'Undone' => 'Undone', 'Discarded' => 'Discarded', 'Failed' => 'Failed', 'Superseded' => 'Superseded', 'Undoing' => 'Applied' };
            List<EsmNx_Write_Intent__c> ups = new List<EsmNx_Write_Intent__c>();
            Set<Id> processTasks = new Set<Id>();
            for (EsmNx_Write_Intent__c w : ws) {
                ESM_Harness_Run__c r = moved.get(w.Harness_Run__c);
                String s = statusMap.get(r.Status__c);
                if (s != null && s != w.Status__c) ups.add(new EsmNx_Write_Intent__c(Id = w.Id, Status__c = s));
                if (r.Status__c == 'Verified' || r.Status__c == 'Mismatch' || r.Status__c == 'Undone' || r.Status__c == 'Discarded')
                    EsmNx.outcome(w, r.Status__c == 'Verified' ? 'Applied' : r.Status__c, r.Id, new Map<String, Object>{ 'readBack' => EsmNx.left(r.Read_Back__c, 2000) });
                if (r.Status__c == 'Verified' || r.Status__c == 'Undone') EsmNx.changed(w.Quote__c, w.Task__c, w.Id, r.Status__c);
                if (r.Status__c == 'Verified' && r.Capability__c == 'Draft_Discount') EsmNx_DealDesk.onSubmitted(r);
                if (w.Task__c != null && PROCESS_KINDS.contains(w.Task__r.Kind__c) && (w.Task__r.Status__c == 'Running' || w.Task__r.Status__c == 'Waiting')) processTasks.add(w.Task__c);
            }
            if (!ups.isEmpty()) Database.update(ups, false);
            if (depth > 0) return;   // a step this transaction just started: the process that started it carries on
            for (Id tid : processTasks) {
                ESM_Harness_Run__c changedRun = null;
                for (EsmNx_Write_Intent__c w : ws) if (w.Task__c == tid) changedRun = moved.get(w.Harness_Run__c);
                advance(tid, changedRun);
            }
        } catch (Exception e) {
            // the harness run's own transaction must never fail because of the New Experience: the screen's resume picks it up
            System.debug(LoggingLevel.WARN, 'EsmNx onRuns: ' + e.getMessage() + ' ' + e.getStackTraceString());
        }
    }

    static ESM_Harness_Run__c runOf(String runId) {
        List<ESM_Harness_Run__c> rs = [SELECT Id, Status__c, Message__c, Result__c, Read_Back__c, Quote__c, Capability__c, Preview__c FROM ESM_Harness_Run__c WHERE Id = :runId];
        return rs.isEmpty() ? null : rs[0];
    }
    static Boolean capacity() { return Limits.getQueueableJobs() < Limits.getLimitQueueableJobs() && !(System.isQueueable() && Limits.getQueueableJobs() >= 1); }
    public static EsmHarness.Context ctx(String quoteId) {
        EsmHarness.Context c = new EsmHarness.Context(String.isBlank(quoteId) ? null : quoteId, 'IDE', EsmNx.SURFACE);
        return c;
    }
}
