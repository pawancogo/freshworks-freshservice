import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { parseStyleString } from 'freshservice/tests/lib/utils';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import EditPageObject from 'freshservice/tests/pages/components/module-problems/details/edit-form';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_PROBLEM = {
	id: 1000,
	human_display_id: 'PRB-1000',
	subject: 'Sample Problem',
	description: 'Description of the <b>sample problem</b>',
	descriptionText: 'Description of the sample problem',
	requester_id: 1,
	requester: {
    'id': '1',
    'name': 'Support',
    'deleted': false,
    'email': 'Support@yopmail.com',
    'mobile': '10234567889',
    'phone': '44345677889',
    'value': 'Support',
    'details': 'Support <Support@yopmail.com>'
	},
	requester_for_hover_card: {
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

module('Integration | Component | module-problems/details/edit-form', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupFroalaEditor(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('problems');
		this.server.loadFixtures('requesters');

		const mockProblem = await this.store.findRecord('problem', 1, { include : 'requester'});
		this.model = mockProblem;

		stubCurrentAccount();
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
	});

	async function renderComponent(context) {
		context.store.unloadAll('problemFormField');
		context.problemFormFields = await context.store.findAll('problemFormField');

		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleProblems::Details::EditForm
				@model = {{this.model}}
				@isFormFieldsLoading = {{true}}
			/>
		`);

		await EditPageObject.triggerEdit();
	}

	// Basic Cases
	// 1.1 Should show all available fields
	test('Should load edit form for Problem', async function(assert) {
		await renderComponent(this);

		assert.ok(EditPageObject.hasSubjectField, 'Subject field should be visible');
		assert.ok(EditPageObject.hasRequesterField, 'Requester field should be visible');
		assert.ok(EditPageObject.hasDepartmentField, 'Department field should be visible');
		assert.ok(EditPageObject.hasDescriptionField, 'Description field should be visible');
		assert.ok(EditPageObject.hasAttachmentField, 'Attachment field should be visible');
		assert.ok(EditPageObject.updateButtonDisabled, 'Update button should be disabled by default');
	});

	// 1.2 Should have star for the required fields
	test('Should have star for the required fields', async function(assert) {
		this.server.fieldsConfig = {
			overrideFieldConfig: {
				subject: { required: true },
				requester: { required: true },
				description: { required: true }
			}
		};

		await renderComponent(this);

		assert.ok(EditPageObject.isSubjectMandatory, 'Subject field should be displayed as mandatory');
		assert.ok(EditPageObject.isRequesterMandatory, 'Requester field should be displayed as mandatory');
		assert.notOk(EditPageObject.isDepartmentMandatory, 'Department field should not be displayed as mandatory');
		assert.ok(EditPageObject.isDescriptionMandatory, 'Description field should be displayed as mandatory');

		this.server.fieldsConfig = {
			overrideFieldConfig: {
				department: { required: true }
			}
		};

		await renderComponent(this);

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

		await renderComponent(this); // Has some default description filled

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

		await renderComponent(this);

		const newDescStyleObj = parseStyleString(EditPageObject.descriptionStyle);
		
		assert.equal(newDescStyleObj['font-family'], newFontSettings['font-family'],
			'[New Font] Description font-family is updated with new settings');
		assert.equal(newDescStyleObj['font-size'], newFontSettings['font-size'], 
		'[New Font] Description font-size is updated with new settings');
	});

	// Validation Cases
	// 2.1 Should add validation to the fields dynamically as configured
	test('Should add validation to the fields dynamically as configured', async function(assert) {
		this.server.fieldsConfig = {
			overrideFieldConfig: {
				subject: { required: true },
				requester: { required: true },
				department: { required: true },
				description: { required: true }
			}
		}
		
		await renderComponent(this);

		assert.ok(EditPageObject.isSubjectMandatory, 'Subject field should be displayed as mandatory');
		assert.ok(EditPageObject.isRequesterMandatory, 'Requester field should be displayed as mandatory');
		assert.ok(EditPageObject.isDepartmentMandatory, 'Department field should be displayed as mandatory');
		assert.ok(EditPageObject.isDescriptionMandatory, 'Description field should be displayed as mandatory');

		await EditPageObject.fillSubject('');
		await EditPageObject.clearRequester();
		await EditPageObject.fillDescription('');

		await EditPageObject.update();
		assert.equal(EditPageObject.errorFields[0].name, 'subject', 'Subject field should throw validation error');
		await EditPageObject.fillSubject('Test Problem Subject');

		await EditPageObject.update();
		assert.equal(EditPageObject.errorFields[0].name, 'requesterId', 'Requester field should throw validation error');
		assert.equal(EditPageObject.errorFields[1].name, 'departmentId', 'Department field should throw validation error');
		await FormUtils.autocompleteSelectMultiple('requesterId', 'com', '0');
		// On selecting Requester, the department should also be updated

		await EditPageObject.update();
		assert.equal(EditPageObject.errorFields[0].name, 'description', 'Description field should throw validation error');
		await EditPageObject.fillDescription(TEST_PROBLEM.description);

		await EditPageObject.update();
		assert.notOk(EditPageObject.hasErrorsInField, 'No Validation errors');
	});

	// Special Handling Cases
	// 3.1 Should render department as autocomplete in case of department search feature enabled
	test('Should render department as autocomplete in case of department search feature enabled', async function(assert) {
		const DepartmentSearchEnabledAccount = { features: ['department_search'] };
		stubCurrentAccount(DepartmentSearchEnabledAccount);

		await renderComponent(this);
		assert.ok(EditPageObject.hasDeptSearchField, 'Department field is displayed as auto complete field');
	});

	// 3.2. Should be able to add requester on freeform
	test('Should be able to add new requester by typing in new email', async function(assert) {
		let newEmail = 'somerandom@yopmail.com';

		await renderComponent(this);

		await EditPageObject.requesterInput();
		await EditPageObject.fillRequester(newEmail);
		await EditPageObject.requesterInput();

		assert.notOk(EditPageObject.updateButtonDisabled, 'Update button should be enabled now');

		let problemData = this.store.peekRecord('problem', 1).serialize();
		assert.equal(problemData.email, newEmail, 'Requester Match');
		assert.notOk(Object.prototype.hasOwnProperty.call(problemData, 'requesterId'), 'Requester Id is not sent to API');
	});

	// 3.3 Should render department value as autocomplete and update it in case of department search feature enabled
	test('Should render department value as autocomplete and update it in case of department search feature enabled', async function(assert) {
		const DepartmentSearchEnabledAccount = { features: ['department_search'] };
		stubCurrentAccount(DepartmentSearchEnabledAccount);

		const serverProblemObj = this.server.create('problem', 'withRequester', 'withDepartmentAsSearch', { id: 95 });

		this.model = await this.store.findRecord('problem', serverProblemObj.id, { include: 'requester'});

		await renderComponent(this);

		const initialDeptId = this.model.departmentId;
		const departmentFieldData = await FormUtils.getDataForField('departmentId', true);

		assert.equal(departmentFieldData.selected, this.model.department.name, 'When department_search feature enabled Model`s department name is rendered in field on load');

		await FormUtils.autocompleteSelectMultiple('departmentId', 'Customer', '0');
		
		const departmentUpdatedData = await FormUtils.getDataForField('departmentId', true);

		assert.notEqual(departmentUpdatedData.selected, this.model.department.name, 'Another Department is searched and updated in form');

		await EditPageObject.update();

		assert.notEqual(this.model.departmentId, initialDeptId, 'Model was updated with the new department successfully');
	});

	// Field - Value Cases
	// 4.1 Should render values in the respective fields
	test('Should render values in the respective fields', async function(assert) {

		this.store.pushPayload({problem: TEST_PROBLEM});
		this.set('model', this.store.peekRecord('problem', 1000));

		await renderComponent(this);

		assert.equal(EditPageObject.subjectValue, TEST_PROBLEM.subject, 'Subject value should match the model value');
		assert.ok(EditPageObject.requesterValue.toLowerCase().includes('support@yopmail.com'), 'Requester value should match the model value');
		assert.equal(EditPageObject.descriptionValue, TEST_PROBLEM.descriptionText, 'Description text should match the model value');
	});

	// 4.2. Should display all available attachments as list
	test('Should display all available attachments as list', async function(assert) {
		this.set('model', await this.store.findRecord('problem', 2, { include: 'requester' }));

		await renderComponent(this);

		assert.equal(EditPageObject.attachments[0].name, 'samsung_note_7_list.csv', 'matching the filename');
		assert.equal	(EditPageObject.attachments[0].size, '(0.28 KB)', 'matching the file size');
	});

	// Field Update Cases
	// 5.1. Should be able to delete the attachments and save
	// Currently skipping this, as the update button can't be enabled via test case when adding attachment
	skip('Should be able to delete the attachments and save', async function(assert) {

		await renderComponent(this);
		assert.equal(EditPageObject.attachments.length, 0, 'No Attachments');

		await EditPageObject.addAttachment({ files: [new Blob(['fileName'])] });
		assert.equal(EditPageObject.attachments.length, 1, 'Attachment Visible');

		await EditPageObject.update();
		// Unloading all existing records to prevent using the same data from local ember data
		this.store.unloadAll('problems');
		await renderComponent(this);

		assert.equal(EditPageObject.attachments[0].name, 'fileName', 'Attachment Visible');
	});

	// 5.2. Should be able to update any single fields and update
	test('Should be able to update any single fields and update', async function(assert) {
		await renderComponent(this);

		let successSpy = spyFlashMessage('success');
		let newSubject = 'Updated Problem From Test Case';

		await EditPageObject.fillSubject(newSubject);
		await EditPageObject.update();

		assert.ok(successSpy.calledOnce, 'Success toastr is displayed');

		// Unloading all existing records to prevent using the same data from local ember data
		this.store.unloadAll('problems');
		await renderComponent(this);

		assert.equal(EditPageObject.subjectValue, newSubject, 'Updated Subject matches');
	});

	// 5.3. Should be able to remove value and update in case of non-mandatory fields
	test('Should be able to remove value and update in case of non-mandatory fields', async function(assert) {
		let successSpy = spyFlashMessage('success');

		await renderComponent(this);

		await EditPageObject.fillSubject('');
		await EditPageObject.update();
		assert.ok(successSpy.calledOnce, 'Success toastr is displayed');

		// Unloading all existing records to prevent using the same data from local ember data
		this.store.unloadAll('problems');
		await renderComponent(this);

		assert.equal(EditPageObject.subjectValue, '', 'Updated Subject matches');
	});

	// 5.4 Should update department automatically when updated requester has a department assigned to them
	test('Should update department (with department_search feature) automatically when updated requester has a department assigned to them', async function(assert) {
		this.server.get('/search/autocomplete/itil_agents', (schema, request) => {
			const { q, qf } = request.queryParams;
			const filterAgent = schema.db.agents.filter(agent => agent.fullName.includes(q));
			filterAgent[0][qf] = `${filterAgent[0].fullName} <${filterAgent[0].email}>`;
			filterAgent[0]['value'] = filterAgent[0].fullName;
			return {results: filterAgent };
		});

		this.server.get('/itil/departments/user_departments', (schema, request) => {
			const { id } = request.queryParams;

			let department;
			const departmentId = schema.db.agents.find(id)?.departmentId;
			
			departmentId && (department = schema.db.departments.find(departmentId));
			
			return department ? [department] : [];
		});		

		const DepartmentSearchEnabledAccount = { features: ['department_search'] };
		stubCurrentAccount(DepartmentSearchEnabledAccount);

		const serverProblemObj = this.server.create('problem', 'withRequester', 'withDepartmentAsSearch', { id: 95 });

		this.model = await this.store.findRecord('problem', serverProblemObj.id, { include: 'requester'});

		await renderComponent(this);

		const agentServerData = this.server.create('agent', 'withDepartment', { id: '865', first_name: 'RandomReq', last_name: 'Agent' });
		const agentWithoutDeptServerData = this.server.create('agent', { id: '866', first_name: 'Without', last_name: 'Dept' });
		
		await FormUtils.autocompleteSelectMultiple('requesterId', agentServerData.first_name, '0');

		const requesterValue = await FormUtils.getDataForField('requesterId', true);
		assert.equal(requesterValue.selected, `${agentServerData.fullName} <${agentServerData.email}>`, 'Requester is updated');
		
		const departmentValue = await FormUtils.getDataForField('departmentId', true);
		assert.equal(departmentValue.selected, this.server.db.departments.find(agentServerData.departmentId)?.name, 'Department is updated automatically when filled requester is associated to any department');

		await FormUtils.autocompleteSelectMultiple('requesterId', agentWithoutDeptServerData.first_name, '0');
		
		const requesterWithoutDeptValue = await FormUtils.getDataForField('requesterId', true);
		assert.equal(requesterWithoutDeptValue.selected, `${agentWithoutDeptServerData.fullName} <${agentWithoutDeptServerData.email}>`, 'Requester without department is assigned');
		
		const revertedDepartmentValue = await FormUtils.getDataForField('departmentId', true);
		assert.equal(revertedDepartmentValue.selected, null, 'Department is set to null when filled requester is not associated to any department');
	});

	// Other Cases
	// 6.1. Update button should enable / disable properly based on the form state
	test('Update button should enable / disable properly based on the form state', async function(assert) {
		await renderComponent(this);

		assert.ok(EditPageObject.updateButtonDisabled, 'Update button should be disabled by default');

		await EditPageObject.fillSubject('Problem Edited Subject');
		assert.notOk(EditPageObject.updateButtonDisabled, 'Update button should be enabled on a change');
	});

	// 6.2. Clicking on cancel / close should move the focus back to edit button (Accessibility)
	test('Clicking on cancel / close should move the focus back to edit button (Accessibility)', async function(assert) {
		await renderComponent(this);
		await EditPageObject.triggerCancel();

		assert.equal(document.activeElement.getAttribute('data-test-id'), 'btn-edit-problems', 'Focus should move to the trigger button');
	});

	// 6.3. The model value should be cleared when closing the UIModal
	test('The model value should be cleared when closing the UIModal', async function(assert) {
		await renderComponent(this);

		const CURR_MODEL_DATA = this.model.toJSON();

		await EditPageObject.fillSubject('');
		await EditPageObject.clearRequester();
		await EditPageObject.fillDescription('');
		assert.notDeepEqual(this.model.toJSON(), CURR_MODEL_DATA, 'Model values are updated');

		await EditPageObject.triggerCancel();
		assert.deepEqual(this.model.toJSON(), CURR_MODEL_DATA, 'Model values retained once cancelled');
	});

});
