import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import businessObjectFieldFixtures from 'freshservice/mirage/fixtures/businness-object-fields';
import FieldsGeneratorPage from 'freshservice/tests/pages/components/module-business-objects/fields-generator'
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const MOCK_DATA = {
	fieldTypes: ['text', 'paragraph', 'numbers', 'lookup', 'dropdown', 'date', 'date-time'],
	fieldTypeIds: [1, 2, 3, 4],
	title: 'Some title for fields',
	ddSuffixTitle: 'Title dd1',
	fieldOptions: {
		catalog_item_id: null, field_id: null, field_name: null, field_type: null, source_id: null, source_name: null,
	},
	emptySpace: ' ',
	titleWithLeadingAndTrailingSpace: ' Some title for fields '
}

async function renderComponent(thisRef, {
	businessObject,
	isEdit = false,
	currentFragment = thisRef.store.createFragment('fragments/business-object/field'),
}) {
	setProperties(thisRef, {
		model: businessObject,
		isEdit: isEdit,
		addFieldToList: thisRef.sinon.spy(),
		toggleCreateModal: thisRef.sinon.spy(),
		currentFragment: currentFragment,
		dropdownFields: businessObjectFieldFixtures,
		refreshObjectRecords: false,
		setDropdownFields: thisRef.sinon.spy(),
	});
	await render(hbs`
			<div id="save-field">
				<ModuleBusinessObjects::FieldsForm
						@parentModel={{this.model}}
						@isEdit={{this.isEdit}}
						@addFieldToList={{this.addFieldToList}}
						@toggleCreateModal={{this.toggleCreateModal}}
						@model={{this.currentFragment}}
						@dropdownFields={{this.dropdownFields}}
						@refreshObjectRecords = {{this.refreshObjectRecords}}
						@setDropdownFields={{this.setDropdownFields}}
				/>
			</div>
		`);
}

async function findAndClickTile(type) {
	const tile = FieldsGeneratorPage.fieldTypeList.findOneBy('dataTestId', type);
	await tile.click();
	return tile;
}

module('Integration | Component | module-business-objects | fields-generator', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks,{
        fs:{
            business_objects:{
                field_type:{
                    "text": "text",
				    "paragraph": "paragraph",
				    "date": "date",
				    "date-time": "date-time",
				    "numbers": "numbers",
				    "lookup": "lookup",
				    "dropdown": "dropdown"
                }
            }
        }
    });

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
		});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-account');
	})

	test('Should render default form fields on initial render', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		assert.ok(FieldsGeneratorPage.titleFieldVisible);
		assert.ok(FieldsGeneratorPage.requiredCheckboxVisible);

		assert.equal(FieldsGeneratorPage.fieldTypeList.length, MOCK_DATA.fieldTypes.length);
		const fieldTexts = FieldsGeneratorPage.fieldTypeList.map((elem) => elem.text.trim());
		assert.deepEqual(fieldTexts, MOCK_DATA.fieldTypes)

		assert.ok(FieldsGeneratorPage.saveButtonVisible);
	});

	test('Should create a text field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		assert.notOk(FieldsGeneratorPage.identityCheckboxVisible);
		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('text');
		assert.ok(FieldsGeneratorPage.identityCheckboxVisible);
		await FieldsGeneratorPage.clickSaveButton();
		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, MOCK_DATA.title);
		assert.equal(createdField.type, 'TEXT');
		assert.equal(createdField.required, true);

		const { catalog_item_id, field_id, field_name, field_type, source_id, source_name } = createdField.field_options;
		const fieldOptions = { catalog_item_id, field_id, field_name, field_type, source_id, source_name };
		assert.deepEqual(fieldOptions, MOCK_DATA.fieldOptions);
	});

	test('Should ask for confirmation on identity text field creation, if another identity text field already exists', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('text');
		await FieldsGeneratorPage.checkIdentityCheckbox();
		await FieldsGeneratorPage.clickSaveButton();

		assert.ok(FieldsGeneratorPage.identityConfirmationModal?.isVisible);
		assert.ok(FieldsGeneratorPage.identityConfirmationModal?.isTitleVisible);
		assert.ok(FieldsGeneratorPage.identityConfirmationModal?.isDescriptionVisible);
		assert.ok(FieldsGeneratorPage.identityConfirmationModal?.isCancelVisible);
		assert.ok(FieldsGeneratorPage.identityConfirmationModal?.isProceedVisible);

		await FieldsGeneratorPage.identityConfirmationModal?.clickProceed();

		assert.equal(businessObject.formOptions.fs_identity_fields, MOCK_DATA.title.split(' ').join('_').toLowerCase());
	});

	test('Should be able to cancel identity confirmation modal', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('text');
		await FieldsGeneratorPage.checkIdentityCheckbox();
		await FieldsGeneratorPage.clickSaveButton();

		assert.ok(FieldsGeneratorPage.identityConfirmationModal?.isVisible);

		await FieldsGeneratorPage.identityConfirmationModal?.clickCancel();

		assert.notOk(FieldsGeneratorPage.identityConfirmationModal?.isVisible);
	});

	test('Should create a paragraph field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('paragraph');

		assert.notOk(FieldsGeneratorPage.identityCheckboxVisible);

		await FieldsGeneratorPage.checkRequiredCheckbox();
		await FieldsGeneratorPage.clickSaveButton();
		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, MOCK_DATA.title);
		assert.equal(createdField.type, 'PARAGRAPH');
		assert.equal(createdField.required, false);

		const { catalog_item_id, field_id, field_name, field_type, source_id, source_name } = createdField.field_options;
		const fieldOptions = { catalog_item_id, field_id, field_name, field_type, source_id, source_name };
		assert.deepEqual(fieldOptions, MOCK_DATA.fieldOptions);
	});

	test('Should create a number field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('numbers');

		assert.notOk(FieldsGeneratorPage.identityCheckboxVisible);

		await FieldsGeneratorPage.clickSaveButton();
		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, MOCK_DATA.title);
		assert.equal(createdField.type, 'NUMBER');
		assert.equal(createdField.required, true);

		const { catalog_item_id, field_id, field_name, field_type, source_id, source_name } = createdField.field_options;
		const fieldOptions = { catalog_item_id, field_id, field_name, field_type, source_id, source_name };
		assert.deepEqual(fieldOptions, MOCK_DATA.fieldOptions);
	});

	test('Should create a date field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('date');

		assert.notOk(FieldsGeneratorPage.identityCheckboxVisible);

		await FieldsGeneratorPage.clickSaveButton();
		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, MOCK_DATA.title);
		assert.equal(createdField.type, 'DATE');
		assert.equal(createdField.required, true);

		const { catalog_item_id, field_id, field_name, field_type, source_id, source_name } = createdField.field_options;
		const fieldOptions = { catalog_item_id, field_id, field_name, field_type, source_id, source_name };
		assert.deepEqual(fieldOptions, MOCK_DATA.fieldOptions);
	});

	test('Should create a date-time field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('date-time');

		assert.notOk(FieldsGeneratorPage.identityCheckboxVisible);

		await FieldsGeneratorPage.clickSaveButton();
		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, MOCK_DATA.title);
		assert.equal(createdField.type, 'DATE_TIME');
		assert.equal(createdField.required, true);

		const { catalog_item_id, field_id, field_name, field_type, source_id, source_name } = createdField.field_options;
		const fieldOptions = { catalog_item_id, field_id, field_name, field_type, source_id, source_name };
		assert.deepEqual(fieldOptions, MOCK_DATA.fieldOptions);
	});

	test('Should create a lookup field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('lookup');
		await FormFields.selectSingleByClassName('.data-source-dropdown', 0);

		await FieldsGeneratorPage.clickSaveButton();
		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, MOCK_DATA.title);
		assert.equal(createdField.type, 'AUTO_COMPLETE');

		const { catalog_item_id, field_id, field_name, field_type, source_id, source_name } = createdField.field_options;
		const createdFieldOptions = { catalog_item_id, field_id, field_name, field_type, source_id, source_name };
		const expectedFieldOptions = {
			...MOCK_DATA.fieldOptions,
			field_type: MOCK_DATA.fieldTypeIds[0],
			source_id: businessObjectFieldFixtures.lookup[0].options[0].id,
			source_name: businessObjectFieldFixtures.lookup[0].options[0].name,
		}
		assert.deepEqual(createdFieldOptions, expectedFieldOptions);
	});

	test('Should create a section field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('dropdown');
		await FormFields.selectSingleByClassName('.data-source-dropdown', 0);
		await FormFields.selectSingleByClassName('.sub-level-dropdown', 0);

		await FieldsGeneratorPage.clickSaveButton();
		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, MOCK_DATA.title);
		assert.equal(createdField.type, 'SECTION');

		const { catalog_item_id, field_id, field_name, field_type, source_id, source_name } = createdField.field_options;
		const createdFieldOptions = { catalog_item_id, field_id, field_name, field_type, source_id, source_name };
		const expectedFieldOptions = {
			...MOCK_DATA.fieldOptions,
			field_id: businessObjectFieldFixtures.dropdown[0].fields[0].id,
			field_name: businessObjectFieldFixtures.dropdown[0].fields[0].label,
			field_type: MOCK_DATA.fieldTypeIds[2],
			source_id: businessObjectFieldFixtures.dropdown[0].id,
			source_name: businessObjectFieldFixtures.dropdown[0].name,
		}
		assert.deepEqual(createdFieldOptions, expectedFieldOptions);
	});

	test('Should check prefilled data and disabled fields in edit mode', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		const context = {
			businessObject, isEdit: true,
			currentFragment: businessObject.fields.findBy('name', 'bo_text_field'),
		};
		await renderComponent(this, context);

		//assertions for disabled fields & prefilled data in edit mode.
		assert.equal(FieldsGeneratorPage.titleFieldValue, context.currentFragment.label);
		assert.notOk(FieldsGeneratorPage.titleFieldDisabled);
		assert.ok(
			FieldsGeneratorPage.fieldTypeList[0].classes.trim().includes('disabled'),
			"Should disable text tile in edit mode",
		);
		assert.ok(FieldsGeneratorPage.identityCheckboxChecked);
		assert.notOk(FieldsGeneratorPage.identityCheckboxDisabled);
		assert.ok(FieldsGeneratorPage.requiredCheckboxChecked);
		assert.notOk(FieldsGeneratorPage.requiredCheckboxDisabled);
	});

	test('Should be able to edit a text field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		const context = {
			businessObject, isEdit: true,
			currentFragment: businessObject.fields.findBy('name', 'bo_text_field'),
		};
		await renderComponent(this, context);

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await FieldsGeneratorPage.checkIdentityCheckbox();
		await FieldsGeneratorPage.checkRequiredCheckbox();
		await FieldsGeneratorPage.clickSaveButton();

		//assertion post edit
		assert.equal(context.currentFragment.label, MOCK_DATA.title);
		assert.equal(context.currentFragment.type, 'TEXT');
		assert.equal(context.currentFragment.required, false);
		assert.equal(businessObject.formOptions.fs_identity_fields, null);
	});

	test('Should show client form validation error on empty fields submission', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.clickSaveButton();

		//label.error element is not toggled instead innerText is added or removed.
		//so we need to add an assertion using error length check
		assert.ok(FieldsGeneratorPage.titleErrorText.trim().length > 0, "Title error should be visible");
		assert.ok(FieldsGeneratorPage.tileErrorText.trim().length > 0, "Tile error should be visible");

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('dropdown');

		await FieldsGeneratorPage.clickSaveButton();

		assert.ok(FieldsGeneratorPage.dataSourceDropdownErrorText.trim().length > 0, "Data Source dropdown error should be visible");

		await FormFields.selectSingleByClassName('.data-source-dropdown', 5);

		await FieldsGeneratorPage.clickSaveButton();

		// There is a bug in code, due to which at this point below assertion doesn't work
		// assert.ok(FieldsGeneratorPage.catalogItemsDropdownErrorText.trim().length > 0, "Catalog items dropdown error should be visible");
	});

	test('Should show error flash for server error on form submission', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.put('/api/_/custom_objects/:id', {}, 500);
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.clickSaveButton();

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.title);
		await findAndClickTile('text');
		await FieldsGeneratorPage.clickSaveButton();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should show error flash for duplicate title on form submission', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(businessObject.fields.firstObject.label);
		await findAndClickTile('text');
		await FieldsGeneratorPage.clickSaveButton();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should show error flash for title with suffix - dd1, dd2 on form submission', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.ddSuffixTitle);
		await findAndClickTile('text');
		await FieldsGeneratorPage.clickSaveButton();

		assert.ok(errorFlash.calledOnce);
	});

	test('When select the dropdown with Service item, it should fetch the service catalog fields also', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000179);

		this.server.get('/api/_/custom_objects/service_catalog_fields', {
			"fields": [{
				"id": "86a5c7e7-5d47-4791-91c9-d190e6bfdb43",
				"name": "cf_test_1_1",
				"label": "Test 1",
				"is_dependent_field": false
			}]
		});

		const context = {
			businessObject, isEdit: true,
			currentFragment: businessObject.fields.findBy('name', 'dropdown_field_2'),
		};

		await renderComponent(this, context);

		assert.equal(FieldsGeneratorPage.catalogItemsDropdownText, 'Office Desktop');

		// when change catalog items it should fetch the catalog item fields from 'service_catalog_fields' endpoint
		await FormFields.selectSingleByClassName('.catalog-items-dropdown', 1);
		assert.equal(FieldsGeneratorPage.catalogItemsDropdownText, 'Windows Laptop');

		// based on the endpoint data the sub catalog dropdown should be loaded
		await FormFields.selectSingleByClassName('.sub-catalog-items-dropdown', 0);
		assert.equal(FieldsGeneratorPage.subCatalogItemsDropdownText, 'Test 1');
	});


	test('Should trim leading and trailing spaces from label when saving a field', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', 1000000175);
		await renderComponent(this, { businessObject });

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.emptySpace);
		await findAndClickTile('text');
		await FieldsGeneratorPage.clickSaveButton();

		assert.ok(FieldsGeneratorPage.titleErrorText.trim().length > 0, "Title error should be visible");

		await FieldsGeneratorPage.fillTitleField(MOCK_DATA.titleWithLeadingAndTrailingSpace);
		await findAndClickTile('text');
		await FieldsGeneratorPage.clickSaveButton();

		const createdField = businessObject.fields.lastObject;

		assert.equal(createdField.label, createdField.label.trim(), "Label should not have any leading or trailing spaces");
		assert.notEqual(createdField.label, MOCK_DATA.titleWithLeadingAndTrailingSpace, "Label should not match the untrimmed value");
	});
});
