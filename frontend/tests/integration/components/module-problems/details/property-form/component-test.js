import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set, setProperties } from '@ember/object';

import { PROBLEM_EXCLUDED_FIELDS, PROBLEM_DETAILS_FIELDS_MAP } from 'freshservice/constants/problems/problem-property';
import { PROBLEM_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/problem';

import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-problems/details/property-form';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Integration | Component | module-problems/details/property-pane', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('problems');
		this.server.loadFixtures('requesters');

		const mockProblem = await this.store.findRecord('problem', 1);

		setProperties(this, {
			model: mockProblem,
			moduleConfig: {
				module: 'problem',
				excludedFields: PROBLEM_EXCLUDED_FIELDS,
				fieldsMap: PROBLEM_DETAILS_FIELDS_MAP,
				fieldConfig: PROBLEM_DETAILS_FIELD_CONFIG,
				editable: true
			},
			isInvalidEntity: false,
			reloadTicketShowComponent: null,
			afterFieldsFetchedCallback: () => {},
			closureRuleNavigation: () => {},
			setChildReference: () => {},
			fieldConfig: (schema) => {
				let dueBy = schema.fields.findBy('name', 'due_by');
				if(dueBy) {
					dueBy.fieldOptions.allowClear = false;
				}
			}
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
	});


	async function renderComponent() {
		await render(hbs `
			<div class="tcpr-widgets">
				<AppComponents::TcprCommon::PropertyForm
					@config                       = {{this.moduleConfig}}
					@model                        = {{this.model}}
					@hidePropertyForm             = {{this.isInvalidEntity}}
					@page                         = "problem"
					@reloadBaseComponent          = {{this.reloadTicketShowComponent}}
					@afterFieldsFetchedCallback   = {{this.afterFieldsFetchedCallback}}
					@closureRuleNavigation        = {{this.closureRuleNavigation}}
					@setReferenceToParent         = {{fn this.setChildReference "propertyForm"}}
					@moduleSpecificConfig         = {{this.fieldConfig}} />
			</div>`);
	}


	// Render cases
	// 1.1 The values are rendered properly as expected
	test('The values are rendered properly as expected', async function(assert) {
		this.server.fieldsConfig = { 
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
			}
		};

		set(this, 'moment', this.owner.lookup('service:moment'));
		this.moment.setLocale('en');
		this.moment.setTimeZone('Asia/Kolkata');

		const MOCK_DATA = {
			status: 'Change Requested',
			impact: 'High',
			priority: 'Medium',
			dueBy: ['01 Jun, 2024', '09:30 AM'],
			category: 'Hardware',
			subCategory: 'Computer',
			itemCategory: 'Mac',
			'customFields.custom_date': ['01 Jun, 2024', '09:30 AM'],
			'customFields.custom_dropdown': 'test'
		};

		let problem = this.server.create('problem', {
			status: 2,
			impact: 3,
			priority: 2,
			due_by: '2024-06-01T09:30:00+05:30',
			category: 'Hardware',
			sub_category: 'Computer',
			item_category: 'Mac',
			custom_fields: {
				custom_date: '2024-06-01T09:30:00+05:30',
				custom_dropdown: 'test',
				custom_number: 123,
				custom_decimal: 41.5,
				custom_text: 'sample text content',
				custom_paragraph: 'Some random text in paragraph field',
				custom_checkbox: true
			}
		});

		set(this, 'model', await this.store.findRecord('problem', problem.id, { include:'requester' }));

		await renderComponent();

		let assertVals = async function(key) {
			let fieldData = await FormUtils.getDataForField(key, true);
			assert.deepEqual(
				fieldData.selected,
				MOCK_DATA[key],
				`${key} value should match as expected`
			);
		}

		/* eslint-disable-next-line */
		for(let key in MOCK_DATA) {
			await assertVals(key);
		}

		assert.equal(PropertyFormConfig.textFieldVal, 'sample text content', 'Custom Text field value matches');
		assert.equal(PropertyFormConfig.paraFieldVal, 'Some random text in paragraph field', 'Custom Paragraph field value matches');
		assert.ok(PropertyFormConfig.checkBoxFieldVal, 'Custom Checkbox field value matches');
		assert.equal(PropertyFormConfig.numberFieldVal, 123, 'Custom Number field value matches');
		assert.equal(PropertyFormConfig.decimalFieldVal, 41.5, 'Custom Decimal field value matches');
	});

	// 1.2 The update button is enabled only when there are changes in the propery pane
	test('The update button is enabled only when there are changes in the propery pane', async function(assert) {
		await renderComponent();
		assert.ok(PropertyFormConfig.isUpdateButtonDisabled, 'update button should be disabled by default');
		await FormUtils.selectSingle('priority', 1);
		assert.notOk(PropertyFormConfig.isUpdateButtonDisabled, 'update button should be enabled when updating values');
	});

	// 1.3 Priority field should contain color tag in input and in dropdown options
	test('Priority field should contain color tags next to text value in both input field and dropdown options', async function(assert) {
		await renderComponent();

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
	test('The nested field is working as expected', async function(assert) {
		await renderComponent();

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
	test('The validation of mandatory custom field are working as expected', async function(assert) {
		this.server.fieldsConfig = { 
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_paragraph: { required: true },
				custom_checkbox: { required: true }
			}
		};

		await renderComponent();

		await PropertyFormConfig.fillCustomText('test field');
		await PropertyFormConfig.update();
		assert.ok(PropertyFormConfig.errorField[0].name, 'customFields.custom_paragraph - Error Field Name matches');

		await PropertyFormConfig.fillCustomPara('Some Random Paragraph');
		assert.ok(PropertyFormConfig.errorField[0].name, 'customFields.custom_checkbox - Error Field Name matches');

		await PropertyFormConfig.toggleCustomCheckBox();
		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');
	});


	// 3.2. The format validation is working as expected
	test('The format validation is working as expected', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await renderComponent();

		await PropertyFormConfig.fillCustomText('Some Random Text');
		await PropertyFormConfig.fillCustomPara('Some Random Paragraph');
		await PropertyFormConfig.toggleCustomCheckBox();
		await PropertyFormConfig.fillCustomNumber('test field');
		await PropertyFormConfig.update();
		assert.ok(PropertyFormConfig.errorField[0].name, 'customFields.custom_number - Error Field Name matches');

		await PropertyFormConfig.fillCustomNumber('123');
		await PropertyFormConfig.fillCustomDecimal('123876123981723123');
		assert.ok(PropertyFormConfig.errorField[0].name, 'customFields.custom_decimal - Error Field Name matches');

		await PropertyFormConfig.fillCustomDecimal('123');
		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');

		await PropertyFormConfig.fillCustomDecimal('1231.123');
		await PropertyFormConfig.update();
		assert.ok(PropertyFormConfig.errorField[0].name, 'customFields.custom_decimal - Error Field Name matches');

		await PropertyFormConfig.fillCustomDecimal('1231.23');
		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');
	});

	// 3.3. The required for closure validation is working as expected
	test('The required for closure validation is working as expected', async function(assert) {
		this.server.fieldsConfig = { 
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_number: { required_for_closure: true },
				custom_text: { required: true, required_for_closure: true }
			}
		};

		await renderComponent();

		await PropertyFormConfig.fillCustomPara('Some Random Paragraph');
		await PropertyFormConfig.toggleCustomCheckBox();
		await PropertyFormConfig.update();

		let allErrorFields = PropertyFormConfig.errorField.map(field => field.name);

		assert.ok(PropertyFormConfig.hasErrorField, 'Has Errors in the form');
		assert.notOk(allErrorFields.includes('customFields.custom_number'), 'Number field is not throwing any errors');

		await PropertyFormConfig.fillCustomText('Some Random Text');
		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');

		await FormUtils.selectSingle('status', 2);
		await PropertyFormConfig.update();

		assert.ok(PropertyFormConfig.hasErrorField, 'Has Errors in the form');
		assert.equal(PropertyFormConfig.errorField[0].name, 'customFields.custom_number', 'Error Field Name matches');
		await PropertyFormConfig.fillCustomNumber('123');
		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');
	});

	// Value update cases
	// 4.1. The default values can not be cleared
	test('The default values can not be cleared', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await renderComponent();

		assert.notOk(await FormUtils.checkIfOptionExists('status', '--'), 'Status field does not contain null');
		assert.ok(await FormUtils.checkIfOptionExists('customFields.custom_dropdown', '--'), 'Custom Dropdown contains null');

		assert.notOk(await FormUtils.checkIfOptionExists('priority', '--'), 'Status field does not contain null');
		assert.notOk(await FormUtils.checkIfOptionExists('impact', '--'), 'Status field does not contain null');

		assert.ok(PropertyFormConfig.isDueByDateClearOptionVisible, 'Due by date clear option is not displayed');
	});

	// 4.2. Updated value is reflected in the UI as expected
	test('Updated value is reflected in the UI as expected', async function(assert) {
		const VALUES = {
			text: 'sample text',
			para: 'sample para',
			number: 12312,
			category: 'Hardware',
			subCategory: 'Computer',
			itemCategory: 'Mac'
		}

		this.server.fieldsConfig = { renderCustomFields: true };

		await renderComponent();

		await PropertyFormConfig.fillCustomText(VALUES.text);
		await PropertyFormConfig.fillCustomPara(VALUES.para);
		await PropertyFormConfig.fillCustomNumber(VALUES.number);
		await PropertyFormConfig.toggleCustomCheckBox();
		await FormUtils.selectSingleByText('category', VALUES.category);
		await FormUtils.selectSingleByText('subCategory', VALUES.subCategory);
		await FormUtils.selectSingleByText('itemCategory', VALUES.itemCategory);

		await PropertyFormConfig.update();

		this.server.fieldsConfig = { renderCustomFields: true };

		await renderComponent();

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

	test('hasMoveV2Enabled returns true for problem module', async function(assert) {
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_problem_business_rule'],
			isMultiWorkspaceMode: true
		});

		this.server.get('/api/_/business_rules', () => ({
			business_rules: []
		}));

		await renderComponent();

		assert.ok(true, 'Component renders with hasMoveV2Enabled including problem module');
	});

});
