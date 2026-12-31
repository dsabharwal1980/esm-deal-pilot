QuoteLineItem l = [SELECT vlocity_cmt__AttributeSelectedValues__c FROM QuoteLineItem WHERE QuoteId = '0Q0Ws00000BCrlNKAT' AND Product2.ProductCode = 'BT_DV_STANDARD' LIMIT 1];
System.debug('SEL ' + l.vlocity_cmt__AttributeSelectedValues__c);
Product2 p = [SELECT vlocity_cmt__AttributeMetadata__c, vlocity_cmt__AttributeDefaultValues__c FROM Product2 WHERE ProductCode = 'BT_DV_STANDARD'];
System.debug('META ' + (p.vlocity_cmt__AttributeMetadata__c == null ? 'null' : String.valueOf(p.vlocity_cmt__AttributeMetadata__c.contains('BT_ATTR_PORT_NUMBER'))) + ' DEF ' + p.vlocity_cmt__AttributeDefaultValues__c);
