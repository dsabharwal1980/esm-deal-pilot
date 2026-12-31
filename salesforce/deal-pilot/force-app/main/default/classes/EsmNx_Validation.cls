/**
 * Validation Agent (ES-6.6, ES-8.1, ES-8.3): the quote is checked on every change, from ESM's own rules (Order readiness, What needs
 * attention, ESM's final-order preview), and each open item says where it is and how to fix it. Green "ready" when nothing blocks.
 */
public with sharing class EsmNx_Validation {
    public static Map<String, Object> check(String quoteId) {
        List<Object> blocking = new List<Object>(), other = new List<Object>(), done = new List<Object>();
        Map<String, Object> readiness = read(quoteId, 'Order_Readiness'), attention = read(quoteId, 'Needs_Attention');
        for (Object o : EsmNx.listOf(readiness.get('items'))) {
            Map<String, Object> i = (Map<String, Object>) o;
            String label = String.valueOf(i.get('label'));
            Map<String, Object> item = new Map<String, Object>{ 'label' => label, 'detail' => i.get('detail'), 'count' => i.get('count'), 'severity' => i.get('severity'), 'fix' => fixFor(label) };
            if (i.get('ok') == true) done.add(item);
            else if (i.get('severity') == 'Block') blocking.add(item); else other.add(item);
        }
        for (Object o : EsmNx.listOf(attention.get('items'))) {
            Map<String, Object> i = (Map<String, Object>) o;
            other.add(new Map<String, Object>{ 'label' => i.get('title'), 'detail' => EsmNx.listOf(i.get('details')).isEmpty() ? null : EsmNx.listOf(i.get('details'))[0], 'count' => i.get('count'),
                'severity' => i.get('severity'), 'fix' => new Map<String, Object>{ 'ask' => i.get('ask'), 'screen' => i.get('screen'), 'filter' => i.get('filter') } });
        }
        Map<String, Object> preview = new Map<String, Object>();
        try { preview = EsmQuoteSetup.orderPreview(quoteId); } catch (Exception e) { preview.put('error', e.getMessage()); }
        for (Object o : EsmNx.listOf(preview.get('checks'))) {
            Map<String, Object> c = (Map<String, Object>) o;
            if (c.get('ok') != true && c.get('blocking') == true) blocking.add(new Map<String, Object>{ 'label' => c.get('text'), 'severity' => 'Block', 'fix' => new Map<String, Object>{ 'screen' => c.get('fix') } });
        }
        // BT's own rules for this kind of deal (desk sale: contract signed, details, appointment, billing, credit; multi-site: planning,
        // dates and quote approval): the same list that holds the order, so the header, the deal path and the order agree
        try {
            for (Object b : EsmNx_Desk.submitBlockers((Id) quoteId)) {
                String t = String.valueOf(b);
                blocking.add(new Map<String, Object>{ 'label' => t, 'severity' => 'Block', 'fix' => new Map<String, Object>{ 'ask' => 'What is left before this quote can be ordered?' } });
            }
        } catch (Exception e) { System.debug(LoggingLevel.WARN, 'BT rules: ' + e.getMessage()); }
        // mobile lines only: they have no address, so address and access checks do not apply
        Map<String, Object> mc = EsmNx_Subscribers.counts((Id) quoteId);
        if ((Integer) mc.get('sites') == 0 && (Integer) mc.get('subscribers') > 0) {
            blocking = withoutAddressChecks(blocking); other = withoutAddressChecks(other); done = withoutAddressChecks(done);
            done.add(new Map<String, Object>{ 'label' => 'No addresses to check: ' + mc.get('subscribers') + ' mobile lines', 'severity' => 'Info' });
        }
        Boolean ready = blocking.isEmpty() && (readiness.get('ready') == true || preview.get('ready') == true);
        return new Map<String, Object>{ 'ready' => ready, 'blocking' => blocking, 'open' => other, 'done' => done,
            'willCreate' => new Map<String, Object>{ 'master' => 1, 'suborders' => preview.get('suborders'), 'forLocations' => preview.get('forLocations'), 'masterOrderId' => preview.get('masterOrderId') },
            'headline' => ready ? (other.isEmpty() ? 'Ready to order' : 'Ready to order · ' + other.size() + ' thing' + (other.size() == 1 ? '' : 's') + ' worth a look')
                               : blocking.size() + ' thing' + (blocking.size() == 1 ? '' : 's') + ' to finish before ordering' };
    }
    @TestVisible static List<Object> withoutAddressChecks(List<Object> items) {
        List<Object> out = new List<Object>();
        for (Object o : items) { String l = String.valueOf(((Map<String, Object>) o).get('label')).toLowerCase(); if (!(l.contains('access') || l.contains('address') || l.contains('location') || l.contains('serviceab'))) out.add(o); }
        return out;
    }
    static Map<String, Object> read(String quoteId, String cap) {
        try {
            Map<String, Object> r = EsmNx_Coordinator.harness('POST', 'read', new Map<String, Object>{ 'quoteId' => quoteId, 'capability' => cap, 'inputs' => new Map<String, Object>() });
            return EsmNx.mapOf(EsmNx.mapOf(r.get('result')).get('data'));
        } catch (Exception e) { return new Map<String, Object>(); }
    }
    public static Map<String, Object> fixFor(String label) {
        String l = label == null ? '' : label.toLowerCase();
        if (l.contains('access')) return new Map<String, Object>{ 'screen' => 'sites', 'filter' => 'access', 'ask' => 'Which sites have no access check?' };
        if (l.contains('prepared')) return new Map<String, Object>{ 'screen' => 'prepared', 'ask' => 'What is waiting for me on this quote?' };
        if (l.contains('discount')) return new Map<String, Object>{ 'screen' => 'discounts' };
        if (l.contains('rule')) return new Map<String, Object>{ 'ask' => 'What rule messages are on this quote?' };
        if (l.contains('lines')) return new Map<String, Object>{ 'screen' => 'catalogue', 'ask' => 'What can these sites take?' };
        if (l.contains('order')) return new Map<String, Object>{ 'screen' => 'orders' };
        return new Map<String, Object>{ 'ask' => 'What needs attention on this quote?' };
    }
}
