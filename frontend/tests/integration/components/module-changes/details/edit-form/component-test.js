import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { parseStyleString } from 'freshservice/tests/lib/utils';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import EditPageObject from 'freshservice/tests/pages/components/module-changes/details/edit-form';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_CHANGE = {
	id: 1000,
	human_display_id: 'CHN-1000',
	subject: 'Sample Change',
	description: 'Description of the <b>sample change</b>',
	descriptionText: 'Description of the sample change',
	requester_id: 1,
	requester: {
		id: '1',
		name: 'Support',
		deleted: false,
		email: 'Support@yopmail.com',
		mobile: '10234567889',
		phone: '44345677889',
		value: 'Support',
		details: 'Support <Support@yopmail.com>'
	},
	department_id: 2,
	createdAt: '2020-07-17T12:09:24Z',
	updatedAt: '2020-07-30T15:14:55Z'
};


const MOCK_ERRORS = {
	SERVER_ERROR: { status: '500' }
};

module('Integration | Component | module-changes/details/edit-form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupFroalaEditor(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('changes');
		this.server.loadFixtures('requesters');

		const mockChange = await this.store.findRecord('change', 1, { include : 'requester'});
		mockChange.statusName = 'Open';
		this.model = mockChange;
		this.changeFormFields = await this.store.findAll('changeFormField');
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
	});

	async function renderComponent() {
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::Details::EditForm
				@model = {{this.model}}
				@isFormFieldsLoading = {{false}} />
		`);

		await EditPageObject.triggerEdit();
	}

	async function setupHintAndPlaceholder(fields, valueHash) {
		fields.forEach((field) => {
			const fieldHelptext = `${field.get('name')} helptext`;
			const fieldPlaceholder = `${field.get('name')} placeholder`;

			valueHash[field.get('name')] = {
				helptext: fieldHelptext,
				placeholder: fieldPlaceholder
			}

			field.set('hint', true);
			field.set('helptext', fieldHelptext);
			field.set('placeholder', fieldPlaceholder);
		});
	}

	// Basic Cases
	// 1.1 Should show all available fields
	test('Should load edit form for Change', async function(assert) {
		await renderComponent();

		assert.ok(EditPageObject.hasSubjectField, 'Subject field should be visible');
		assert.ok(EditPageObject.hasRequesterField, 'Requester field should be visible');
		assert.ok(EditPageObject.hasDepartmentField, 'Department field should be visible');
		assert.ok(EditPageObject.hasDescriptionField, 'Description field should be visible');
		assert.ok(EditPageObject.hasAttachmentField, 'Attachment field should be visible');
		assert.ok(EditPageObject.updateButtonDisabled, 'Update button should be disabled by default');
	});

	// 1.2 Should have star for the required fields
	test('Should have star for the required fields', async function(assert) {
		let fields = this.store.peekAll('changeFormField');
		let fieldsToBeMandated = ['subject', 'description'];
		fieldsToBeMandated.forEach(field => {
			fields.findBy('name', field).set('required', true);
		});

		await renderComponent();

		assert.ok(EditPageObject.isSubjectMandatory, 'Subject field should be displayed as mandatory');
		assert.ok(EditPageObject.isRequesterMandatory, 'Requester field should be displayed as mandatory');
		assert.notOk(EditPageObject.isDepartmentMandatory, 'Department field should not be displayed as mandatory');
		assert.ok(EditPageObject.isDescriptionMandatory, 'Description field should be displayed as mandatory');

		// Updating the required attributes in the fields
		fields.findBy('name', 'description').set('required', false);
		fields.findBy('name', 'department').set('required', true);

		await renderComponent();

		assert.ok(EditPageObject.isDepartmentMandatory, 'Department field should be displayed as mandatory');
		assert.notOk(EditPageObject.isDescriptionMandatory, 'Description field should not be displayed as mandatory');
	});

	// 1.3 Should contain the default font-settings set in the `Admin > Email Notifications` in the description Froala editor
	test('Should contain the font-settings set in the `Admin > Email Notifications` in the description Froala editor', async function (assert) {
		const defaultFontSettings = {
			'font-family': '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
			'font-size': '14px'
		};

		stubCurrentAccount({ EmailFontSettings: defaultFontSettings }); // Defaults

		await renderComponent(); // Has some default description filled

		const defaultDescStyleObj = parseStyleString(EditPageObject.descriptionStyle);

		assert.equal(defaultDescStyleObj['font-family'], defaultFontSettings['font-family'],
			'[Default Font] Description font-family is set from current-account');
		assert.equal(defaultDescStyleObj['font-size'], defaultFontSettings['font-size'],
			'[Default Font] Description font-size is set from current-account');
	});

	// 1.3 Should contain the new font-settings set in the `Admin > Email Notifications` in the description Froala editor
	test('Should contain the new font-settings set in the `Admin > Email Notifications` in the description Froala editor', async function (assert) {
		const newFontSettings = {
			'font-family': '"arial black", sans-serif',
			'font-size': '16px',
		};

		stubCurrentAccount({ EmailFontSettings: newFontSettings }); // Updated font settings

		await renderComponent();

		const newDescStyleObj = parseStyleString(EditPageObject.descriptionStyle);

		assert.equal(newDescStyleObj['font-family'], newFontSettings['font-family'],
			'[New Font] Description font-family is updated with new settings');
		assert.equal(newDescStyleObj['font-size'], newFontSettings['font-size'],
		'[New Font] Description font-size is updated with new settings');
	});

	// Validation Cases
	// 2.1 Should add validation to the fields dynamically as configured
	test('Should add validation to the fields dynamically as configured', async function(assert) {
		let fields = this.store.peekAll('changeFormField');
		let fieldsToBeMandated = ['subject', 'department', 'description'];
		fieldsToBeMandated.forEach(field => {
			fields.findBy('name', field).set('required', true);
		});

		await renderComponent();

		assert.ok(EditPageObject.isSubjectMandatory, 'Subject field should be displayed as mandatory');
		assert.ok(EditPageObject.isRequesterMandatory, 'Requester field should be displayed as mandatory');
		assert.ok(EditPageObject.isDepartmentMandatory, 'Department field should be displayed as mandatory');
		assert.ok(EditPageObject.isDescriptionMandatory, 'Description field should be displayed as mandatory');

		await EditPageObject.fillSubject('');
		await EditPageObject.clearRequester();
		await EditPageObject.fillDescription('');

		await EditPageObject.update();
		assert.equal(EditPageObject.errorFields[0].name, 'subject', 'Subject field should throw validation error');
		await EditPageObject.fillSubject('Test Change Subject');

		await EditPageObject.update();
		assert.equal(EditPageObject.errorFields[0].name, 'requesterId', 'Requester field should throw validation error');
		assert.equal(EditPageObject.errorFields[1].name, 'departmentId', 'Department field should throw validation error');
		await FormUtils.autocompleteSelectMultiple('requesterId', 'com', '0');
		// On selecting Requester, the department should also be updated

		await EditPageObject.update();
		assert.equal(EditPageObject.errorFields[0].name, 'description', 'Description field should throw validation error');
		await EditPageObject.fillDescription(TEST_CHANGE.description);

		await EditPageObject.update();
		assert.notOk(EditPageObject.hasErrorsInField, 'No Validation errors');
	});

	// Special Handling Cases
	// 3.1 Should render department as autocomplete in case of department search feature enabled
	test('Should render department as autocomplete in case of department search feature enabled', async function(assert) {
		const DepartmentSearchEnabledAccount = { features: ['department_search'] };
		stubCurrentAccount(DepartmentSearchEnabledAccount);

		await renderComponent();
		assert.ok(EditPageObject.hasDeptSearchField, 'Department field is displayed as auto complete field');
	});

	// 3.2. Should be able to add requester on freeform
	test('Should be able to add new requester by typing in new email', async function(assert) {
		let newEmail = 'somerandom@yopmail.com';

		await renderComponent();

		await EditPageObject.requesterInput();
		await EditPageObject.fillRequester(newEmail);
		await EditPageObject.requesterInput();

		assert.notOk(EditPageObject.updateButtonDisabled, 'Update button should be enabled now');

		let changeData = this.store.peekRecord('change', 1).serialize();
		assert.equal(changeData.email, newEmail, 'Requester Match');
		assert.notOk(Object.prototype.hasOwnProperty.call(changeData, 'requesterId'), 'Requester Id is not sent to API');
	});

	// Field - Value Cases
	// 4.1 Should render values in the respective fields
	test('Should render values in the respective fields', async function(assert) {

		this.store.pushPayload({change: TEST_CHANGE});
		this.set('model', this.store.peekRecord('change', 1000));

		await renderComponent();

		assert.equal(EditPageObject.subjectValue, TEST_CHANGE.subject, 'Subject value should match the model value');
		assert.ok(EditPageObject.requesterValue.toLowerCase().includes('support@yopmail.com'), 'Requester value should match the model value');
		assert.equal(EditPageObject.descriptionValue, TEST_CHANGE.descriptionText, 'Description text should match the model value');
	});

	// 4.2. Should display all available attachments as list
	test('Should display all available attachments as list', async function(assert) {
		this.set('model', await this.store.findRecord('change', 2, { include: 'requester' }));

		await renderComponent();

		assert.equal(EditPageObject.attachments[0].name, 'samsung_note_7_list.csv', 'matching the filename');
		assert.equal	(EditPageObject.attachments[0].size, '(0.28 KB)', 'matching the file size');
	});

	// 5.1. Should be able to update any single fields and update
	test('Should be able to update any single fields and update', async function(assert) {
		await renderComponent();

		let successSpy = spyFlashMessage('success');
		let newSubject = 'Updated Change From Test Case';

		await EditPageObject.fillSubject(newSubject);
		await EditPageObject.update();

		assert.ok(successSpy.calledOnce, 'Success toastr is displayed');

		// Unloading all existing records to prevent using the same data from local ember data
		this.store.unloadAll('changes');
		await renderComponent();

		assert.equal(EditPageObject.subjectValue, newSubject, 'Updated Subject matches');
	});

	// 5.2. Should be able to remove value and update in case of non-mandatory fields
	test('Should be able to remove value and update in case of non-mandatory fields', async function(assert) {
		let successSpy = spyFlashMessage('success');
		let fields = this.store.peekAll('changeFormField');
		fields.findBy('name', 'subject').set('required', false);
		await renderComponent();

		await EditPageObject.fillSubject('');
		await EditPageObject.update();
		assert.ok(successSpy.calledOnce, 'Success toastr is displayed');

		// Unloading all existing records to prevent using the same data from local ember data
		this.store.unloadAll('changes');
		await renderComponent();

		assert.equal(EditPageObject.subjectValue, '', 'Updated Subject matches');
	});

	// Other Cases
	// 6.1. Update button should enable / disable properly based on the form state
	test('Check update button state in edit form for Change', async function(assert) {
		await renderComponent();

		assert.ok(EditPageObject.updateButtonDisabled, 'Update button should be disabled by default');

		await EditPageObject.fillSubject('Change Edited Subject');
		assert.notOk(EditPageObject.updateButtonDisabled, 'Update button should be enabled on a change');
	});

	// 6.2. Clicking on cancel / close should move the focus back to edit button (Accessibility)
	test('Clicking on cancel / close should move the focus back to edit button (Accessibility)', async function(assert) {
		await renderComponent();
		await EditPageObject.triggerCancel();

		assert.equal(document.activeElement.getAttribute('data-test-id'), 'btn-edit-changes', 'Focus should move to the trigger button');
	});

	// 6.3. The model value should be cleared when closing the UIModal
	test('The model value should be cleared when closing the UIModal', async function(assert) {
		await renderComponent();

		const CURR_MODEL_DATA = this.model.toJSON();

		await EditPageObject.fillSubject('');
		await EditPageObject.clearRequester();
		await EditPageObject.fillDescription('');
		assert.notDeepEqual(this.model.toJSON(), CURR_MODEL_DATA, 'Model values are updated');

		await EditPageObject.triggerCancel();
		assert.deepEqual(this.model.toJSON(), CURR_MODEL_DATA, 'Model values retained once cancelled');
	});

	// 7.1 Should show all hint, placeholders for fields if hint and placeholder are applicable
	test('should show all hint, placeholders for fields if hint and placeholder are applicable', async function (assert) {
		let fields = this.store.peekAll('changeFormField');
		const valueHash = {}
		setupHintAndPlaceholder(fields, valueHash);

		await renderComponent();

		await EditPageObject.fillSubject('');
		await EditPageObject.clearRequester();

		assert.equal(EditPageObject.subjectHelpText, valueHash.subject.helptext, 'Subject helptext rendered');
		assert.equal(EditPageObject.requesterHelpText, valueHash.requester.helptext, 'Requester helptext rendered');
		assert.equal(EditPageObject.departmentDropdownHelpText, valueHash.department.helptext, 'Department helptext rendered');
		assert.equal(EditPageObject.descriptionHelpText, valueHash.description.helptext, 'Description helptext rendered');

		assert.equal(EditPageObject.subjectPlaceholder, valueHash.subject.placeholder, 'Subject placeholder rendered');
		assert.equal(EditPageObject.requesterPlaceholder, valueHash.requester.placeholder, 'Requester placeholder rendered');
		assert.equal(EditPageObject.departmentDropdownPlaceholder, valueHash.department.placeholder, 'Department placeholder rendered');
	});

	test('should render department placeholder when department_search feature is enabled', async function(assert) {
		let fields = this.store.peekAll('changeFormField');
		const valueHash = {}
		setupHintAndPlaceholder(fields, valueHash);

		stubCurrentAccount({
			features: ['department_search'],
		});

		await renderComponent();

		assert.equal(EditPageObject.departmentAutoCompletePlaceholder, valueHash.department.placeholder, 'Department placeholder rendered');
	});

	test('should allow search requesters and create requester in change requester field if populate_users is enabled', async function(assert) {
		let fields = this.store.peekAll('changeFormField');
		fields.findBy('name', 'requester').set('populateUsers', true);

		const newMail = 'somerandom1@yopmail.com'

		await renderComponent();

		const choice = await FormUtils.checkIfOptionExists('requesterId', 'andrea', 'andrea');
		assert.ok(choice, 'Requester search enabled');
		await EditPageObject.fillRequester(newMail);
		await EditPageObject.requesterInput();

		const changeData = this.store.peekRecord('change', 1).serialize();
		assert.equal(changeData.email, newMail, 'new requester filled in field');
	});

	test('should not allow search requesters and create requester in change requester field if populate_user is turned off', async function(assert) {
		let fields = this.store.peekAll('changeFormField');
		fields.findBy('name', 'requester').set('populateUsers', false);

		await renderComponent();

		const choice = await FormUtils.checkIfOptionExists('requesterId', 'andrea', 'andrea');
		assert.notOk(choice, 'Requester search enabled');
	});

	test('Change update failure in edit side modal throws 5xx server' , async function(assert) {
		// Mocking the api to throw error
		this.server.put('/api/_/changes/:id', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		await renderComponent();

		await EditPageObject.fillSubject('Test Change Subject');
		await FormUtils.autocompleteSelectMultiple('requesterId', 'com', '0');
		await EditPageObject.fillDescription(TEST_CHANGE.description);

		let failureToasterSpy = spyFlashMessage("danger");
		await EditPageObject.update();
		assert.ok(failureToasterSpy.calledOnce);
	});

});
