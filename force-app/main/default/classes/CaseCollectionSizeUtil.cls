/*
	* Created By       	: Arif Khan A
	* Created Date     	: 11/10/2025
	* Last Modified By 	: Arif Khan A
	* Last Modified Date: 11/11/2025
	* Description      	: [ABGMSA-466] - Utility class that provides a method to determine the size of one or more string collections.
                   		  Designed to be used as an Invocable Method in Flow - ([CPS] Bulk Close Case) to return the count of seleted records.
*/
public with sharing class CaseCollectionSizeUtil {
    @InvocableMethod(label='Get Collection Size' description='Returns the count of collection records')
    public static List<Integer> getSize(List<List<String>> inputCollections) {
        List<Integer> sizes = new List<Integer>();
        for (List<String> c : inputCollections) {
            sizes.add(c == null ? 0 : c.size());
        }
        return sizes;
    }
}