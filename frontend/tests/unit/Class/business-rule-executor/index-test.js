import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import { customFieldNamePrefix } from 'freshservice/constants/business-rule-executor';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';

const TEST_USER = {
    "first_name": "Support",
    "email": "sample@freshservice.com",
};

module('Unit | Class | business-rule-executor', function(hooks) {
  setupTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function() {
    stubCurrentUser(TEST_USER);
    this.server.loadFixtures('tickets');
    const store = this.owner.lookup('service:store');
    this.ticket = await store.findRecord('ticket', 13);
    this.currentUser = this.owner.lookup("service:current-user");
  });

  hooks.after(function () {
    this.owner.destroy("service:current-user");
  });

  test('#1 brExecutor _processConditions test', function(assert) {
    const services = {
        currentUserData: this.currentUser,
        currentEntity: { ipsum: 'lorem' }
      },
      moduleConfig = {
        module: 'ticket',
        prefix: customFieldNamePrefix['ticket']
      },
      brConfig = { business_rules: [], services};

    this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
    this.brExecutor.formFields = ticketFormFields;
    let condition = {
      "any": [{
        "name": "urgency",
        "value": "2",
        "operator": "is",
        "evaluate_on": "ticket"
      }, {
        "name": "msf_custom_ms_dropdown",
        "value": ["178", "179"],
        "getter": "multi_select_fields",
        "operator": "includes",
        "column_name": "mstf_01",
        "evaluate_on": "ticket"
      }]
    };
    let satisfied = this.brExecutor._processConditions(condition, this.ticket);
    assert.notEqual(satisfied, true, "BR _processConditions of 'any' not satisfied");

    this.ticket.urgency = 2;
    satisfied = this.brExecutor._processConditions(condition, this.ticket);
    assert.equal(satisfied, true, "BR _processConditions of 'any' satisfied");

    condition = {
      "all": [{
        "name": "urgency",
        "value": "2",
        "operator": "is",
        "evaluate_on": "ticket"
      }, {
        "name": "msf_custom_ms_dropdown",
        "value": ["178", "179"],
        "getter": "multi_select_fields",
        "operator": "includes",
        "column_name": "mstf_01",
        "evaluate_on": "ticket"
      }]
    };
    satisfied = this.brExecutor._processConditions(condition, this.ticket);
    assert.notEqual(satisfied, true, "BR _processConditions of 'all' not satisfied");

    condition = {
      "all": [{
        "name": "urgency",
        "value": "2",
        "operator": "is",
        "evaluate_on": "ticket"
      }, {
        "name": "priority",
        "value": "2",
        "operator": "is",
        "evaluate_on": "ticket"
      }]
    };
    satisfied = this.brExecutor._processConditions(condition, this.ticket);
    assert.equal(satisfied, true, "BR _processConditions of 'all' satisfied");

    condition = {
      "all": [{
        "name": "email",
        "value": "sample@freshservice.com",
        "operator": "is",
        "evaluate_on": "current_user"
      }, {
        "name": "first_name",
        "value": "Support",
        "operator": "contains",
        "evaluate_on": "current_user"
      }]
    };
    satisfied = this.brExecutor._processConditions(condition, this.ticket);
    assert.equal(satisfied, true, "BR user data based _processConditions of 'all' satisfied");

    condition = {
      "all": [{
        "name": "ipsum",
        "value": "lorem",
        "operator": "is",
        "evaluate_on": "current_entity"
      }]
    };
    satisfied = this.brExecutor._processConditions(condition, this.ticket);
    assert.equal(satisfied, true, "BR current_entity data based _processConditions of 'all' satisfied");
  });

  test('#2 brExecutor modelSchema changes - test', function(assert) {
    const ticketModuleCustomFieldPrefix = customFieldNamePrefix['ticket'].formSchema;
    const services = {
        currentAccount: { id: 1 }
      },
      moduleConfig = {
        module: 'ticket',
        prefix: customFieldNamePrefix['ticket']
      },
      modelSchema = { status: '3' },
      brConfig = { business_rules: [{
        "id": 1,
        "condition_data": { 
          "any": [{
            "name": "status",
            "value": "3",
            "operator": "is",
            "evaluate_on": "ticket"
          }]
        },
        "action_data":
        {
          "action": [{
            "name": [`${ticketModuleCustomFieldPrefix}cust_text`, `${ticketModuleCustomFieldPrefix}cust_number`, "impact"],
            "property": "hide"
          }, {
            "name": ["agent", "category"],
            "property": "disable"
          }]
        },
        "is_reversible": true,
        "is_validation": false
      }], services};

    this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
    this.brExecutor.formFields = ticketFormFields.map(field => {
      let newField = JSON.parse(JSON.stringify(field));
      if (!field.default_field) newField.name = `${ticketModuleCustomFieldPrefix}${field.name}`;
      return newField;
    });

    this.brExecutor.execute([], modelSchema, 'status');
    this.brExecutor.execute(ticketFormFields, modelSchema, 'status');
    this.brExecutor._originalFieldStates.hidden.push(`${ticketModuleCustomFieldPrefix}cust_number`);
    this.brExecutor.setFieldStates(modelSchema);
    assert.equal(modelSchema.br_hidden_fields.length, 2, "Field states - hidden custom fields has been updated properly");
    assert.equal(modelSchema.br_hidden_fields.includes(`${ticketModuleCustomFieldPrefix}cust_number`), false, "Field states - hidden fields does not includes Original field state");
    assert.notEqual(modelSchema.br_validation_excludes.length, 0, "JWT has been generated");
  });

  test('#3 brExecutor execute Validation Rules', function(assert) {
    let hasException = false;
    const services = {
        flashMessages: {
          danger: (msg) => {
            hasException = msg[0] === 'has error';
          },
          clearMessages: () => {
            hasException = false;
          }
        }
      },
      moduleConfig = {
        module: 'ticket',
        prefix: customFieldNamePrefix['ticket']
      },
      modelSchema = { status: '3' },
      brConfig = { business_rules: [{
        "id": 2,
        "condition_data": {
          "any": [{
            "name": "status",
            "value": "4",
            "operator": "is",
            "evaluate_on": "ticket"
          }]
        },
        "action_data": {
          "action": [{
            "name": ["has error"],
            "property": "message"
          }]
        },
        "is_reversible": true,
        "is_validation": true
      }, {
        "id": 3,
        "condition_data": {
          "all": null
        },
        "action_data": {
          "action": [{
            "name": ["has error"],
            "property": "message"
          }]
        },
        "is_reversible": true,
        "is_validation": true
      }], services};

    this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
    assert.equal(this.brExecutor.executeValidationRules(modelSchema), true, "Form has Business rule alert Exception");
    assert.equal(hasException, true, "Exception message has been notified");

    brConfig.business_rules[1].is_validation = false;
    assert.equal(this.brExecutor.executeValidationRules(modelSchema), false, "Form does not have Business rule alert Exception - Case 1");
    assert.equal(hasException, false, "Exception message has not been notified");

    brConfig.business_rules.splice(0, 1)
    assert.equal(this.brExecutor.executeValidationRules(modelSchema), false, "Form does not have Business rule alert Exception - Case 2");
  });

  test('#4 brExecutor - NonModelSchemaFields Validation tests', function(assert) {
    const services = {},
      moduleConfig = {
        module: 'ticket',
        prefix: customFieldNamePrefix['ticket']
      },
      modelSchema = {},
      brConfig = { business_rules: [], services};

    this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
    this.brExecutor.nonFormSchemaFields.attachment_ids['notAllowed'] = true;
    assert.equal(this.brExecutor.areNonModelSchemaFieldsValid(modelSchema), true, "BR non form schema field.notAllowed validated");
  });
});