import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render, settled, typeIn, click, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties, set } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { camelize } from '@ember/string';
import TimeUtil from 'freshservice/utils/time-util';
import Service from '@ember/service';
import sinon from 'sinon';

import { deepCloneNestedObject } from 'freshservice/utils/common';

import { TICKET_DETAILS_FIELDS_MAP, TICKET_EXCLUDED_FIELDS } from 'freshservice/constants/tickets/ticket-property';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';
import { AAR_PROP_PANE_NON_FIELD_ATTRS } from 'freshservice/constants/tickets/details-auto-refresh';

import PropertyFormConfig from 'freshservice/tests/pages/components/module-tickets/property-form';
import autoRefresh from 'freshservice/tests/pages/components/app-components/tcpr-common/auto-refresh';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import translatePaths from 'freshservice/utils/translate-path-value';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import BUSINESS_RULES  from 'freshservice/mirage/fixtures/business-rules';
import USERS from 'freshservice/mirage/fixtures/users';
import AgentGroups from 'freshservice/mirage/fixtures/agents_groups'
import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';
import { FIREHYDRANT_SOURCE_ID } from 'freshservice/constants/ticket';
import ticketFormFieldsFixture from 'freshservice/mirage/fixtures/ticket-form-fields';

module('Integration | Component | module-tickets/details/property-form', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('ticketFormFields');

		const mockTicket = await this.store.findRecord('ticket', 22);

		setProperties(this, {
			model: mockTicket,
			moduleConfig: {
				module: 'ticket',
				excludedFields: TICKET_EXCLUDED_FIELDS,
				fieldsMap: TICKET_DETAILS_FIELDS_MAP,
				fieldConfig: translatePaths(TICKET_DETAILS_FIELD_CONFIG, this.intl),
				editable: true,
			}
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
		this.owner.destroy('service:sockets.advanced-auto-refresh');
	});

	async function  renderComponent(hasFSEnabled) {
		this.hasFSEnabled = hasFSEnabled;
		await render(hbs `
			{{!-- template-lint-disable block-indentation --}}
			<UiComponents::AppToaster></UiComponents::AppToaster>
			<div class="tcpr-widgets">
				<AppComponents::TcprCommon::PropertyForm
					@config = {{this.moduleConfig}}
					@model = {{this.model}}
					@page = "ticket"
					@hasFSEnabled = {{this.hasFSEnabled}}/>
			</div>`);
	}

	// 1.
	test('Priority field should contain color tags next to text value in both input field and dropdown options in ticket property form', async function(assert) {
		await renderComponent.bind(this)();

		// Check for color tag in selected value
		assert.ok(PropertyFormConfig.isPriorityVisible, 'Priority field is visible');
		assert.ok(PropertyFormConfig.isPriorityColorTagVisible, 'Color tag is present in priority field value');

		// Check for color tag in dropdown options
		await PropertyFormConfig.clickPriorityDropdown();
		assert.ok(PropertyFormConfig.isPriorityDropdownVisible, 'Priority dropdown options are visible');
		assert.ok(PropertyFormConfig.isPriorityDdOptionColorTagVisible, 'Color tag is visible in priority dropdown options');
	});

	// TC-61811145: Verify that the property form keeps the Firehydrant source choice and disables the source field when the ticket is from Firehydrant source
	test('[test-id: 61811145][FCT] - Property form keeps Firehydrant source choice and disables source field when ticket is from Firehydrant source', async function(assert) {
		// Override ticket form fields to include Firehydrant source choice so formFieldsCallback branch is covered
		const formFieldsWithFirehydrant = deepCloneNestedObject(ticketFormFieldsFixture);
		const sourceField = formFieldsWithFirehydrant.find((f) => f.field_type === 'default_source');
		if (sourceField?.choices) {
			sourceField.choices.push({ id: FIREHYDRANT_SOURCE_ID, value: 'Firehydrant', visible: true });
		}
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: formFieldsWithFirehydrant
		}));

		set(this.model, 'source', FIREHYDRANT_SOURCE_ID);
		sinon.stub(this.model, 'isFirehydrantSource').get(() => true);

		await renderComponent.bind(this)();

		// Form should render; schema was built with options.model.isFirehydrantSource true (new-entity.js)
		// and formFieldsCallback filtered source choices keeping FIREHYDRANT_SOURCE_ID (property-form)
		assert.ok(PropertyFormConfig.isSourceFieldVisible, 'Property form renders for Firehydrant source ticket');
		assert.ok(PropertyFormConfig.isSourceFieldDisabled, 'Source field is disabled for Firehydrant source ticket');
		assert.ok(PropertyFormConfig.isTypeFieldDisabled, 'Type field is disabled for Firehydrant source ticket');
		assert.strictEqual(PropertyFormConfig.sourceFieldText, 'Firehydrant', 'Source field value is Firehydrant');
	});

	test('Property form omits Firehydrant source choice and enables source field when ticket is not from Firehydrant source', async function(assert) {
		// Override ticket form fields to include Firehydrant source choice so formFieldsCallback branch is covered
		const formFieldsWithFirehydrant = deepCloneNestedObject(ticketFormFieldsFixture);
		const sourceField = formFieldsWithFirehydrant.find((f) => f.field_type === 'default_source');
		if (sourceField?.choices) {
			sourceField.choices.push({ id: FIREHYDRANT_SOURCE_ID, value: 'Firehydrant', visible: true });
		}
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: formFieldsWithFirehydrant
		}));

		set(this.model, 'source', FIREHYDRANT_SOURCE_ID);
		sinon.stub(this.model, 'isFirehydrantSource').get(() => false);

		await renderComponent.bind(this)();

		// Form should render; schema was built with options.model.isFirehydrantSource false (new-entity.js)
		// and formFieldsCallback filtered source choices removing FIREHYDRANT_SOURCE_ID (property-form)
		assert.ok(PropertyFormConfig.isSourceFieldVisible, 'Property form renders for non-Firehydrant source ticket');
		assert.notOk(PropertyFormConfig.isSourceFieldDisabled, 'Source field is enabled for non-Firehydrant source ticket');
		assert.notOk(PropertyFormConfig.isTypeFieldDisabled, 'Type field is enabled for non-Firehydrant source ticket');
	});

	// 2.
	test('Should not show confirmation message type changed from INC to SR', async function(assert) {
		await this.store.pushPayload({ 'workspace': workspaceListData.workspaces });
		stubCurrentAccount({
			subscription: {},
		});

		const successFlashMessageSpy = spyFlashMessage('success');

		const model = await this.store.findRecord('ticket', 164);
		const moduleConfig = {
			module: 'ticket',
			excludedFields: TICKET_EXCLUDED_FIELDS,
				fieldsMap: TICKET_DETAILS_FIELDS_MAP,
				fieldConfig: translatePaths(TICKET_DETAILS_FIELD_CONFIG, this.intl),
				editable: true,
		};

		this.set('moduleConfig', moduleConfig);
		this.set('model', model);

		await render(hbs `
				{{!-- template-lint-disable block-indentation --}}
				<AppComponents::TcprCommon::PropertyForm
					@config = {{this.moduleConfig}}
					@model = {{this.model}}
					@page = "ticket" />
		`);

		await FormFields.selectSingle('type', '1');

		assert.equal(PropertyFormConfig.typeFieldText, this.intl.t('fs.modules.Service_request'), 'Type field is set to Service Request');
		await PropertyFormConfig.clickFormSubmit();

		assert.ok(successFlashMessageSpy.calledOnce, 'Success message is shown');
	});

	test('Should open Freddy Suggestion Popover on click of Freddy suggestion banner for TFS v1', async function(assert) {
		let suggestedFields = {
			show_predicted: true,
			toggle_prediction: true,
			fields: {
				impact: '2',
				urgency: '2'
			}
		}

		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);
		await renderComponent.bind(this)(true);
		await PropertyFormConfig.clickFreddySuggestionBanner();
		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 2, 'Freddy Suggested Fields count');
		assert.equal(PropertyFormConfig.freddySuggestedPopOverCardCount, 2, 'Freddy Suggested Popover Cards count');
	});

	test('Should open Freddy Suggestion Popover on click of Freddy suggestion banner for TFS v2', async function(assert) {
		stubCurrentAccount({ temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm', 'mee_tfs_custom_fields'] });
		let suggestedFields = {
			show_predicted: true,
			toggle_prediction: true,
			fields: {
				impact: '2',
				urgency: '2'
			}
		}

		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);
		await renderComponent.bind(this)(true);
		await PropertyFormConfig.clickFreddySuggestionBanner();
		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 2, 'Freddy Suggested Fields count');
		assert.equal(PropertyFormConfig.freddySuggestedPopOverCardCount, 2, 'Freddy Suggested Popover Cards count');
	});

	test('Should open Freddy Suggestion Popover on click of Freddy suggestion banner when custom fields are suggested  for TFS v2', async function(assert) {
		stubCurrentAccount({ temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm', 'mee_tfs_custom_fields'] });
		let suggestedFields = {
			show_predicted: true,
			toggle_prediction: true,
			fields: {
				impact: '2',
				urgency: '2'
			},
			custom_fields: {
				cust_dd_1: "~ Choice 1"
			}
		}

		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);
		await renderComponent.bind(this)(true);
		await PropertyFormConfig.clickFreddySuggestionBanner();
		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 3, 'Freddy Suggested Fields count');
		assert.equal(PropertyFormConfig.freddySuggestedPopOverCardCount, 3, 'Freddy Suggested Popover Cards count');
	});

	test('Should not show Freddy Suggestion banner if field suggestion API gives show predicted flag as false', async function (assert) {
		this.server.get('/api/_/tickets/:id/field-suggestion', { show_predicted: false }, 200);
		await renderComponent.bind(this)(true);
		assert.false(PropertyFormConfig.isFreddySuggestedBannerVisible, 'Freddy Suggestion Banner is not visible');
	});

	test('Should hide the suggested field if the field is hidden due to a business rules with toggle off and on', async function(assert) {
		stubCurrentAccount({ features: ['business_rules'], temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm', 'mee_tfs_custom_fields'] });
		let rule = this.server.create('business-rule', 'forEditForm', {
			workspace_id: 2,
			is_reversible: true,
			is_validation: false,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket' }] },
			action_data: { action: [
				{ name: ['urgency', 'group_id', 'category'], property: 'hide' },
				{ name: ['category'], values: [{display_id: 58, nested_options: [{ display_id: 59, nested_options: null}] }], property: 'remove', nested_levels: ['sub_category', 'item_category'] }
			] }
		});

		let suggestedFields = {
			show_predicted: true,
			toggle_prediction: true,
			fields: {
				impact: '2',
				urgency: '2',
				category: 'Hardware',
				sub_category: 'Computer'
			}
		}

		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);

		this.server.get('/api/_/ws/:id/business_rules', () => ({ business_rules: [rule] }));

		await renderComponent.bind(this)(true);

		assert.ok(PropertyFormConfig.freddySuggestionTitle('4'), 'Freddy Suggested Fields count matched');

		await FormUtils.selectSingle('status', 1);
		assert.ok(PropertyFormConfig.freddySuggestionTitle('1'), 'Freddy Suggested Fields count matched');

		await FormUtils.selectSingle('status', 0);
		assert.ok(PropertyFormConfig.freddySuggestionTitle('4'), 'Freddy Suggested Fields count matched');

		await PropertyFormConfig.toggleFieldSuggestions();
		assert.ok(PropertyFormConfig.freddySuggestionTitle('4'), 'Freddy Suggested Fields count matched after toggle off');
		await PropertyFormConfig.toggleFieldSuggestions();
		assert.ok(PropertyFormConfig.freddySuggestionTitle('4'), 'Freddy Suggested Fields count matched after toggle on');
	});


	test('[Mkp]: Should be able to {disable/enable/hide/show/setValue} on field in Ticket property form fields from marketplace app', async function (assert) {
		await renderComponent.bind(this)();
		let marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		// Agent field specific actions ---

		// 2.1 Disable
		marketplaceAdapter.triggerAction('ticket', 'disable', { field: 'responder_id' });
		await settled();
		assert.equal(PropertyFormConfig.isAgentFieldDisabled, 'true', '[Mkp] Agent field is disabled in the Ticket property form');

		// 2.2 Enable
		marketplaceAdapter.triggerAction('ticket', 'enable', { field: 'responder_id' });
		await settled();
		assert.notOk(PropertyFormConfig.isAgentFieldDisabled, '[Mkp] Agent field is enabled in the Ticket property form');

		// 2.3 Hide
		marketplaceAdapter.triggerAction('ticket', 'hide', { field: 'responder_id' });
		await settled();
		assert.false(PropertyFormConfig.isAgentFieldVisible, '[Mkp] Agent field is hidden in the Ticket property form');

		// 2.4 Show
		marketplaceAdapter.triggerAction('ticket', 'show', { field: 'responder_id' });
		await settled();
		assert.true(PropertyFormConfig.isAgentFieldVisible, '[Mkp] Agent field is made visible in the Ticket property form');

		// 2.5 SetValue
		let responderFieldData = await FormUtils.getDataForField('responderId', true); // =null
		assert.equal(responderFieldData.selected, null, '[Mkp] Agent field value is null, before setValue from mkp');
		const testAgent = { id: 1, name: 'Support Man' };
		marketplaceAdapter.triggerAction('ticket', 'setValue', { field: 'responderId', fieldValue: testAgent.id });
		await settled();
		responderFieldData = await FormUtils.getDataForField('responderId', true);		// =1='Support Man'
		assert.equal(responderFieldData.selected, testAgent.name,
			'[Mkp] Agent field value is set properly in the Ticket property form');

		this.owner.destroy('service:marketplaceAdapter');
	});


	function generateExpectedDefaultPayloadForAutoRefresh(notification) {
		let modelChanges = fetchModelChanges(notification);
		let expectedPropValues = {}

		for (let field in modelChanges) {
			expectedPropValues[camelize(field)] = modelChanges[field][1];
		}

		return expectedPropValues;
	}

	function generateExpectedCustomPayloadForAutoRefresh(notification) {
		let customFieldChanges = fetchModelChanges(notification).custom_fields;
		let expectedPropValues = {}

		for (let field of customFieldChanges) {
			expectedPropValues[field.name] = field.value[1];

			// date fields
			if(field.id === 39 || field.id === 40) {
				let dateValue = TimeUtil.formatDate(expectedPropValues[field.name], this.dateTimeFormats.getFormat['dateWithoutDayFormatted'], this.moment);
				let timeValue = TimeUtil.formatDate(expectedPropValues[field.name], 'hh:mm A', this.moment);

				expectedPropValues[field.name] = field.id === 40
					? [dateValue, timeValue] // date time
					: dateValue; // date only
			}
		}

		return expectedPropValues;
	}

	function fetchModelChanges(notification) {
		let msg = JSON.parse(notification.msg);
		let payload = JSON.parse(msg.payload);

		return JSON.parse(JSON.parse(payload.extra).model_changes);
	}

	function fetchNotificationActor(notification) {
		let msg = JSON.parse(notification.msg);
		let payload = JSON.parse(msg.payload);

		return payload.actor;
	}

	test('[AAR]: auto refresh notifications on ticket default properties should get reflected on property form', async function(assert) {

		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		// forming this attribute for ease of assertion
		let expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);
		let expectedActorValue = fetchNotificationActor(NOTIFICATIONS.ticket_default_props_user_update);

		// method to ensure that non field attr in ticket model and data received through RTS are in sync
		let compareRtsDataToModel = () => {
			let modelSyncedWithRTS = true;

			for (let field of AAR_PROP_PANE_NON_FIELD_ATTRS) {
				let camelizedField = camelize(field);

				let isCurrentFieldInSync = ['dueBy', 'frDueBy'].includes(camelizedField)
				 ? new Date (this.model[camelizedField]).toString() === new Date(expectedPropValues[camelizedField]).toString()
				 : this.model[camelizedField] === expectedPropValues[camelizedField];

				modelSyncedWithRTS = modelSyncedWithRTS && isCurrentFieldInSync;
			}

			return modelSyncedWithRTS;
		}

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: [], temp_features: ['workload_management'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled(); // wait added as few props getting updated in next run


		let priorityField = await FormUtils.getDataForField('priority', true, null, true);
		let statusField = await FormUtils.getDataForField('status', true);
		let sourceField = await FormUtils.getDataForField('source', true);
		let urgencyField = await FormUtils.getDataForField('urgency', true);
		let impactField = await FormUtils.getDataForField('impact', true);
		let groupField = await FormUtils.getDataForField('groupId', true, null, true);
		let agentField = await FormUtils.getDataForField('responderId', true);
		let departmentField = await FormUtils.getDataForField('departmentId', true);
		let categoryField = await FormUtils.getDataForField('category', true, null, true);
		let subCategoryField = await FormUtils.getDataForField('subCategory', true);
		let itemCategoryField = await FormUtils.getDataForField('itemCategory', true, null, true);

		assert.equal(priorityField.selected, expectedPropValues.priorityName, 'Priority value synced in properties form')
		assert.equal(statusField.selected, expectedPropValues.statusName, 'Status value synced in properties form')
		assert.equal(sourceField.selected, expectedPropValues.sourceName, 'Source value synced in properties form')
		assert.equal(urgencyField.selected, expectedPropValues.urgencyName, 'Urgency value synced in properties form')
		assert.equal(impactField.selected, expectedPropValues.impactName, 'Impact value synced in properties form')
		assert.equal(groupField.selected, expectedPropValues.groupName, 'Group value synced in properties form')
		assert.equal(agentField.selected, expectedPropValues.responderName, 'Agent value synced in properties form')
		assert.equal(departmentField.selected, expectedPropValues.departmentName, 'Department value synced in properties form')
		assert.equal(categoryField.selected, expectedPropValues.category, 'Category value synced in properties form');
		assert.equal(subCategoryField.selected, expectedPropValues.subCategory, 'Sub Category value synced in properties form');
		assert.equal(itemCategoryField.selected, expectedPropValues.itemCategory, 'Item Category value synced in properties form');
		assert.ok(compareRtsDataToModel(), 'All non field attrs in model in sync with RTS data');

		const expectedTooltip = this.intl.t('fs.tcpr_common.details.auto_refresh.field_tooltip', { user: expectedActorValue });
		assert.equal(priorityField.tooltip, expectedTooltip, 'Tooltip shown for Priority');
		assert.equal(groupField.tooltip, expectedTooltip, 'Tooltip shown for Group');
		assert.equal(categoryField.tooltip, expectedTooltip, 'Tooltip shown for Category');
		assert.equal(itemCategoryField.tooltip, expectedTooltip, 'Tooltip shown for Item Category');
	});

	test('[AAR]: auto refresh notifications on ticket custom properties should get reflected on property form', async function(assert) {

		let ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');
		let advancedAutoRefreshService = this.owner.lookup('service:sockets.advanced-auto-refresh');
		let dbData = this.server.db.tickets.find(22);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

		let expectedCustomFieldValues = generateExpectedCustomPayloadForAutoRefresh.bind(this)(NOTIFICATIONS.ticket_custom_props_user_update);
		let expectedActorValue = fetchNotificationActor(NOTIFICATIONS.ticket_custom_props_user_update);

		await renderComponent.bind(this)();


		// modifying data in DB post rendering the component to mimic textual field sync through AAR
		dbData.custom_fields.cust_text = 'Lorem ipsum dolor sit amet';
		dbData.custom_fields.cust_para = 'Lorem ipsum dolor sit amet, consectetur adipiscing elit';

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_custom_props_user_update);
		await settled(); // wait added as few props getting updated in next run

		let customText = PropertyFormConfig.customTextFieldValue;
		let customPara = PropertyFormConfig.customParaFieldValue;
		let customCB = PropertyFormConfig.customCheckboxFieldValue;
		let customNum = PropertyFormConfig.customNumberFieldValue;
		let customDecimal = PropertyFormConfig.customDecimalFieldValue;
		let customDD1 = await FormUtils.getDataForField('customFields.cust_dd_1', true, null, true);
		let customDD2 = await FormUtils.getDataForField('customFields.cust_sec_parent_dd_2', true, null, true);
		let customDateTime = await FormUtils.getDataForField('customFields.cust_date_time', false, null, true);
		let customDateOnly = await FormUtils.getDataForField('customFields.cust_date_only', false, null, true);
		let customDepL1 = await FormUtils.getDataForField('customFields.cust_dep_l1', true, null, true);
		let customDepL2 = await FormUtils.getDataForField('customFields.cust_dep_l2', true, null, true);
		let customDepL3 = await FormUtils.getDataForField('customFields.cust_dep_l3', true, null, true);
		let customLocationLookup = await FormUtils.getDataForField('customFields.lf_location_lookup', true, null, true);
		let customMultiLookup = await FormUtils.getDataForField('customFields.msf_lf_department_custom_multi_lookup', true, null, true);

		assert.equal(customText, dbData.custom_fields.cust_text, 'custom text field synced in properties form from DB')
		assert.equal(customPara, dbData.custom_fields.cust_para, 'custom para field synced in properties form from DB');
		assert.equal(customCB, 'on', 'custom check box field synced in properties form');
		assert.equal(customNum, expectedCustomFieldValues['CUST NUMBER'], 'custom number field synced in properties form');
		assert.equal(customDecimal, expectedCustomFieldValues['CUST DECIMAL'], 'custom decimal field synced in properties form');
		assert.equal(customDD1.selected, expectedCustomFieldValues['CUST DD 1'], 'custom dropdown field synced in properties form');
		assert.equal(customDD2.selected, null, 'custom dropdown emptied through RTS in properties form');
		assert.deepEqual(customDateTime.selected, expectedCustomFieldValues['CUST DATE TIME'], 'custom date time field synced in properties form');
		assert.equal(customDateOnly.selected, expectedCustomFieldValues['CUST DATE ONLY'], 'custom date only field synced in properties form');
		assert.equal(customDepL1.selected, expectedCustomFieldValues['CUST DEP L1'], 'custom dep L1 field synced in properties form');
		assert.equal(customDepL2.selected, expectedCustomFieldValues['CUST DEP L2'], 'custom dep L2 field synced in properties form');
		assert.equal(customDepL3.selected, expectedCustomFieldValues['CUST DEP L3'], 'custom dep L3 field synced in properties form');
		assert.equal(customLocationLookup.selected, expectedCustomFieldValues['location lookup field'], 'custom lookup field synced in properties form');
		assert.deepEqual(customMultiLookup.selected, expectedCustomFieldValues['department custom multi lookup'], 'custom multi lookup field synced in properties form');

		const expectedTooltip = this.intl.t('fs.tcpr_common.details.auto_refresh.field_tooltip', { user: expectedActorValue });
		assert.equal(customDD1.tooltip, expectedTooltip, 'Tooltip shown for custom dropdown');
		assert.equal(customDateTime.tooltip, expectedTooltip, 'Tooltip shown for custom date time');
		assert.equal(customDepL1.tooltip, expectedTooltip, 'Tooltip shown for custom dep L1');
		assert.equal(customDepL2.tooltip, expectedTooltip, 'Tooltip shown for custom dep L2');
		assert.equal(customDepL3.tooltip, expectedTooltip, 'Tooltip shown for custom dep L3');
		assert.equal(customLocationLookup.tooltip, expectedTooltip, 'Tooltip shown for custom lookup');
		assert.equal(customMultiLookup.tooltip, expectedTooltip, 'Tooltip shown for custom multi lookup');

		// just to enable the submit button
		await FormFields.selectSingleByText('customFields.cust_sec_parent_dd', 'Second Choice');
		await PropertyFormConfig.fillCustomSec2TextField('test');

		await PropertyFormConfig.clickFormSubmit();

		assert.deepEqual(advancedAutoRefreshService.fieldsUpdated, {}, 'fieldsUpdated is reset as expected');

		customDD1 = await FormUtils.getDataForField('customFields.cust_dd_1', false, null, true);
		assert.equal(customDD1.tooltip, '','Tooltip not shown after submit');
	});

	test('[AAR]: auto refresh tooltip should not be shown after updating the field', async function (assert) {

		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		let expectedActorValue = fetchNotificationActor(NOTIFICATIONS.ticket_default_props_user_update);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: [], temp_features: ['workload_management'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled();

		let priorityField = await FormUtils.getDataForField('priority', false, null, true);
		let statusField = await FormUtils.getDataForField('status', false, null, true);

		const expectedTooltip = this.intl.t('fs.tcpr_common.details.auto_refresh.field_tooltip', { user: expectedActorValue });
		assert.equal(priorityField.tooltip, expectedTooltip, 'Tooltip shown for Priority');
		assert.equal(statusField.tooltip, expectedTooltip, 'Tooltip shown for Status');

		await FormFields.selectSingleByText('priority', 'Medium');

		priorityField = await FormUtils.getDataForField('priority', false, null, true);
		statusField = await FormUtils.getDataForField('status', false, null, true);
		assert.equal(priorityField.tooltip, '', 'Tooltip is not shown for updated field Priority');
		assert.equal(statusField.tooltip, expectedTooltip, 'Tooltip is still shown for Status');
	});

	test('[AAR]: Mandatory on close validations should get reflected on close through auto refresh', async function(assert) {

		let customNumericField, statusField;
		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		let customNumericFieldConfig = this.server.db.ticketFormFields.find('37');
		let customNumericFieldName = `customFields.${customNumericFieldConfig.name}`;
		// forming this attribute for ease of assertion
		let expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets', 'manage_problems', 'manage_changes'] } });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();

		customNumericField = await FormUtils.getDataForField(customNumericFieldName, true, null, true);
		assert.notOk(customNumericField.properties.required, 'The number field is not mandatory on open status');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled(); // wait added as few props getting updated in next run

		statusField = await FormUtils.getDataForField('status', true);
		customNumericField = await FormUtils.getDataForField(customNumericFieldName, true, null, true);

		assert.equal(statusField.selected, expectedPropValues.statusName, 'Status is closed')
		assert.ok(customNumericField.properties.required, 'The number field is mandatory on close status');
	});

	test('[AAR]: Business rules should get applied through advanced auto refresh', async function(assert) {

		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		let typeField, categoryField, sourceField, groupFieldInitial, groupFieldFinal, groupIdsRemoved, groupsRemoved;

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: ['business_rules'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)

		this.server.get('/api/_/ws/:id/business_rules', () => {
			let businessRules = deepCloneNestedObject(BUSINESS_RULES);
			// Modifying condition to listen for closed tickets
			businessRules[0].condition_data.all[0].value = '5';
			return { business_rules: businessRules, user: USERS[0]};
		});

		await renderComponent.bind(this)();

		groupFieldInitial = await FormUtils.getDataForField('groupId', true);

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled(); // wait added as few props getting updated in next run

		typeField = await FormUtils.getDataForField('type', true);
		categoryField = await FormUtils.getDataForField('category', true);
		sourceField = await FormUtils.getDataForField('source', true);
		groupFieldFinal = await FormUtils.getDataForField('groupId', true);
		groupIdsRemoved = BUSINESS_RULES[0].action_data.action.find( rule => rule.name[0] === 'group_id' && rule.property === 'remove').values;
		groupsRemoved = AgentGroups.groups.filter(group => groupIdsRemoved.includes(group.id)).map(group => group.name);

		assert.notOk(typeField.properties.editable, 'ticket type is disabled');
		assert.ok(categoryField.properties.required, 'category is mandated');
		assert.ok(sourceField.properties.hidden, 'source is hidden');
		assert.deepEqual(groupFieldInitial.options.filter( option => !groupFieldFinal.options.includes(option) ), groupsRemoved, 'group options removed');
	});

	test('[AAR]: Business rules should get applied through advanced auto refresh - after applying conflict', async function (assert) {
		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		let typeField, categoryField, sourceField, groupFieldInitial, groupFieldFinal, groupIdsRemoved, groupsRemoved;

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: ['business_rules'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)

		this.server.get('/api/_/ws/:id/business_rules', () => {
			let businessRules = deepCloneNestedObject(BUSINESS_RULES);
			// Modifying condition to listen for source field update
			businessRules[0].condition_data.all[0].name = 'source';
			businessRules[0].condition_data.all[0].value = '4';
			return { business_rules: businessRules, user: USERS[0] };
		});

		await renderComponent.bind(this)();
		await FormUtils.selectSingle('source', 6);

		groupFieldInitial = await FormUtils.getDataForField('groupId', true);

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_single_props_user_update);
		await settled(); // wait added as few props getting updated in next run

		await FormUtils.applyFieldIncomingChange('source');

		typeField = await FormUtils.getDataForField('type', true);
		categoryField = await FormUtils.getDataForField('category', true);
		sourceField = await FormUtils.getDataForField('source', true);
		groupFieldFinal = await FormUtils.getDataForField('groupId', true);
		groupIdsRemoved = BUSINESS_RULES[0].action_data.action.find(rule => rule.name[0] === 'group_id' && rule.property === 'remove').values;
		groupsRemoved = AgentGroups.groups.filter(group => groupIdsRemoved.includes(group.id)).map(group => group.name);

		assert.notOk(typeField.properties.editable, 'ticket type is disabled');
		assert.ok(categoryField.properties.required, 'category is mandated');
		assert.ok(sourceField.properties.hidden, 'source is hidden');
		assert.deepEqual(groupFieldInitial.options.filter(option => !groupFieldFinal.options.includes(option)), groupsRemoved, 'group options removed');
	});

	test('[AAR]: We should throw flash message and terminate AAR when ticket type changes', async function(assert) {
		const ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		const warningFlashMessageSpy = spyFlashMessage('warning');
		const expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);
		const routeRefreshSpy = sinon.spy();

		class MockTicketShowRoute extends Service {
			refresh() {
				routeRefreshSpy();
			}
		}

		this.owner.register('route:tickets.show', MockTicketShowRoute);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_type_change);
		await settled(); // wait added as few props getting updated in next run
		assert.ok(warningFlashMessageSpy.calledOnce, 'toaster message shown');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		const priorityField = await FormUtils.getDataForField('priority', true);
		assert.notEqual(priorityField.selected, expectedPropValues.priorityName, 'Priority value not synced in properties form');

		await autoRefresh.refreshPageThroughAAR();
		assert.ok(routeRefreshSpy.calledOnce, 'Route refreshed');
	});

	test('[AAR]: We should throw flash message when ticket ws changes', async function(assert) {
		const ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		const warningFlashMessageSpy = spyFlashMessage('warning');

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_ws_change);
		await settled(); // wait added as few props getting updated in next run
		assert.ok(warningFlashMessageSpy.calledOnce, 'toaster message shown');
	});

	test('[AAR]: auto refresh notifications on ticket default properties should show conflict for draft change', async function (assert) {
		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		let expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);
		let expectedActorValue = fetchNotificationActor(NOTIFICATIONS.ticket_default_props_user_update);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: [], temp_features: ['workload_management'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();

		await FormUtils.selectSingle('status', 1);
		await FormUtils.selectSingleByText('priority', 'Low');
		await FormUtils.selectSingleByText('responderId', 'Thomas');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled();

		let priorityField = await FormUtils.getDataForField('priority', true, null, true);
		let priorityFieldConflict = FormUtils.getFieldConflictMessage('priority');
		let agentFieldConflict = FormUtils.getFieldConflictMessage('responderId');

		assert.notEqual(priorityField.selected, expectedPropValues.priorityName, 'Priority value not synced in properties form');
		assert.equal(priorityFieldConflict,
			`${this.intl.t('fs.tcpr_common.details.auto_refresh.conflict_message', { user: expectedActorValue, from: 'Medium', to: 'High' })} ${this.intl.t('fs.common.apply')}`,
			'Conflict shown for Priority');
		assert.equal(agentFieldConflict,
			`${this.intl.t('fs.tcpr_common.details.auto_refresh.conflict_message', { user: expectedActorValue, from: this.intl.t('fs.common.none'), to: 'Agent Three' })} ${this.intl.t('fs.common.apply')}`,
			'Conflict shown for Agent');
		assert.equal(priorityField.tooltip, '', 'Tooltip not shown for Priority');

		await FormUtils.applyFieldIncomingChange('priority');
		await FormUtils.applyFieldIncomingChange('status');
		await FormUtils.applyFieldIncomingChange('responderId');

		priorityField = await FormUtils.getDataForField('priority', true, null, true);
		let agentField = await FormUtils.getDataForField('responderId', true, null, true);
		let statusField = await FormUtils.getDataForField('status', true, null, true);

		assert.equal(priorityField.selected, expectedPropValues.priorityName, 'Priority value synced in properties form after Apply');
		assert.equal(statusField.selected, expectedPropValues.statusName, 'Status value synced in properties form after Apply');
		assert.equal(agentField.selected, expectedPropValues.responderName, 'Responder value synced in properties form after Apply');
	});

	test('[AAR]: auto refresh notifications on ticket default properties should show conflict for parent field for draft change in dependent child', async function (assert) {
		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		let expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);
		let expectedActorValue = fetchNotificationActor(NOTIFICATIONS.ticket_default_props_user_update);
		let expectedConflictMessage = `${this.intl.t('fs.tcpr_common.details.auto_refresh.field_tooltip', { user: expectedActorValue })} ${this.intl.t('fs.common.apply')}`;

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: [], temp_features: ['workload_management'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();
		// For dependent fields, after AAR, value is fetched from DB by API request, so updating DB value with AAR value to mimic the flow
		this.server.db.tickets.update('22', {
			category: expectedPropValues.category,
			sub_category: expectedPropValues.subCategory,
			item_category: expectedPropValues.itemCategory
		});

		await FormUtils.selectSingleByText('category', 'Hardware');
		await FormUtils.selectSingleByText('subCategory', 'Peripherals');
		await FormUtils.selectSingleByText('itemCategory', 'Switch');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled();

		let subCategoryField = await FormUtils.getDataForField('subCategory', true);
		let itemCategoryField = await FormUtils.getDataForField('itemCategory', true, null, true);
		let categoryConflict = FormUtils.getFieldConflictMessage('category', true);
		let subCategoryConflict = FormUtils.getFieldConflictMessage('subCategory', true);
		let itemCategoryConflict = FormUtils.getFieldConflictMessage('itemCategory', true);

		assert.notEqual(subCategoryField.selected, expectedPropValues.subCategory, 'Sub Category value not synced in properties form');
		assert.notEqual(itemCategoryField.selected, expectedPropValues.itemCategory, 'Item Category value not synced in properties form');
		assert.equal(categoryConflict, expectedConflictMessage, 'Conflict message shown for Category');
		assert.equal(subCategoryConflict, '', 'Conflict not shown for Sub Category');
		assert.equal(itemCategoryConflict, '', 'Conflict not shown for Sub Category');

		// Applying for parent
		await FormUtils.applyFieldIncomingChange('category', true);

		subCategoryField = await FormUtils.getDataForField('subCategory', true);
		itemCategoryField = await FormUtils.getDataForField('itemCategory', true, null, true);
		categoryConflict = FormUtils.getFieldConflictMessage('category', true);

		assert.equal(subCategoryField.selected, expectedPropValues.subCategory, 'Sub Category value synced in properties form');
		assert.equal(itemCategoryField.selected, expectedPropValues.itemCategory, 'Item Category value synced in properties form');
		assert.equal(categoryConflict, '', 'Conflict message no longer shown for Category');
	});

	test('[AAR]: auto refresh notifications on ticket custom properties should show conflict for draft change', async function (assert) {
		let ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');
		let dbData = this.server.db.tickets.find(22);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] }, preferences: { shortcuts_enabled: false } });
		ticketAutoRefreshService.channels(this.model.displayId);

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

		let expectedCustomFieldValues = generateExpectedCustomPayloadForAutoRefresh.bind(this)(NOTIFICATIONS.ticket_custom_props_user_update);
		let expectedActorValue = fetchNotificationActor(NOTIFICATIONS.ticket_custom_props_user_update);
		let expectedDateTimeToValue = TimeUtil.formatDate(expectedCustomFieldValues['CUST DATE TIME'].join(), this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'], this.moment);

		await renderComponent.bind(this)();

		await FormUtils.selectSingleByText('customFields.cust_dd_1', '~ Choice 1');
		await FormUtils.clickCheckbox('customFields.cust_cb');
		await FormUtils.autocompleteSelectMultipleByText('customFields.lf_location_lookup', 'China', 'China');
		await FormFields.calendarSelectSingleDate('customFields.cust_date_time', this.moment.moment().format("YYYY-MM-DD"));
		await FormFields.calendarSelectSingleDate('customFields.cust_date_only', this.moment.moment().format("YYYY-MM-DD"));
		await typeIn('[data-test-field-name="customFields.cust_para"] textarea', 'Custom value');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_custom_props_user_update);
		await settled();

		// Dropdown
		let customDD1 = await FormUtils.getDataForField('customFields.cust_dd_1', true, null, true);
		let customDD1Conflict = FormUtils.getFieldConflictMessage('customFields.cust_dd_1');
		// Checkbox
		let customCBConflict = FormUtils.getFieldConflictMessage('customFields.cust_cb');
		// Location lookup
		let customLocationLookup = await FormUtils.getDataForField('customFields.lf_location_lookup', true, null, true);
		let customLocationConflict = FormUtils.getFieldConflictMessage('customFields.lf_location_lookup');
		// Date
		let customDateTime = await FormUtils.getDataForField('customFields.cust_date_time', false, null, true);
		let customDateTimeConflict = FormUtils.getFieldConflictMessage('customFields.cust_date_time');
		let customDateOnlyConflict = FormUtils.getFieldConflictMessage('customFields.cust_date_only');

		assert.notEqual(customDD1.selected, expectedCustomFieldValues['CUST DD 1'], 'Custom Dropdown value not synced in properties form');
		assert.equal(customDD1Conflict,
			`${this.intl.t('fs.tcpr_common.details.auto_refresh.conflict_message', { user: expectedActorValue, from: 'none', to: 'First Choice' })} ${this.intl.t('fs.common.apply')}`,
			'Conflict shown for Custom Dropdown');
		assert.equal(customDD1.tooltip, '', 'Tooltip not shown for Custom Dropdown');
		assert.equal(customCBConflict, '', 'Conflict not shown for checkbox (same value)');
		assert.notEqual(customLocationLookup.selected, expectedCustomFieldValues['location lookup field'], 'custom lookup field not synced in properties form');
		assert.notDeepEqual(customDateTime.selected, expectedCustomFieldValues['CUST DATE TIME'], 'custom date time field not synced in properties form');
		assert.equal(customLocationConflict,
			`${this.intl.t('fs.tcpr_common.details.auto_refresh.conflict_message', { user: expectedActorValue, from: this.intl.t('fs.common.none'), to: 'America' })} ${this.intl.t('fs.common.apply')}`,
			'Conflict shown for Location lookup');
		assert.equal(customDateTimeConflict,
			`${this.intl.t('fs.tcpr_common.details.auto_refresh.conflict_message', { user: expectedActorValue, from: this.intl.t('fs.common.none'), to: expectedDateTimeToValue })} ${this.intl.t('fs.common.apply')}`,
			'Conflict shown for Custom Date');
		assert.equal(customDateOnlyConflict,
			`${this.intl.t('fs.tcpr_common.details.auto_refresh.conflict_message', { user: expectedActorValue, from: this.intl.t('fs.common.none'), to: expectedCustomFieldValues['CUST DATE ONLY'] })} ${this.intl.t('fs.common.apply')}`,
			'Conflict shown for Custom Date');

		// Applying
		await FormUtils.applyFieldIncomingChange('customFields.cust_dd_1');
		customDD1 = await FormUtils.getDataForField('customFields.cust_dd_1', true, null, true);
		await FormUtils.applyFieldIncomingChange('customFields.lf_location_lookup');
		customLocationLookup = await FormUtils.getDataForField('customFields.lf_location_lookup', true, null, true);
		await FormUtils.applyFieldIncomingChange('customFields.cust_date_time');
		customDateTime = await FormUtils.getDataForField('customFields.cust_date_time', false, null, true);

		assert.equal(customDD1.selected, expectedCustomFieldValues['CUST DD 1'], 'Custom Dropdown value synced in properties form after Apply');
		assert.equal(customLocationLookup.selected, expectedCustomFieldValues['location lookup field'], 'custom lookup field synced in properties form after Apply');
		assert.deepEqual(customDateTime.selected, expectedCustomFieldValues['CUST DATE TIME'], 'custom date time field synced in properties form after Apply');

		await FormUtils.applyFieldIncomingChange('customFields.cust_para');
		dbData.custom_fields.cust_para = 'new value through autorefresh';
		await typeIn('[data-test-field-name="customFields.cust_para"] textarea', 'draft value entered by user');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_custom_props_user_update);
		await settled();

		await FormUtils.applyFieldIncomingChange('customFields.cust_para'); // Open preview for paragraph conflict
		await click(document.querySelectorAll('.conflict-preview-modal .ember-modal-footer button')[0]); // cancel
		let customPara = PropertyFormConfig.customParaFieldValue;
		assert.equal(customPara, 'draft value entered by user', 'Custom Paragraph value retails as draft');

		await FormUtils.applyFieldIncomingChange('customFields.cust_para'); // Open preview for paragraph conflict
		await click(document.querySelectorAll('.conflict-preview-modal .ember-modal-footer button')[1]); // Insert
		customPara = PropertyFormConfig.customParaFieldValue;
		assert.equal(customPara, `draft value entered by user\nnew value through autorefresh`, 'Custom Paragraph value is correct in properties form after Insert');
	});

	test('[AAR]: auto refresh notifications on ticket custom properties should show conflict for parent field for draft change in dependent child', async function (assert) {
		let ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');
		let dbData = this.server.db.tickets.find(22);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

		let expectedCustomFieldValues = generateExpectedCustomPayloadForAutoRefresh.bind(this)(NOTIFICATIONS.ticket_custom_props_user_update);
		let expectedActorValue = fetchNotificationActor(NOTIFICATIONS.ticket_custom_props_user_update);
		let expectedConflictMessage = `${this.intl.t('fs.tcpr_common.details.auto_refresh.field_tooltip', { user: expectedActorValue })} ${this.intl.t('fs.common.apply')}`;

		await renderComponent.bind(this)();
		// For dependent fields, after AAR, value is fetched from DB by API request, so updating DB value with AAR value to mimic the flow
		dbData.custom_fields.cust_dep_l1 = expectedCustomFieldValues['CUST DEP L1'];
		dbData.custom_fields.cust_dep_l2 = expectedCustomFieldValues['CUST DEP L2'];

		await FormUtils.selectSingleByText('customFields.cust_dep_l1', 'cat 1');
		await FormUtils.selectSingleByText('customFields.cust_dep_l2', 'subcat 2');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_custom_props_user_update);
		await settled();

		let customDepL2 = await FormUtils.getDataForField('customFields.cust_dep_l2', true, null, true);
		let customDepL1Conflict = FormUtils.getFieldConflictMessage('customFields.cust_dep_l1', true);
		let customDepL2Conflict = FormUtils.getFieldConflictMessage('customFields.cust_dep_l2', true);

		assert.notEqual(customDepL2.selected, expectedCustomFieldValues['CUST DEP L2'], 'custom dep L2 field not synced in properties form');
		assert.equal(customDepL1Conflict, expectedConflictMessage, 'Conflict message shown for dep L1');
		assert.equal(customDepL2Conflict, '', 'Conflict not shown for dep L2');

		// Applying for parent
		await FormUtils.applyFieldIncomingChange('customFields.cust_dep_l1', true);

		customDepL2 = await FormUtils.getDataForField('customFields.cust_dep_l2', true, null, true);
		customDepL1Conflict = FormUtils.getFieldConflictMessage('customFields.cust_dep_l1', true);

		assert.equal(customDepL2.selected, expectedCustomFieldValues['CUST DEP L2'], 'custom dep L2 field synced in properties form');
		assert.equal(customDepL1Conflict, '', 'Conflict message no longer shown for dep L1');
	});

	test('[AAR]: The user should be redirected to list view if he looses access', async function(assert) {
		const ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');
		const redirectFlashMessageSpy = spyFlashMessage('danger');
		const router= this.owner.lookup('service:router');

		sinon.stub(router, 'replaceWith');

		// mock api to indicate access loss
		this.server.get('/api/_/tickets/:id', () => {}, 503);

		// manage_tickets access only to owned tickets
		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 3:['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);

		await renderComponent.bind(this)();
		// setting a draft value to ensure that draft values are ignored while checking for access
		await FormFields.selectSingleByText('responderId', 'Thomas');
		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_custom_props_update);
		// wait for the redirection to happen
		await settled();

		assert.ok(redirectFlashMessageSpy.calledWith(this.intl.t('fs.tcpr_common.details.auto_refresh.aar_redirect_message', {
			module : this.intl.t('fs.modules.ticket')
		})), 'redirect toaster shown');
		assert.ok(router.replaceWith.calledOnceWith('tickets.view'), 'redirected to list view');
	});

	test('[AAR]: auto refresh notifications on TFS suggested fields should show conflict', async function (assert) {
		const ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');
		let expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);
		stubCurrentAccount({ temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm', 'mee_tfs_custom_fields'] });
		const suggestedFields = {
			show_predicted: true,
			fields: {
				urgency: '2',
				category: 'Software',
				sub_category: 'Windows'
			}
		}

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0:['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);
		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);

		await renderComponent.bind(this)(true);
		// For dependent fields, after AAR, value is fetched from DB by API request, so updating DB value with AAR value to mimic the flow
		this.server.db.tickets.update('22', {
			category: expectedPropValues.category,
			sub_category: expectedPropValues.subCategory
		});

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled();
		await PropertyFormConfig.clickFreddySuggestionBanner();

		let urgencyFieldConflict = FormUtils.getFieldConflictMessage('urgency');
		let categoryFieldConflict = FormUtils.getFieldConflictMessage('category', true);

		assert.ok(urgencyFieldConflict, 'Conflict shown for Urgency');
		assert.ok(categoryFieldConflict, 'Conflict shown for Category');
		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 3, 'Freddy Suggested Fields count');
		assert.equal(PropertyFormConfig.freddySuggestedPopOverCardCount, 3, 'Freddy Suggested Popover Cards count');

		await FormUtils.applyFieldIncomingChange('urgency');
		await FormUtils.applyFieldIncomingChange('category', true);

		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 0, 'Freddy Suggested Fields count');
		assert.notOk(PropertyFormConfig.isFreddySuggestedBannerVisible,'Freddy Suggested banner hidden');

	});

	test('[AAR]: auto refresh notifications on TFS suggested fields with same value as suggestion should remove the suggestions', async function (assert) {
		const ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');
		stubCurrentAccount({ temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm', 'mee_tfs_custom_fields'] });
		const suggestedFields = {
			show_predicted: true,
			fields: {
				urgency: '3',
				category: 'Hardware',
				sub_category: 'Computer'
			}
		}

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0:['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);
		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);

		await renderComponent.bind(this)(true);

		await PropertyFormConfig.clickFreddySuggestionBanner();

		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 3, 'Freddy Suggested Fields count');
		assert.equal(PropertyFormConfig.freddySuggestedPopOverCardCount, 3, 'Freddy Suggested Popover Cards count');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled();

		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 0, 'Freddy Suggested Fields count');
		assert.notOk(PropertyFormConfig.isFreddySuggestedBannerVisible,'Freddy Suggested banner hidden');
	});

	test('[AAR]: property update to default value through AAR should reenable TFS', async function (assert) {
		const ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');
		const mockTicket = await this.store.findRecord('ticket', 165);
		stubCurrentAccount({ temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm', 'mee_tfs_custom_fields'] });
		let suggestedFields = {
			show_predicted: true,
			toggle_prediction: false,
			fields: {
				priority: '2',
				impact: '2',
				urgency: '2',
				group_id: '1',
				category: 'Hardware',
				sub_category: 'Computer',
				item_category: 'Mac'
			}
		}

		set(this, 'model', mockTicket);
		this.store.pushPayload({ 'workspace': workspaceListData.workspaces });
		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0:['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);
		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);

		await renderComponent.bind(this)(true);

		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 0, 'No freddy suggestions');
		assert.notOk(PropertyFormConfig.isFreddySuggestedBannerVisible,'Freddy Suggested banner hidden');

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.revert_tfs_fields_to_default);
		await settled();

		await PropertyFormConfig.clickFreddySuggestionBanner();
		assert.ok(PropertyFormConfig.isFreddySuggestedBannerVisible,'Freddy Suggested banner shown');
		assert.equal(PropertyFormConfig.freddySuggestedPopOverCardCount, 7, 'Freddy Suggested Popover Cards count');
	});
	test('[AAR]: Multiple RTS updates should get reflected properly', async function(assert) {
		const ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');
		let expectedCustomFieldValues = generateExpectedCustomPayloadForAutoRefresh.bind(this)(NOTIFICATIONS.ticket_custom_props_user_update);
		let expectedDefaultFieldValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0:['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_custom_props_user_update);
		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);

		// TODO: fix below random failure
		// await wait(10);

		// assert.equal(PropertyFormConfig.updateButtonText, this.intl.t(
		// 	'fs.tcpr_common.details.auto_refresh.aar_refresh_in_msg',
		// 	{ t: 0.03 }
		// ), 'Update button indicates auto refresh is running');

		await settled();

		assert.equal(PropertyFormConfig.updateButtonText, this.intl.t(
			'fs.form.button.update'
		), 'Update button reverts to normal post delay time');

		let customDD1 = await FormUtils.getDataForField('customFields.cust_dd_1', true, null, true);
		let priorityField = await FormUtils.getDataForField('priority', true, null, true);

		assert.equal(customDD1.selected, expectedCustomFieldValues['CUST DD 1'], 'custom field synced in properties form');
		assert.equal(priorityField.selected, expectedDefaultFieldValues.priorityName, 'Default field synced in properties form');
	});

	test('[AAR]: The second update within delay time should not reflect if first update results in AAR termination ', async function(assert) {
		const ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');

		let expectedDefaultFieldValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0:['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_type_change); // results in AAR termination
		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);

		await settled();

		let priorityField = await FormUtils.getDataForField('priority', true, null, true);
		assert.notEqual(priorityField.selected, expectedDefaultFieldValues.priorityName, 'Field not synced in properties form');
	});
	test('[AAR]: auto refresh notifications on ticket default properties should trigger marketplace events', async function (assert) {
		let dbData = this.server.db.tickets.find(22);

		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		marketplaceAdapter.isMarketplaceScriptInitialized = true;
		let sinon = getSinonContext();
		let mkpPublishSpy = sinon.spy(marketplaceAdapter, 'publishEvent');

		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		let expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh(NOTIFICATIONS.ticket_default_props_user_update);

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: [], temp_features: ['workload_management'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_default_props_user_update);
		await settled();

		assert.ok(mkpPublishSpy.called, 'Marketplace publish event(s) is/are triggered');
		assert.equal(mkpPublishSpy.getCalls(0)[0].args[0].type, 'ticket.propertiesLoaded', 'First event is propertiesLoaded');

		const sourceChangedEvent = mkpPublishSpy.getCalls(0).find(a => a.args[0].type === 'ticket.sourceChanged');
		assert.equal(sourceChangedEvent.args[0].data.old, dbData.source, 'ticket.sourceChanged triggered with correct old value');
		assert.equal(sourceChangedEvent.args[0].data.new, expectedPropValues.source, 'ticket.sourceChanged triggered with correct new value');

		const propertiesLoadedEvents = mkpPublishSpy.getCalls(0).filter(a => a.args[0].type === 'ticket.propertiesLoaded');
		assert.equal(propertiesLoadedEvents.length, 1, 'propertiesLoaded event triggered only once');
	});

	test('[AAR]: auto refresh notifications on ticket custom properties should trigger marketplace events', async function(assert) {
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		marketplaceAdapter.isMarketplaceScriptInitialized = true;
		let sinon = getSinonContext();
		let mkpPublishSpy = sinon.spy(marketplaceAdapter, 'publishEvent');

		let ticketAutoRefreshService = this.owner.lookup('service:sockets.ticket-details-auto-refresh-rts');

		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		ticketAutoRefreshService.channels(this.model.displayId);

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

		let expectedCustomFieldValues = generateExpectedCustomPayloadForAutoRefresh.bind(this)(NOTIFICATIONS.ticket_custom_props_user_update);

		await renderComponent.bind(this)();

		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_custom_props_user_update);
		await settled();

		assert.ok(mkpPublishSpy.called, 'Marketplace publish event(s) is/are triggered');
		assert.equal(mkpPublishSpy.getCalls(0)[0].args[0].type, 'ticket.propertiesLoaded', 'First event is propertiesLoaded');

		const customDepL1ChangedEventData = mkpPublishSpy.getCalls(0).find(a => a.args[0].data['CUST DEP L1']).args[0].data['CUST DEP L1'];
		assert.equal(customDepL1ChangedEventData.old, '', 'ticket.customFieldChanged triggered with correct old value');
		assert.equal(customDepL1ChangedEventData.new, expectedCustomFieldValues['CUST DEP L1'], 'ticket.customFieldChanged triggered with correct new value');

		const propertiesLoadedEvents = mkpPublishSpy.getCalls(0).filter(a => a.args[0].type === 'ticket.propertiesLoaded');
		assert.equal(propertiesLoadedEvents.length, 1, 'propertiesLoaded event triggered only once');
	});

  test('Auto refresh should not be shown when the modelChanges is empty or when the modelChanges has just updated_at', async function (assert) {
		let ticketAutoRefreshService = this.owner.lookup("service:sockets.ticket-details-auto-refresh-rts");
		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets'] } });
		stubCurrentAccount({ features: [], temp_features: ['workload_management'], subscription: {} });
		ticketAutoRefreshService.channels(this.model.displayId)
		await renderComponent.bind(this)();
		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_with_updated_at_only_model_changes);
		await settled();
		assert.notOk(document.querySelector('.refresh-notification'), 'Notification bubble is present');
		ticketAutoRefreshService.autoRefreshMessageHandler(NOTIFICATIONS.ticket_with_empty_model_changes);
		await settled();
		assert.notOk(document.querySelector('.refresh-notification'), 'Notification bubble is present');
  });

	test('MKP: Hide-show and enable-disable fields using marketplace interface api', async function (assert){
		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
		await renderComponent.bind(this)();

		//Hide and Show
		await this.interfaceApi.hideElement({options:{id:'cust_text'}}, 'ticket');
		await settled();
		assert.notOk(PropertyFormConfig.isCustomFieldVisible, 'Custom text field is hidden');

		await this.interfaceApi.showElement({options:{id:'cust_text'}}, 'ticket');
		await settled();
		assert.ok(PropertyFormConfig.isCustomFieldVisible, 'Custom text field is visible');

		//Enable and disable
		await this.interfaceApi.disableElement({options:{id:'source'}}, 'ticket');
		await settled();
		assert.ok(PropertyFormConfig.isSourceFieldDisabled, 'Source field is disabled');

		await this.interfaceApi.enableElement({options:{id:'source'}}, 'ticket');
		await settled();
		assert.notOk(PropertyFormConfig.isSourceFieldDisabled, 'Source field is enabled');

		this.owner.destroy('service:marketplace-interface-api');
	});

	test('MKP: Resize properties widget using marketplace interface api', async function (assert){
		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
		await renderComponent.bind(this)();
		assert.expect(4);

		this.interfaceApi.resize({options:{height:'100px', instanceId: 'properties-widget'}});
		let propertiesWidgetParent = document.getElementById('properties-widget').parentElement;
		assert.equal(propertiesWidgetParent.style.height, '100px', 'Height of properties widget is set to 100px');

		this.interfaceApi.resize({options:{height:'100%', instanceId: 'properties-widget'}});
		propertiesWidgetParent = document.getElementById('properties-widget').parentElement;
		assert.equal(propertiesWidgetParent.style.height, '80vh', 'Height of properties widget is set to 100px');

		this.interfaceApi.resize({options:{height:'abc', instanceId: 'properties-widget'}}).catch((err) => {
			assert.equal(err.error, 't:fs.marketplace.errors.invalidHeight:()', 'Error is thrown if height is invalid');
		});

		this.interfaceApi.resize({options:{height:'abc'}}).catch((err) => {
			assert.equal(err.error, 't:fs.marketplace.errors.appUnavailable:()', 'Error is thrown if instanceId is not given');
		});

		this.owner.destroy('service:marketplace-interface-api');
	});

	test('MKP: SetValue, setOptions for source field and showing notifications using marketplace interface api', async function (assert){
		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
		await renderComponent.bind(this)();

		assert.expect(7);
		//SetValue
		await this.interfaceApi.setValue({options:{id:'source', value: 2}}, 'ticket');
		await settled();
		assert.equal(PropertyFormConfig.sourceFieldText, 'Portal', 'Source field is set to Portal');

		//SetOptions
		await this.interfaceApi.setOptions({options:{id:'source', value: [1, 3]}}, 'ticket');
		await settled();
		await PropertyFormConfig.clickSourceDropdown();
		assert.equal(PropertyFormConfig.sourceFieldText, 't:fs.form.dropdown.select:()', 'Source field is reset since available options are changed using MKP api');
		await this.interfaceApi.setOptions({options:{id:'source', value: '1'}}, 'ticket').catch((err) => {
			assert.equal(err.error, 't:fs.tickets.errors.invalid_input:()', 'Error message is shown when invalid value is given');
		});
		await this.interfaceApi.setOptions({options:{id:'sourcee', value: '1'}}, 'ticket').catch((err) => {
			assert.equal(err.error, 't:fs.marketplace.errors.invalidAttr:()', 'Error message is shown when invalid options id is given');
		});

		//showNotify
		const successFlashMessageSpy = spyFlashMessage('success');
		await this.interfaceApi.showNotify({options:{message: 'Test message', type: 'success'}});
		await settled();
		assert.ok(successFlashMessageSpy.calledOnce, 'Success message is shown through MKP api');
		await this.interfaceApi.showNotify({options:{message: 'Test message'}}).catch((err) => {
			assert.equal(err.error, 't:fs.marketplace.errors.noType:()', 'Error message is shown when message type is not given');
		});
		await this.interfaceApi.showNotify({options:{type: 'success'}}).catch((err) => {
			assert.equal(err.error, 't:fs.marketplace.errors.noMessage:()', 'Error message is shown when message is not given');
		});

		this.owner.destroy('service:marketplace-interface-api');
	});

	test('Should show the Assign agent using policy button inside the agent dropdown', async function(assert) {
		const ticketID = 1340;
		this.server.createList('ticket', 1, { workspace_id: 9, id: ticketID });
		const mockTicket = await this.store.findRecord('ticket', ticketID);
		setProperties(this, { model: mockTicket });
		await this.store.pushPayload({ 'workspace': workspaceListData.workspaces });
		stubCurrentAccount({ features: ['route_iq'], assignmentPolicyEnabledWorkspaces: [this.model.workspaceId] });
		await renderComponent.bind(this)();
		await PropertyFormConfig.triggerAgentDropdown();
		assert.true(PropertyFormConfig.isAssignAgentUsingPolicyButtonVisible, 'Assign using policy button is visible in agent dropdown');
	});

	test('Should handle missing sub_category field or value when validating item_category suggestions for TFS', async function (assert) {
		stubCurrentAccount({ temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm', 'mee_tfs_custom_fields'] });

		let suggestedFieldsWithoutSubCategory = {
			show_predicted: true,
			toggle_prediction: true,
			fields: {
				category: 'Hardware',
				item_category: 'Mac'  // item_category without sub_category
			}
		};

		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFieldsWithoutSubCategory, 200);
		await renderComponent.bind(this)(true);
		assert.equal(PropertyFormConfig.freddySuggestionHighlightedFieldsCount, 1, 'Freddy Suggested Fields count');
	});

	test('Should call metrics API for individual TFS field acceptance', async function (assert) {
		stubCurrentAccount({
			temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm'],
			hasTempFeature: (feature) => ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm'].includes(feature)
		});
		// Make cust_text, msf_cust_multi_dd, cust_sec_parent_dd non-mandatory so form can submit with only suggested custom_fields
		[34, 32, 14].forEach((id) => {
		  this.server.db.ticketFormFields.update(id, { required_for_closure: false, required_for_agents: false });
		});
		this.server.get('/api/_/ticket_form_fields', () => ({
		  ticket_fields: this.server.db.ticketFormFields
		}));
		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const performSpy = sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

		let suggestedFields = {
			show_predicted: true,
			toggle_prediction: true,
			fields: {
				priority: '2',
				impact: '2',
				urgency: '2'
			},
			custom_fields: {
				cust_text: 'Test text',
				cust_dd_1: "~ Choice 1",
				msf_cust_multi_dd: "~ Choice 1, ~ Choice 2",
				cust_sec_parent_dd: "~ Choice 1",
			}
		};

		this.server.get('/api/_/tickets/:id/field-suggestion', suggestedFields, 200);
		this.server.post('/api/_/ticket_field_suggester/toggle_for_ticket', {}, 200);

		this.server.put('/api/_/tickets/:id', (schema, request) => {
			const id = request.params.id;
			const ticket = this.server.db.tickets.find(id);
			if (!ticket) {
				return new Response(404, {}, {});
			}
			const requestBody = JSON.parse(request.requestBody);
			this.server.db.tickets.update(id, requestBody);
			return { ticket: this.server.db.tickets.find(id) };
		});

		await renderComponent.bind(this)(true);
		await settled();

		await waitUntil(() => PropertyFormConfig.isFreddySuggestedBannerVisible, { timeout: 5000 });
		await settled();

		await PropertyFormConfig.clickFreddySuggestionBanner();
		await settled();

		await PropertyFormConfig.clickFormSubmit();
		await settled();

		assert.ok(performSpy.called, 'Metrics API should be called for TFS field acceptance');
	});

	test('Should handle isTfsFieldAcceptedAsIs with undefined suggested values', async function (assert) {
		stubCurrentAccount({
			temp_features: ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm'],
			hasTempFeature: (feature) => ['mee_tfs_v2_ui_erm', 'mee_tfs_v2_erm'].includes(feature)
		});

		await renderComponent.bind(this)(true);
		await settled();

		// Get the TFS metrics service
		const tfsMetricsService = this.owner.lookup('service:metrics.tfs');
		const modelSchema = { displayId: '22', priority: '2' };
		const suggestedFields = {};

		// Test with undefined suggested value
		suggestedFields.priority = undefined;
		assert.notOk(tfsMetricsService.isTfsFieldAcceptedAsIs(modelSchema, suggestedFields, 'priority'), 'Should return false when suggested value is undefined');

		// Test with matching values
		suggestedFields.priority = '2';
		assert.ok(tfsMetricsService.isTfsFieldAcceptedAsIs(modelSchema, suggestedFields, 'priority'), 'Should return true when values match');

	});
});
