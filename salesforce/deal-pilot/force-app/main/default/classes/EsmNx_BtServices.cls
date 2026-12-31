/**
 * The BT services ESM Deal Pilot depends on, behind one interface so they can be connected without changing the journeys:
 * line checker (PQS, gold key, working lines), distance service, booking (Openreach, Expert Setup), credit check, switching check,
 * e-signature and customer messages (KCIs). The mode comes from the setting "BT Services Mode" (ESM NX Setting · Default):
 *  - Simulated (default): the behaviour used in this phase, marked "simulated" on screen;
 *  - Live: each call is a JSON POST to the named credential BT_Services (callout:BT_Services/<operation>), as described in the
 *    BT Services Interface Specification. Answers come back in the same shape as the simulation, so nothing else changes.
 * A live call that fails raises a clear error for the seller (no silent fallback to the simulation).
 */
public with sharing class EsmNx_BtServices {
    public interface Provider {
        Map<String, Object> lineCheck(String postcode, String address);
        Map<String, Object> distance(String postcode);
        List<Object> slots(String kind, String fromDate);
        Map<String, Object> credit(String director, String dob, String company);
        Map<String, Object> switching(String provider, String contractEnd, Decimal monthly);
        Map<String, Object> signature(String contractId, String signer, String channel, String sendTo);
        Map<String, Object> message(String reference, String type, String text, String channel);
    }
    public class BtServiceException extends Exception {}

    @TestVisible static Provider instance;
    @TestVisible static String modeOverride;
    public static String mode() {
        if (modeOverride != null) return modeOverride;
        EsmNx_Setting__mdt s = EsmNx_Setting__mdt.getInstance('Default');
        return s == null || String.isBlank(s.BT_Services_Mode__c) ? 'Simulated' : s.BT_Services_Mode__c;
    }
    public static Provider get() {
        if (instance == null) instance = mode() == 'Live' ? (Provider) new Live() : (Provider) new Simulated();
        return instance;
    }
    public static Boolean simulated() { return !(get() instanceof Live); }

    /* ------------------------------------------------------------ simulated (this phase) */
    public class Simulated implements Provider {
        public Map<String, Object> lineCheck(String postcode, String address) { return EsmNx_Desk.simulate(EsmNx_Desk.defaultScenario(postcode)); }
        public Map<String, Object> distance(String postcode) { return EsmNx_Sites.simDistance(postcode); }
        public List<Object> slots(String kind, String fromDate) { return EsmNx_DeskCheckout.simSlots(fromDate); }
        public Map<String, Object> credit(String director, String dob, String company) { return EsmNx_DeskCheckout.decide(director); }
        public Map<String, Object> switching(String provider, String contractEnd, Decimal monthly) { return EsmNxA_Journeys.simSwitching(provider, contractEnd, monthly); }
        public Map<String, Object> signature(String contractId, String signer, String channel, String sendTo) {
            return new Map<String, Object>{ 'status' => 'Sent', 'envelopeId' => 'SIM-' + contractId, 'source' => 'Simulated e-signature' };
        }
        public Map<String, Object> message(String reference, String type, String text, String channel) {
            return new Map<String, Object>{ 'status' => 'Recorded', 'source' => 'Simulated KCI (recorded on the quote)' };
        }
    }

    /* ------------------------------------------------------------ live (BT services through the named credential BT_Services) */
    public class Live implements Provider {
        public Map<String, Object> lineCheck(String postcode, String address) { return call('line-check', new Map<String, Object>{ 'postcode' => postcode, 'address' => address }); }
        public Map<String, Object> distance(String postcode) { return call('distance', new Map<String, Object>{ 'postcode' => postcode }); }
        public List<Object> slots(String kind, String fromDate) { return EsmNx.listOf(call('appointment-slots', new Map<String, Object>{ 'kind' => kind, 'from' => fromDate }).get('slots')); }
        public Map<String, Object> credit(String director, String dob, String company) { return call('credit-check', new Map<String, Object>{ 'director' => director, 'dateOfBirth' => dob, 'company' => company }); }
        public Map<String, Object> switching(String provider, String contractEnd, Decimal monthly) { return call('switching-check', new Map<String, Object>{ 'provider' => provider, 'contractEnd' => contractEnd, 'currentMonthly' => monthly }); }
        public Map<String, Object> signature(String contractId, String signer, String channel, String sendTo) { return call('e-signature', new Map<String, Object>{ 'contractId' => contractId, 'signer' => signer, 'channel' => channel, 'sendTo' => sendTo }); }
        public Map<String, Object> message(String reference, String type, String text, String channel) { return call('customer-message', new Map<String, Object>{ 'reference' => reference, 'type' => type, 'text' => text, 'channel' => channel }); }
    }
    @TestVisible static Map<String, Object> call(String operation, Map<String, Object> body) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:BT_Services/' + operation);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(20000);
        req.setBody(JSON.serialize(body));
        HttpResponse res;
        try { res = new Http().send(req); } catch (Exception e) { throw new BtServiceException('The BT ' + operation + ' service could not be reached: ' + e.getMessage()); }
        if (res.getStatusCode() < 200 || res.getStatusCode() > 299) throw new BtServiceException('The BT ' + operation + ' service answered ' + res.getStatusCode() + ': ' + res.getBody().left(200));
        Object parsed = String.isBlank(res.getBody()) ? new Map<String, Object>() : JSON.deserializeUntyped(res.getBody());
        Map<String, Object> out = parsed instanceof Map<String, Object> ? (Map<String, Object>) parsed : new Map<String, Object>{ 'items' => parsed };
        if (!out.containsKey('source')) out.put('source', 'BT ' + operation + ' service');
        return out;
    }
}
