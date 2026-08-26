import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from "ember-cli-mirage/response";
import { render, settled, waitFor, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";
import { setupFullCalendar } from 'freshservice/tests/lib/test-helpers/full-calendar';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import CustomFields from 'freshservice/tests/pages/components/module-service-request/fields';
import { FIELD_TYPE } from 'freshservice/mirage/factories/service-item-field';

const ITEMS = {
	CUSTOM_FIELD_VALIDATION_ITEM: 4204,
	CUSTOM_FIELD_VALIDATION_ADDITIONAL_ITEM: 4205
};

const TEST_USER = {
	userEmail: 'sample@freshservice.com'
};

const customFieldPrefix = 'customField.sr_';

function buildField(server, overrides = {}) {
	return server.build('service-item-field', overrides);
}

function createValidationItem(context, customFields, options = {}) {
	const id = options.id ?? ITEMS.CUSTOM_FIELD_VALIDATION_ITEM;
	const is_bundle = options.is_bundle ?? false;
	const name = options.name ?? 'Custom field validations';
	const validationItem = context.server.create('service-item', {
		id,
		display_id: id,
		name,
		is_bundle,
		custom_fields: customFields
	});
	context.store.pushPayload({ 'service-items': [validationItem.attrs] });
	return validationItem;
}

function mockFieldValidationPlaceRequest(context, options) {
	const { validate } = options;
	context.server.post('/api/_/catalog/service-items/:id/place-request', (schema, request) => {
		const payload = JSON.parse(request.requestBody || '{}');
		const result = validate(payload);
		if (!result.valid) {
			return new Response(400, {}, {
				description: 'Validation failed',
				errors: result.errors
			});
		}
		context.placeReqSpy();
		return {
			service_request: {
				id: 30,
				custom_fields: payload.custom_fields || {}
			}
		};
	});
}

module('Integration | Component | module-service-request/detail | field-validations', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFullCalendar(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser(TEST_USER);
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	async function renderComponent(testInstance, itemId = ITEMS.CUSTOM_FIELD_VALIDATION_ITEM) {
		let model = testInstance.store.peekRecord('service-item', itemId);
		testInstance.set('model', model);

		await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);
	}

	test('[test-id: 61798823, 61798822] - Verify single-line text(email) field validation with valid and invalid input using regex validation', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();
		let textField = {
			id: 'custom-text',
			name: 'custom_text',
			label: 'Custom text',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.TEXT,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'Enter valid email address',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		};

		const customTextField = buildField(this.server, textField);
		const validationItem = createValidationItem(this, [customTextField]);
		const validateEmailStub = sinon.stub();
		validateEmailStub.withArgs('sample@domain').returns(false);
		validateEmailStub.withArgs('sample@domain.com').returns(true);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const customText = payload.custom_fields?.custom_text;
				if (!validateEmailStub(customText)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_text',
							message: 'Enter valid email address',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomTextField('sample@domain');
		await CatalogDetail.placeReq();
		await waitFor('.form-field--errors');

		const textError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}custom_text`);
		assert.ok(textError.length, 'Validation error displayed for single-line custom_text field');
		assert.equal(textError[0].errorMessage, 'Enter valid email address', 'Validation error message is displayed for single-line custom_text field');

		await CustomFields.fillCustomTextField('sample@domain.com');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CatalogDetail.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after correcting the input');
	});

	test('[test-id: 61798824, 61798825][FCT] - Verify  number field(postl code) validation with valid and invalid input using regex validation', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();

		const customNumberField = buildField(this.server, {
			id: 'custom-number',
			name: 'custom_number',
			label: 'Custom number',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.NUMBER,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'Enter valid postal code',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		const validationItem = createValidationItem(this, [customNumberField]);

		const validatePostalCodeStub = sinon.stub();
		validatePostalCodeStub.withArgs('400001').returns(true);
		validatePostalCodeStub.withArgs('987654321').returns(false);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const postalCode = payload.custom_fields?.custom_number;
				if (!validatePostalCodeStub(postalCode)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_number',
							message: 'Enter valid postal code',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomNumberField('987654321');
		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const textError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}custom_number`);
		assert.ok(textError.length, 'Validation error displayed for custom_number field');
		assert.equal(textError[0].errorMessage, 'Enter valid postal code', 'Validation error message is displayed for custom_number field');

		await CustomFields.fillCustomNumberField('400001');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after correcting the input');
	});

	test('[test-id: 61798826, 61798827][FCT] - Verify decimal field validation with valid and inValid input using regex validation', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();

		const customDecimalField = buildField(this.server, {
			id: 'custom-decimal',
			name: 'custom_decimal',
			label: 'Custom decimal',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.DECIMAL,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'you can add up to one decimal values',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		const validationItem = createValidationItem(this, [customDecimalField]);

		const validateDecimalStub = sinon.stub();
		validateDecimalStub.withArgs('12.3').returns(true);
		validateDecimalStub.withArgs('12.34').returns(false);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const decimalValue = payload.custom_fields?.custom_decimal;
				if (!validateDecimalStub(decimalValue)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_decimal',
							message: 'you can add up to one decimal values',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomDecimalField('12.34');
		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const decimalError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}custom_decimal`);
		assert.ok(decimalError.length, 'Validation error displayed for custom_decimal field');
		assert.equal(decimalError[0].errorMessage, 'you can add up to one decimal values', 'Validation error message is displayed for custom_decimal field');

		await CustomFields.fillCustomDecimalField('12.3');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting decimal');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after correcting the decimal');
	});

	test('[test-id: 61798830, 61798831][FCT] - Verify URL field validation with valid and invalid input using regex validation', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();

		const customUrlField = buildField(this.server, {
			id: 'custom-url',
			name: 'custom_url',
			label: 'custom url',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.URL,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'Enter valid URL',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		const validationItem = createValidationItem(this, [customUrlField]);
		const validateUrlStub = sinon.stub();
		validateUrlStub.withArgs('http://other.com').returns(true);
		validateUrlStub.withArgs('https://www.example.abc').returns(false);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const urlValue = payload.custom_fields?.custom_url;
				if (!validateUrlStub(urlValue)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_url',
							message: 'Enter valid URL',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomUrlField('https://www.example.abc');
		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const urlError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}custom_url`);
		assert.ok(urlError.length, 'Validation error displayed for custom_url field');
		assert.equal(urlError[0].errorMessage, 'Enter valid URL', 'Validation error message is displayed for custom_url field');

		await CustomFields.fillCustomUrlField('http://other.com');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting URL');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after correcting the URL');
	});

	test('[test-id: 61798828, 61798829][FCT] - Verify date field validation with valid and invalid input using regex validation', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();
		const today = new Date();
		const formattedDate = today.toISOString().split('T')[0];

		const tomorrow = new Date();
		tomorrow.setDate(tomorrow.getDate() + 1);
		const tomorrowFormattedDate = tomorrow.toISOString().split('T')[0];

		const customDateField = buildField(this.server, {
			id: 'custom-date',
			name: 'custom_date',
			label: 'Custom date',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.DATE,
			field_options: {
				validation_type: 'regex',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		const validationItem = createValidationItem(this, [customDateField]);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const cf = payload.custom_fields || {};
				if (cf.custom_date?.includes(tomorrowFormattedDate)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_date',
							message: 'you can only select date till today',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.clickCustomDateIcon();
		await waitFor(`[data-date="${tomorrowFormattedDate}"]`);
		await click(`[data-date="${tomorrowFormattedDate}"]`);
		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const dateError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}custom_date`);
		assert.ok(dateError.length, 'Validation error displayed for custom_date field');
		assert.equal(dateError[0].errorMessage, 'you can only select date till today', 'Validation error message is displayed for custom_date field');

		await CustomFields.clickCustomDateIcon();
		await waitFor(`[data-date="${formattedDate}"]`);
		await click(`[data-date="${formattedDate}"]`);
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting date');
		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after correcting the date');
	});

	test('[test-id: 61798847, 61798846] - Verify single-line text(email) field validation with valid and invalid placeholders', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();

		const customTextField = buildField(this.server, {
			id: 'custom-text',
			name: 'custom_text',
			label: 'Custom text',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.TEXT,
			field_options: { validation_type: 'custom', visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const textPlaceholderField = buildField(this.server, {
			id: 'text-placeholder',
			name: 'text_placeholder',
			label: 'Text placeholder',
			position: 2,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.TEXT,
			field_options: { validation_type: 'custom', validation_expr: { 'placeholders': ['custom_text'] }, visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const validationItem = createValidationItem(this, [customTextField, textPlaceholderField]);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const cf = payload.custom_fields || {};
				if (cf.text_placeholder !== cf.custom_text) {
					return {
						valid: false,
						errors: [{
							field: 'text_placeholder',
							message: 'it should match with custom text',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomTextField('sample@domain');
		await CustomFields.fillTextPlaceholdersField('sample@domain.com');

		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const textPlaceholdersError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}text_placeholder`);
		assert.ok(textPlaceholdersError.length, 'Validation error displayed for single-line text_placeholder field');
		assert.equal(textPlaceholdersError[0].errorMessage, 'it should match with custom text', 'Error message indicates what is wrong with the input');

		await CustomFields.fillCustomTextField('sample@domain.com');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Form submission is successful with corrected input');
	});

	test('[test-id: 61798851, 61798850, 61798859, 61798858][FCT] - Verify number field(postal code) validation with valid and invalid placeholders', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();

		const customNumberField = buildField(this.server, {
			id: 'custom-number',
			name: 'custom_number',
			label: 'Custom number',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.NUMBER,
			field_options: { visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const numberPlaceholderField = buildField(this.server, {
			id: 'number-placeholder',
			name: 'number_placeholder',
			label: 'Number placeholder',
			position: 2,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.NUMBER,
			field_options: { validation_type: 'regex', validation_expr: { 'placeholders': ['custom_number'] }, visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const validationItem = createValidationItem(this, [customNumberField, numberPlaceholderField]);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const cf = payload.custom_fields || {};
				if (cf.number_placeholder !== cf.custom_number) {
					return {
						valid: false,
						errors: [{
							field: 'number_placeholder',
							message: 'it should match with custom number',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomNumberField('0400001');
		await CustomFields.fillNumberPlaceholderField('400001');

		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const numberPlaceholdersError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}number_placeholder`);
		assert.ok(numberPlaceholdersError.length, 'Validation error displayed for number_placeholder field');
		assert.equal(numberPlaceholdersError[0].errorMessage, 'it should match with custom number', 'Error message indicates what is wrong with the input');

		await CustomFields.fillCustomNumberField('400001');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Form submission is successful with corrected input');
	});

	test('[test-id: 61798856, 61798857][FCT] - Verify decimal_placeholder validation with valid and invalid placeholders', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();

		const customDecimalField = buildField(this.server, {
			id: 'custom-decimal',
			name: 'custom_decimal',
			label: 'Custom decimal',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.DECIMAL,
			field_options: { visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const decimalPlaceholderField = buildField(this.server, {
			id: 'decimal-placeholder',
			name: 'decimal_placeholder',
			label: 'Decimal placeholder',
			position: 2,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.DECIMAL,
			field_options: { validation_type: 'regex', validation_expr: { 'placeholders': ['custom_decimal'] }, visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const validationItem = createValidationItem(this, [customDecimalField, decimalPlaceholderField]);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const cf = payload.custom_fields || {};
				if (String(cf.decimal_placeholder) !== String(cf.custom_decimal)) {
					return {
						valid: false,
						errors: [{
							field: 'decimal_placeholder',
							message: 'it should match with custom decimal',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomDecimalField('12.3');
		await CustomFields.fillDecimalPlaceholderField('99.9');

		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const decimalPlaceholderError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}decimal_placeholder`);
		assert.ok(decimalPlaceholderError.length, 'Validation error displayed for decimal_placeholder field');
		assert.equal(decimalPlaceholderError[0].errorMessage, 'it should match with custom decimal', 'Error message indicates what is wrong with the input');

		await CustomFields.fillCustomDecimalField('99.9');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Form submission is successful with corrected input');
	});

	test('[test-id: 61798855, 61798854][FCT] - Verify url_placeholder validation with valid and invalid placeholders', async function (assert) {
		assert.expect(4);

		this.placeReqSpy = sinon.spy();
		const validUrl = 'https://example.com';

		const customUrlField = buildField(this.server, {
			id: 'custom-url',
			name: 'custom_url',
			label: 'custom url',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.URL,
			field_options: { visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const urlPlaceholderField = buildField(this.server, {
			id: 'url-placeholder',
			name: 'url_placeholder',
			label: 'URL placeholder',
			position: 2,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.URL,
			column_name: 'string_ri_03',
			field_options: { validation_type: 'regex', validation_expr: { 'placeholders': ['custom_url'] }, visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const validationItem = createValidationItem(this, [customUrlField, urlPlaceholderField]);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const cf = payload.custom_fields || {};
				if (cf.url_placeholder !== cf.custom_url) {
					return {
						valid: false,
						errors: [{
							field: 'url_placeholder',
							message: 'it should match with custom URL',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomUrlField(validUrl);
		await CustomFields.fillUrlPlaceholderField('http://other.com');

		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const urlPlaceholderError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}url_placeholder`);
		assert.ok(urlPlaceholderError.length, 'Validation error displayed for url_placeholder field');
		assert.equal(urlPlaceholderError[0].errorMessage, 'it should match with custom URL', 'Error message indicates what is wrong with the input');

		await CustomFields.fillCustomUrlField('http://other.com');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Form submission is successful with corrected input');
	});

	test('[test-id: 61798853, 61798852][FCT] - Verify date_placeholder validation with valid and invalid placeholders', async function (assert) {
		assert.expect(4);
		this.placeReqSpy = sinon.spy();
		const today = new Date();
		const formattedDate = today.toISOString().split('T')[0];

		const tomorrow = new Date();
		tomorrow.setDate(tomorrow.getDate() + 1);
		const tomorrowFormattedDate = tomorrow.toISOString().split('T')[0];

		const customDateField = buildField(this.server, {
			id: 'custom-date',
			name: 'custom_date',
			label: 'Custom date',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.DATE,
			field_options: { visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const datePlaceholderField = buildField(this.server, {
			id: 'date-placeholder',
			name: 'date_placeholder',
			label: 'Date placeholder',
			position: 2,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.DATE,
			field_options: { validation_type: 'regex', validation_expr: { 'placeholders': ['custom_date'] }, visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
		});
		const validationItem = createValidationItem(this, [customDateField, datePlaceholderField]);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const cf = payload.custom_fields || {};
				if (cf.date_placeholder !== cf.custom_date) {
					return {
						valid: false,
						errors: [{
							field: 'date_placeholder',
							message: 'it should match with custom date',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.clickCustomDateIcon();
		await waitFor(`[data-date="${formattedDate}"]`);
		await click(`[data-date="${formattedDate}"]`);

		await CustomFields.clickDatePlaceholderIcon();
		await waitFor(`[data-date="${tomorrowFormattedDate}"]`);
		await click(`[data-date="${tomorrowFormattedDate}"]`);

		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		const datePlaceholderError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}date_placeholder`);
		assert.ok(datePlaceholderError.length, 'Validation error displayed for date_placeholder field');
		assert.equal(datePlaceholderError[0].errorMessage, 'it should match with custom date', 'Error message indicates what is wrong with the input');

		await CustomFields.clickCustomDateIcon();
		await waitFor(`[data-date="${tomorrowFormattedDate}"]`);
		await click(`[data-date="${tomorrowFormattedDate}"]`);
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CustomFields.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Form submission is successful with corrected input');
	});

	test('[test-id: 61798867, 61798868][FCT] - Place request with all custom fields with valid and invalid values', async function (assert) {
		assert.expect(4);

		const today = new Date();
		const tomorrow = new Date();
		tomorrow.setDate(tomorrow.getDate() + 1);

		const validDate = today.toISOString().split('T')[0];
		const validUrl = 'http://example.com';
		const validDecimal = '12.3';
		const validNumber = '400001';

		const invalidText = 'ab';
		const invalidNumber = '12345';
		const invalidDecimal = '12.34';
		const invalidUrl = 'https://www.example.abc';
		const inValidDate = tomorrow.toISOString().split('T')[0];

		const customTextMinLengthRegex = /^.{5,}$/;
		const indiaPostalRegex = /^[1-9][0-9]{5}$/;
		const decimalRegex = /^[0-9]+(\.[0-9]{1})?$/;
		const urlRegex = /^(https?:\/\/)?(www\.)?[a-zA-Z0-9-]+\.(com|org|net|in)(\/.*)?$/;

		this.placeReqSpy = sinon.spy();

		const allFields = [
			buildField(this.server, {
				id: 'custom-text',
				name: 'custom_text',
				label: 'Custom text',
				position: 1,
				form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
				type: FIELD_TYPE.TEXT,
				field_options: { validation_type: 'regex', validation_error_message: 'please fill at least 5 chars', visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
			}),
			buildField(this.server, {
				id: 'custom-number',
				name: 'custom_number',
				label: 'Custom number',
				position: 2,
				form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
				type: FIELD_TYPE.NUMBER,
				field_options: { validation_type: 'regex', validation_error_message: 'Enter valid postal code', visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
			}),
			buildField(this.server, {
				id: 'custom-decimal',
				name: 'custom_decimal',
				label: 'Custom decimal',
				position: 3,
				form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
				type: FIELD_TYPE.DECIMAL,
				field_options: { validation_type: 'regex', validation_error_message: 'you can add up to one decimal values', visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
			}),
			buildField(this.server, {
				id: 'custom-url',
				name: 'custom_url',
				label: 'custom url',
				position: 4,
				form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
				type: FIELD_TYPE.URL,
				field_options: { validation_type: 'regex', validation_error_message: 'Enter valid URL', visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
			}),
			buildField(this.server, {
				id: 'custom-checkbox',
				name: 'custom_checkbox',
				label: 'custom checkbox',
				position: 5,
				form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
				type: FIELD_TYPE.CHECKBOX,
				field_options: { validation_type: 'regex', validation_error_message: 'Enter valid URL', visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
			}),
			buildField(this.server, {
				id: 'custom-date',
				name: 'custom_date',
				label: 'Custom date',
				position: 6,
				form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
				type: FIELD_TYPE.DATE,
				field_options: { validation_type: 'regex', validation_error_message: 'you can only select date till today', visible_in_portal: 'true', visible_in_agent_portal: 'true', displayed_to_requester: 'true', requester_can_edit: 'true' }
			})
		];
		const validationItem = createValidationItem(this, allFields);

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const cf = payload.custom_fields || {};
				const errors = [];

				if (cf.custom_text != null && !customTextMinLengthRegex.test(cf.custom_text)) {
					errors.push({ field: 'custom_text', message: 'please fill at least 5 chars', code: 'invalid_value', meta: { type: 'inline' } });
				}
				if (cf.custom_number != null && !indiaPostalRegex.test(String(cf.custom_number))) {
					errors.push({ field: 'custom_number', message: 'Enter valid postal code', code: 'invalid_value', meta: { type: 'inline' } });
				}
				if (cf.custom_decimal != null && !decimalRegex.test(String(cf.custom_decimal))) {
					errors.push({ field: 'custom_decimal', message: 'you can add up to one decimal values', code: 'invalid_value', meta: { type: 'inline' } });
				}
				if (cf.custom_url != null && cf.custom_url !== '' && !urlRegex.test(cf.custom_url)) {
					errors.push({ field: 'custom_url', message: 'Enter valid URL', code: 'invalid_value', meta: { type: 'inline' } });
				}
				if (cf.custom_date?.includes(inValidDate)) {
					errors.push({ field: 'custom_date', message: 'you can only select date till today', code: 'invalid_value', meta: { type: 'inline' } });
				}

				if (errors.length) {
					return { valid: false, errors };
				}
				return { valid: true };
			}
		});

		await renderComponent(this, validationItem.id);
		await waitFor('.custom-fields');

		await CustomFields.fillCustomTextField(invalidText);
		await CustomFields.fillCustomNumberField(invalidNumber);
		await CustomFields.fillCustomDecimalField(invalidDecimal);
		await CustomFields.fillCustomUrlField(invalidUrl);
		await CustomFields.clickCustomDateIcon();
		await waitFor(`[data-date="${inValidDate}"]`);
		await click(`[data-date="${inValidDate}"]`);

		await CustomFields.placeReq();
		await waitFor('.form-field--errors');

		assert.equal(CustomFields.errorFields.length, 5, 'Validation errors displayed when all fields are invalid');
		assert.notOk(this.placeReqSpy.called, 'Place request not successful when fields are invalid');

		await CustomFields.fillCustomTextField('valid text');
		await CustomFields.fillCustomNumberField(validNumber);
		await CustomFields.fillCustomDecimalField(validDecimal);
		await CustomFields.fillCustomUrlField(validUrl);

		await CustomFields.clickCustomDateIcon();
		await waitFor(`[data-date="${validDate}"]`);
		await click(`[data-date="${validDate}"]`);

		await CustomFields.placeReq();
		await settled();

		assert.ok(this.placeReqSpy.calledOnce, 'Form submission is successful when all normal fields are valid');
		assert.notOk(CustomFields.errorFields.length, 'No validation errors displayed');
	});

	test('[test-id: 61804368] - Verify single-line text(email) field validation for additional item with valid and invalid input using regex validation', async function (assert) {
		assert.expect(5);

		const ADDITIONAL_ITEM_ID = ITEMS.CUSTOM_FIELD_VALIDATION_ADDITIONAL_ITEM;
		this.placeReqSpy = sinon.spy();
		const validateEmailStub = sinon.stub();
		validateEmailStub.withArgs('sample@domain').returns(false);
		validateEmailStub.withArgs('sample@domain.com').returns(true);

		const additionalItemCustomTextField = buildField(this.server, {
			id: 'custom-text',
			name: 'custom_text',
			label: 'Custom text',
			position: 1,
			form_id: ADDITIONAL_ITEM_ID,
			type: FIELD_TYPE.TEXT,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'Enter valid email address',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		createValidationItem(this, [additionalItemCustomTextField], { id: ADDITIONAL_ITEM_ID, name: 'Custom field validations Bundle item' });
		const bundleItem = createValidationItem(this, [], { id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM, is_bundle: true });

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const childItems = payload.child_items || [];
				const child = childItems.find(c => Number(c.service_item_id) === ADDITIONAL_ITEM_ID);
				const customText = child?.custom_fields?.custom_text;
				if (!validateEmailStub(customText)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_text',
							message: 'Enter valid email address',
							code: 'invalid_value',
							meta: { type: 'inline', item_id: ADDITIONAL_ITEM_ID, field_name: 'custom_text' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, bundleItem.id);

		await waitFor('[data-test-id="child-items-container"]');
		await CatalogDetail.additionalItems.items.objectAt(0).selectItem();
		await CatalogDetail.additionalItems.items.objectAt(0).toggleAccordion();
		assert.ok(CatalogDetail.additionalItems.items.objectAt(0).panelVisible, 'Additional item panel is expanded');

		await waitFor(`[data-test-id="child-item-accordion-item-${ADDITIONAL_ITEM_ID}"] .custom-fields`);

		await CustomFields.fillAdditionalItemCustomTextField(ADDITIONAL_ITEM_ID, 'sample@domain');

		await CatalogDetail.placeReq();
		await waitFor('.form-field--errors');

		const textError = CustomFields.errorFields.filterBy('errorFieldName', `sr_custom_text`);
		assert.ok(textError.length, 'Validation error displayed for additional item single-line custom_text field');
		assert.equal(textError[0].errorMessage, 'Enter valid email address', 'Validation error message is displayed for additional item custom_text field');

		await CustomFields.fillAdditionalItemCustomTextField(ADDITIONAL_ITEM_ID, 'sample@domain.com');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after correcting input');

		await CatalogDetail.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after correcting the additional item input');
	});

	skip('Parent custom field update clears inline validation error on bundle child when both share the same field name', async function (assert) {
		assert.expect(4);

		const ADDITIONAL_ITEM_ID = ITEMS.CUSTOM_FIELD_VALIDATION_ADDITIONAL_ITEM;
		this.placeReqSpy = sinon.spy();
		const validateEmailStub = sinon.stub();
		validateEmailStub.withArgs('sample@domain').returns(false);
		validateEmailStub.withArgs('sample@domain.com').returns(true);

		const additionalItemCustomTextField = buildField(this.server, {
			id: 'custom-text',
			name: 'custom_text',
			label: 'Custom text',
			position: 1,
			form_id: ADDITIONAL_ITEM_ID,
			type: FIELD_TYPE.TEXT,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'Enter valid email address',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		const parentItemCustomTextField = buildField(this.server, {
			id: 'custom-text',
			name: 'custom_text',
			label: 'Custom text',
			position: 1,
			form_id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM,
			type: FIELD_TYPE.TEXT,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'Enter valid email address',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		createValidationItem(this, [additionalItemCustomTextField], { id: ADDITIONAL_ITEM_ID, name: 'Custom field validations Bundle item' });
		const bundleItem = createValidationItem(this, [parentItemCustomTextField], { id: ITEMS.CUSTOM_FIELD_VALIDATION_ITEM, is_bundle: true });

		mockFieldValidationPlaceRequest(this, {
			validate(payload) {
				const childItems = payload.child_items || [];
				const child = childItems.find(c => Number(c.service_item_id) === ADDITIONAL_ITEM_ID);
				const customText = child?.custom_fields?.custom_text;
				if (!validateEmailStub(customText)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_text',
							message: 'Enter valid email address',
							code: 'invalid_value',
							meta: { type: 'inline', item_id: ADDITIONAL_ITEM_ID, field_name: 'custom_text' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent(this, bundleItem.id);

		await waitFor('[data-test-id="child-items-container"]');
		await CatalogDetail.additionalItems.items.objectAt(0).selectItem();
		await CatalogDetail.additionalItems.items.objectAt(0).toggleAccordion();
		await waitFor(`[data-test-id="child-item-accordion-item-${ADDITIONAL_ITEM_ID}"] .custom-fields`);

		await CustomFields.fillCustomTextField('sample@domain');
		await CustomFields.fillAdditionalItemCustomTextField(ADDITIONAL_ITEM_ID, 'sample@domain');

		await CatalogDetail.placeReq();
		await waitFor('.form-field--errors');

		const childErrorsBefore = CustomFields.errorFields.filterBy('errorFieldName', 'sr_custom_text');
		assert.ok(childErrorsBefore.length, 'Child item shows inline validation error for shared custom_text');
		assert.equal(childErrorsBefore[0].errorMessage, 'Enter valid email address', 'Child error message matches server response');

		await CustomFields.fillCustomTextField('sample@domain.com');
		await CustomFields.fillAdditionalItemCustomTextField(ADDITIONAL_ITEM_ID, 'sample@domain.com');
		await settled();

		assert.notOk(
			CustomFields.errorFields.filterBy('errorFieldName', 'sr_custom_text').length,
			'Child inline error clears when parent custom_text is updated (parent-to-child copy resets server error)'
		);

		await CatalogDetail.placeReq();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce, 'Place request succeeds after parent value is copied to child');
	});
});
