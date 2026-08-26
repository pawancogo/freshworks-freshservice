import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { waitFor, settled, triggerEvent, fillIn } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import CustomFields from 'freshservice/tests/pages/components/module-service-request/fields';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { dataWithDelay } from 'freshservice/tests/lib/utils';
import sinon from 'sinon';

import { decodeJWT }  from 'freshservice/tests/helpers/decode-jwt';

import SERVICE_ITEMS from 'freshservice/mirage/fixtures/service-items';

const ITEMS = {
	ALL_VISIBLE_ITEM	: 999,
	BR_HW_ITEM          : 500,
	ADOBE_IND           : 74,
	LOANER_ITEM         : 87,
	SI_WITH_BUNDLE		: 73,
	FORMULA_ITEM        : 239,
}

const FILTERED_ITEMS = SERVICE_ITEMS.filter(item => Object.values(ITEMS).includes(item.id));

const customFieldPrefix = 'customField.sr_';

//Todo: Move this to a fixture file or create factories
const BUSINESS_RULES = {
	ATTACHMENT_MANDATE_IF_NOT_EMPTY: {
		business_rules: [
			{
				id: 26,
				created_at: '2026-02-01T10:02:16-05:00',
				updated_at: '2026-02-02T03:47:23-05:00',
				name: 'If attachment is not empty, mandate single text custom field',
				workspace_id: 2,
				module_type: 'service_request',
				item_id: 239,
				user_type: 'agent',
				form_type: 'new_form',
				state: 'active',
				rule_type: 'client_side',
				description: '',
				condition_data: {
					all: [
						{
							name: 'customField.cf_custom_attachment',
							operator: 'is_not_empty',
							field_type: 'no_value',
							evaluate_on: 'service_request'
						}
					]
				},
				action_data: {
					action: [
						{
							name: ['customField.cf_single_text_custom_field'],
							property: 'mandate'
						}
					]
				},
				is_reversible: true,
				is_validation: false
			}
		],
		user: { first_name: 'Support', email: 'sample@freshservice.com' }
	},
	ATTACHMENT_MANDATE_IF_EMPTY: {
		business_rules: [
			{
				id: 25,
				created_at: '2026-02-01T10:02:16-05:00',
				updated_at: '2026-02-02T03:47:23-05:00',
				name: 'If attachment is empty, mandate single text custom field',
				workspace_id: 2,
				module_type: 'service_request',
				item_id: 239,
				user_type: 'agent',
				form_type: 'new_form',
				state: 'active',
				rule_type: 'client_side',
				description: '',
				condition_data: {
					all: [
						{
							name: 'customField.cf_custom_attachment',
							operator: 'is_empty',
							field_type: 'no_value',
							evaluate_on: 'service_request'
						}
					]
				},
				action_data: {
					action: [
						{
							name: ['customField.cf_single_text_custom_field'],
							property: 'mandate'
						}
					]
				},
				is_reversible: true,
				is_validation: false
			}
		],
		user: { first_name: 'Support', email: 'sample@freshservice.com' }
	},
	HIDE_FORMULA_RTE_ATTACHMENT: {
		business_rules: [
			{
				id: 30,
				created_at: '2026-02-01T10:02:16-05:00',
				updated_at: '2026-02-02T03:47:23-05:00',
				name: 'Hide formula, RTE, and attachment fields on load',
				workspace_id: 2,
				module_type: 'service_request',
				item_id: 239,
				user_type: 'agent',
				form_type: 'new_form',
				state: 'active',
				rule_type: 'client_side',
				description: '',
				condition_data: { all: [] },
				action_data: {
					action: [
						{ name: ['customField.cf_simple_concat_formula'], property: 'hide' },
						{ name: ['customField.cf_custom_rte'], property: 'hide' },
						{ name: ['customField.cf_custom_attachment'], property: 'hide' }
					]
				},
				is_reversible: false,
				is_validation: false
			}
		],
		user: { first_name: 'Support', email: 'sample@freshservice.com' }
	},
	HIDE_ATTACHMENT_ON_TEXT: {
		business_rules: [
			{
				id: 32,
				name: 'Hide attachment when text field contains hide',
				workspace_id: 2,
				module_type: 'service_request',
				item_id: 239,
				user_type: 'agent',
				form_type: 'new_form',
				state: 'active',
				rule_type: 'client_side',
				condition_data: {
					all: [
						{
							name: 'customField.cf_single_text_custom_field',
							value: 'hide',
							operator: 'contains',
							field_type: 'custom_text',
							evaluate_on: 'service_request'
						}
					]
				},
				action_data: {
					action: [{ name: ['customField.cf_custom_attachment'], property: 'hide' }]
				},
				is_reversible: true,
				is_validation: false
			}
		],
		user: { first_name: 'Support', email: 'sample@freshservice.com' }
	},
	HIDE_FORMULA: {
		business_rules: [
			{
				id: 31,
				name: 'Hide formula field on load',
				workspace_id: 2,
				module_type: 'service_request',
				item_id: 239,
				user_type: 'agent',
				form_type: 'new_form',
				state: 'active',
				rule_type: 'client_side',
				condition_data: { all: [] },
				action_data: {
					action: [
						{
							name: ['customField.cf_simple_concat_formula'],
							property: 'hide'
						}
					]
				},
				is_reversible: false,
				is_validation: false
			}
		],
		user: { first_name: 'Support', email: 'sample@freshservice.com' }
	},
	FORMULA_VALIDATION_ON_SUBMISSION: {
		business_rules: [{
			id: 28,
			workspace_id: 2,
			item_id: ITEMS.FORMULA_ITEM,
			name: 'if formula contains test, do a validate form on submission',
			module_type: 'service_request',
			user_type: 'agent',
			form_type: 'new_form',
			state: 'active',
			rule_type: 'client_side',
			is_validation: true,
			is_reversible: true,
			condition_data: {
				all: [{
					name: 'customField.simple_concat_formula',
					value: 'low',
					operator: 'contains',
					field_type: 'custom_text',
					evaluate_on: 'service_request'
				}]
			},
			action_data: {
				action: [{
					name: ['validate form on submission message'],
					property: 'message'
				}]
			}
		}],
		user: {
			first_name: 'Support',
			email: 'sample@freshservice.com'
		}
	}
};

module('Integration | Component | module-service-request | detail - Business rules', async function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('service-items');
		this.server.loadFixtures("users");

		const serviceItems = FILTERED_ITEMS.map(item => ({
			...item,
			workspace_id: 2
		}));
		this.store.pushPayload({'service-items': serviceItems});

		const TEST_ACCOUNT = {
			features: ['business_rules'],
		};
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.afterEach(async function() {
		await this.store.unloadAll();

		this.owner.destroy('service:store');
		this.owner.destroy('service:current-account');
	});

	async function renderComponent(testInstance, itemId = ITEMS.ALL_VISIBLE_ITEM) {
		let model = testInstance.store.peekRecord('service-item', itemId);
		testInstance.set('model', model);

		await render(hbs`
			<div id='new-sr-sidebar'></div>
			<ModuleServiceRequest::Detail 
				@item={{this.model}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo='new-sr-sidebar'
				@wormholeBtnsTo='sr-btn-container' />
			<section class='btn-container flex' id='sr-btn-container'></section>
		`);
	}

	// 1
	test('Enable "SR - Business rules" and Verify BR action', async function (assert) {
		await renderComponent(this);

		await FormFields.autocompleteSelectMultiple('customField.sr_custom_department_lookup', 'Sales', '0');
		let deptLookupField = await FormFields.getDataForField('customField.sr_custom_department_lookup', true);
		
		assert.notEqual(deptLookupField.selected, 'Sales', '[Department Lookup] field has valid selected state w.r.t BR action');
		assert.false(CatalogDetail.attachmentVisible, 'Attachment is hidden by BR');
	});

	//2
	test('BR on HW - Fill diff type fields & Mandate attachment', async function (assert) {
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated on initial load');
		await CustomFields.fillBrHwFieldText('Text');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 1');
		await CustomFields.fillBrHwFieldPara('description');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 2');
		//await CustomFields.toggleBrHwFieldChkBox();
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 3');
		await CustomFields.fillBrHwFieldNoField('5');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 4');
		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_field_with_choices`, 0);
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 5');
		//await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}custom_dropdown_field_with_locations_lookup`, 0);
		await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}custom_multi_dropdown_field_with_choices`, 0);
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 6');
		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}custom_date_amp_time_field`, '00', 2023, '2023-01-26');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 7');
		await FormFields.selectSingle(`${customFieldPrefix}country`, 0);
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 8');
		await FormFields.selectSingle(`${customFieldPrefix}cd_04_state`, 0);
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 9');
		await CustomFields.fillBrHwFieldDecimal('3.2');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 10');
		await CustomFields.fillBrHwFieldUrl('https://www.google.com');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is not mandated at step 11');
		await CustomFields.fillBrHwQty(4);
		
		assert.ok(CustomFields.isBrHwAttachmentMandatory, 'Attachment is mandated via BR');

	});

	//3
	test('BR on HW - url "starts with" & "date is not x days away" rule && disable nested(all levels)', async function (assert) {
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');
		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_field_with_choices`, 1);//To open dynamic section fields
		
		assert.notOk(CustomFields.brHwFieldNestDDDisabled, 'Custom Nested DD Field is enabled on load');

		await FormFields.selectSingle(`${customFieldPrefix}country`, 0);//Selecting India
		assert.notOk(CustomFields.brHwFieldNestDDL2Disabled, 'Custom Nested DD L2 Field is enabled on load');
		await FormFields.selectSingle(`${customFieldPrefix}cd_04_state`, 0); //Selecting Tamil Nadu
		assert.notOk(CustomFields.brHwFieldNestDDL3Disabled, 'Custom Nested DD L3 Field is enabled on load');

		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days').format('YYYY-MM-DD');
		const nextDayArr = nextDay.split('-');

		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}custom_date_amp_time_field`, nextDayArr[1]-1, nextDayArr[0], nextDay);
		await CustomFields.fillBrHwFieldUrl('www.google.com');

		assert.ok(CustomFields.brHwFieldNestDDDisabled, 'Custom Nested DD Field is disabled by BR');
		assert.ok(CustomFields.brHwFieldNestDDL2Disabled, 'Custom Nested DD L2 Field is disabled by BR');
		assert.ok(CustomFields.brHwFieldNestDDL3Disabled, 'Custom Nested DD L3 Field is disabled by BR');
	});

	//4
	test('BR on HW - date "is" rule && hiding/showing multiple fields', async function (assert) {
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');
		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_field_with_choices`, 1);//To open dynamic section fields

		let contentFieldEl = this.element.querySelector('[data-test-field-name="sr-form"] .static-rich-text-field');
		
		assert.ok(CustomFields.brHwFieldTextVisible, 'Custom Text Field is visible on load');
		assert.ok(CustomFields.brHwFieldParaVisible, 'Custom Para Field is visible on load');
		assert.ok(CustomFields.brHwFieldChkBoxVisible, 'Custom Checkbox Field is visible on load');
		assert.ok(CustomFields.brHwFieldNoFieldVisible, 'Custom Number Field is visible on load');
		assert.ok(CustomFields.brHwFieldDDVisible, 'Custom DD Field is visible on load');
		assert.ok(CustomFields.brHwFieldDyParaVisible, 'Custom Dynamic Para Field is visible on load');
		assert.ok(CustomFields.brHwFieldDyDateVisible, 'Custom Dynamic Date Field is visible on load');
		assert.ok(CustomFields.brHwFieldDyDateTimeVisible, 'Custom Dynamic Date Time Field is visible on load');
		assert.ok(CustomFields.brHwFieldDyChkBoxVisible, 'Custom Dynamic Checkbox Field is visible on load');
		assert.ok(CustomFields.brHwFieldLookUpDDVisible, 'Custom Lookup DD Field is visible on load');
		assert.ok(CustomFields.brHwFieldMultiDDVisible, 'Custom Multi DD Field is visible on load');
		assert.ok(CustomFields.brHwFieldDecimalVisible, 'Custom Decimal Field is visible on load');
		assert.ok(CustomFields.brHwFieldNestDDVisible, 'Custom Nested DD Field is visible on load');
		assert.ok(CustomFields.brHwFieldUrlVisible, 'Custom URL Field is visible on load');
		assert.ok(CustomFields.brHwAttachmentVisible, 'Attachment is visible on load');
		assert.notEqual(contentFieldEl.textContent.trim(), '', 'Content field is visible on load');

		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}custom_date_amp_time_field`, '00', 2023, '2023-01-01');

		assert.notOk(CustomFields.brHwFieldTextVisible, 'Custom Text Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldParaVisible, 'Custom Para Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldChkBoxVisible, 'Custom Checkbox Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldNoFieldVisible, 'Custom Number Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldDDVisible, 'Custom DD Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldDyParaVisible, 'Custom Dynamic Para Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldDyDateVisible, 'Custom Dynamic Date Field is visible on load');
		assert.notOk(CustomFields.brHwFieldDyDateTimeVisible, 'Custom Dynamic Date Time Field is visible on load');
		assert.notOk(CustomFields.brHwFieldDyChkBoxVisible, 'Custom Dynamic Checkbox Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldLookUpDDVisible, 'Custom Lookup DD Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldMultiDDVisible, 'Custom Multi DD Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldDecimalVisible, 'Custom Decimal Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldNestDDVisible, 'Custom Nested DD Field is hidden by BR');
		assert.notOk(CustomFields.brHwFieldUrlVisible, 'Custom URL Field is hidden by BR');
		assert.notOk(CustomFields.brHwAttachmentVisible, 'Attachment is hidden by BR');
		assert.equal(contentFieldEl.textContent.trim(), '', 'Content field is hidden by BR');

		await CustomFields.fillBrHwQty(1001);

		assert.ok(CustomFields.brHwFieldTextVisible, 'Custom Text Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldParaVisible, 'Custom Para Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldChkBoxVisible, 'Custom Checkbox Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldNoFieldVisible, 'Custom Number Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldDDVisible, 'Custom DD Field is made visible again by BR');
		assert.notOk(CustomFields.brHwFieldDyParaVisible, 'Custom Dynamic Para Field is made visible again by BR'); //Dy fields wont be in opened state(old state)
		assert.notOk(CustomFields.brHwFieldDyChkBoxVisible, 'Custom Dynamic Checkbox Field is made visible again by BR'); //Dy fields wont be in opened state(old state)
		assert.notOk(CustomFields.brHwFieldDyDateVisible, 'Custom Dynamic Date Field is visible on load'); //Dy fields wont be in opened state(old state)
		assert.notOk(CustomFields.brHwFieldDyDateTimeVisible, 'Custom Dynamic Date Time Field is visible on load'); //Dy fields wont be in opened state(old state)
		assert.ok(CustomFields.brHwFieldLookUpDDVisible, 'Custom Lookup DD Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldMultiDDVisible, 'Custom Multi DD Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldDecimalVisible, 'Custom Decimal Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldNestDDVisible, 'Custom Nested DD Field is made visible again by BR');
		assert.ok(CustomFields.brHwFieldUrlVisible, 'Custom URL Field is made visible again by BR');
		assert.ok(CustomFields.brHwAttachmentVisible, 'Attachment is made visible again by BR');
		assert.notEqual(contentFieldEl.textContent.trim(), '', 'Content field is made visible again by BR');

	});
	
	var fetchedUserDataForBrCount;
	function fetchUserDataForBrApi() {
		fetchedUserDataForBrCount = 0;
		this.server.post('/users/evaluate_br_conditions', (schema, request) => {
			fetchedUserDataForBrCount++;
			const userEmail = JSON.parse(request.requestBody).user_email;
			const user = schema.db.users.findBy({ email: userEmail });
			if (!user) {
				throw new Error(`Entity not found for user_email ${userEmail}`);
			}
			return {
				"27000007890": [null, null, true]
			};
		});
	}

	//5
	test('BR on HW - Multiple Rules on Req & Req_for fields || remove options action', async function (assert) {
		const CURRENT_USER = {
			userName: 'Support',
			userEmail: 'sample@freshservice.com',
			language: 'en'
		};

		stubCurrentUser(CURRENT_USER);
		fetchUserDataForBrApi.call(this);
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');

		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'First Choice'), 'First Choice exists under custom dropdown on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Second Choice'), 'Second Choice exists under custom dropdown on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Third Choice'), 'Third Choice exists under custom dropdown on load');

		await CatalogDetail.reqInfo.clickReqForCheckbox();
		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('testadam@gmail.com');

		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'First Choice'), 'First Choice doesnt exists under custom dropdown after BR execution');
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Second Choice'), 'Second Choice doesnt exists under custom dropdown after BR execution');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Third Choice'), 'Third Choice exists under custom dropdown after BR execution');

		assert.notEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was called for a valid requested_for email.');

		fetchedUserDataForBrCount = 0;
		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('invalid-email');
		await CatalogDetail.reqInfo.clickReqField();
		await CatalogDetail.reqInfo.fillReqField('invalid-email');

		assert.strictEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was not called again for an invalid requested_for email.');

		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('testadam@gmail.com');
		await CatalogDetail.reqInfo.clickReqField(); // to trigger fillReqForField blur

		assert.strictEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was not called again for an valid requested_for email if it had already been evaluated.');
	});

	//6
	test('BR on HW - any condition test && mandating multiple fields', async function (assert) {
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');
		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_field_with_choices`, 1);//To open dynamic section fields
		
		assert.notOk(CustomFields.brHwFieldTextMandated, 'Custom Text Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldParaMandated, 'Custom Para Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldChkBoxMandated, 'Custom Checkbox Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldNoFieldMandated, 'Custom Number Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldDDMandated, 'Custom DD Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldDyParaMandated, 'Custom Dynamic Para Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldDyChkBoxMandated, 'Custom Dynamic Checkbox Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldDateMandated, 'Custom Date Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldLookUpDDMandated, 'Custom Lookup DD Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldMultiDDMandated, 'Custom Multi DD Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldDecimalMandated, 'Custom Decimal Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldNestDDMandated, 'Custom Nested DD Field is non mandatory on load');
		assert.notOk(CustomFields.brHwFieldUrlMandated, 'Custom URL Field is non mandatory on load');
		assert.notOk(CustomFields.isBrHwAttachmentMandatory, 'Attachment is non mandatory on load');

		await CustomFields.fillBrHwQty(10);

		assert.ok(CustomFields.brHwFieldTextMandated, 'Custom Text Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldParaMandated, 'Custom Para Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldChkBoxMandated, 'Custom Checkbox Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldNoFieldMandated, 'Custom Number Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldDDMandated, 'Custom DD Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldDyParaMandated, 'Custom Dynamic Para Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldDyChkBoxMandated, 'Custom Dynamic Checkbox Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldDateMandated, 'Custom Date Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldLookUpDDMandated, 'Custom Lookup DD Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldMultiDDMandated, 'Custom Multi DD Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldDecimalMandated, 'Custom Decimal Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldNestDDMandated, 'Custom Nested DD Field is mandated via BR');
		assert.ok(CustomFields.brHwFieldUrlMandated, 'Custom URL Field is mandated via BR');
		assert.ok(CustomFields.isBrHwAttachmentMandatory, 'Attachment is mandated via BR');
	});

	//7
	test('BR on HW - checkbox is "selected" - default mandate fields are non mandated && set options for dynamic section parent dropdown', async function (assert) {
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');

		assert.ok(CustomFields.brHwFieldManTextMandated, 'Custom Default Mandatory Text Field is mandatory on load');
		assert.ok(CustomFields.brHwFieldManDateMandated, 'Custom Default Mandatory Date Field is mandatory on load');

		//dynamic section parent(trigger) dropdown field
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'First Choice'), 'First Choice exists under sec dd on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Second Choice'), 'Second Choice exists under sec dd country on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Third Choice'), 'Third Choice exists under sec dd country on load');

		await CustomFields.toggleBrHwFieldChkBox();

		assert.notOk(CustomFields.brHwFieldManTextMandated, 'Custom Default Mandatory Text Field is non mandated via BR');
		assert.notOk(CustomFields.brHwFieldManDateMandated, 'Custom Default Mandatory Date Field is non mandated via BR');

		//dynamic section parent(trigger) dropdown field
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'First Choice'), 'First Choice does not exists under sec dd after BR');
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Second Choice'), 'Second Choice does not exists under sec dd country after BR');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'Third Choice'), 'Third Choice exists under sec dd country after BR');

	});

	//8
	test('BR on HW - dynamic field condition && set options for nested field', async function (assert) {
		const CURRENT_USER = {
			userName: 'Support',
			userEmail: 'sample@freshservice.com',
			language: 'en'
		};

		stubCurrentUser(CURRENT_USER);
		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');

		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days');
		const nextDate = nextDay.format('YYYY-MM-DD');
		const nextDateArr = nextDate.split('-');

		//filling up for date field comparison condition
		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}custom_date_amp_time_field`, nextDateArr[1]-1, nextDateArr[0], nextDate);

		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_field_with_choices`, 1);//To open dynamic section fields

		//3 level nested field
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}country`, 'India'), 'India exists under country on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}country`, 'Australia'), 'Australia exists under country on load');

		await FormFields.selectSingle(`${customFieldPrefix}country`, 0); //Selecting India

		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_04_state`, 'Tamil Nadu'), 'TN exists under India on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_04_state`, 'Andhra Pradesh'), 'AP exists under India on load');

		await FormFields.selectSingle(`${customFieldPrefix}cd_04_state`, 0); //Selecting Tamil Nadu

		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_03_city`, 'Chennai'), 'Chennai exists under TN on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_03_city`, 'Coimbatore'), 'Coimbatore exists under TN on load');

		//2 level nested field
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}transport_ways`, 'Waterways'), 'Waterways exists under transport on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}transport_ways`, 'Airways'), 'Airways exists under transport on load');

		await FormFields.selectSingle(`${customFieldPrefix}transport_ways`, 1); //Selecting Airways

		assert.ok(CustomFields.brHwField2LvlNestDDVisible, 'Airways 2nd level dropdown is visible');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_08_sub_category_ways`, 'Aeroplane'), 'Aeroplane exists under waterwats on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_08_sub_category_ways`, 'Helicopter'), 'Helicopter exists under waterways on load');

		//BR action
		await CustomFields.toggleBrHwFieldDyChkBox();
		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}dynamic_section_date_only_field_1`, '01', 2023, '2023-02-20');


		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}dynamic_section_date_amp_time_field_1`, '01', 2023, '2023-02-20');//checking for date placeholder condn not satisfying
		assert.ok(CustomFields.brHwField2LvlNestDDVisible, 'Airways 2nd level dropdown is still visible - with a placeholde date field condn failing');

		const dayAfterTom = moment.moment(new Date()).add(2, 'days');
		const dayAfterTmrwDate = dayAfterTom.format('YYYY-MM-DD');
		const dayAfterTmrwDateArr = dayAfterTmrwDate.split('-');

		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}dynamic_section_date_amp_time_field_1`, dayAfterTmrwDateArr[1]-1, dayAfterTmrwDateArr[0], dayAfterTmrwDate);

		//3 level nested field
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}country`, 'India'), 'India exists under country after BR');
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}country`, 'Australia'), 'Australia doesnt exists under country after BR');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_04_state`, 'Tamil Nadu'), 'TN exists under India after BR');
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_04_state`, 'Andhra Pradesh'), 'AP doesnt exists under India after BR');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_03_city`, 'Chennai'), 'Chennai exists under TN after BR');
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_03_city`, 'Coimbatore'), 'Coimbatore doesnt exists under TN after BR');

		//2 level nested field
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}transport_ways`, 'Waterways'), 'Waterways exists under transport after BR');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}transport_ways`, 'Airways'), 'Airways exists under transport after BR');

		await FormFields.selectSingle(`${customFieldPrefix}transport_ways`, 1); //Selecting Airways

		assert.notOk(CustomFields.brHwField2LvlNestDDVisible, 'Airways 2nd level dropdown is hidden after set options via BR');

		//2 level nested field is mandatory by default
		assert.ok(CustomFields.brHwFieldManNestedDDMandated, 'Nested field is mandatory by default');

		let BRExcludesToken = '';
		this.server.post('/api/_/catalog/service-items/:id/place-request', (schema, request) => {
			BRExcludesToken = JSON.parse(request.requestBody).br_validation_excludes;
			let response = {
				service_request: {}
			};
			response.service_request.id = 30;
			return response
		});

		await CustomFields.fillBrManTextField('Text');
		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}custom_mandatory_date_time_field`, '00', 2023, '2023-01-01');
		await CatalogDetail.placeReq();

		let BR_excludes_obj = await decodeJWT(BRExcludesToken);
		assert.ok(BR_excludes_obj[ITEMS.BR_HW_ITEM].optional.includes('cf_08_sub_category_ways_1'), '2nd level nested field is added to br_excludes optional, since its hidden via BR');

		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_field_with_choices`, 0);//To close dynamic section fields

		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}country`, 'Australia'), 'Australia exists under country after BR reversal due to clearing section disappearing');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_04_state`, 'Andhra Pradesh'), 'AP doesnt exists under India after BR reversal due to clearing section disappearing');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}cd_03_city`, 'Coimbatore'), 'Coimbatore exists under TN after BR reversal due to clearing section disappearing');

		assert.ok(CustomFields.brHwField2LvlNestDDVisible, 'Airways 2nd level dropdown is visible after BR reversal due to clearing section disappearing');
	});

	//9
	test('BR on HW - nested field "is" && enable/disable multiple fields', async function (assert) {
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');
		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_field_with_choices`, 1);//To open dynamic section fields

		await FormFields.selectSingle(`${customFieldPrefix}country`, 0);//Selecting India
		await FormFields.selectSingle(`${customFieldPrefix}cd_04_state`, 0); //Selecting Tamil Nadu
		await FormFields.selectSingle(`${customFieldPrefix}cd_03_city`, 1); //Selecting Coimbatore

		assert.equal(CustomFields.brHwFieldTextDisabled, 'disabled', 'Custom Text Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldParaDisabled, 'disabled', 'Custom Para Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldChkBoxDisabled, 'disabled', 'Custom Checkbox Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldNoFieldDisabled, 'disabled', 'Custom Number Field is disabled by BR');
		assert.ok(CustomFields.brHwFieldDDDisabled, 'Custom DD Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldDyParaDisabled, 'disabled', 'Custom Dynamic Para Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldDyChkBoxDisabled, 'disabled', 'Custom Dynamic Checkbox Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldDyDateDisabled, 'disabled', 'Custom Dynamic Date Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldDyDateTimeDisabled, 'disabled', 'Custom Dynamic Date Time Field is disabled by BR');
		assert.ok(CustomFields.brHwFieldLookUpDDDisabled, 'Custom Lookup DD Field is disabled by BR');
		assert.ok(CustomFields.brHwFieldMultiDDDisabled, 'Custom Multi DD Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldDecimalDisabled, 'disabled', 'Custom Decimal Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldDateDisabled, 'disabled', 'Custom Date Field is disabled by BR');
		assert.equal(CustomFields.brHwFieldKWNoFieldDisabled, 'disabled', 'Custom Number Field with a Keyword name is disabled by BR');
		assert.ok(CustomFields.brHwAttachmentDisabled, 'Attachment is disabled by BR');

		await FormFields.selectSingle(`${customFieldPrefix}cd_03_city`, 0); //Selecting Chennai
		
		assert.notEqual(CustomFields.brHwFieldTextDisabled, 'disabled', 'Custom Text Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldParaDisabled, 'disabled', 'Cusptom Para Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldChkBoxDisabled, 'disabled', 'Custom Checkbox Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldNoFieldDisabled, 'disabled', 'Custom Number Field is enabled by BR');
		assert.notOk(CustomFields.brHwFieldDDDisabled, 'Custom DD Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldDyParaDisabled, 'disabled', 'Custom Dynamic Para Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldDyChkBoxDisabled, 'disabled', 'Custom Dynamic Checkbox Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldDyDateDisabled, 'disabled', 'Custom Dynamic Date Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldDyDateTimeDisabled, 'disabled', 'Custom Dynamic Date Time Field is enabled by BR');
		assert.notOk(CustomFields.brHwFieldLookUpDDDisabled, 'Custom Lookup DD Field is enabled by BR');
		assert.notOk(CustomFields.brHwFieldMultiDDDisabled, 'Custom Multi DD Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldDecimalDisabled, 'disabled', 'Custom Decimal Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldDateDisabled, 'disabled', 'Custom Date Field is enabled by BR');
		assert.notEqual(CustomFields.brHwFieldKWNoFieldDisabled, 'disabled', 'Custom Number Field with a Keyword name is enabled by BR');
		assert.notOk(CustomFields.brHwAttachmentDisabled, 'Attachment is enabled by BR');
		
	});

	//10
	test('BR on AI (condition with no `cf_` in formserv_field_name) - set/remove options of lookup fields | BR on keyword named field(ex : store,error,class)', async function (assert) {
		await renderComponent(this, ITEMS.ADOBE_IND);

		//single dropdown - lookup
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}department_lookup_dd`, 'Customer Support', 'Customer'), 'Customer Support exists under dept lookup dd on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}department_lookup_dd`, 'HR', 'HR'), 'HR Team exists under dept lookup dd on load');

		//multi dropdown - lookup
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}location_lookup_multi_dropdown`, 'China'), 'China exists under location lookup multi dd on load');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}location_lookup_multi_dropdown`, 'India'), 'India exists under location lookup multi dd on load');

		await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}adobe_multi_dd`, 1);

		//single dropdown - lookup
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}department_lookup_dd`, 'Customer Support', 'Customer'), 'Customer Support does not exists under dept lookup dd after BR set options');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}department_lookup_dd`, 'HR', 'HR'), 'HR Team exists under dept lookup dd after BR set options');
		//multi dropdown - lookup
		assert.notOk(await FormFields.checkIfOptionExists(`${customFieldPrefix}location_lookup_multi_dropdown`, 'China'), 'China does not exist under location lookup multi dd after BR set/remove options');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}location_lookup_multi_dropdown`, 'India'), 'India exists under location lookup multi dd after BR set/remove options');
	});

	//11
	test('BR on AI - BR without any condition works successfully', async function (assert) {
		await renderComponent(this, ITEMS.ADOBE_IND);

		assert.ok(CustomFields.AICstmDDFieldIsMandatory, 'Dropdown field is mandated');
	});

	//12
	test('BR on HW - Check if clearing the date field reverses BR', async function (assert) {
		await renderComponent(this, ITEMS.BR_HW_ITEM);

		await waitFor('.custom-fields');

		assert.ok(CustomFields.brHwFieldTextVisible, 'Custom Text Field is visible on load');

		await FormFields.calendarSelectAnySingleDate(`${customFieldPrefix}custom_date_amp_time_field`, '00', 2023, '2023-01-01');

		assert.notOk(CustomFields.brHwFieldTextVisible, 'Custom Text Field is hidden by BR');

		await CustomFields.brHwDateFieldClearBtn();

		assert.ok(CustomFields.brHwFieldTextVisible, 'Custom Text Field is visible due to date field clearing(BR reversal)');
	});

	//13
	test('BR on Loaner - Loaner item field conditions & Check for BR validate on Form submit', async function (assert) {
		const CURRENT_USER = {
			userName: 'Support',
			userEmail: 'sample@freshservice.com',
			language: 'en'
		};

		stubCurrentUser(CURRENT_USER);
		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.LOANER_ITEM);

		const dangerFlash = spyFlashMessage('danger');

		await FormFields.selectSingleByText('locationId', 'Canada');

		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days');
		const nextDate = nextDay.format('YYYY-MM-DD');
		const nextDateArr = nextDate.split('-');

		await FormFields.calendarSelectAnySingleDate('fromDate', nextDateArr[1]-1, nextDateArr[0], nextDate);

		const dayAfterTom = moment.moment(new Date()).add(3, 'days');
		const dayAfterTmrwDate = dayAfterTom.format('YYYY-MM-DD');
		const dayAfterTmrwDateArr = dayAfterTmrwDate.split('-');

		await FormFields.calendarSelectAnySingleDate('toDate', dayAfterTmrwDateArr[1]-1, dayAfterTmrwDateArr[0], dayAfterTmrwDate);

		await CatalogDetail.placeReq();

		assert.ok(dangerFlash.calledOnce, 'BR validation form error is thrown on submission');
	});

	/**
	 * BR :
	 *  - Condition : Custom Checkbox = [Not Selected]
	 *  - Action: Hide = [BundleItem (id=30)]
	 *  - is_reversible : true
	 */
	function createBusinessRule() {
		this.server.create('business-rule', 'forSrModule', 'asReversible', {
			workspace_id: 2,
			item_id: ITEMS.SI_WITH_BUNDLE,
			condition_data: {
				all: [{
					name: 'customField.cf_custom_checkbox', field_type: 'custom_checkbox',
					operator: 'not_selected', evaluate_on: 'service_request'
				}]
			},
			action_data: {
				action: [{ name: ['bundleitem_30'], property: 'hide' }],
			}
		});
	}
	
	/**
	 * The below APIs will return the data with some delay, to simulate the Network latency.
	 * Since during the parallel execution there is a race condition between different endpoints.
	 */
	function mockApiWithDelay(delay) {
		this.server.get('/api/_/ws/:id/business_rules', (schema) => {
			const data = {
				business_rules: schema.db.businessRules?.where({ item_id: ITEMS.SI_WITH_BUNDLE }),
				user: {}
			};
	
			return dataWithDelay(data, delay.businessRules);
		});
	
		this.server.get("/api/_/catalog/service-items/:id/additional-items", (schema) => {
			const childItems = schema.db.serviceItems.where(item => ['30','74'].includes(item.id));
			const meta = { total_items: childItems.length };
			const data = { service_items: childItems , meta };
	
			return dataWithDelay(data, delay.bundleItems);
		});
	}
	
	// We are assigned two bundle items ['30', '74'] for the Service item [ITEMS.SI_WITH_BUNDLE],
	// and based on the BR BundleItem (id=30) should be hidden and other one should be visible.
	const BUNDLE_ITEM_HIDDEN = '[data-test-id="child-item-accordion-item-30"]';
	const BUNDLE_ITEM_NOT_HIDDEN = '[data-test-id="child-item-accordion-item-74"]';

	//14. During page load, if the BR loaded after all the child components (AdditionalItems) rendered then
	//    BR will be applied including the child items as well.
	test('BR on SI with Bundle - when Bundle items loaded first and BR loaded with delay', async function (assert) {
		assert.expect(4);

		createBusinessRule.call(this);
		mockApiWithDelay.call(this, { bundleItems: 0, businessRules: 100 });

		await renderComponent(this, ITEMS.SI_WITH_BUNDLE);

		assert.dom(BUNDLE_ITEM_HIDDEN).exists({ count: 1 }).hasClass('hide');
		assert.dom(BUNDLE_ITEM_NOT_HIDDEN).exists({ count: 1 }).hasNoClass('hide');
	});

	//15. During page load, if the BR loaded before the child components (AdditionalItems) rendered then
	//    BR will be applied for the initial state alone. And then once the child items loaded then BR will be 
	//    processed once again for the newly loaded items.
	//    related bug --> https://freshworks.freshrelease.com/ws/FS/tasks/FS-142169
	test('BR on SI with Bundle - when BR loaded first and Bundle items loaded with delay', async function (assert) {
		assert.expect(4);

		createBusinessRule.call(this);
		mockApiWithDelay.call(this, { businessRules: 0, bundleItems: 100 });

		await renderComponent(this, ITEMS.SI_WITH_BUNDLE);

		assert.dom(BUNDLE_ITEM_HIDDEN).exists({ count: 1 }).hasClass('hide');
		assert.dom(BUNDLE_ITEM_NOT_HIDDEN).exists({ count: 1 }).hasNoClass('hide');
	});

	test('BR on SI with Bundle - when Bundle items loaded first and BR configures to disable and mandate the bundle item', async function (assert) {
		this.server.create('business-rule', 'forSrModule', {
			workspace_id: 2,
			item_id: ITEMS.SI_WITH_BUNDLE,
			condition_data: { all: null },
            action_data: { action: [{ name: ['bundleitem_74'], property: 'disable' }]},
		});
		this.server.create('business-rule', 'forSrModule', 'asReversible', {
			workspace_id: 2,
			item_id: ITEMS.SI_WITH_BUNDLE,
			condition_data: { all: [{ name: 'customField.cf_custom_checkbox', field_type: 'custom_checkbox', operator: 'selected', evaluate_on: 'service_request' }] },
            action_data: { action: [{ name: ['bundleitem_74'], property: 'mandate' }]},
			
		});
		mockApiWithDelay.call(this, { bundleItems: 0, businessRules: 100 });

		await renderComponent(this, ITEMS.SI_WITH_BUNDLE);

		await CustomFields.toggleSRParentChckBox();
		assert.ok(CustomFields.AIChildItemIsChecked, 'Adobe Indesign is checked by BR');
		await CustomFields.toggleSRParentChckBox();
		assert.notOk(CustomFields.AIChildItemIsChecked, 'Adobe Indesign is unchecked by BR');
	});

	function fetchUserDataBrsApi() {
		const rule = this.server.create('business-rule', {
			workspace_id: 2,
			condition_data: {
				all: [{ name: 'first_name', value: 'test', operator: 'does_not_contain', field_type: 'default_first_name', evaluate_on: 'requester' }]
			},
			action_data: {
				action: [{
					name: ['customField.cf_custom_dropdown_field_with_choices'],
					values: ['3f30c1f7-e86f-4a72-a112-c9bae31eacdd', 'c5005e35-1e9a-462e-8067-2826d8392efe'],
					property: 'remove'
				}]
			}
		});

		this.server.get('/api/_/ws/:id/business_rules', () => {
			return {
				business_rules: [ rule ],
				user: {}
			};
		});
	}

	// 16.
	test('fetchUserDataFor BR early return asserts', async function (assert) {
		const CURRENT_USER = {
			userName: 'Support',
			userEmail: 'sample@freshservice.com',
			language: 'en'
		};
		fetchUserDataForBrApi.call(this);
		fetchUserDataBrsApi.call(this);
		stubCurrentUser(CURRENT_USER);
		await renderComponent(this, ITEMS.BR_HW_ITEM);
		await waitFor('.custom-fields');
		assert.ok(await FormFields.checkIfOptionExists(`${customFieldPrefix}custom_dropdown_field_with_choices`, 'First Choice'), 'First Choice exists under custom dropdown on load');

		await CatalogDetail.reqInfo.clickReqField();
		await CatalogDetail.reqInfo.fillReqField('testadam@gmail.com');
		await CatalogDetail.reqInfo.clickReqForCheckbox();
		assert.notEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was called for a valid requester email.');
		fetchedUserDataForBrCount = 0;

		await CatalogDetail.reqInfo.clickReqField();
		await CatalogDetail.reqInfo.fillReqField('invalid-email');
		await CatalogDetail.reqInfo.clickReqForCheckbox();
		assert.strictEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was not called for an invalid requester email.');

		await CatalogDetail.reqInfo.clickReqField();
		await CatalogDetail.reqInfo.fillReqField('');
		await CatalogDetail.reqInfo.clickReqForCheckbox();
		assert.strictEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was not called for an empty requester email.');

		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('testadam@gmail.com');
		await CatalogDetail.reqInfo.clickReqField();
		assert.strictEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was not called for a valid requested_for email as no BR condition matched the evaluate_on case.');

		await CatalogDetail.reqInfo.fillReqField('invaliduseremail@gmail.com');
		await CatalogDetail.reqInfo.clickReqForCheckbox();
		assert.notEqual(fetchedUserDataForBrCount, 0, 'fetchUserData API was called for a requester email matching email pattern but not available in our records.');
	});

	// 17
	test('[test-id: 61791847][FCT] Verify admin can use formula fields in conditions', async function (assert) {
		assert.expect(2);
		const CURRENT_USER = {
			userName: 'Support',
			userEmail: 'sample@freshservice.com',
			language: 'en'
		};

		stubCurrentUser(CURRENT_USER);
		const dangerFlash = spyFlashMessage('danger');

		this.server.get('/api/_/ws/:id/business_rules', () => BUSINESS_RULES.FORMULA_VALIDATION_ON_SUBMISSION);
		this.server.get('/api/_/business_rules', () => BUSINESS_RULES.FORMULA_VALIDATION_ON_SUBMISSION);

		// Mock formula evaluation API to return value containing 'low'
		this.server.post('https://eval-serv.freshservice.com/api/v1/formulas/evaluate', () => {
			return {
				results: [{
					status: 'success',
					value: 'Helloworld' // Contains 'low' substring
				}]
			};
		});

		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.FORMULA_ITEM);

		await waitFor('.custom-fields');

		await CatalogDetail.placeReq();

		assert.ok(dangerFlash.calledOnce, 'BR validation error is thrown on form submission when BR condition is satisfied');
		assert.notOk(saveCallbackSpy.called, 'Save callback is not called when validation fails');
	});

	test('[test-id: 61791846][FCT] Verify admin can validate presence of an attachment using Is not empty condition', async function (assert) {
		assert.expect(2);

		this.server.get('/api/_/ws/:id/business_rules', () => BUSINESS_RULES.ATTACHMENT_MANDATE_IF_NOT_EMPTY);
		this.server.get('/api/_/business_rules', () => BUSINESS_RULES.ATTACHMENT_MANDATE_IF_NOT_EMPTY);

		// Mock formula evaluation API (for formula field in item 239)
		this.server.post('https://eval-serv.freshservice.com/api/v1/formulas/evaluate', () => {
			return {
				results: [{
					status: 'success',
					value: 'Helloworld'
				}]
			};
		});

		// Mock attachment upload API
		this.server.post('/api/_/itil_attachments', () => {
			return {
				itil_attachment: {
					id: 55108,
					attachable_type: 'UserDraft',
					attachment_url: 'https://example.com/test-attachment.png',
					content_type: 'image/png',
					name: 'test-attachment.png',
					size: 1024,
					created_at: '2026-02-02T12:54:02+05:30',
					updated_at: '2026-02-02T12:54:02+05:30'
				}
			};
		});

		// Act
		await renderComponent(this, ITEMS.FORMULA_ITEM);
		await waitFor('.custom-fields');

		// Assertion - TC-61791846: On load, attachment is empty - text field should NOT be mandated
		assert.notOk(
			CustomFields.singleTextCustomFieldMandatory,
			'Single text field is not mandated on load when attachment is empty'
		);

		// Act - Simulate file selection (properly sets element.files like real user flow)
		const fileInput = this.element.querySelector(
			'[formserv-field-name="customField.sr_custom_attachment"] input.input-file-upload'
		);
		const file = new File(['test content'], 'test-attachment.png', { type: 'image/png' });
		await triggerEvent(fileInput, 'change', { files: [file] });

		// Assertion - TC-61791846: After upload, attachment is not empty - text field should be mandated
		assert.ok(
			CustomFields.singleTextCustomFieldMandatory,
			'Single text field is mandated after attachment upload'
		);
	});

	test('[test-id: 61791845][FCT] Verify admin can validate absence of an attachment using Is empty condition', async function (assert) {
		assert.expect(2);

		this.server.get('/api/_/ws/:id/business_rules', () => BUSINESS_RULES.ATTACHMENT_MANDATE_IF_EMPTY);
		this.server.get('/api/_/business_rules', () => BUSINESS_RULES.ATTACHMENT_MANDATE_IF_EMPTY);

		// Mock formula evaluation API (for formula field in item 239)
		this.server.post('https://eval-serv.freshservice.com/api/v1/formulas/evaluate', () => {
			return {
				results: [{
					status: 'success',
					value: 'Helloworld'
				}]
			};
		});

		// Mock attachment upload API
		this.server.post('/api/_/itil_attachments', () => {
			return {
				itil_attachment: {
					id: 55107,
					attachable_type: 'UserDraft',
					attachment_url: 'https://example.com/test-attachment.png',
					content_type: 'image/png',
					name: 'test-attachment.png',
					size: 1024,
					created_at: '2026-02-02T12:54:02+05:30',
					updated_at: '2026-02-02T12:54:02+05:30'
				}
			};
		});

		// Act
		await renderComponent(this, ITEMS.FORMULA_ITEM);
		await waitFor('.custom-fields');

		// Assertion - TC-61791845: On load, attachment is empty - text field should be mandated
		assert.ok(
			CustomFields.singleTextCustomFieldMandatory,
			'Single text field is mandated on load when attachment is empty'
		);

		// Act - Simulate file selection (properly sets element.files like real user flow)
		const fileInput = this.element.querySelector(
			'[formserv-field-name="customField.sr_custom_attachment"] input.input-file-upload'
		);
		const file = new File(['test content'], 'test-attachment.png', { type: 'image/png' });
		await triggerEvent(fileInput, 'change', { files: [file] });

		// Assertion - TC-61791845: After upload, attachment is not empty - text field mandate should be removed
		assert.notOk(
			CustomFields.singleTextCustomFieldMandatory,
			'Single text field mandate is removed after attachment upload'
		);
	});

	test('[test-id: 61791850, 61791851, 61791852][FCT] Verify admin can use formula, RTE, and attachment fields in actions', async function (assert) {
		assert.expect(3);

		this.server.get('/api/_/ws/:id/business_rules', () => BUSINESS_RULES.HIDE_FORMULA_RTE_ATTACHMENT);

		// Mock formula evaluation API (for formula field in item 239)
		this.server.post('https://eval-serv.freshservice.com/api/v1/formulas/evaluate', () => {
			return {
				results: [{
					status: 'success',
					value: 'Helloworld'
				}]
			};
		});

		// Act
		await renderComponent(this, ITEMS.FORMULA_ITEM);
		await waitFor('.custom-fields');

		// Assertion - TC-61791852: Verify formula field is hidden by BR action
		assert.notOk(
			CustomFields.simpleConcatFormulaVisible,
			'Formula field is hidden by BR action'
		);

		// Assertion - TC-61791850: Verify RTE field is hidden by BR action
		assert.notOk(
			CustomFields.customRteVisible,
			'RTE field is hidden by BR action'
		);

		// Assertion - TC-61791851: Verify attachment field is hidden by BR action
		assert.notOk(
			CustomFields.customAttachmentVisible,
			'Attachment field is hidden by BR action'
		);
	});

	test('File field attachments are cleared when BR hides the field', async function (assert) {
		assert.expect(3);

		this.server.get('/api/_/ws/:id/business_rules', () => BUSINESS_RULES.HIDE_ATTACHMENT_ON_TEXT);
		this.server.get('/api/_/business_rules', () => BUSINESS_RULES.HIDE_ATTACHMENT_ON_TEXT);
		this.server.post('https://eval-serv.freshservice.com/api/v1/formulas/evaluate', () => ({
			results: [{ status: 'success', value: 'Helloworld' }]
		}));
		this.server.post('/api/_/itil_attachments', () => ({
			itil_attachment: {
				id: 55107,
				attachable_type: 'UserDraft',
				attachment_url: 'https://example.com/test-attachment.png',
				content_type: 'image/png',
				name: 'test-attachment.png',
				size: 1024,
				created_at: '2026-02-02T12:54:02+05:30',
				updated_at: '2026-02-02T12:54:02+05:30'
			}
		}));

		await renderComponent(this, ITEMS.FORMULA_ITEM);
		await waitFor('.custom-fields');

		const attachmentFieldSelector = '[formserv-field-name="customField.sr_custom_attachment"]';
		const fileInput = this.element.querySelector(`${attachmentFieldSelector} input.input-file-upload`);
		const file = new File(['test content'], 'test-attachment.png', { type: 'image/png' });
		await triggerEvent(fileInput, 'change', { files: [file] });

		const attachmentContainer = this.element.querySelector(attachmentFieldSelector);
		const listItemsBefore = attachmentContainer?.querySelectorAll('.list-file-item') ?? [];
		assert.ok(listItemsBefore.length > 0, 'Attachment appears in list after upload');

		await fillIn(
			this.element.querySelector('[formserv-field-name="customField.sr_single_text_custom_field"] input'),
			'hide'
		);

		const listItemsAfter = attachmentContainer?.querySelectorAll('.list-file-item') ?? [];
		assert.equal(listItemsAfter.length, 0, 'Attachments are cleared when BR hides file field');
		assert.ok(
			attachmentContainer?.hasAttribute('hidden'),
			'Attachment field is hidden by BR'
		);
	});

	test('Formula field value is preserved when hidden by BR', async function (assert) {
		assert.expect(2);

		const stubbedFormulaValue = 'Helloworld';

		this.server.get('/api/_/ws/:id/business_rules', () => BUSINESS_RULES.HIDE_FORMULA);
		this.server.get('/api/_/business_rules', () => BUSINESS_RULES.HIDE_FORMULA);

		// Stub expression-evaluation API (actual endpoint used by formula field) - value will be set on form object on load
		this.server.post('/api/_/ws/:workspaceId/expression-evaluation/evaluate', () => ({
			result: stubbedFormulaValue
		}));

		// Act
		await renderComponent(this, ITEMS.FORMULA_ITEM);
		await waitFor('.custom-fields');
		await settled();

		const formulaField = this.element.querySelector('[formserv-field-name="customField.sr_simple_concat_formula"]');

		// Assertion - Formula field should be hidden by BR
		assert.ok(formulaField?.hasAttribute('hidden'), 'Formula field is hidden by BR');

		// Assertion - Object still has formula value even when field is hidden (input is bound to form object)
		const formulaInput = formulaField?.querySelector('input');
		assert.equal(
			formulaInput?.value,
			stubbedFormulaValue,
			'Formula field value is preserved even when the formula field is hidden by BR'
		);
	});

});
