/**
 * WarrantyEligibilityService
 * Agent action: checks if a NovaHome warranty is eligible for a claim today.
 */
public with sharing class WarrantyEligibilityService {

    // ---------- INPUT: what the agent sends ----------
    public class Request {
        @InvocableVariable(
            label='Warranty Number'
            description='The NovaHome warranty number the customer is asking about, e.g., WAR-0003'
            required=true)
        public String warrantyNumber;
    }

    // ---------- OUTPUT: what we send back to the agent ----------
    public class Result {
        @InvocableVariable(label='Is Eligible'
            description='True if the warranty can be used for a claim today, otherwise false')
        public Boolean isEligible;

        @InvocableVariable(label='Reason'
            description='Short explanation of why the warranty is or is not eligible')
        public String reason;

        @InvocableVariable(label='Product Name'
            description='The product covered by this warranty')
        public String productName;

        @InvocableVariable(label='End Date'
            description='The date the warranty coverage ends')
        public Date endDate;
    }

    // ---------- THE ACTION ----------
    @InvocableMethod(
        label='Check Warranty Eligibility'
        description='Checks whether a NovaHome warranty is eligible for a claim today, based on its status and end date. Use this when a customer asks if their warranty is still valid or whether they can file a warranty claim. Requires the warranty number (e.g., WAR-0003).')
    public static List<Result> checkEligibility(List<Request> requests) {

        // 1. Collect all warranty numbers (bulk-safe: ONE query for all requests)
        Set<String> numbers = new Set<String>();
        for (Request req : requests) {
            if (req != null && String.isNotBlank(req.warrantyNumber)) {
                numbers.add(req.warrantyNumber.trim());
            }
        }

        // 2. Query warranties AS THE RUNNING USER (respects CRUD, FLS, sharing)
        Map<String, Warranty__c> warrantiesByNumber = new Map<String, Warranty__c>();
        for (Warranty__c w : [
            SELECT Name, Product_Name__c, Status__c, End_Date__c
            FROM Warranty__c
            WHERE Name IN :numbers
            WITH USER_MODE
        ]) {
            warrantiesByNumber.put(w.Name.toUpperCase(), w);
        }

        // 3. Evaluate each request, same order as input
        List<Result> results = new List<Result>();
        for (Request req : requests) {
            String num = (req == null) ? null : req.warrantyNumber;
            results.add(evaluate(num, warrantiesByNumber, Date.today()));
        }
        return results;
    }

    // ---------- THE RULES ----------
    @TestVisible
    private static Result evaluate(String warrantyNumber, Map<String, Warranty__c> warrantiesByNumber, Date today) {
        Result res = new Result();
        res.isEligible = false;

        if (String.isBlank(warrantyNumber)) {
            res.reason = 'No warranty number was provided.';
            return res;
        }

        Warranty__c w = warrantiesByNumber.get(warrantyNumber.trim().toUpperCase());
        if (w == null) {
            res.reason = 'No warranty found with number ' + warrantyNumber.trim() + '.';
            return res;
        }

        res.productName = w.Product_Name__c;
        res.endDate = w.End_Date__c;

        if (w.Status__c == 'Claimed') {
            res.reason = 'A claim has already been filed on this warranty.';
        } else if (w.End_Date__c == null) {
            res.reason = 'This warranty has no end date recorded.';
        } else if (w.End_Date__c < today) {
            res.reason = 'This warranty expired on ' + String.valueOf(w.End_Date__c) + '.';
        } else if (w.Status__c == 'Active') {
            res.isEligible = true;
            res.reason = 'Warranty is active until ' + String.valueOf(w.End_Date__c) + '.';
        } else {
            res.reason = 'Warranty status is ' + w.Status__c + ', so it is not eligible.';
        }
        return res;
    }
}