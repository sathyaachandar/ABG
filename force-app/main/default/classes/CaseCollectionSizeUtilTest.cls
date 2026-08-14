/*
	* Created By       	: Arif Khan A
	* Created Date     	: 11/13/2025
	* Last Modified By 	: Arif Khan A
	* Last Modified Date: 11/13/2025
	* Description      	: Test class for CaseCollectionSizeUtil.
                 		  Verifies that the utility correctly returns the size of multiple string collections,
                    	  including handling of null and empty lists. Ensures 100% code coverage.
*/

@IsTest
private class CaseCollectionSizeUtilTest {

    @IsTest
    static void testGetSize() {
        List<String> list1 = new List<String>{'A', 'B', 'C'};
        List<String> list2 = new List<String>{'X', 'Y'};
        List<String> list3 = new List<String>(); // empty list
        List<String> list4 = null; // null list

        List<List<String>> inputCollections = new List<List<String>>{list1, list2, list3, list4};
        List<Integer> result = CaseCollectionSizeUtil.getSize(inputCollections);

        System.assertEquals(4, result.size(), 'There should be 4 results');
        System.assertEquals(3, result[0], 'First list should have size 3');
        System.assertEquals(2, result[1], 'Second list should have size 2');
        System.assertEquals(0, result[2], 'Empty list should return size 0');
        System.assertEquals(0, result[3], 'Null list should return size 0');
    }

    @IsTest
    static void testEmptyInput() {
        List<List<String>> emptyInput = new List<List<String>>();
        List<Integer> result = CaseCollectionSizeUtil.getSize(emptyInput);

        System.assertEquals(0, result.size(), 'Empty input should return empty result');
    }
}