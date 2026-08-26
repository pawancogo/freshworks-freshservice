import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, triggerKeyEvent } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import faker from "faker";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import recordFixtures from 'freshservice/mirage/fixtures/business-object-records';
import RecordsListPage from 'freshservice/tests/pages/components/module-business-objects/records-list'
import RecordsFormPage from 'freshservice/tests/pages/components/module-business-objects/records-form'

const TEST_ACCOUNT = {
	temp_features: ['co_lookup_field_type']
}

const MOCK_DATA = {
	boIds: [1000000175, 1000000179],
	//array of visible field labels from business object with id `1000000179`
	fieldNames: {
		textField: 'Text Field',
		paragraphField: 'Paragraph Field',
		numberField: 'Numbers Field',
		dateField: 'Date Field',
		dateTimeField: 'Date Time Field',
		dropdownField1: 'Dropdown Field 1',
		dropdownField1DD2: 'Dropdown Field 1_dd2',
		dropdownField1DD3: 'Dropdown Field 1_dd3',
		dropdownField2: 'Dropdown Field 2',
		lookupField: 'Lookup Field',
		lookupFieldWithBO: 'Lookup Field With BO',
		locationField: 'Location Field'
	},
	randomText: faker.random.word(),
	randomParagraph: faker.random.words(5),
	randomNumber: `${faker.random.number()}`,
}

async function renderComponent(thisRef, { businessObject }) {
	setProperties(thisRef, {
		refreshObjectRecords: false,
		model: businessObject,
		editDisabled: false,
	});

	await render(hbs`
				<ModuleBusinessObjects::RecordsList
						@model={{this.model}}
						@refreshObjectRecords = {{this.refreshObjectRecords}}
						@editDisabled = {{this.editDisabled}}
				/>
		`)
}

module('Integration | Component | module-business-objects | records-form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			router: this.owner.lookup('service:router'),
			moment: this.owner.lookup('service:moment').moment,
			sinon: getSinonContext(),
		});

		stubCurrentAccount({ currentWorkspaceId: 2 });
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-account');
	})

	test('Should render records-form component with default elements', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		assert.notOk(RecordsListPage.isRecordsFormModalVisible);

		await RecordsListPage.clickAddRecordsBtn();

		assert.ok(RecordsListPage.isRecordsFormModalVisible);
		assert.ok(RecordsFormPage.isTitleVisible);

		const initialVisibleFields = businessObject.fields.reduce((acc, elem) => {
			if (elem.visible) acc.push(elem.label);
			return acc;
		}, []);

		initialVisibleFields.forEach((fieldLabel) => {
			assert.ok(
				RecordsFormPage.getField(fieldLabel).isVisible,
				`Field with label '${fieldLabel}' should be visible`
			);
		});
	});

	test('Should show errors for empty submission', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.clickAddRecordsBtn();
		await RecordsFormPage.clickSubmit();

		const expectedVisibleErrorCount = businessObject.fields.filter(elem => elem.visible && elem.required).length;
		const renderedVisibleErrorCount = RecordsFormPage.fieldsList.filter(elem => elem.isErrorVisible).length;
		assert.equal(renderedVisibleErrorCount, expectedVisibleErrorCount);
	});

	test('Should show error when enter invalid number', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.clickAddRecordsBtn();

		await RecordsFormPage.numberField.fillValue(4.5);
		await RecordsFormPage.numberField.focusOut();
		assert.ok(RecordsFormPage.numberField.hasError);

		await RecordsFormPage.numberField.fillValue(4);
		await RecordsFormPage.numberField.focusOut();
		// now the error should gone
		assert.notOk(RecordsFormPage.numberField.hasError);
	});

	test('Should be able to create a new record', async function (assert) {
		//mock POST, add_record api
		stubCurrentAccount(TEST_ACCOUNT);
		const handler = this.sinon.stub().returns({ business_object: { data: {}, id: MOCK_DATA.boIds[1] } });
		this.server.post('/api/_/custom_objects/1000000179/add_record', handler);
		//mock GET
		this.server.get("api/_/search/autocomplete/custom_objects.json", {
			"results": [{ "id": 5001, "value": "Test", "record_id": "11-5001" }]
		});

		//render component
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });
		await RecordsListPage.clickAddRecordsBtn();

		const today = this.moment().format("YYYY-MM-DD");

		// Fill the record fields
		RecordsFormPage.getField(MOCK_DATA.fieldNames.textField).fillIn(MOCK_DATA.randomText);
		RecordsFormPage.getField(MOCK_DATA.fieldNames.paragraphField).fillIn(MOCK_DATA.randomParagraph);
		RecordsFormPage.getField(MOCK_DATA.fieldNames.numberField).fillIn(MOCK_DATA.randomNumber)
		await FormFields.selectSingleByClassName('.records-location-field', 0, `[data-test-id="${MOCK_DATA.fieldNames.locationField}"]`);
		await FormFields.calendarSelectSingleDate("value", today, `[data-test-id="${MOCK_DATA.fieldNames.dateField}"]`);
		await FormFields.calendarSelectSingleDate("value", today, `[data-test-id="${MOCK_DATA.fieldNames.dateTimeField}"]`);
		await FormFields.selectSingleByClassName('.records-dropdown-field', 0, `[data-test-id="${MOCK_DATA.fieldNames.dropdownField2}"]`);
		await FormFields.selectSingle('value', 0, `[data-test-id="${MOCK_DATA.fieldNames.dropdownField1}"]`);
		await FormFields.selectSingle(`${MOCK_DATA.fieldNames.dropdownField1DD2.toLowerCase().split(" ").join("_")}`, 0);
		await FormFields.selectSingle(`${MOCK_DATA.fieldNames.dropdownField1DD3.toLowerCase().split(" ").join("_")}`, 0);
		await FormFields.autocompleteSelectMultiple('value', 'random word', 0, `[data-test-id="${MOCK_DATA.fieldNames.lookupField}"]`);
		await FormFields.autocompleteSelectMultiple('value', 'Test', 0, `[data-test-id="${MOCK_DATA.fieldNames.lookupFieldWithBO}"]`);

		//save the record
		await RecordsFormPage.clickSubmit();

		// assertion on the request data
		const requestBody = JSON.parse(handler.getCall(0).args[1].requestBody);
		assert.deepEqual(requestBody.data, {
			bo_display_id: null,
			text_field: MOCK_DATA.randomText,
			paragraph_field: MOCK_DATA.randomParagraph,
			numbers_field: MOCK_DATA.randomNumber,
			date_field: today,
			date_time_field: `${today}T00:00:00`,
			location_field: 1000189544, // field.choices[0].metadata.id
			lookup_field: 1001, // 1st agent ID returned from api '/search/autocomplete/itil_agents.json'
			lookup_field_with_bo: '11-5001', // 1st Record ID returned from api '/search/autocomplete/custom_objects.json'
			dropdown_field_2: '4 GB', //field.choices[0].id
			dropdown_field_1_dd1: '79', //field.choices[0].id
			dropdown_field_1_dd2: '80', //field.fields[0].nested_options[0].id
			dropdown_field_1_dd3: '147', //field.fields[0].nested_options[0].nested_options[0].id
		});
	});

	test('Should autofill record fields in edit mode', async function (assert) {
		//render component
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		// click on 1st record row to open edit modal form
		const secondCell = RecordsListPage.objectRows[0].cells[1];
		await secondCell.clickOn(secondCell.text);

		// should autofill the record fields
		assert.equal(RecordsFormPage.getField(MOCK_DATA.fieldNames.textField).value, recordFixtures[0].data.text_field);
		assert.equal(RecordsFormPage.getField(MOCK_DATA.fieldNames.paragraphField).value, recordFixtures[0].data.paragraph_field);
		assert.equal(RecordsFormPage.getField(MOCK_DATA.fieldNames.numberField).value, recordFixtures[0].data.numbers_field);

		const dateFieldData = await FormFields.getDataForField('value', true, `[data-test-id="${MOCK_DATA.fieldNames.dateField}"]`);
		assert.equal(this.moment(dateFieldData.selected).format("YYYY-MM-DD"), recordFixtures[0].data.date_field)

		const dateTimeFieldData = await FormFields.getDataForField('value', true, `[data-test-id="${MOCK_DATA.fieldNames.dateTimeField}"]`);
		assert.equal(
			this.moment(dateTimeFieldData.selected[0]).format("YYYY-MM-DD") + 'T' + this.moment(dateTimeFieldData.selected[1], "hh:mm A").format("HH:mm:ss"),
			recordFixtures[0].data.date_time_field,
		);

		const lookupField = await FormFields.getDataForField('value', true, `[data-test-id="${MOCK_DATA.fieldNames.lookupField}"]`);
		assert.equal(lookupField.selected, `${recordFixtures[0].data.lookup_field.value} <${recordFixtures[0].data.lookup_field.email}>`);

		const dropdownField1 = await FormFields.getDataForField('value', true, `[data-test-id="${MOCK_DATA.fieldNames.dropdownField1}"]`);
		const dropdownField1dd2 = await FormFields.getDataForField(`${MOCK_DATA.fieldNames.dropdownField1DD2.toLowerCase().split(" ").join("_")}`, true);
		const dropdownField1dd3 = await FormFields.getDataForField(`${MOCK_DATA.fieldNames.dropdownField1DD3.toLowerCase().split(" ").join("_")}`, true);
		assert.equal(dropdownField1.selected, "category level 1"); //recordFixtures[0].data.dropdown_field_1_dd1 choice id
		assert.equal(dropdownField1dd2.selected, "category level 2"); //recordFixtures[0].data.dropdown_field_1_dd2
		assert.equal(dropdownField1dd3.selected, "category level 3"); //recordFixtures[0].data.dropdown_field_1_dd3


		const locationFieldText = await FormFields.getBasicDropdownSelectedText(MOCK_DATA.fieldNames.locationField);
		assert.equal(locationFieldText, 'Canada'); //recordFixtures[0].data.location_field

		const dropdownField2Text = FormFields.getBasicDropdownSelectedText(`${MOCK_DATA.fieldNames.dropdownField2}`);
		assert.equal(dropdownField2Text, '4 GB'); //recordFixtures[0].data.dropdown_field_2
	});

	test('Should update record fields successfully', async function (assert) {
		//mock POST, update_record api
		const handler = this.sinon.stub().returns({
			business_object: {
				data: { ...recordFixtures[0].data, text_field: MOCK_DATA.randomText },
				id: recordFixtures[0].id,
				version: recordFixtures[0].version
			}
		});
		this.server.post('/api/_/custom_objects/1000000179/update_record', handler);

		//render component
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		// click on 1st record row to open edit modal form
		const secondCell = RecordsListPage.objectRows[0].cells[1];
		await secondCell.clickOn(secondCell.text);

		//text field changes
		RecordsFormPage.getField(MOCK_DATA.fieldNames.textField).fillIn(MOCK_DATA.randomText);

		//save the record
		await RecordsFormPage.clickSubmit();

		assert.ok(handler.calledOnce);
		const requestBody = JSON.parse(handler.getCall(0).args[1].requestBody);
		assert.equal(requestBody.data.text_field, MOCK_DATA.randomText);
		assert.equal(requestBody.data.paragraph_field, recordFixtures[0].data.paragraph_field);

		const response = JSON.parse(handler.getCall(0).args[1].response);
		assert.equal(response.business_object.data.version, recordFixtures[0].data.version);
	});

	test('Should show danger flash on update api error', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		//mock POST, update_record api
		this.server.post('/api/_/custom_objects/1000000179/update_record', {}, 500);

		//render component
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		// click on 1st record row to open edit modal form
		const secondCell = RecordsListPage.objectRows[0].cells[1];
		await secondCell.clickOn(secondCell.text);

		await RecordsFormPage.clickSubmit();
		assert.ok(errorFlash.calledOnce);

		this.server.post('/api/_/custom_objects/1000000179/update_record', () => ({}));
		await RecordsFormPage.clickSubmit();
		assert.equal(errorFlash.callCount, 2);
	});
	test('should call submitRecord on Enter key press', async function (assert) {

		//render component
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });
		await RecordsListPage.clickAddRecordsBtn();
		await triggerKeyEvent(`input[data-test-id="${MOCK_DATA.fieldNames.numberField}"]`, 'keydown', 'Enter');
		assert.ok('submitRecord was called on Enter key press for number field');
	})
});
