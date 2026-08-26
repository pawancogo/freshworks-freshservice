import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { render, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { camelize } from '@ember/string';
import TimeUtil from 'freshservice/utils/time-util';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import AgentGroups from 'freshservice/mirage/fixtures/agents_groups';

import {
	CHANGE_EXCLUDED_FIELDS,
	CHANGE_DETAILS_FIELDS_MAP
} from 'freshservice/constants/changes/change-property';
import {
	DEFAULT_ENTITY_FIELD_CONFIG
} from 'freshservice/constants/common/form-field-configs/details/default';

import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-changes/details/property-form';
import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';
import Service from '@ember/service';
import sinon from 'sinon';

const VALUES = {
	text: 'sample text',
	para: 'sample para',
	number: 12312,
	category: 'Hardware',
	subCategory: 'Computer',
	itemCategory: 'Mac',
	department: 'IT'
}

module('Integration | Component | module-changes/details/property-pane', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('changes');
		this.server.loadFixtures('requesters');

		let ws = this.server.create('workspace');
		this.store.pushPayload({ workspace: [ws] });
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
	});

	async function renderComponent(factoryCreate, createParams = {}) {
		this.server.get('/api/_/changes/:id', (schema, request) => ({
			changes: schema.changes.find(request.params.id)
		}));

		let mockChange;
		if (factoryCreate) {
			let changeServerData = this.server.create('change', 'withPlannedStartDate', 'withPlannedEndDate', {
				change_type: createParams?.changeType,
				agent_id: createParams?.agentId,
				group_id: createParams?.groupId,
				workspace_id: createParams?.workspaceId,
				custom_fields: createParams?.customFields || {}
			});
			mockChange = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });
		} else {
			mockChange = await this.store.findRecord('change', 3);
		}
		setProperties(this, {
			model: mockChange,
			moduleConfig: {
				module: 'change',
				excludedFields: CHANGE_EXCLUDED_FIELDS,
				fieldsMap: CHANGE_DETAILS_FIELDS_MAP,
				fieldConfig: DEFAULT_ENTITY_FIELD_CONFIG,
				editable: true,
				formType: 'CHANGE_EDIT_FORM'
			},
			isInvalidEntity: false,
			reloadBaseComponent: null,
			afterFieldsFetchedCallback: () => {},
			refreshModel: () => {},
			redirectCB: () => {},
			setChildReference: () => {},
			fieldConfig: () => {},
			onFieldChangeCallback: () => {},
			afterSubmitCallback: () => {}
		});

		await render(hbs `
			{{!-- template-lint-disable block-indentation --}}
			<div class="tcpr-widgets">
				<AppComponents::TcprCommon::PropertyForm
					@config                       = {{this.moduleConfig}}
					@model                        = {{this.model}}
					@hidePropertyForm             = {{this.model.deleted}}
					@page                         = "change"
					@reloadBaseComponent          = {{this.reloadBaseComponent}}
					@afterFieldsFetchedCallback   = {{this.afterFieldsFetchedCallback}}
					@setReferenceToParent         = {{fn this.setChildReference "propertyForm"}}
					@reloadBaseModel              = {{this.refreshModel}}
					@redirectCB                   = {{this.redirectCB}}
					@moduleBasedFieldConfig       = {{this.fieldConfig}}
					@onFieldChangeCallback        = {{this.onFieldChangeCallback}}
					@afterSubmitCallback          = {{this.afterSubmitCallback}}
					@statusNameAttr               = "selectedStatusName" />
			</div>`);
	}

	async function prepareEsmData() {
		await this.store.pushPayload({ 'workspace': workspaceListData.workspaces });
		const TEST_ACCOUNT = {
			temp_features: [],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true
		};
		const TEST_USER = {
			isAdmin: true,
			scoped_privileges: { 0: ['edit_change', 'view_change'], 1: [], 2: [], 3: [] },
			privileges: ['manage_changes'],
			language: 'en',
			preferences: { shortcuts_enabled: true },
			userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
		}

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
	}

	// Render cases
	// 1.1 The values are rendered properly as expected
	test('The values are rendered properly as expected in change property form', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields:  true,
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] },
				change_type: { helptext: 'Change type' }
			}
		}

		set(this, 'moment', this.owner.lookup('service:moment'));
		this.moment.setLocale('en');

		const CUSTOM_FIELDS = {
			custom_text: 'test',
			custom_dropdown: 'test',
			custom_paragraph: 'test',
			custom_number: 123,
			custom_decimal: 1.1,
			custom_checkbox: true
		}

		await renderComponent.bind(this)(true, { customFields: CUSTOM_FIELDS });

		const DEFAULT_VALUE_MAP = {
			status: 'Open',
			impact: 'Low',
			priority: 'Low',
			risk: 'Low'
		};

		assert.expect(11);
		let assertVals = async function(key) {
			let fieldData = await FormUtils.getDataForField(key, true);
			assert.deepEqual(
				fieldData.selected,
				DEFAULT_VALUE_MAP[key],
				`${key} value should match as expected`
			);
		}

		/* eslint-disable-next-line */
		for(let key in DEFAULT_VALUE_MAP) {
			await assertVals(key);
		}

		let customDropdown = await FormUtils.getDataForField('customFields.custom_dropdown', true, null, true);
		assert.equal(customDropdown.selected, CUSTOM_FIELDS.custom_dropdown);
		assert.equal(PropertyFormConfig.customTextFieldVal, CUSTOM_FIELDS.custom_text, 'Custom Text field value matches');
		assert.equal(PropertyFormConfig.customParaFieldVal, CUSTOM_FIELDS.custom_paragraph, 'Custom Paragraph field value matches');
		assert.ok(PropertyFormConfig.customCheckBoxFieldVal, 'Custom Checkbox field value matches');
		assert.equal(PropertyFormConfig.customNumberFieldVal, CUSTOM_FIELDS.custom_number, 'Custom Number field value matches');
		assert.equal(PropertyFormConfig.decimalFieldVal, CUSTOM_FIELDS.custom_decimal, 'Custom Decimal field value matches');

		assert.dom('[data-test-field-name="changeType"] label .form-field-hint-tooltip').exists('Change Type field has helptext configured, Helptext is rendered beside Label as tooltip');
	});

	// 1.2 The update button is enabled only when there are changes in the change property pane
	test('The update button is enabled only when there are changes in the change property pane', async function(assert) {
		await renderComponent.bind(this)();
		assert.ok(PropertyFormConfig.isUpdateButtonDisabled, 'update button should be disabled by default');
		await FormUtils.selectSingle('priority', 2);
		assert.notOk(PropertyFormConfig.isUpdateButtonDisabled, 'update button should be enabled when updating values');
	});

	// 1.3 Priority field should contain color tag in input and in dropdown options
	test('Priority field should contain color tags next to text value in both input field and dropdown options in change property form', async function(assert) {
		await renderComponent.bind(this)();

		// Check for color tag in selected value
		assert.ok(PropertyFormConfig.isPriorityVisible, 'Priority field is visible');
		assert.ok(PropertyFormConfig.isPriorityColorTagVisible, 'Color tag is present in priority field value');

		// Check for color tag in dropdown options
		await PropertyFormConfig.clickPriorityDropdown();
		assert.ok(PropertyFormConfig.isPriorityDropdownVisible, 'Priority dropdown options are visible');
		assert.ok(PropertyFormConfig.isPriorityDdOptionColorTagVisible, 'Color tag is visible in priority dropdown options');
	});

	// custom field cases
	// 2.2. The nested field is working as expected
	test('The nested field is working as expected in change property form', async function(assert) {
		await renderComponent.bind(this)();

		assert.ok(PropertyFormConfig.isCategoryVisible, 'Category Field is Visible');
		assert.notOk(PropertyFormConfig.isSubCategoryVisible, 'Sub Category field should be hidden');
		assert.notOk(PropertyFormConfig.isItemCategoryVisible, 'Item Category field should be hidden');


		await FormUtils.selectSingle('category', 1);
		assert.ok(PropertyFormConfig.isSubCategoryVisible, 'Sub Category field should be visible');
		assert.notOk(PropertyFormConfig.isItemCategoryVisible, 'Item Category field should be hidden');

		await FormUtils.selectSingle('subCategory', 1);
		assert.ok(PropertyFormConfig.isItemCategoryVisible, 'Item Category field should be visble');

	});

	// Validation cases
	// 3.1. The validation of mandatory custom field are working as expected
	test('The validation of mandatory custom field are working as expected in change property form', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_dropdown: { required: true },
				custom_paragraph: { required: true },
				custom_checkbox: { required: true }
			}
		};

		await renderComponent.bind(this)(true);

		await PropertyFormConfig.update();

		let allErrorFields = PropertyFormConfig.errorField.map(field => field.name);

		assert.equal(allErrorFields.length, 3);
		assert.ok(allErrorFields.includes('customFields.custom_dropdown'));
		assert.ok(allErrorFields.includes('customFields.custom_paragraph'));
		assert.ok(allErrorFields.includes('customFields.custom_checkbox'));

		await FormUtils.selectSingle('customFields.custom_dropdown', 1);
		await PropertyFormConfig.fillCustomPara('Some Random Paragraph');
		await PropertyFormConfig.toggleCustomCheckBox();

		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');
	});


	// 3.2. The format validation is working as expected
	test('The format validation is working as expected in change property form', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await renderComponent.bind(this)();

		await PropertyFormConfig.fillCustomText('Some Random Text');
		await PropertyFormConfig.fillCustomPara('Some Random Paragraph');
		await PropertyFormConfig.toggleCustomCheckBox();
		await PropertyFormConfig.fillCustomNumber('test field');
		await PropertyFormConfig.update();
		assert.equal(PropertyFormConfig.errorField[0].name, 'customFields.custom_number', 'Error Field Name matches');

		await PropertyFormConfig.fillCustomNumber('123');
		await PropertyFormConfig.fillCustomDecimal('123876123981723123');
		assert.equal(PropertyFormConfig.errorField[0].name, 'customFields.custom_decimal', 'Error Field Name matches');

		await PropertyFormConfig.fillCustomDecimal('123');
		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');

		await PropertyFormConfig.fillCustomDecimal('1231.123');
		await PropertyFormConfig.update();
		assert.equal(PropertyFormConfig.errorField[0].name, 'customFields.custom_decimal', 'Error Field Name matches');

		await PropertyFormConfig.fillCustomDecimal('1231.23');
		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');
	});

	// 3.3. The required for closure validation is working as expected
	test('The required for closure validation is working as expected in change property form', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				priority: { required_for_closure: true },
				category: { required_for_closure: true },
				custom_number: { required_for_closure: true }
			}
		};

		await renderComponent.bind(this)(true, {});

		await FormUtils.selectSingle('status', "5");
		await PropertyFormConfig.update();

		assert.dom('[data-test-field-name="priority"] .star').exists();
		assert.dom('[data-test-field-name="category"] .star').exists();
		assert.dom('[data-test-field-name="customFields.custom_number"] .star').exists();
		assert.equal(PropertyFormConfig.errorFieldCount, 3, 'Error fields are custom_number, category, subCategory');

		// fill values for the required fields
		await PropertyFormConfig.fillCustomNumber(123);
		// priority is auto-filled by default value
		await FormUtils.selectSingleByText('category', VALUES.category);
		await FormUtils.selectSingleByText('subCategory', VALUES.subCategory);
		await FormUtils.selectSingleByText('itemCategory', VALUES.itemCategory);

		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');
	});

	// Value update cases
	// 4.1. The default values can not be cleared
	test('The default values can not be cleared in change property form', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await renderComponent.bind(this)();

		assert.notOk(await FormUtils.checkIfOptionExists('status', '--'), 'Status field does not contain null');
		assert.ok(await FormUtils.checkIfOptionExists('customFields.custom_dropdown', '--'), 'Custom Dropdown contains null');

		assert.notOk(await FormUtils.checkIfOptionExists('priority', '--'), 'Priority field does not contain null');
		assert.notOk(await FormUtils.checkIfOptionExists('impact', '--'), 'Impact field does not contain null');
	});

	// 4.2. Updated value is reflected in the UI as expected
	test('Updated value is reflected in the UI as expected in change property form', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await prepareEsmData.bind(this)();

		await renderComponent.bind(this)(true, {agentId: 17, groupId: 9, workspaceId: 1 });

		// set value for fields
		await PropertyFormConfig.fillCustomText(VALUES.text);
		await PropertyFormConfig.fillCustomPara(VALUES.para);
		await PropertyFormConfig.fillCustomNumber(VALUES.number);
		await PropertyFormConfig.toggleCustomCheckBox();
		await FormUtils.selectSingleByText('category', VALUES.category);
		await FormUtils.selectSingleByText('subCategory', VALUES.subCategory);
		await FormUtils.selectSingleByText('itemCategory', VALUES.itemCategory);

		// update property fields
		await PropertyFormConfig.update();

		// check for field values after update
		assert.equal(PropertyFormConfig.textFieldVal, VALUES.text, 'text field value matches');
		assert.equal(PropertyFormConfig.paraFieldVal, VALUES.para, 'para field value matches');
		assert.equal(PropertyFormConfig.numberFieldVal, VALUES.number, 'number field value matches');
		assert.ok(PropertyFormConfig.checkBoxFieldVal, 'Checkbox val matches');

		let categoryField = await FormUtils.getDataForField('category', true);
		assert.equal(categoryField.selected, VALUES.category, 'Category Value matches');

		let subCategoryField = await FormUtils.getDataForField('subCategory', true);
		assert.equal(subCategoryField.selected, VALUES.subCategory, 'Sub Category Value matches');

		let itemCategoryField = await FormUtils.getDataForField('itemCategory', true);
		assert.equal(itemCategoryField.selected, VALUES.itemCategory, 'Category Value matches');
	});

	// Marketplace app cases

	test('[Mkp]: Should be able to {disable/enable/hide/show} field in Change property form from marketplace app', async function(assert) {
		await renderComponent.bind(this)();

		let marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		// 1. --- Category field specific actions ---
		// 1.1 Disable
		marketplaceAdapter.triggerAction('change', 'disable', { field: 'category' });
		await settled();

		assert.dom('[data-test-field-name="category"] .ember-power-select-trigger')
			.hasAttribute('aria-disabled', 'true', 'Category is disabled by Marketplace App');

		// 1.2 Hide
		marketplaceAdapter.triggerAction('change', 'hide', { field: 'category' });
		await settled();
		assert.dom('[data-test-field-name="category"]')
			.hasAttribute('hidden', '', 'Category is hidden by Marketplace App');

		// 1.2 Show
		marketplaceAdapter.triggerAction('change', 'show', { field: 'category' });
		await settled();
		assert.dom('[data-test-field-name="category"]')
			.hasNoAttribute('hidden', 'Category is shown by Marketplace App');

		// 2. --- Agent field specific actions ---

		// 2.1 Disable
		marketplaceAdapter.triggerAction('change', 'disable', { field: 'responder_id' });
		await settled();
		assert.dom('[data-test-field-name="responderId"] .ember-power-select-trigger')
			.hasAttribute('aria-disabled', 'true', 'Agent field is disabled by Marketplace App');

		// 2.2 Enable
		marketplaceAdapter.triggerAction('change', 'enable', { field: 'responder_id' });
		await settled();
		assert.dom('[data-test-field-name="responderId"] .ember-power-select-trigger')
			.hasNoAttribute('aria-disabled', 'Agent field is enabled by Marketplace App');

		// 2.3 Hide
		marketplaceAdapter.triggerAction('change', 'hide', { field: 'responder_id' });
		await settled();
		assert.dom('[data-test-field-name="responderId"]')
			.hasAttribute('hidden', '', 'Agent field is hidden by Marketplace App');

		// 2.3.1 Hide defaultFields
		marketplaceAdapter.triggerAction('change', 'hide', { field: 'defaultFields' });
		await settled();
		assert.dom('[data-test-field-name="status"]')
			.hasAttribute('hidden', '', 'Status field is hidden by Marketplace App');
		assert.dom('[data-test-field-name="priority"]')
			.hasAttribute('hidden', '', 'Priority field is hidden by Marketplace App');
		assert.dom('[data-test-field-name="impact"]')
			.hasAttribute('hidden', '', 'Impact field is hidden by Marketplace App');

		// 2.4 Show
		marketplaceAdapter.triggerAction('change', 'show', { field: 'responder_id' });
		await settled();
		assert.dom('[data-test-field-name="responderId"]')
			.hasNoAttribute('hidden', 'Agent field is shown by Marketplace App');

		// 2.4.1 Show defaultFields
		marketplaceAdapter.triggerAction('change', 'show', { field: 'defaultFields' });
		await settled();
		assert.dom('[data-test-field-name="status"]')
			.hasNoAttribute('hidden', '', 'Status field is shown by Marketplace App');
		assert.dom('[data-test-field-name="priority"]')
			.hasNoAttribute('hidden', '', 'Priority field is shown by Marketplace App');
		assert.dom('[data-test-field-name="impact"]')
			.hasNoAttribute('hidden', '', 'Impact field is shown by Marketplace App');

		this.owner.destroy('service:marketplaceAdapter');
	});

	test('[Mkp]: Should be able to setValue on a field in Change property form, from marketplace app', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await renderComponent.bind(this)();

		let marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		set(this, 'moment', this.owner.lookup('service:moment'));

		// 1. Impact field
		marketplaceAdapter.triggerAction('change', 'setValue', { field: 'impact', fieldValue: 2 });
		await settled();
		let impactFieldData = await FormUtils.getDataForField('impact', true);
		assert.equal(impactFieldData.selected, 'Medium', 'Was able to set impact field value from Marketplace app'
		);

		// 2. Custom text field
		const customText = 'Value set from Marketplace';
		marketplaceAdapter.triggerAction('change', 'setValue', {
			field: 'customFields.custom_text', fieldValue: customText
		});
		await settled();
		assert.equal(PropertyFormConfig.textFieldVal, customText,
			'Custom text field value from Marketplace is set properly');

		// 3. Agent field
		let responderFieldData = await FormUtils.getDataForField('responderId', true); // =null
		assert.equal(responderFieldData.selected, null, 'Agent field value is null, before setValue from mkp');
		const testAgent = { id: 1, name: 'Support Man' };
		marketplaceAdapter.triggerAction('change', 'setValue', {
			field: 'responderId', fieldValue: testAgent.id
		});
		await settled();
		responderFieldData = await FormUtils.getDataForField('responderId', true);		// =1='Support Man'
		assert.equal(responderFieldData.selected, testAgent.name,
			'Agent field value is set properly, from Marketplace app');

		// 4. Planned date fields
		let plannedDateVal  = this.moment.moment(new Date()).format('DD MMM, YYYY');

		marketplaceAdapter.triggerAction('newChange', 'setValue', { field: 'plannedStartDate', fieldValue: plannedDateVal });
		await settled();
		let plannedStartField = await FormUtils.getDataForField('plannedStartDate', true);
		assert.equal(plannedStartField.selected[0], plannedDateVal, 'Planned start date field value is set properly, from Marketplace app');

		marketplaceAdapter.triggerAction('newChange', 'setValue', { field: 'plannedEndDate', fieldValue: plannedDateVal });
		await settled();
		let plannedEndField = await FormUtils.getDataForField('plannedEndDate', true);
		assert.equal(plannedEndField.selected[0], plannedDateVal, 'Planned end date field value is set properly, from Marketplace app');

		this.owner.destroy('service:marketplaceAdapter');
		this.owner.destroy('service:moment');
	});

	// Disabled change type
	test('Disabled change type should not be visible in dropdown as options', async function(assert) {
		this.server.fieldsConfig = {
			overrideFieldConfig: {
				change_type: { placeholder: 'Select Change type' }
			}
		}

		await renderComponent.bind(this)();

		let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'change_type');
		let changeTypeChoices = field.choices;

		assert.equal(changeTypeChoices.length, 8, 'Total number of change type is 8');

		let enabledChoices = changeTypeChoices.filter(({ visible }) => visible === true);
		assert.equal(enabledChoices.length, 4, 'Enabled change type is 4');

		let changeTypeField = await FormUtils.getDataForField('changeType', true);
		assert.equal(changeTypeField.options.length, 4+1, 'Options count in dropdown along with placeholder');
		assert.equal(changeTypeField.options.length, enabledChoices.length + 1, 'Visible choices in dropdown is equal to enabled choice in form fields configuration along with placeholder as an option');
	});

	test('If change created already contains disabled change type, disabled type should be shown in dropdown until type is updated', async function(assert) {
		this.server.fieldsConfig = {
			overrideFieldConfig: {
				change_type: { placeholder: 'Select Change type' }
			}
		}

		await renderComponent.bind(this)(true, {changeType: 5, workspaceId: 1 });

		let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'change_type');

		let enabledChoices = field.choices.filter(({ visible }) => visible === true);
		assert.equal(enabledChoices.length, 4, 'Enabled change type is 4');

		await prepareEsmData.bind(this)();

		let changeTypeField = await FormUtils.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Retrospective', 'Disabled type is shown as selected value')
		assert.equal(changeTypeField.options.length, 4+1+1, 'Options count in dropdown along with placeholder and disabled option');
		assert.equal(changeTypeField.options.length, enabledChoices.length + 2, 'Visible choices in dropdown is equal to enabled choice in form fields configuration along with placeholder and disabled option');
	});

	// can be used later once agent un assignment is done in BE once agent is removed from workspace
	skip('If non workspace agent is assigned to a change, agent options should be removed from options and should not be selected on landing in change details page', async function(assert) {
		await prepareEsmData.bind(this)();

		await renderComponent.bind(this)(true, {agentId: 17, groupId: 9, workspaceId: 1 });

		let agentField = await FormUtils.getDataForField('responderId', true);
		assert.equal(agentField.options.length, 1+1, 'Agent Options count in dropdown along with placeholder');
		assert.equal(agentField.selected, null, 'Selected agent value is empty');
		let isAgentInOptions = agentField.options?.includes('Agent One');
		assert.false(isAgentInOptions, 'Agent One is not in options since agent does not belong to change workspace')
	});

	test('If workspace agent is assigned to a change, agent name should be selected on landing in change details page', async function(assert) {
		await prepareEsmData.bind(this)();

		await renderComponent.bind(this)(true, {agentId: 19, groupId: 9, workspaceId: 8});

		let agentField = await FormUtils.getDataForField('responderId', true);
		assert.equal(agentField.options.length, 1+3, 'Agent Options count in dropdown along with placeholder');
		assert.equal(agentField.selected, 'Agent Three', 'Selected agent is Agent Three');
		let isAgentInOptions = agentField.options?.includes('Agent Three');
		assert.true(isAgentInOptions, 'Agent Three is in options since agent belongs to change workspace')
	});

	test('If change agent does not belongs to current change group, agent name should be added to agent list and should be selected', async function(assert) {
		await prepareEsmData.bind(this)();

		let selectedAgentId = 19;
		await renderComponent.bind(this)(true, {agentId: selectedAgentId, groupId: 9,  workspaceId: 8}); //Agent: Agent  Three, Group: Capacity Management Team

		let groupField = await FormUtils.getDataForField('groupId', true);
		assert.equal(groupField.selected, 'Capacity Management Team', 'Capacity Management Team is selected for Group');

		const selectedAgentGroup = AgentGroups.groups.find(({ id }) => id === 9);
		let agentInGroup = selectedAgentGroup?.agent_ids.includes(selectedAgentId);
		assert.false(agentInGroup, 'Agent Three is not part of selected Group');

		let agentField = await FormUtils.getDataForField('responderId', true);
		assert.equal(agentField.selected, 'Agent Three', 'Selected agent is Agent One even though not part of selected group');
	});

	test('If change agent is deleted,  agent name should be added to agent list and should also be selected', async function(assert) {
		await prepareEsmData.bind(this)();

		let agentData = AgentGroups.agents.find(({ id }) => id === 17);
		agentData.deleted = true;

		await renderComponent.bind(this)(true, {agentId: 17, groupId: 9, workspaceId: 8});

		assert.true(agentData.deleted, 'Agent One is deleted');

		let agentField = await FormUtils.getDataForField('responderId', true);
		let selectedValueHasAgentOne = agentField.selected?.includes('Agent One');
		assert.true(selectedValueHasAgentOne, 'Selected agent is Agent One even though deleted');

		agentData.deleted = false;
	});

	// can be used later once agent un assignment is done in BE once agent is removed from workspace
	skip('If selected agent is deleted but not workspace agent, agent should not be added to options or selected', async function(assert) {
		await prepareEsmData.bind(this)();

		let agentData = AgentGroups.agents.find(({ id }) => id === 17);
		agentData.deleted = true;

		await renderComponent.bind(this)(true, {agentId: 17, groupId: 9, workspaceId: 1 });

		let agentField = await FormUtils.getDataForField('responderId', true);
		assert.equal(agentField.selected, null, 'Selected agent is not Agent One even though deleted since agent is not part of change workspace');

		agentData.deleted = false;
	});

	function generateExpectedDefaultPayloadForAutoRefresh(notification) {
		let modelChanges = fetchModelChanges(notification);
		let expectedPropValues = {}

		for (let field in modelChanges) {
			expectedPropValues[camelize(field)] = modelChanges[field][1];
			if(field === "planned_start_date" || field === "planned_end_date") {
				let dateValue = TimeUtil.formatDate(expectedPropValues[camelize(field)], this.dateTimeFormats.getFormat['dateWithoutDayFormatted'], this.moment);
				let timeValue = TimeUtil.formatDate(expectedPropValues[camelize(field)], 'hh:mm A', this.moment);

				expectedPropValues[camelize(field)] = [dateValue, timeValue];

			}
		}
		return expectedPropValues;
	}

	function generateExpectedCustomPayloadForAutoRefresh(notification) {
		let customFieldChanges = fetchModelChanges(notification).custom_fields;
		let expectedPropValues = {}

		for (let field of customFieldChanges) {
			expectedPropValues[field.name] = field.value[1];
		}

		return expectedPropValues;
	}

	function fetchModelChanges(notification) {
		let msg = JSON.parse(notification.msg);
		let payload = JSON.parse(msg.payload);

		return JSON.parse(JSON.parse(payload.extra).model_changes);
	}

	test('[AAR]: auto refresh notifications on change default properties should get reflected on property form', async function (assert) {
		stubCurrentUser({ privileges: ['view_changes'], scoped_privileges: { 0: ['view_changes'] } });
		const rtsSetup = this.owner.factoryFor('service:sockets.tcpr-details-rts-setup');
		const rtsService = rtsSetup.create();
		rtsService.rtsHandler.setContext('change', '3');

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

		let expectedPropValues = generateExpectedDefaultPayloadForAutoRefresh.bind(this)(NOTIFICATIONS.change_default_props_user_update);

		await renderComponent.bind(this)();

		// Draft changes
		await FormUtils.selectSingle('status', 1);
		await FormUtils.selectSingleByText('priority', 'Medium');
		await FormUtils.selectSingleByText('responderId', 'Thomas');

		rtsService.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS.change_default_props_user_update);
		await settled();

		let priorityField = await FormUtils.getDataForField('priority', true, null, true);
		let statusField = await FormUtils.getDataForField('status', true);
		let riskField = await FormUtils.getDataForField('risk', true);
		let impactField = await FormUtils.getDataForField('impact', true);
		let groupField = await FormUtils.getDataForField('groupId', true, null, true);
		let agentField = await FormUtils.getDataForField('responderId', true);
		let departmentField = await FormUtils.getDataForField('departmentId', true);

		await FormUtils.selectSingleByText('category', 'Hardware');
		await FormUtils.selectSingleByText('subCategory', 'Computer');
		await FormUtils.selectSingleByText('itemCategory', 'Mac');

		let categoryField = await FormUtils.getDataForField('category', true);
		let subCategoryField = await FormUtils.getDataForField('subCategory', true);
		let itemCategoryField = await FormUtils.getDataForField('itemCategory', true);
		let plannedStartDateField = await FormUtils.getDataForField('plannedStartDate', true, null, true);
		let plannedEndDateField = await FormUtils.getDataForField('plannedEndDate', true, null, true);

		assert.notEqual(priorityField.selected, expectedPropValues.priorityName, 'Priority value not synced in properties form due to conflict');
		assert.notEqual(statusField.selected, expectedPropValues.statusName, 'Status value not synced in properties form due to conflict');
		assert.notEqual(agentField.selected, expectedPropValues.ownerId, 'Agent value not synced in properties form');
		assert.equal(riskField.selected, expectedPropValues.riskName, 'Risk value synced in properties form');
		assert.equal(impactField.selected, expectedPropValues.impactName, 'Impact value synced in properties form');
		assert.equal(groupField.selected, expectedPropValues.groupId, 'Group value synced in properties form');
		assert.equal(departmentField.selected, expectedPropValues.departmentName, 'Department value synced in properties form');
		assert.equal(categoryField.selected, expectedPropValues.category, 'Category value synced in properties form');
		assert.equal(subCategoryField.selected, expectedPropValues.subCategory, 'Sub Category value synced in properties form');
		assert.equal(itemCategoryField.selected, expectedPropValues.itemCategory, 'Item Category value synced in properties form');
		assert.deepEqual(plannedStartDateField.selected, expectedPropValues.plannedStartDate, 'Planned Start Date value synced in properties form');
		assert.deepEqual(plannedEndDateField.selected, expectedPropValues.plannedEndDate, 'Planned End Date value synced in properties form');

		// Apply conflict
		await FormUtils.applyFieldIncomingChange('priority');
		await FormUtils.applyFieldIncomingChange('status');
		await FormUtils.applyFieldIncomingChange('responderId');

		priorityField = await FormUtils.getDataForField('priority', true);
		statusField = await FormUtils.getDataForField('status', true);
		agentField = await FormUtils.getDataForField('responderId', true);

		assert.equal(priorityField.selected, expectedPropValues.priorityName, 'Priority value synced in properties form');
		assert.equal(statusField.selected, expectedPropValues.statusName, 'Status value synced in properties form');
		assert.equal(agentField.selected, expectedPropValues.ownerId, 'Agent value synced in properties form');
	});

	test('[AAR]: auto refresh notifications on change custom properties should get reflected on property form', async function (assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
			}
		};

		const rtsSetup = this.owner.factoryFor('service:sockets.tcpr-details-rts-setup');
		const rtsService = rtsSetup.create();
		rtsService.rtsHandler.setContext('change', '3');

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

		let dbData = this.server.db.changes.find(3);

		stubCurrentUser({ privileges: ['view_changes'], scoped_privileges: { 0: ['view_changes'] } });

		let expectedCustomFieldValues = generateExpectedCustomPayloadForAutoRefresh.bind(this)(NOTIFICATIONS.change_custom_props_user_update);

		await renderComponent.bind(this)(true, { customFields: { custom_text: 'test', custom_paragraph: 'test', custom_checkbox: true } });

		// modifying data in DB post rendering the component to mimic textual field sync through AAR
		dbData.custom_fields.custom_text = 'test';
		dbData.custom_fields.custom_paragraph = 'test';

		rtsService.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS.change_custom_props_user_update);
		await settled();

		let customText = PropertyFormConfig.customTextFieldVal;
		let customPara = PropertyFormConfig.customParaFieldVal;
		let customCheckbox = PropertyFormConfig.customCheckBoxFieldVal;
		let customDropdown = await FormUtils.getDataForField('customFields.custom_dropdown', true, null, true);

		assert.equal(customText, dbData.custom_fields.custom_text, 'custom text field synced in properties form from DB')
		assert.equal(customPara, dbData.custom_fields.custom_paragraph, 'custom para field synced in properties form from DB');
		assert.true(customCheckbox, 'custom check box field synced in properties form');
		assert.equal(customDropdown.selected, expectedCustomFieldValues['custom_dropdown'], 'custom dropdown field synced in properties form');
	});

	test('[AAR]: We should throw flash message when change type changes', async function (assert) {
		stubCurrentUser({ privileges: ['view_changes'], scoped_privileges: { 0: ['view_changes'] } });
		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');
		const rtsSetup = this.owner.factoryFor('service:sockets.tcpr-details-rts-setup');
		const rtsService = rtsSetup.create();
		rtsService.rtsHandler.setContext('change', '3');
		const warningFlashMessageSpy = spyFlashMessage('warning');
		const routeRefreshSpy = sinon.spy();
		class MockChangeShowRoute extends Service {
			refresh() {
				routeRefreshSpy();
			}
		}

		this.owner.register('route:changes.show', MockChangeShowRoute);

		await renderComponent.bind(this)();

		rtsService.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS.change_change_type_user_update);
		await settled(); // wait added as few props getting updated in next run
		assert.ok(warningFlashMessageSpy.calledOnce, 'toaster message shown');

	});

});
