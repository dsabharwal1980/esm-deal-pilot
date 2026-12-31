/**
 * The Quote Planning Agent's background work: reads a customer document into plan rows, CHUNK rows at a time, so a 5,000-row site list
 * shows progress and partial results instead of a wall of cards. Unstructured text (an RFP, an email) is read by the existing ESM
 * document engine (harness "plan"); structured rows are read by their column headings. Nothing is written to the quote.
 */
public with sharing class EsmNx_PlanJob implements Queueable, Database.AllowsCallouts {
    Id taskId; String quoteId; String customer; String fileName; List<Object> rows; String text; Integer offset;

    public EsmNx_PlanJob(Id taskId, String quoteId, String customer, String fileName, List<Object> rows, String text, Integer offset) {
        this.taskId = taskId; this.quoteId = quoteId; this.customer = customer; this.fileName = fileName; this.rows = rows == null ? new List<Object>() : rows; this.text = text; this.offset = offset;
    }
    public void execute(QueueableContext qc) {
        try { work(); }
        catch (Exception e) { EsmNx.finishTask(taskId, 'Failed', null, 'The document could not be read: ' + e.getMessage()); }
    }

    public void work() {
        List<Map<String, Object>> catalog = EsmNx_Planning.catalog(quoteId);
        if (rows.isEmpty() && String.isNotBlank(text)) { readText(catalog); finish(); return; }
        List<Object> chunk = new List<Object>();
        for (Integer i = offset; i < Math.min(offset + EsmNx_Planning.CHUNK, rows.size()); i++) chunk.add(rows[i]);
        List<EsmNx_Plan_Row__c> out = EsmNx_Planning.readStructured(taskId, quoteId, chunk, offset, catalog);
        insert as user out;
        Integer done = offset + chunk.size();
        if (done < rows.size()) {
            EsmNx.progress(taskId, Math.min(95, (100.0 * done / rows.size()).setScale(0)), 'Analysing… ' + done + ' of ' + rows.size() + ' rows read');
            EsmNx_PlanJob next = new EsmNx_PlanJob(taskId, quoteId, customer, fileName, rows, null, done);
            if (Test.isRunningTest()) next.work(); else System.enqueueJob(next);
            return;
        }
        finish();
    }

    /** An RFP or email: the ESM document engine proposes sites per group and the offers asked for; each becomes a plan row. */
    void readText(List<Map<String, Object>> catalog) {
        Map<String, Object> plan = EsmNx_Coordinator.harness('POST', 'plan', new Map<String, Object>{ 'quoteId' => quoteId == null ? '' : quoteId, 'fileName' => fileName, 'text' => text, 'customer' => customer });
        if (plan.get('error') != null) throw new EsmNx.NxException(String.valueOf(plan.get('error')));
        if (String.isBlank(customer) && plan.get('customer') != null) {
            EsmNx_Task__c t = [SELECT Brief__c FROM EsmNx_Task__c WHERE Id = :taskId WITH USER_MODE];
            Map<String, Object> b = EsmNx.parse(t.Brief__c); Map<String, Object> doc = EsmNx.mapOf(b.get('doc')); doc.put('customer', plan.get('customer')); b.put('doc', doc);
            update as user new EsmNx_Task__c(Id = taskId, Brief__c = JSON.serialize(b));
        }
        Map<String, String> offerByGroup = new Map<String, String>();
        List<EsmNx_Plan_Row__c> out = new List<EsmNx_Plan_Row__c>();
        Integer n = 0;
        for (Object o : EsmNx.listOf(plan.get('steps'))) {
            Map<String, Object> s = EsmNx.mapOf(o), in2 = EsmNx.mapOf(s.get('inputs'));
            if ((s.get('capability') == 'Add_Offer_To_Sites' || s.get('capability') == 'Add_Offer_Each_Site') && in2.get('offer') != null) offerByGroup.put(String.valueOf(in2.get('sites')), String.valueOf(in2.get('offer')));
        }
        for (Object o : EsmNx.listOf(plan.get('steps'))) {
            Map<String, Object> s = EsmNx.mapOf(o), in2 = EsmNx.mapOf(s.get('inputs'));
            if (s.get('capability') != 'Add_Sites') continue;
            String g = EsmNx.str(in2.get('group'));
            for (Object ro : EsmNx.listOf(in2.get('rows'))) {
                Map<String, Object> r = EsmNx.mapOf(ro);
                n++;
                out.add(new EsmNx_Plan_Row__c(Task__c = taskId, Row_No__c = n, Raw__c = EsmNx.left(JSON.serialize(r), 32000), Decision__c = 'Pending',
                    Site_Name__c = EsmNx.str(r.get('site')) != null ? EsmNx.str(r.get('site')) : EsmNx.str(r.get('name')), Street__c = EsmNx.str(r.get('street')), City__c = EsmNx.str(r.get('city')),
                    Postcode__c = EsmNx.str(r.get('postcode')), Group__c = EsmNx.left(g, 120), Requested_Service__c = g == null ? null : offerByGroup.get(g)));
            }
        }
        EsmNx_Planning.matchAll(quoteId, out, catalog);
        // the engine names the sites (or the group) its offer is for: each row gets the offer asked for it; one offer only goes to every row
        Set<String> offers = new Set<String>(offerByGroup.values());
        // the offer named on the site's own line of the document wins over an offer the document asks for in general
        List<String> names = new List<String>();
        for (Map<String, Object> c : catalog) if (c.get('name') != null) names.add(String.valueOf(c.get('name')));
        List<String> lines = text == null ? new List<String>() : text.split('\n');
        for (EsmNx_Plan_Row__c r : out) {
            String own = EsmNx_PlanIssues.offerOnLine(r.Site_Name__c, lines, names);
            if (own != null) { r.Offer__c = own; r.Offer_Confidence__c = 95; r.Requested_Service__c = own; }
        }
        for (EsmNx_Plan_Row__c r : out) {
            if (r.Offer__c != null) continue;
            String hit = r.Group__c != null && offerByGroup.containsKey(r.Group__c) ? offerByGroup.get(r.Group__c) : null;
            if (hit == null && r.Site_Name__c != null) for (String k : offerByGroup.keySet()) if (k != null && k.containsIgnoreCase(r.Site_Name__c)) { hit = offerByGroup.get(k); break; }
            if (hit == null && offers.size() == 1) hit = new List<String>(offers)[0];
            if (hit != null) { r.Offer__c = hit; r.Offer_Confidence__c = 90; if (r.Requested_Service__c == null) r.Requested_Service__c = hit; if (r.Match_Status__c == 'Needs input' && r.Note__c != null && r.Note__c.startsWith('Choose the offer')) { r.Match_Status__c = 'New site'; r.Note__c = 'New site: address complete, ESM checks it on creation'; } }
        }
        insert as user out;
    }

    /** Duplicates inside the document, the summary, and the plan waits for the seller's review. */
    void finish() {
        Map<String, Id> seen = new Map<String, Id>();
        List<EsmNx_Plan_Row__c> dups = new List<EsmNx_Plan_Row__c>();
        for (EsmNx_Plan_Row__c r : [SELECT Id, Site_Name__c, Postcode__c, Street__c FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId WITH USER_MODE ORDER BY Row_No__c LIMIT 10000]) {
            String k = (r.Site_Name__c == null ? '' : r.Site_Name__c.toLowerCase().trim()) + '|' + (r.Postcode__c == null ? '' : r.Postcode__c.toLowerCase().replace(' ', '')) + '|' + (r.Street__c == null ? '' : r.Street__c.toLowerCase().trim());
            if (k == '||') continue;
            if (seen.containsKey(k)) dups.add(new EsmNx_Plan_Row__c(Id = r.Id, Match_Status__c = 'Duplicate', Note__c = 'Listed twice in the document', Decision__c = 'Rejected'));
            else seen.put(k, r.Id);
        }
        if (!dups.isEmpty()) update as user dups;
        // a document that does not look like a site request at all (prose with nothing about connectivity, no service asked for)
        if (String.isNotBlank(text) && rows.isEmpty()) {
            Integer total = [SELECT COUNT() FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId WITH USER_MODE];
            Integer asking = [SELECT COUNT() FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND (Requested_Service__c != null OR Offer__c != null) WITH USER_MODE];
            if (EsmNx_PlanIssues.notSiteRequest(text, total, asking)) EsmNx_PlanIssues.setFlag(taskId, 'notSiteRequest', true);
        }
        // which rows have an issue, what it is, and the suggested fix with its confidence
        Map<String, Integer> issues = EsmNx_PlanIssues.detect(taskId, null);
        Integer fixable = [SELECT COUNT() FROM EsmNx_Plan_Row__c WHERE Task__c = :taskId AND Fix_Confidence__c != null WITH USER_MODE];
        Map<String, Object> s = EsmNx_Planning.summary(taskId);
        String text2 = (EsmNx_PlanIssues.docCheck(taskId) != null ? 'Does not look like a site request · ' : '') + s.get('extracted') + ' rows read · ' + s.get('newSites') + ' ready · ' + s.get('needsInput') + ' with an issue (' + fixable + ' with a suggested fix)' + (Integer.valueOf(String.valueOf(s.get('duplicates'))) > 0 ? ' · ' + s.get('duplicates') + ' duplicates' : '');
        update as user new EsmNx_Task__c(Id = taskId, Status__c = 'Waiting', Progress__c = 100, Progress_Text__c = text2.left(255), Result__c = JSON.serialize(s));
        List<EsmNx_Delegation__c> ds = [SELECT Id FROM EsmNx_Delegation__c WHERE Turn__r.Task__c = :taskId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        if (!ds.isEmpty()) update as user new EsmNx_Delegation__c(Id = ds[0].Id, Status__c = 'Returned', Result__c = JSON.serialize(s));
    }
}
