import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { A } from '@ember/array';
import { setupTranslations } from "freshservice/tests/lib/intl";
import BR_EXECUTOR_DATA from 'freshservice/mirage/fixtures/business-rules-executor';
import ActionProcessor from 'freshservice/Class/business-rule-executor/action-processor';
import { nonFormSchemaFields } from 'freshservice/constants/business-rule-executor';
import { deepCloneNestedObject } from 'freshservice/utils/common';

module('Unit | Class | business-rule-executor | action-processor', function(hooks) {
    setupTest(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function() {
        this.getFormField = (fields, fieldName) => fields.find((f) => f.name === fieldName);
        const moduleFields = { getFormField: (fieldName) => this.getFormField(A(deepCloneNestedObject([...BR_EXECUTOR_DATA.ticketFormFields])), fieldName) };
				const currentAccount = {
					isMultiWorkspaceMode: true,
					incidentEnabledWorkspaces: [],
					majorIncidentEnabledWorkspaces: [],
					temp_features: [],
					hasTempFeature: (feature) => currentAccount.temp_features.includes(feature)
				}
        this.services = { moduleFields,  currentAccount};
    });

    test('#1 processActions test', function(assert) {
        const action = [{
                "name": ["status"],
                "values": [2, 3, 4],
                "property": "populate"
            }, {
                "name": ["source"],
                "values": [3, 4, 5, 6, 7, 8, 9, 10, 12, 13, 15, 16],
                "property": "remove"
            }, {
                "name": ["priority"],
                "property": "disable"
            }, {
                "name": ["priority"],
                "property": "mandate"
            }, {
                "name": ["description", "approval_request", "config_item_ids", "attachment_ids"],
                "property": "hide"
            }, {
                "name": ["category"],
                "values": [{
                    "display_id": 267,
                    "nested_options": [{
                        "display_id": 268,
                        "nested_options": [{
                            "display_id": 269,
                            "nested_options": null
                        }]
                    }]
                }],
                "property": "remove",
                "nested_levels": ["sub_category", "item_category"]
            }, {
                "name": ["department_id"],
                "values": [7, 5],
                "property": "populate"
            },
						{
							"name": ["workspace_id"],
							"values": [7, 5],
							"property": "populate"
					}],
            formSchema = A(deepCloneNestedObject([...BR_EXECUTOR_DATA.ticketFormSchema])),
            module = "ticket",
            services = this.services;

        let trigger = "status";
        const fieldStates = {},
            actionProcessor1 = new ActionProcessor({
                formSchema,
                modelSchema: {},
                module,
                trigger,
                services,
                fieldStates,
								moduleConfig: {
                  isChildTicket: true,
									isParentTypeIncident: true
								},
                nonFormSchemaFields
            });
        const sourceField = this.getFormField(formSchema, "source"),
            departmentField = this.getFormField(formSchema, "department_id"),
            categoryField = this.getFormField(formSchema, "category"),
            statusField = this.getFormField(formSchema, "status");

        assert.notEqual(sourceField.getChoices.length, 2, "Source Field actions - yet to applied");
        assert.notEqual(departmentField.getChoices.length, 2, "department Field actions - yet to applied");
        assert.notEqual(categoryField.fields[0].fields[0].getChoices.length, 4, "category Field actions - yet to applied");

        actionProcessor1.processActions(action);
        actionProcessor1.applyActions();

        assert.notEqual(statusField.getChoices.length, action[0].values.length, "Status Field actions not applied, since the trigger is 'status'");
        assert.equal(sourceField.getChoices.length, 2, "Source Field actions has applied");
        assert.equal(departmentField.getChoices.length, 2, "department Field actions has applied");
        assert.equal(categoryField.fields[0].fields[0].getChoices.length, 5, "category Field actions has applied");

        trigger = "source";
        const actionProcessor2 = new ActionProcessor({
                formSchema,
                modelSchema: {},
                module,
                trigger,
                services,
                fieldStates,
								moduleConfig: {
                  isChildTicket: true,
									isParentTypeMajorIncident: true
								},
                nonFormSchemaFields
            });
        actionProcessor2.processActions(action);
        actionProcessor2.fieldStates['invalid-field'] = {};
        actionProcessor2.applyActions();

        assert.equal(statusField.getChoices.length, action[0].values.length, "Status Field actions has applied, since the trigger is changed now");
    });

    test('#2 processActions - restrict enable rule for archived entities', function(assert) {
        // Arrange
        const action = [{
                "name": ["priority"],
                "property": "enable"
            }],
            formSchema = A(deepCloneNestedObject([...BR_EXECUTOR_DATA.ticketFormSchema])),
            module = "ticket",
            trigger = "status",
            services = this.services,
            archivedEntity = {archived: true},
            priorityField = this.getFormField(formSchema, "priority"),
            fieldStates = {};

        const actionProcessor = new ActionProcessor({
            formSchema,
            modelSchema: archivedEntity,
            module,
            trigger,
            services,
            fieldStates,
            nonFormSchemaFields
        });

        // Act
        actionProcessor.processActions(action);
        actionProcessor.applyActions();

        // Assert
        assert.equal(priorityField.editable, false, "Field not enabled even if enable rule is configured");
    });

	test('#3 process actions - do not filter out workspaces when workspace_id BR exists', async function (assert) {

		const action = [{
			"name": ["workspace_id"],
			"values": [3],
			"property": "remove"
		}],
		formSchema = A(deepCloneNestedObject([...BR_EXECUTOR_DATA.ticketFormSchema])),
		module = "ticket",
		trigger = undefined,
		services = this.services,
		archivedEntity = {archived: true},
		fieldStates = {};
		const actionProcessor = new ActionProcessor({
            formSchema,
            modelSchema: archivedEntity,
            module,
            trigger,
            services,
            fieldStates,
            nonFormSchemaFields
        });

		let workspacesField = this.getFormField(formSchema, "workspace_id");

		assert.equal(workspacesField.getChoices.length, 7, "seven workspaces are available in the field");
		assert.ok(workspacesField.getChoices.find((choice) => choice.id == 3), "workspace with id 3 is available in the field");

		actionProcessor.processActions(action);
        actionProcessor.applyActions();

		workspacesField = this.getFormField(formSchema, "workspace_id");

		assert.equal(workspacesField.getChoices.length, 6, "six workspaces are available in the field");
		assert.notOk(workspacesField.getChoices.find((choice) => choice.id == 3), "workspace with id 3 is not available in the field");
	})
});
