import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import clientListPage1 from "freshservice/mirage/fixtures/workspaces/client-list1";
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import { isSatisfied } from 'freshservice/Class/business-rule-executor/condition-checker';

module('Unit | Class | business-rule-executor | condition-checker', function(hooks) {
    setupTest(hooks);
    setupMirage(hooks);

    hooks.beforeEach(async function() {
        this.server.loadFixtures('tickets');
        this.server.loadFixtures('users');
        const store = this.owner.lookup('service:store');
        this.ticket = await store.findRecord('ticket', 13);
        this.user = await store.findRecord('user', 22);
        this.server.create('workspace', clientListPage1.workspaces[1]); // PayPal workspace with custom_fields
        this.workspace = this.server.db.workspaces[0];
    });

    test('#1 condition.isSatisfied "ticket form field - urgency" test', function(assert) {
        const condition = {
            "name": "urgency",
            "value": "2",
            "operator": "is",
            "evaluate_on": "ticket"
        };
        let satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { currentUserData: this.user },
                sensitiveBrConditionsState: {}
            }
        );
        assert.notEqual(satisfied, true, "BR form default field condition not satisfied");

        this.ticket.urgency = 2;
        satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                sensitiveBrConditionsState: {}
            }
        );
        assert.equal(satisfied, true, "BR form default field condition satisfied");
    });

    test('#2 condition.isSatisfied "user data - email" test', function(assert) {
        const condition = {
            "name": "email",
            "value": "sample@freshservice.com",
            "operator": "contains",
            "evaluate_on": "current_user"
        };
        this.user.email = "";
        let satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { currentUserData: this.user },
                sensitiveBrConditionsState: {}
            }
        );
        assert.notEqual(satisfied, true, "BR user field condition not satisfied");

        this.user.email = "sample@freshservice.com";
        satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { currentUserData: this.user },
                sensitiveBrConditionsState: {}
            }
        );
        assert.equal(satisfied, true, "BR user field condition satisfied");
    });

    test('#3 condition.isSatisfied "lookup fields" test', function(assert) {
        const lookupCondition = {
            "name": "customFields.lf_custom_lookup_depts",
            "value": "2",
            "operator": "is",
            "evaluate_on": "ticket"
        };
        this.ticket.customFields.lf_custom_lookup_depts = {"id": 2, "value": "Sales"};
        let satisfied = isSatisfied(
            lookupCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                sensitiveBrConditionsState: {}
            }
        );
        assert.equal(satisfied, true, "BR single lookup condition satisfied");

        const multiLookupCondition = {
            "name": "customFields.msf_cus_luk_multi_depts",
            "value": "2",
            "operator": "includes",
            "evaluate_on": "ticket"
        };
        this.ticket.customFields.msf_cus_luk_multi_depts = [{"id": 2, "value": "Sales"}, {"id": 4,"value": "Finance"}];
        satisfied = isSatisfied(
            multiLookupCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                sensitiveBrConditionsState: {}
            }
        );
        assert.equal(satisfied, true, "BR multi lookup condition satisfied");
    });

    test('#4 condition.isSatisfied "system fields" test', function(assert) {
        const condition = {
            "name": "portal",
            "value": "1",
            "operator": "is",
            "evaluate_on": "system"
        };
        this.user['accountData'] = { portal: {id: 1}};
        let satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { currentAccount: this.user },
                sensitiveBrConditionsState: {}
            }
        );
        assert.equal(satisfied, true, "BR system field condition satisfied");
    });

    test('#5 condition.isSatisfied "invalid condition" test', function(assert) {
        let condition = {
            "name": "urgency",
            "value": "2",
            "operator": "invalid_operator",
            "evaluate_on": "ticket"
        };
        let satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                sensitiveBrConditionsState: {}
            }
        );
        assert.notEqual(satisfied, true, "BR invalid_operator condition operator");

        condition = {
            "name": "custom_date",
            "operator": "is_not",
            "field_type": "date",
            "evaluate_on": "current_user"
        };
        satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { currentUserData: {} },
                sensitiveBrConditionsState: {}
            }
        );
        assert.notEqual(satisfied, true, "BR invalid condition");
    });

    test('#6 condition.isSatisfied "current loggedin user private field" test', function(assert) {
        const condition = {
            "name": "cf_salary",
            "value": "50000",
            "operator": "greater_than",
            "evaluate_on": "current_user",
            "satisfied": true
        };
        this.user['accountData'] = { portal: {id: 1}};
        let satisfied = isSatisfied(
            condition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { currentAccount: this.user },
                sensitiveBrConditionsState: {}
            }
        );
        assert.ok(satisfied, "BR logged in user private field condition was satisfied");
    });

    test('#7 condition.isSatisfied "workspace" test', function(assert) {
        // Test workspace email_domain field
        const emailDomainCondition = {
            "name": "email_domain",
            "value": ["newmail.com"],
            "operator": "contains",
            "evaluate_on": "workspace",
            "field_type": "array"
        };
        
        let satisfied = isSatisfied(
            emailDomainCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace email domain condition satisfied");

        // Test workspace email_domain field with non-matching value
        const emailDomainNotMatchCondition = {
            "name": "email_domain",
            "value": ["nonexistent.com"],
            "operator": "contains",
            "evaluate_on": "workspace",
            "field_type": "array"
        };
        
        satisfied = isSatisfied(
            emailDomainNotMatchCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.false(satisfied, "BR workspace email domain condition not satisfied for non-matching value");

        // Test workspace condition with non-existent field
        const nonExistentFieldCondition = {
            "name": "nonexistent_field",
            "value": "",
            "operator": "is_empty",
            "evaluate_on": "workspace",
            "field_type": "text"
        };
        
        satisfied = isSatisfied(
            nonExistentFieldCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace condition with non-existent field satisfied");

        // Test workspace condition with empty field - Field is not empty so condition should not be satisfied
        const emptyConditionNotMatch = {
            "name": "email_domain",
            "value": "",
            "operator": "is_empty",
            "evaluate_on": "workspace",
            "field_type": "text"
        };
        
        satisfied = isSatisfied(
            emptyConditionNotMatch, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.false(satisfied, "BR workspace condition with empty field not satisfied");

        // Test workspace condition with empty field - Field is empty so condition should be satisfied
        const emptyConditionMatch = {
            "name": "email_domain",
            "value": "",
            "operator": "is_empty",
            "evaluate_on": "workspace",
            "field_type": "text"
        };
        
        satisfied = isSatisfied(
            emptyConditionMatch, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: {...this.workspace, metadata: {email_domains: []}} },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace condition with empty field satisfied");
    });

    test('#8 condition.isSatisfied "workspace custom_fields" test', function(assert) {
        // Test checkbox field (check)
        const checkboxCondition = {
            "name": "check",
            "value": "true",
            "operator": "is",
            "evaluate_on": "workspace",
            "field_type": "checkbox"
        };
        
        let satisfied = isSatisfied(
            checkboxCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace checkbox field condition satisfied");

        // Test checkbox field with cf_ prefix
        const checkboxCfCondition = {
            "name": "cf_check",
            "value": "true",
            "operator": "is",
            "evaluate_on": "workspace",
            "field_type": "checkbox"
        };
        
        satisfied = isSatisfied(
            checkboxCfCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace checkbox field with cf_ prefix condition satisfied");

        // Test dropdown field
        const dropdownCondition = {
            "name": "dropdown",
            "value": "332489",
            "operator": "is",
            "evaluate_on": "workspace",
            "field_type": "dropdown"
        };
        
        satisfied = isSatisfied(
            dropdownCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace dropdown field condition satisfied");

        // Test text field
        const textCondition = {
            "name": "text",
            "value": "gdsfgsd",
            "operator": "is",
            "evaluate_on": "workspace",
            "field_type": "text"
        };
        
        satisfied = isSatisfied(
            textCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace text field condition satisfied");

        // Test text field with starts_with operator
        const textStartsWithCondition = {
            "name": "text",
            "value": "gds",
            "operator": "starts_with",
            "evaluate_on": "workspace",
            "field_type": "text"
        };
        
        satisfied = isSatisfied(
            textStartsWithCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace text field starts_with condition satisfied");

        // Test dropdown field with is_not operator
        const dropdownNotCondition = {
            "name": "dropdown",
            "value": "999999",
            "operator": "is_not",
            "evaluate_on": "workspace",
            "field_type": "dropdown"
        };
        
        satisfied = isSatisfied(
            dropdownNotCondition, 0, null, {
                formFields: ticketFormFields,
                modelSchema: this.ticket,
                services: { workspaceData: this.workspace },
                sensitiveBrConditionsState: {}
            }
        );
        assert.true(satisfied, "BR workspace dropdown field is_not condition satisfied");
    });
});