/**
 * One "Start a deal" (ES-2.9): works out whether this is a prospect, an existing customer with installed services, or a renewal
 * (contract or services ending), proposes the right path, and explains the choice. The quote itself is prepared by ESM (Start_Deal).
 */
public with sharing class EsmNx_DealStarter {
    public static Map<String, Object> detect(Map<String, Object> b) {
        String words = EsmNx.str(b.get('customer'));
        String accountId = EsmNx.str(b.get('accountId'));
        List<Account> accs = new List<Account>();
        if (accountId != null) accs = [SELECT Id, Name, Industry, BillingCity FROM Account WHERE Id = :accountId WITH USER_MODE];
        else if (words != null) { String likeStr = '%' + words + '%'; accs = [SELECT Id, Name, Industry, BillingCity FROM Account WHERE Name LIKE :likeStr AND ParentId = null WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 6]; }
        if (accs.isEmpty()) return new Map<String, Object>{ 'situation' => 'prospect', 'title' => words == null ? 'Which customer?' : 'New customer: ' + words,
            'why' => words == null ? 'Say the customer\'s name.' : 'No customer called "' + words + '" yet. Set the customer up first (contacts, billing), then the quote starts from it.',
            'path' => 'new_customer', 'options' => new List<Object>() };
        if (accs.size() > 1 && accountId == null) {
            List<Object> opts = new List<Object>();
            for (Account a : accs) opts.add(new Map<String, Object>{ 'label' => a.Name, 'value' => a.Id, 'detail' => a.BillingCity });
            return new Map<String, Object>{ 'situation' => 'choose', 'title' => 'Which customer do you mean?', 'options' => opts };
        }
        Account a = accs[0];
        Integer assets = [SELECT COUNT() FROM Asset WHERE (AccountId = :a.Id OR Account.ParentId = :a.Id) AND Status != 'Inactive' WITH USER_MODE];
        Date horizon = Date.today().addDays(180);
        Integer ending = [SELECT COUNT() FROM Asset WHERE (AccountId = :a.Id OR Account.ParentId = :a.Id) AND UsageEndDate != null AND UsageEndDate <= :horizon WITH USER_MODE];
        Integer contractsEnding = 0;
        try { contractsEnding = [SELECT COUNT() FROM Contract WHERE AccountId = :a.Id AND EndDate != null AND EndDate <= :horizon AND EndDate >= TODAY WITH USER_MODE]; } catch (Exception e) { }
        List<Object> openQuotes = new List<Object>();
        for (Quote q : [SELECT Id, Name, Status, LastModifiedDate FROM Quote WHERE Opportunity.AccountId = :a.Id AND Status NOT IN ('Accepted', 'Denied', 'Ordered') AND RecordType.DeveloperName != 'WorkingCart' WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 5])
            openQuotes.add(new Map<String, Object>{ 'id' => q.Id, 'name' => q.Name, 'status' => q.Status });
        List<Object> opps = new List<Object>();
        for (Opportunity o : [SELECT Id, Name, StageName, CloseDate FROM Opportunity WHERE AccountId = :a.Id AND IsClosed = false WITH USER_MODE ORDER BY CloseDate LIMIT 5])
            opps.add(new Map<String, Object>{ 'id' => o.Id, 'name' => o.Name, 'stage' => o.StageName });
        String situation, path, title, why;
        if (ending + contractsEnding > 0) { situation = 'renewal'; path = 'renewal';
            title = 'Renewal: ' + a.Name; why = (contractsEnding > 0 ? contractsEnding + ' contract' + (contractsEnding == 1 ? '' : 's') : ending + ' service' + (ending == 1 ? '' : 's')) + ' ending within 6 months. Start from what they have: a new quote with the installed services brought in.'; }
        else if (assets > 0) { situation = 'existing'; path = 'asset_to_quote';
            title = 'Existing customer: ' + a.Name; why = assets + ' services installed. Add to what they have, or change it: start a quote and bring in the installed services you want to change.'; }
        else { situation = 'new_business'; path = 'new_quote';
            title = 'New business: ' + a.Name; why = 'No services installed yet. A new quote on ' + (opps.isEmpty() ? 'a new opportunity' : 'their open opportunity') + '.'; }
        return new Map<String, Object>{ 'situation' => situation, 'path' => path, 'title' => title, 'why' => why, 'accountId' => a.Id, 'customer' => a.Name,
            'assets' => assets, 'ending' => ending + contractsEnding, 'openQuotes' => openQuotes, 'opportunities' => opps,
            'installedBase' => assets > 0 ? EsmNxA_Quote.installedBase(null, null, a.Name) : null };
    }
}
