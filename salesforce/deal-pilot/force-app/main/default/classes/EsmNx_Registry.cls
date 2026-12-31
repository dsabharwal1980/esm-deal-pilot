/**
 * The capability registry as the New Experience sees it: every ESM capability defined once (ESM_Harness_Capability__mdt) with a
 * versioned, typed contract, filtered to what this person may use on this surface. Agents and screens call capabilities by name;
 * a name that is not here is refused ("never invent a capability").
 */
public with sharing class EsmNx_Registry {
    public static List<Map<String, Object>> contracts(String surface, String kind) {
        Map<String, ESM_Harness_Capability__mdt> extra = new Map<String, ESM_Harness_Capability__mdt>();
        for (ESM_Harness_Capability__mdt r : [SELECT DeveloperName, Contract_Version__c, Surfaces__c, Side_Effects__c, Output_Schema__c, Policy__c, Limit__c, Limit_Metric__c, Checks__c
                                              FROM ESM_Harness_Capability__mdt WHERE Active__c = true]) extra.put(r.DeveloperName, r);
        List<Map<String, Object>> out = new List<Map<String, Object>>();
        for (Map<String, Object> c : EsmHarness.catalog(kind)) {
            String name = String.valueOf(c.get('name'));
            ESM_Harness_Capability__mdt r = extra.get(name);
            if (r != null && String.isNotBlank(r.Surfaces__c) && String.isNotBlank(surface) && !r.Surfaces__c.containsIgnoreCase(surface) && !r.Surfaces__c.containsIgnoreCase('All')) continue;
            Map<String, Object> m = new Map<String, Object>(c);
            m.put('version', r == null || r.Contract_Version__c == null ? 1.0 : r.Contract_Version__c);
            m.put('sideEffects', r == null || String.isBlank(r.Side_Effects__c) ? (c.get('kind') == 'Read' ? 'none' : 'writes through ESM after Apply; undoable') : r.Side_Effects__c);
            m.put('policy', r == null ? null : r.Policy__c);
            m.put('needsPerson', r != null && r.Policy__c == 'Person');
            m.put('limit', r == null || r.Limit__c == null ? null : new Map<String, Object>{ 'max' => r.Limit__c, 'metric' => r.Limit_Metric__c });
            m.put('checks', r == null ? null : r.Checks__c);
            if (r != null && String.isNotBlank(r.Output_Schema__c)) m.put('output', EsmNx.parse(r.Output_Schema__c));
            out.add(m);
        }
        return out;
    }
    /** Refuses any capability that is not registered and active (the determinism guard, ES-10.7). */
    public static EsmHarness.Capability require(String name) {
        if (String.isBlank(name)) throw new EsmNx.NxException('No capability named.');
        EsmHarness.Capability c;
        try { c = EsmHarness.capability(name); } catch (Exception e) { c = null; }
        if (c == null) throw new EsmNx.NxException('"' + name + '" is not a registered capability. Ask what can be done instead.');
        return c;
    }
}
