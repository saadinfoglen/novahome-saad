@IsTest
private class WarrantyEligibilityServiceTest {

    // Creates test data ONCE; every test method gets a fresh copy
    @TestSetup
    static void makeData() {
        Date today = Date.today();
        insert new List<Warranty__c>{
            new Warranty__c(Name = 'TST-ACTIVE',  Product_Name__c = 'Test Thermostat',
                Status__c = 'Active',  Start_Date__c = today.addYears(-1), End_Date__c = today.addYears(1)),
            new Warranty__c(Name = 'TST-EXPIRED', Product_Name__c = 'Test Vacuum',
                Status__c = 'Expired', Start_Date__c = today.addYears(-3), End_Date__c = today.addDays(-1)),
            new Warranty__c(Name = 'TST-CLAIMED', Product_Name__c = 'Test Lock',
                Status__c = 'Claimed', Start_Date__c = today.addYears(-1), End_Date__c = today.addYears(1)),
            new Warranty__c(Name = 'TST-NODATE',  Product_Name__c = 'Test Plug',
                Status__c = 'Active',  Start_Date__c = today.addYears(-1), End_Date__c = null),
            new Warranty__c(Name = 'TST-ODD',     Product_Name__c = 'Test Fan',
                Status__c = 'Expired', Start_Date__c = today.addYears(-1), End_Date__c = today.addYears(1))
        };
    }

    // Helper: call the invocable method for one warranty number
    private static WarrantyEligibilityService.Result check(String warrantyNumber) {
        WarrantyEligibilityService.Request req = new WarrantyEligibilityService.Request();
        req.warrantyNumber = warrantyNumber;
        return WarrantyEligibilityService.checkEligibility(
            new List<WarrantyEligibilityService.Request>{ req })[0];
    }

    @IsTest
    static void activeWarrantyIsEligible() {
        Test.startTest();
        WarrantyEligibilityService.Result res = check('TST-ACTIVE');
        Test.stopTest();
        Assert.isTrue(res.isEligible, 'Active, unexpired warranty should be eligible');
        Assert.areEqual('Test Thermostat', res.productName);
        Assert.isTrue(res.reason.startsWith('Warranty is active until'));
    }

    @IsTest
    static void lowercaseNumberStillMatches() {
        Assert.isTrue(check('tst-active').isEligible, 'Lookup should ignore letter case');
    }

    @IsTest
    static void expiredWarrantyIsNotEligible() {
        WarrantyEligibilityService.Result res = check('TST-EXPIRED');
        Assert.isFalse(res.isEligible);
        Assert.isTrue(res.reason.contains('expired'));
    }

    @IsTest
    static void claimedWarrantyIsNotEligible() {
        WarrantyEligibilityService.Result res = check('TST-CLAIMED');
        Assert.isFalse(res.isEligible);
        Assert.areEqual('A claim has already been filed on this warranty.', res.reason);
    }

    @IsTest
    static void missingEndDateIsNotEligible() {
        WarrantyEligibilityService.Result res = check('TST-NODATE');
        Assert.isFalse(res.isEligible);
        Assert.areEqual('This warranty has no end date recorded.', res.reason);
    }

    @IsTest
    static void nonActiveStatusIsNotEligible() {
        WarrantyEligibilityService.Result res = check('TST-ODD');
        Assert.isFalse(res.isEligible);
        Assert.isTrue(res.reason.startsWith('Warranty status is Expired'));
    }

    @IsTest
    static void unknownWarrantyNumber() {
        WarrantyEligibilityService.Result res = check('WAR-9999');
        Assert.isFalse(res.isEligible);
        Assert.areEqual('No warranty found with number WAR-9999.', res.reason);
    }

    @IsTest
    static void blankWarrantyNumber() {
        WarrantyEligibilityService.Result res = check('   ');
        Assert.isFalse(res.isEligible);
        Assert.areEqual('No warranty number was provided.', res.reason);
    }

    @IsTest
    static void bulkRequestsReturnResultsInOrder() {
        List<WarrantyEligibilityService.Request> reqs = new List<WarrantyEligibilityService.Request>();
        for (String num : new List<String>{ 'TST-ACTIVE', 'TST-EXPIRED', null }) {
            WarrantyEligibilityService.Request r = new WarrantyEligibilityService.Request();
            r.warrantyNumber = num;
            reqs.add(r);
        }
        reqs.add(null);

        Test.startTest();
        List<WarrantyEligibilityService.Result> results = WarrantyEligibilityService.checkEligibility(reqs);
        Test.stopTest();

        Assert.areEqual(4, results.size(), 'One result per request');
        Assert.isTrue(results[0].isEligible);
        Assert.isFalse(results[1].isEligible);
        Assert.areEqual('No warranty number was provided.', results[2].reason);
        Assert.areEqual('No warranty number was provided.', results[3].reason);
    }
}