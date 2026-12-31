/**
 * A next step is an action, not a sentence: a registered capability with its inputs. Its words are rendered from the capability's own
 * entry in the registry, so the words and the action are the same thing, for any path, any readiness item and any quote.
 * Asking it unchanged prepares exactly that action (nothing to interpret); edited words go to Coworker. Either way the change is
 * prepared through ESM, applied by the seller, verified, recorded and undoable (a question is answered on the deal page). A capability
 * that is not registered and active gives no action.
 */
public with sharing class EsmNx_NextStep {
    static Map<String, ESM_Harness_Capability__mdt> registry;
    static Map<String, ESM_Harness_Capability__mdt> registry() {
        if (registry == null) {
            registry = new Map<String, ESM_Harness_Capability__mdt>();
            for (ESM_Harness_Capability__mdt c : ESM_Harness_Capability__mdt.getAll().values())
                if (c.Active__c) registry.put(c.DeveloperName, c);
        }
        return registry;
    }
    /** the same guard every surface uses: registered and active, or no action */
    public static Boolean registered(String capability) {
        if (capability == null || !registry().containsKey(capability)) return false;
        try { EsmNx_Registry.require(capability); return true; } catch (Exception e) { return false; }
    }

    /** the step's suggestion as an action: { ask: words from the registry, prepare: { capability, inputs } }; words only when not registered */
    public static Map<String, Object> action(String capability, Map<String, Object> inputs) {
        if (!registered(capability)) return null;
        Map<String, Object> clean = new Map<String, Object>();
        for (String k : inputs.keySet()) if (inputs.get(k) != null && String.valueOf(inputs.get(k)) != '') clean.put(k, inputs.get(k));
        return new Map<String, Object>{ 'ask' => words(capability, clean), 'prepare' => new Map<String, Object>{ 'capability' => capability, 'inputs' => clean, 'kind' => registry().get(capability).Kind__c } };
    }
    /** a suggestion Coworker reads as words (the seller can edit it); no exact action */
    public static Map<String, Object> said(String text) { return text == null ? null : new Map<String, Object>{ 'ask' => text }; }
    /** nothing to suggest because only the seller knows it (an address, what the customer wants): a hint in the empty box */
    public static Map<String, Object> hint(String text) { return new Map<String, Object>{ 'placeholder' => text }; }

    /** the capability's label, then its inputs in the registry's order: "Check distance and price each site: the Warehouse group" */
    @TestVisible static String words(String capability, Map<String, Object> inputs) {
        ESM_Harness_Capability__mdt c = registry().get(capability);
        List<String> parts = new List<String>();
        List<String> order = new List<String>();
        try { for (Object o : (List<Object>) JSON.deserializeUntyped(c.Inputs__c)) order.add(String.valueOf(((Map<String, Object>) o).get('name'))); } catch (Exception e) { }
        for (String k : inputs.keySet()) if (!order.contains(k)) order.add(k);
        for (String k : order) if (inputs.containsKey(k) && !(inputs.get(k) instanceof Map<String, Object>) && !(inputs.get(k) instanceof Boolean)) parts.add(String.valueOf(inputs.get(k)));
        return c.MasterLabel + (parts.isEmpty() ? '' : ': ' + String.join(parts, ' · '));
    }

    /** put a suggestion on a path step (ask, prepare, placeholder) */
    public static Map<String, Object> onStep(Map<String, Object> step, Map<String, Object> suggestion) {
        step.put('ask', suggestion == null ? null : suggestion.get('ask'));
        if (suggestion != null && suggestion.containsKey('prepare')) step.put('prepare', suggestion.get('prepare'));
        if (suggestion != null && suggestion.containsKey('placeholder')) step.put('placeholder', suggestion.get('placeholder'));
        return step;
    }
}
